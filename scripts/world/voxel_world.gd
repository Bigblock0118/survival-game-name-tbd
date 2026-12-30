class_name VoxelWorld
extends Node
## Authoritative voxel storage. Gameplay never writes here directly: it goes
## through GameAuthority, which validates and then calls set_micro/set_block.
## Coordinates: block (1 m) and cell ("micro", 0.5 m = block * 2 + local cell).

## 1024 x 384 x 1024 blocks: the map's first 1024 m (world generation phase 2;
## Block, Q32) and 384 blocks tall (Block, 2026-12-26, question 3830: "Raise
## the ceiling to 384", room over the peaks for the deep sea's lift; it was
## 320 from 2026-12-23 and 128 before). Most of a column is sky: `levels` says
## how many of its chunks can hold anything, so loops over a column stop there.
const SIZE_CHUNKS := Vector3i(64, 24, 64)


## The world's top, in metres: where a scan down a column for the ground
## starts when it has no height of its own to start from.
static func ceiling_y() -> float:
	return float(SIZE_CHUNKS.y * VoxelDefs.CHUNK)

var size_chunks := SIZE_CHUNKS
var size_blocks := SIZE_CHUNKS * VoxelDefs.CHUNK
## The map's west and north edges (world generation phase 2, step 3): chunk
## and block coordinates run from min_chunks / min_blocks (0 or negative) up
## to size_chunks / size_blocks (exclusive). The default is the 1024 m map
## from 0; `set_span` opens regions on every side of region (0, 0), where the
## game starts, so x and z can be negative: use floori and >> on them, never
## int() or / on a coordinate.
var min_chunks := Vector3i.ZERO
var min_blocks := Vector3i.ZERO
var world_seed := 1
## A region was made (world generation phase 2): its generated entities,
## for the entity manager (main adds copies, GeneratedEntities.add_region).
signal region_built(region: Vector2i, entities: Array)
## True while `region_built` is announcing a region made in the background,
## far from every player: listeners may take its things in over some frames
## (GeneratedEntities.add_region).
var region_in_background := false
## Water surface or current changed in these block columns (dams): the water look re-reads them.
signal flow_changed(rect: Rect2i)

## Chunks by coordinate (Vector3i -> ChunkData), made the first time anything
## asks for one (`_chunk_raw`): a chunk not filled yet shares the air array
## (`ChunkData.pending`). World generation phase 2: the map grows by regions.
var chunks := {}
## Generator data per chunk column (world generation phase 2, step 3), keyed
## by Vector2i(cx, cz): [heights (PackedInt32Array), water distance
## (PackedFloat32Array), current (PackedVector2Array), soil (PackedByteArray,
## 3 bytes a column), water surface (PackedInt32Array, -1 for none), the
## half-height state of the top block (PackedByteArray, 0 for a whole block;
## quarter-block terrain)], 16 x 16 columns each, index lx + lz * 16. Read through
## gen_height, wdist, flow_at and soil_at, never directly, so columns can be
## generated and dropped as players move (the endless map). Never saved:
## always regenerated from the seed.
## - heights: the generator's surface height (for spawning, trees, soil).
## - water distance: to the nearest channel or pond, scaled so a channel edge
##   reads like the old stream's (2.5 at the bank). Used for placement.
## - current in m/s (x, z): the river and streams flow downhill, ponds and dry
##   ground are still. Read by swimming and the water shader.
## - soil: the top soil block as generated (0 = bare rock), its depth in
##   blocks, and the hill share (0-255). Soil reads its traits from these
##   (Block, Q54).
var columns := {}
## Boulders from the generator: block column Vector2i(x, z) ->
## Vector3i(first y, last y, block state): granite for the erratics, the
## local rock for a rock boulder (MarkerStones.place_boulders); written when
## the column is filled.
var erratics := {}
## The generator that made this world, kept to fill chunk columns on demand.
var gen: WorldGenerator = null
var filling_dams := {}   # chunk column -> {pool id: upstream seed}, independent of column storage
var water_over := {}   # chunk column -> {column index: [water top, current]} (dams' pools, Dams)
var race_water := {}   # chunk column -> {column index: [top cell, current]}: the dug channels that run (WaterRaces)
var spills := {}       # block column Vector2i -> Vector3(strength, head m, m^3/s) where a dam spills (a head below 0 is not read yet: `spill_info`)
var flow_version := 0  # bumped by mark_flow_changed
var dam_seeds: Array = []   # Vector2i upstream water columns of beaver dams just laid, for Dams to fill their pools
var _region_queue: Array[Vector2i] = []   # regions to make in the background, nearest first (step_regions)
var _carve_todo: Array = []                  # carvings of regions made in the background, found one outcrop at a time: [{"r", "i", "oc"}]
var _carve_wait: Array = []                  # the same, waiting for a region around the outcrop to be made
## Filled chunk columns (Vector2i -> true). Untouched ones further than
## `keep_m` from every player are dropped again (`unload_far`).
var filled := {}
var _levels := {}   # filled column (Vector2i) -> chunks of it that can hold anything (`levels`)
var _gen_levels := {}   # column not filled yet -> chunks its generator data can fill (`levels_ahead`)
## Generated pieces stand at most this many blocks over a column's highest
## ground or water (a camp's lean-to, a beaver dam): `levels_ahead` allows for them.
const GEN_STAMP_UP := 8
## Columns being filled on worker threads without waiting (`prefill_start`):
## column -> its job ({"gid", "todo"}). Anything that touches one first
## finishes its job (`_end_async`), so no column is ever filled twice.
var _async_fill := {}
var _async_jobs: Array = []
## A region step that must not run beside fill workers (they read what it
## writes) lets them run out for up to this many calls, a frame each, before
## it waits for them in its frame (`fills_quiet`; walking into new land on
## Low, 2026-12-28: waiting for a batch at once held frames up to ~110 ms).
const FILL_HOLD_CALLS := 20
var _fill_hold_calls := 0   # calls `fills_quiet` has answered false in a row
var _fill_hold_frame := -1   # the frame it last did (renderer batches are held back while recent)
const CARVE_BUDGET_US := 2000   # time a frame spends looking for a carving's rock face (_carve_next)
const REGION_OFF_WAY := 4.0   # in the background queue's order a metre off a moving player's way counts as this many along it
const REGION_WAY_STEP_M := 64.0   # queue_regions_near looks along a moving player's way in steps of this
const KEEP_M := 384.0
## A short view (Low's 96 m) keeps land less far: about 140 MB less on an
## 8 GB computer, with nothing seen to change (speed on weaker PCs).
const SHORT_VIEW_M := 96.0
const SHORT_KEEP_M := 256.0
var keep_m := KEEP_M
var _air := PackedByteArray()            # shared by every chunk not generated yet
## Springs where streams rise (water surface position), from the generator.
var springs := PackedVector3Array()
var fall_spots := PackedVector3Array()   # one per generated waterfall: (x, drop m, z) at its lip
var fall_feet: Array = []   # one per generated waterfall: {"pos" (its foot, on the pool's surface), "dir" (downstream), "hw", "drop" m} (FallMist)
var fall_sheet := {}   # Vector2i chunk column -> {Vector2i corner: Vector4}: falls over a slanting lip drawn as one smooth sheet (FallSheet, question 921)
var falls := {}   # Vector2i block column -> Vector3(1, drop m, -1): generated waterfalls (Basins), read like spills
## Limestone outcrop centres (x, z), from the generator: every 512 m region
## has its own (world generation phase 2). Hints point to the nearest.
var outcrops := PackedVector2Array()
var generated_entities: Array = []       # entity dictionaries produced by the generator
var generated_cols := {}                 # GeneratedEntities.column_of key -> Vector2i(first index in generated_entities, count)
var gen_stats := {}
## Blocks edited since the authority last looked (water flow reacts to them).
## Only logged while `log_edits` is on, so generation and loading add nothing.
var log_edits := false
var edit_log: Array[Vector3i] = []
var growth_log: Array[Vector3i] = []   # the same edits, for grass creeping back (PlantSpread)
## Bumped on every block or cell edit: room checks (Shelters) cache on it.
var edit_count := 0
## How many times this world was made from a seed (`generate`). What is drawn
## from the world (ChunkRenderer, TallGrassView) lets go of everything when it
## changes: a client joining a host makes the host's world over its own, and
## the first world's ground stayed drawn wherever the new one had no chunk
## yet (Kyle, 2026-12-22: slabs of the old ground hanging in the host's world).
var times_made := 0
## True while natural ground changes are written (`Trails.lay_generated`:
## worn trails, grass creeping back). They still remesh and reach co-op
## clients, but aren't logged for water, dams or regrowth and leave
## `edit_count` alone, so caches of what covers or walls a spot (snow cover,
## shelters, cellars) aren't thrown away for a change of soil.
var quiet_edits := false
## Game hour the ice is read at (Ice.refresh); -1 turns ice off (tests, a
## fixed climate). Frozen water cells then block movement (Ice.holds).
var ice_hours := -1.0
## Holes broken in the ice (GameAuthority.ice_holes; ThinIce): column -> game hour.
var ice_holes := {}
## How far the sea's surface stands below its generated level now, as a
## height (0 or less, metres; the tide, Sea.refresh). 0 in a fixed climate.
var tide_m := 0.0
## True in the running game: after a jump of the clock (a time skip) the
## surface moves to its new height bit by bit (Sea.refresh). Tests leave it
## off and get the tide of the hour at once. `tide_at_us` is when it last
## moved (microseconds of real time; -1 not yet).
var tide_eases := false
## How far storm surges lift the sea round each player now: player id ->
## {"at": Vector2, "m": metres over the tide, ...} (StormSurge.ease_spot).
var surge_spots := {}
## True while water a storm surge laid is still in the world, waiting to be
## drained or under a player's surge (the host's StormSurge.step sets it).
var surge_laid := false
var tide_at_us := -1
## Game hour the sea's waves are read at (Sea.refresh); -1 turns them off
## (a fixed climate), and the sea state lately worked out (SeaWaves.state).
var wave_hours := -1.0
var wave_cache := {}
var wave_open := {}     # 4 m square Vector2i -> the waves' share the shallows round it leave (SeaWaves.open_share)
var wave_beds := {}     # chunk column -> that share by its own bed, 16 squares (SeaWaves.bed_shares)
var wave_depths := {}   # block column Vector2i -> the sea's depth at its corners (SeaWaves.sea_depth)
## Co-op host (NetSync): chunks whose blocks or per-block data changed since the
## host last sent them. Only kept while `net_track` is on.
var net_track := false
## Changed chunks waiting for their column to be filled (chunk coord ->
## ChunkData.to_save), written when it is (`net_take_chunk`, `_finish_fill`):
## on a co-op client the host's changes in columns not filled here, and after
## a load the save's changes in regions not made yet (`SaveSystem.apply_snapshot`,
## which also saves them again). Filling a far column to write them at once
## made its whole region, seconds at a time.
var net_late := {}
## Regions a load kept changed chunks aside for (`SaveSystem.apply_snapshot`;
## region -> true): made in the background after the land round the
## players, a bit at a time, so the far changes come back without the load
## waiting for them (Kyle, 2026-12-24, question 93301: "load the land near
## your saved spot first, and the rest a bit at a time after").
var load_regions := {}
var net_dirty := {}                      # chunk coord -> true
## Called with each chunk column (Vector2i) once the generator has filled it,
## so generated-looking state kept outside the chunks (game trails) can be
## laid on it again without marking it as changed by a player.
var on_filled: Callable
var _dirty := {}
var _solid := PackedByteArray()          # BlockRegistry solid table (refreshed by generate)
var _shape := PackedInt32Array()         # BlockRegistry shape index per state (0 = not a shape)
var _half := PackedInt32Array()          # BlockRegistry half_base: half-height ground state -> its full block (0 = none)
var _half_top := PackedInt32Array()      # BlockRegistry half_top: what fills a half block's upper half (air, or water on a bed)
var _step := PackedByteArray()           # BlockRegistry step: how a piece stands over a half-height step (HalfSteps)
var _sill := PackedFloat32Array()        # BlockRegistry sill: a door's threshold box over a step, 6 floats per state
var _uniform := {}                       # byte -> shared PackedByteArray for uniform chunks


## Generate a world from the seed. Only the generator's per-column data, the
## water network and the generated entities are made here; a chunk column's
## blocks are filled from that data the first time anything touches the
## column (`_fill`), or in bulk around players (`prefill`). World generation
## phase 2: the groundwork for the endless map.
## `near`: points (Vector3) to make the regions around now, leaving the rest
## to be made as players come near (`ensure_regions_near`); empty makes every
## region (tests, tools).
func generate(p_seed: int, threaded := true, near: Array = []) -> void:
	prefill_poll(true)
	if gen != null and gen.job_region() != null:
		gen.step_job(-1.0)   # let a background region's workers finish (its data is cleared next)
	times_made += 1
	edit_count += 1   # caches keyed on it (snow cover) look again
	world_seed = p_seed
	Climate.set_seed(p_seed)   # the weather follows the world seed
	refresh_tables()
	_uniform.clear()
	FarLand.clear(self)   # stowed regions belonged to the old land (their files go)
	columns.clear()
	packed_columns = 0
	stowed_columns = 0
	_chunk_drop.clear()
	_col_list.clear()
	_pack_scan = []
	_pack_i = 0
	_pack_size = 0
	_pack_from = []
	water_over.clear()
	race_water.clear()
	filling_dams.clear()
	spills.clear()
	erratics.clear()
	filled.clear()
	_levels.clear()
	_gen_levels.clear()
	net_late.clear()
	load_regions.clear()
	_air = PackedByteArray()
	_air.resize(VoxelDefs.CHUNK_VOLUME)   # all VoxelDefs.AIR (0)
	_uniform[VoxelDefs.AIR] = _air
	chunks.clear()
	remove_meta("grass_canopy")   # TallGrass shade, rebuilt from the new trees
	remove_meta("grass_canopy_trees")
	set_meta(Carvings.META, [])
	set_meta(BeaverDams.META, [])
	dam_seeds.clear()
	gen = WorldGenerator.new(self, p_seed)
	_region_queue.clear()
	_carve_todo.clear()
	_carve_wait.clear()
	if near.is_empty() and (size_chunks.x - min_chunks.x) * (size_chunks.z - min_chunks.z) > 64 * 64 * 4:
		near = [Vector3(256.0, 0.0, 256.0)]   # a big map: only around the start
	gen.run(threaded, near.is_empty())
	for r in gen.built_regions():
		BeaverDams.place_region(self, r)
	if not filled.is_empty():
		BeaverDams.stamp(self, filled.keys())   # columns run() already filled
	for r in gen.built_regions():
		_place_carvings(r)   # regions run() made (all of them, with no `near`)
	if not near.is_empty():
		ensure_regions_near(near, keep_m, threaded)
	_dirty.clear()
	for c in chunks.keys():
		_dirty[c] = true


## Put the given chunk columns back to generator output and mark them (and
## their neighbours) for remeshing.
func regenerate_columns(cols: Array) -> void:
	prefill_poll(true)
	for col in cols:
		_reset_column(col)
	prefill(cols)   # on all worker threads (one at a time here held a frame)
	for col in cols:
		for cy in size_chunks.y:
			for d in [Vector3i.ZERO, Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
				var cc: Vector3i = Vector3i(col.x, cy, col.y) + d
				var c := _chunk_raw(cc)
				if c != null:
					c.version += 1
					_dirty[cc] = true


## Chunk column cc back to "not generated yet" (shared air, no data).
func _reset_column(cc: Vector2i) -> void:
	var top := levels(cc.x, cc.y)
	var ident: PackedInt32Array = BlockRegistry.tables()["identity"]
	for cy in size_chunks.y:
		var c := _chunk_raw(Vector3i(cc.x, cy, cc.y))
		if cy >= top and not c.pending:
			# Sky above the column's top chunk is the shared air array already,
			# with nothing in it (`levels`): a dropped row of columns reset
			# every chunk of each in one frame (30 ms when the world grew to 320).
			c.version += 1
			c.pending = true
			continue
		c.blocks = _air
		c.blocks_shared = true
		c.micro = {}
		c.data = {}
		c.non_air = 0
		c.opaque_full = 0
		c.modified = false
		c.reset_palette(ident)
		c.version += 1
		c.pending = true
	filled.erase(cc)
	_levels.erase(cc)


## Co-op client: the host's copy of chunk `cd` (ChunkData.to_save). Written
## now when its column is filled here, otherwise kept for when it is: a
## client far from the change doesn't build that land to mirror it.
func net_take_chunk(cd: Vector3i, saved: Dictionary) -> void:
	if not filled.has(Vector2i(cd.x, cd.z)):
		if cd.y >= 0 and cd.y < size_chunks.y and in_map_column(cd.x, cd.z):
			net_late[cd] = saved
		return
	var c := chunk_at(cd)
	if c == null:
		return
	c.from_save(saved)
	_mark_edit(c, cd.x * 16, cd.y * 16, cd.z * 16)
	_mark_edit(c, cd.x * 16 + 15, cd.y * 16 + 15, cd.z * 16 + 15)


## Fill chunk column (cx, cz) from the generator, on the calling (main)
## thread. Every chunk access below calls this for a column not filled yet.
func _fill(cx: int, cz: int) -> void:
	var cc := Vector2i(cx, cz)
	if _async_fill.has(cc):
		_end_async(_async_fill[cc])
		return
	_ensure_region_of(cc)
	_make_column(cc)
	if gen != null and column(cc) != null:   # unpacked here: fill workers read only arrays
		gen.fill_column(cc)
	_finish_fill(cc)


## Main-thread part of filling a column: palettes, shared uniform arrays,
## then the camps' standing pieces. Generator output is not a player edit.
func _finish_fill(cc: Vector2i) -> void:
	for cy in size_chunks.y:
		var c := _chunk_raw(Vector3i(cc.x, cy, cc.y))
		c.pending = false
		_after_generate(c)
	filled[cc] = true
	var track := net_track
	net_track = false
	Camps.stamp(self, [cc])
	CaveCamps.stamp(self, [cc])
	OldSites.stamp(self, [cc])
	Ruins.stamp(self, [cc])
	TinCamps.stamp(self, [cc])
	SettlementSites.stamp(self, [cc])   # band camps' lean-tos (settlements)
	BeaverDams.stamp(self, [cc])
	Caves.stamp(self, cc)
	GreatCavern.stamp(self, cc)
	var lv := _levels_in(cc)
	_levels[cc] = lv
	var guess = _gen_levels.get(cc)
	_gen_levels.erase(cc)
	if guess != null and lv > int(guess):
		# More than the generator data promised (`levels_ahead`): whatever
		# queued the column by the guess sees these chunks as edited.
		for cy in range(int(guess), lv):
			_dirty[Vector3i(cc.x, cy, cc.y)] = true
	if on_filled.is_valid():
		on_filled.call(cc)
	net_track = track
	if not net_late.is_empty():
		# Written as a load writes them: not a change the water, dams or
		# regrowth wake for (the load drops its edit log too).
		var logging := log_edits
		log_edits = false
		for cy in size_chunks.y:
			var cd := Vector3i(cc.x, cy, cc.y)
			if net_late.has(cd):
				var late: Dictionary = net_late[cd]
				net_late.erase(cd)
				net_take_chunk(cd, late)
		log_edits = logging


## Fill these chunk columns (Vector2i) on all worker threads and wait: used
## for the area around players at startup, so the first frames don't fill
## column by column.
func prefill(cols: Array) -> void:
	if not _async_jobs.is_empty():
		for cc in cols:
			if _async_fill.has(cc):
				_end_async(_async_fill[cc])
	var todo: Array[Vector2i] = []
	for cc in cols:
		var c := _chunk_raw(Vector3i(cc.x, 0, cc.y))
		if c != null and c.pending and not todo.has(cc):
			todo.append(cc)
	if todo.is_empty():
		return
	todo = _make_ready(todo)
	if todo.is_empty():
		return
	if gen != null:
		var g := gen
		var gid := WorkerThreadPool.add_group_task(func(i: int) -> void:
			if columns.has(todo[i]):
				g.fill_column(todo[i]), todo.size(), WorkerThreads.count(), true, "worldfill")
		LoadProgress.wait_group(gid, todo.size(), 0.0, 0.4)
	for i in todo.size():
		# Once only: finishing an earlier column can read this one (a camp
		# piece across the border), which fills and finishes it on the spot;
		# finishing it again reset its chunks' palettes under the pieces just
		# stamped ("Out of bounds get index" loading a world, 2026-12-24).
		if not filled.has(todo[i]):
			_finish_fill(todo[i])
		LoadProgress.at(0.4 + 0.2 * i / todo.size())



## Get these columns' regions, chunks and data ready for the fill workers, and
## return the ones still to fill. Making a region reads the land round it, which
## fills and finishes some of the listed columns on the spot: filled again by a
## worker, those lost what finishing them had stamped, or changed under a
## neighbour that had already read them (from Gemini's review, 2026-12-28; 36 to
## 72 of 1,024 columns, a few wrong blocks in one region of three).
func _make_ready(cols: Array[Vector2i]) -> Array[Vector2i]:
	for cc in cols:
		_ensure_region_of(cc)
		_make_column(cc)   # workers only read the chunks dictionary
		column(cc)   # and the column's data, unpacked first (pack_far)
	var left: Array[Vector2i] = []
	for cc in cols:
		if _chunk_raw(Vector3i(cc.x, 0, cc.y)).pending and not _async_fill.has(cc):
			left.append(cc)
	return left


## Start filling these chunk columns on the worker threads without waiting
## for them (Block's hitch pass: a fill that waited could sit behind a
## background region's work for half a second). `prefill_poll` finishes them
## once their workers are done; touching one before that waits for it.
## Returns how many were started.
func prefill_start(cols: Array) -> int:
	var todo: Array[Vector2i] = []
	for cc in cols:
		var c := _chunk_raw(Vector3i(cc.x, 0, cc.y))
		if c != null and c.pending and not todo.has(cc) and not _async_fill.has(cc):
			todo.append(cc)
	if todo.is_empty():
		return 0
	todo = _make_ready(todo)
	if todo.is_empty():
		return 0
	if gen == null:
		for cc in todo:
			if not filled.has(cc):   # once only (see prefill)
				_finish_fill(cc)
		return todo.size()
	var g := gen
	var job := {"todo": todo}
	job["gid"] = WorkerThreadPool.add_group_task(func(i: int) -> void:
		if columns.has(todo[i]):
			g.fill_column(todo[i]), todo.size(), WorkerThreads.land_count(), true, "worldfill_async")
	_async_jobs.append(job)
	for cc in todo:
		_async_fill[cc] = job
	return todo.size()


## Finish the fills `prefill_start` began whose workers are done (all of
## them with `wait`). True when none are left in flight.
func prefill_poll(wait := false) -> bool:
	var i := 0
	while i < _async_jobs.size():
		var job: Dictionary = _async_jobs[i]
		if wait or job.has("done") or WorkerThreadPool.is_group_task_completed(int(job["gid"])):
			_end_async(job)
		else:
			i += 1
	return _async_jobs.is_empty()


## `prefill_poll` for the chunk renderer while playing (the land loading
## pass, asked for by Kyle, 2026-12-28): the columns of fills whose workers
## are done are finished for about `budget_us` a call (always `at_least`),
## the rest on later calls, so a large batch coming in doesn't finish every
## column in one frame. True when no fill is left in flight or waiting to be
## finished. A column still waiting is finished at once by anything that
## touches it, as while its workers ran (`_fill`).
func prefill_poll_some(budget_us: int, at_least := 1) -> bool:
	var t0 := Time.get_ticks_usec()
	var i := 0
	var n := 0
	while i < _async_jobs.size():
		var job: Dictionary = _async_jobs[i]
		if not job.has("done"):
			if not WorkerThreadPool.is_group_task_completed(int(job["gid"])):
				i += 1
				continue
			WorkerThreadPool.wait_for_group_task_completion(int(job["gid"]))
			job["done"] = true
		var todo: Array[Vector2i] = job["todo"]
		var k := int(job.get("next", 0))
		var spent := false
		while k < todo.size() and not spent:
			if not filled.has(todo[k]):   # once only (see prefill)
				_async_fill.erase(todo[k])
				_finish_fill(todo[k])
				n += 1
				spent = n >= at_least and Time.get_ticks_usec() - t0 >= budget_us
			k += 1
		job["next"] = k
		if k < todo.size():
			return false   # the rest next call
		_async_jobs.erase(job)   # (gone already if finishing a column ended the job, `_end_async`)
		for cc in todo:
			_async_fill.erase(cc)
	return _async_jobs.is_empty()


## For a step that must not run beside fill workers: true when none are
## running (finished ones are ended here, as `prefill_poll` does). While some
## are, false, and the renderer starts no new batch (`fills_held`), so the
## running ones end within a few frames and the step goes on next frame
## without waiting; after FILL_HOLD_CALLS such calls in a row it waits for
## them, as before. Only when to go on changes, never what is made.
func fills_quiet() -> bool:
	if prefill_poll():
		_fill_hold_calls = 0
		_fill_hold_frame = -1
		return true
	_fill_hold_calls += 1
	if _fill_hold_calls > FILL_HOLD_CALLS:
		prefill_poll(true)
		_fill_hold_calls = 0
		_fill_hold_frame = -1
		return true
	_fill_hold_frame = Engine.get_process_frames()
	return false


## True while a step is waiting on `fills_quiet` (asked this frame or the
## last): the renderer then starts no new fill batch.
func fills_held() -> bool:
	return _fill_hold_frame >= 0 and Engine.get_process_frames() - _fill_hold_frame <= 1


func _end_async(job: Dictionary) -> void:
	if not job.has("done"):   # (waited for already by `prefill_poll_some`)
		WorkerThreadPool.wait_for_group_task_completion(int(job["gid"]))
		job["done"] = true
	_async_jobs.erase(job)
	for cc in job["todo"]:
		_async_fill.erase(cc)
	for cc in job["todo"]:
		if not filled.has(cc):   # once only (see prefill)
			_finish_fill(cc)


func _exit_tree() -> void:
	prefill_poll(true)   # no fill workers left writing into freed chunks
	if gen != null:
		gen.wait_workers()   # nor a background region's column workers calling into a freed generator
	FarLand.clear(self)   # its stowed regions' files

## Fill every chunk column (tests, benchmarks, tools that read the whole
## map); on all threads, or one column at a time on this one.
func fill_all(threaded := true) -> void:
	var all: Array = []
	for cz in range(min_chunks.z, size_chunks.z):
		for cx in range(min_chunks.x, size_chunks.x):
			if gen == null or gen.is_built(WorldGenerator.region_of_column(Vector2i(cx, cz))):
				all.append(Vector2i(cx, cz))
	if threaded:
		prefill(all)
		return
	for cc in all:
		if _chunk_raw(Vector3i(cc.x, 0, cc.y)).pending:
			_fill(cc.x, cc.y)


## How many of the columns chunk cc's mesh reads (its own and the four
## beside it) are not filled yet.
func columns_to_fill(cc: Vector3i) -> int:
	var n := 0
	for d in [Vector3i.ZERO, Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		var c := _chunk_raw(Vector3i(cc.x + d.x, 0, cc.z + d.z))
		if c != null and c.pending:
			n += 1
	return n


## The columns chunk cc's mesh reads (its own and the four beside it) that
## are not filled yet, for `prefill_start`.
func mesh_columns_unfilled(cc: Vector3i) -> Array:
	var out: Array = []
	for d in [Vector3i.ZERO, Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		var c := _chunk_raw(Vector3i(cc.x + d.x, 0, cc.z + d.z))
		if c != null and c.pending:
			out.append(Vector2i(cc.x + d.x, cc.z + d.z))
	return out


## True when the chunks of every column chunk cc's mesh reads exist already,
## so looking at them makes none (making a chunk waits for a fill that is
## still running on the worker threads, `_chunk_raw`).
func mesh_columns_made(cc: Vector3i) -> bool:
	for d in [Vector3i.ZERO, Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		if in_map_column(cc.x + d.x, cc.z + d.z) and not chunks.has(Vector3i(cc.x + d.x, 0, cc.z + d.z)):
			return false
	return true


## True when the regions of all these chunk columns (Vector2i) are made, so
## filling them makes no region first.
func regions_ready(cols: Array) -> bool:
	for cc in cols:
		if not region_ready(cc):
			return false
	return true


## True when every region of these chunk columns (Vector2i) that isn't made
## yet is being made in the background or queued for it, so it will be ready
## without anyone making it at once. The chunk mesher waits for those rather
## than make the region in one frame (Kyle, 2026-12-23: flying still froze
## for seconds each time the land ahead was late).
func regions_coming(cols: Array) -> bool:
	if gen == null:
		return false
	for cc in cols:
		if region_ready(cc):
			continue
		var r := WorldGenerator.region_of_column(cc)
		if not gen.is_building(r) and not _region_queue.has(r):
			return false
	return true


## Chunk columns within r metres of p (Vector3), for `prefill`.
func columns_near(p: Vector3, r: float) -> Array:
	var out: Array = []
	var c := Vector2i(floori(p.x / VoxelDefs.CHUNK), floori(p.z / VoxelDefs.CHUNK))
	var n := ceili(r / VoxelDefs.CHUNK) + 1
	for dz in range(-n, n + 1):
		for dx in range(-n, n + 1):
			var cc := c + Vector2i(dx, dz)
			if not in_map_column(cc.x, cc.y):
				continue
			if _col_dist(cc, p) <= r:
				out.append(cc)
	return out


## Horizontal distance from p to the nearest point of chunk column cc.
static func _col_dist(cc: Vector2i, p: Vector3) -> float:
	var x0 := cc.x * VoxelDefs.CHUNK
	var z0 := cc.y * VoxelDefs.CHUNK
	var dx := maxf(0.0, maxf(x0 - p.x, p.x - (x0 + VoxelDefs.CHUNK)))
	var dz := maxf(0.0, maxf(z0 - p.z, p.z - (z0 + VoxelDefs.CHUNK)))
	return sqrt(dx * dx + dz * dz)


## Drop the blocks of filled chunk columns that no player has changed and
## that are further than `keep_m` from every point: they fill again from the
## seed when touched. Returns how many columns were dropped.
func unload_far(points: Array) -> int:
	var drop: Array[Vector2i] = []
	for cc in filled:
		var near := false
		for p in points:
			if _col_dist(cc, p) <= keep_m:
				near = true
				break
		if near:
			continue
		var touched := false
		for cy in levels(cc.x, cc.y):
			var cd := Vector3i(cc.x, cy, cc.y)
			var c := _chunk_raw(cd)
			if c.modified or net_dirty.has(cd):
				touched = true
				break
		if not touched:
			drop.append(cc)
	for cc in drop:
		_reset_column(cc)
	return drop.size()


## Re-read the block tables (after BlockRegistry is reloaded).
func refresh_tables() -> void:
	_solid = VoxelDefs.solid_table()
	_shape = BlockRegistry.tables()["shape"]
	_half = BlockRegistry.tables()["half_base"]
	_half_top = BlockRegistry.tables()["half_top"]
	_step = BlockRegistry.tables()["step"]
	_sill = BlockRegistry.tables()["sill"]


## A chunk the generator just wrote: the identity palette and the states past
## it the generator wrote there (`gen_extra`), no data, and a uniform chunk
## shares one array per byte (most of the sky is all air; the bytes mean the
## same in every chunk only up to the identity palette, but each chunk reads
## them through its own palette).
func _after_generate(c: ChunkData) -> void:
	var ident: PackedInt32Array = BlockRegistry.tables()["identity"]
	if c.gen_extra.is_empty():
		if not c.has_palette(ident):   # (a chunk made for this fill has it already)
			c.reset_palette(ident)
	else:
		var pal := ident.duplicate()
		pal.append_array(c.gen_extra)
		c.reset_palette(pal)
		c.gen_extra = PackedInt32Array()
	c.data = {}
	c.modified = false
	c.blocks_shared = false
	var first: int = c.blocks[0]
	if (c.non_air == 0 or c.opaque_full == VoxelDefs.CHUNK_VOLUME) and c.blocks.count(first) == VoxelDefs.CHUNK_VOLUME:
		if not _uniform.has(first):
			_uniform[first] = c.blocks
		c.blocks = _uniform[first]
		c.blocks_shared = true


# --- generator column data (world generation phase 2: read through these, so
# the backing can move from whole-map arrays to chunk columns) -------------

## True once the generator has written its per-column data.
func has_column_data() -> bool:
	return not columns.is_empty()


## Store one chunk column's generator data (see `columns`). The arrays are
## kept as given: pass copies of anything a worker still holds.
func set_column(cc: Vector2i, heights: PackedInt32Array, wdists: PackedFloat32Array,
		flows: PackedVector2Array, grounds: PackedInt32Array, tops: PackedInt32Array,
		halves: PackedInt32Array) -> void:
	if not _async_jobs.is_empty():
		prefill_poll(true)   # fill workers read `columns` (see `_chunk_raw`)
	# Pools behind dams keep their raised water when a column comes back
	# (the generator's own is kept beside it for `base_water_surface`).
	var over: Dictionary = water_over.get(cc, {})
	for i in over:
		var o: Array = over[i]
		if o.size() < 4:
			o.append(tops[i])
			o.append(flows[i])
		tops[i] = int(o[0])
		flows[i] = o[1]
	var was = columns.get(cc)
	if was == null:
		_col_list.append(cc)
	elif was is PackedByteArray:
		packed_columns -= 1
	columns[cc] = [heights, wdists, flows, grounds, tops, halves]
	_gen_levels.erase(cc)


## Pools behind dams (Dams; Block chose real pools): set column (x, z)'s
## water surface and current over the generator's, kept across column
## reloads. `flow_changed` tells the water look to re-read them.
func set_water_over(x: int, z: int, top: int, flow: Vector2) -> void:
	var cc := Vector2i(x >> 4, z >> 4)
	var i := (x & 15) + (z & 15) * 16
	if not water_over.has(cc):
		water_over[cc] = {}
	var d: Dictionary = water_over[cc]
	var rec: Array = [top, flow]
	var prev = d.get(i)
	if prev != null and (prev as Array).size() >= 4:
		rec.append((prev as Array)[2])
		rec.append((prev as Array)[3])
	elif column(cc) != null:
		rec.append(((columns[cc] as Array)[4] as PackedInt32Array)[i])
		rec.append(((columns[cc] as Array)[2] as PackedVector2Array)[i])
	d[i] = rec
	_put_water(cc, i, top, flow)


## Back to the generator's water at column (x, z) (a pool drained).
## `top` and `flow` are the generator's own, kept by the dam.
func clear_water_over(x: int, z: int, top: int, flow: Vector2) -> void:
	var cc := Vector2i(x >> 4, z >> 4)
	var i := (x & 15) + (z & 15) * 16
	if water_over.has(cc):
		(water_over[cc] as Dictionary).erase(i)
		if (water_over[cc] as Dictionary).is_empty():
			water_over.erase(cc)
	_put_water(cc, i, top, flow)


## Write one column's water surface and current (packed arrays are values:
## change a copy, then put it back).
func _put_water(cc: Vector2i, i: int, top: int, flow: Vector2) -> void:
	var c = column(cc)
	if c == null:
		return
	var tops: PackedInt32Array = c[4]
	var flows: PackedVector2Array = c[2]
	tops[i] = top
	flows[i] = flow
	c[4] = tops
	c[2] = flows
	_gen_levels.erase(cc)


## The generator's own water surface at (x, z), under any dam pool (as
## `water_surface`): world generation reads this, so a region's features
## come out the same however the pools stand.
func base_water_surface(x: int, z: int) -> int:
	var o = _base_over(x, z)
	if o == null:
		return water_surface(x, z)
	var top: int = (o as Array)[2]
	var c = column(Vector2i(x >> 4, z >> 4))
	if c == null:
		return -1
	return top if wet_over(c, (x & 15) + (z & 15) * 16, top) else -1


## The generator's own current at (x, z), under any dam pool.
func base_flow_at(x: int, z: int) -> Vector2:
	var o = _base_over(x, z)
	return column_flow(x, z) if o == null else (o as Array)[3]


func _base_over(x: int, z: int) -> Variant:
	var d = water_over.get(Vector2i(x >> 4, z >> 4))
	if d == null:
		return null
	var o = (d as Dictionary).get((x & 15) + (z & 15) * 16)
	if o == null or (o as Array).size() < 4:
		return null
	return o


## White water where a dam spills (0 to 1; 0 almost everywhere), for the
## water look and for waterwheels (`spill_info`).
func spill_at(x: int, z: int) -> float:
	var s = spills.get(Vector2i(x, z), falls.get(Vector2i(x, z)))
	return 0.0 if s == null else float((s as Vector3).x)


## A dam's spill or a generated waterfall at column (x, z): (strength 0 to
## 1, head of fall in metres, water over it in m^3/s, or -1 for a waterfall:
## the river's own), zero where none.
func spill_info(x: int, z: int) -> Vector3:
	var k := Vector2i(x, z)
	var s = spills.get(k)
	if s == null:
		s = falls.get(k)
		return Vector3.ZERO if s == null else s
	var v: Vector3 = s
	if v.y < 0.0:   # the head not read yet: the spill was set on land not filled then (`Dams._set_spill`)
		v.y = Dams.head_at(self, k, int(-v.y) - 1)
		spills[k] = v
	return v


## The water at these block columns changed (a pool rose, fell or spills).
func mark_flow_changed(rect: Rect2i) -> void:
	flow_version += 1
	flow_changed.emit(rect)


## Drop a chunk column's generator data (it regenerates from the seed).
func drop_column(cc: Vector2i) -> void:
	prefill_poll(true)   # fill workers read `columns` (see `_chunk_raw`)
	if columns.get(cc) is PackedByteArray:
		packed_columns -= 1
	elif columns.get(cc) is int:
		stowed_columns -= 1   # stowed with its far region (FarLand): not taken back
	columns.erase(cc)
	_gen_levels.erase(cc)


## The generator data of chunk column cc (see `columns`), or null where none
## is loaded. Read every column through this (or the readers below it): a
## column far from every player is kept packed (`pack_far`) and is unpacked
## here, in place, the first time anything reads it again, and a column
## stowed with its far region (`FarLand.STOWED`) brings its region back first.
## Main thread: fill workers get their columns unpacked before they start.
func column(cc: Vector2i) -> Variant:
	var c = columns.get(cc)
	if c is int:
		FarLand.take_back(self, WorldGenerator.region_of_column(cc))
		c = columns.get(cc)
	if c is PackedByteArray:
		c = _unpack(c)
		columns[cc] = c   # an existing key: the dictionary doesn't move under fill workers
		packed_columns -= 1
		unpacked_total += 1
	return c


## Column data far from every player, packed (question 1602): the generator
## data of every column of every region made so far was kept as arrays (about
## 6 KB a column, 184 MB after walking 2 km) though nothing reads a column so
## far away; compressed it takes a fraction of that and comes back exactly.
const PACK_FAR_M := 256.0      # beyond keep_m: columns at least this much further from every player are packed
const PACK_BUDGET_US := 600    # time one call of `pack_far` spends (once a frame, from the shared frame budget)
var packed_columns := 0        # columns held packed now
var stowed_columns := 0        # columns stowed with their far region (FarLand)
## Columns whose empty chunk objects wait to be dropped until no fill workers
## run (`drop_pending_chunks_later`): a long trip left about 24,000 of them
## per 1,000 blocks, 28 MB, when they were dropped only if packing found no
## fill running.
var _chunk_drop: Array[Vector2i] = []
var unpacked_total := 0        # packed columns read again since the world was made (tests, probes)
var _col_list: Array[Vector2i] = []   # every column given data, in order (`set_column`), for `pack_far` to look through without listing the dictionary
var _pack_scan: Array[Vector2i] = []   # the list `pack_far` is looking through, a part each call
var _pack_i := 0
var _pack_size := 0            # columns there were when the look began
var _pack_from: Array = []     # where the players were then
const PACK_RESCAN_M := 64.0


static func _pack(col: Array) -> PackedByteArray:
	var raw := var_to_bytes(col)
	var out := PackedByteArray()
	out.resize(4)
	out.encode_u32(0, raw.size())
	out.append_array(raw.compress(FileAccess.COMPRESSION_ZSTD))
	return out


static func _unpack(p: PackedByteArray) -> Array:
	return bytes_to_var(p.slice(4).decompress(p.decode_u32(0), FileAccess.COMPRESSION_ZSTD))


## Pack the generator data of columns not filled and further than keep_m +
## PACK_FAR_M from every point, and drop their chunk objects (shared air:
## made again when asked for), looking through a part of the columns each
## call for about `budget_us` (all of them when < 0). Columns a region
## still to be made can read (beside one not made yet: GenPlacement._settled)
## and those of the region being made in the background and round it are
## left, so making new land doesn't unpack them again. Returns how many it
## packed.
func pack_far(points: Array, budget_us := PACK_BUDGET_US) -> int:
	if not _chunk_drop.is_empty() and _async_jobs.is_empty():   # fill workers read `chunks`: no erasing under them
		var t1 := Time.get_ticks_usec()
		while not _chunk_drop.is_empty():
			var dc: Vector2i = _chunk_drop.pop_back()
			if not filled.has(dc) and _far_from(dc, points, keep_m + PACK_FAR_M):
				_drop_pending_chunks(dc)
			if budget_us >= 0 and Time.get_ticks_usec() - t1 >= budget_us:
				return 0
	if _pack_i >= _pack_size:
		# A new look through every column only once there are new ones or a
		# player has moved on, so standing still costs nothing.
		if _col_list.size() == _pack_size and not _moved_on(points):
			return 0
		_pack_scan = _col_list   # read up to the size it has now; new columns are appended
		_pack_i = 0
		_pack_size = _col_list.size()
		_pack_from = points.duplicate()
	var t0 := Time.get_ticks_usec()
	var far := keep_m + PACK_FAR_M
	var job = gen.job_region() if gen != null else null
	var drop_chunks := _async_jobs.is_empty()   # fill workers read `chunks`: no erasing under them
	var n := 0
	while _pack_i < _pack_size:
		var cc: Vector2i = _pack_scan[_pack_i]
		_pack_i += 1
		var c = columns.get(cc)
		if c is Array and not filled.has(cc) and not _async_fill.has(cc) and _far_from(cc, points, far) \
				and (job == null or (WorldGenerator.region_of_column(cc) - (job as Vector2i)).abs().x > 1
					or (WorldGenerator.region_of_column(cc) - (job as Vector2i)).abs().y > 1) \
				and (gen == null or GenPlacement._settled(gen, cc)):
			columns[cc] = _pack(c)
			packed_columns += 1
			n += 1
			if drop_chunks:
				_drop_pending_chunks(cc)
			else:
				_chunk_drop.append(cc)
		if budget_us >= 0 and Time.get_ticks_usec() - t0 >= budget_us:
			break
	return n


func _moved_on(points: Array) -> bool:
	if points.size() != _pack_from.size():
		return true
	for i in points.size():
		if (points[i] as Vector3).distance_to(_pack_from[i]) > PACK_RESCAN_M:
			return true
	return false


func _far_from(cc: Vector2i, points: Array, far: float) -> bool:
	for p in points:
		if _col_dist(cc, p) <= far:
			return false
	return true


## Drop column cc's empty chunk objects the next time no fill workers run
## (`pack_far`), if it is still far and not filled then.
func drop_pending_chunks_later(cc: Vector2i) -> void:
	_chunk_drop.append(cc)


## Forget the chunk objects of a column that isn't filled (each only shares
## the air array; one is made again, pending, whenever anything asks).
func _drop_pending_chunks(cc: Vector2i) -> void:
	for cy in size_chunks.y:
		var cd := Vector3i(cc.x, cy, cc.y)
		var ch = chunks.get(cd)
		if ch != null and (ch as ChunkData).pending and not (ch as ChunkData).modified and not net_dirty.has(cd):
			chunks.erase(cd)


## Generator distance from column (x, z) to water (2.5 at a stream's bank);
## INF where no column data is loaded.
func wdist(x: int, z: int) -> float:
	var c = column(Vector2i(x >> 4, z >> 4))
	if c == null:
		return INF
	return (c[1] as PackedFloat32Array)[(x & 15) + (z & 15) * 16]


## The running dug channel at column (x, z): [its water's top cell height, its
## current], or [] (WaterRaces).
func race_at(x: int, z: int) -> Array:
	var d = race_water.get(Vector2i(x >> 4, z >> 4))
	if d == null:
		return []
	return (d as Dictionary).get((x & 15) + (z & 15) * 16, [])


func set_race(c: Vector2i, top: int, flow: Vector2) -> void:
	(race_water.get_or_add(Vector2i(c.x >> 4, c.y >> 4), {}) as Dictionary)[(c.x & 15) + (c.y & 15) * 16] = [top, flow]


func clear_race(c: Vector2i) -> void:
	var cc := Vector2i(c.x >> 4, c.y >> 4)
	if race_water.has(cc):
		(race_water[cc] as Dictionary).erase((c.x & 15) + (c.y & 15) * 16)
		if (race_water[cc] as Dictionary).is_empty():
			race_water.erase(cc)


## The top block of the water at column (x, z), the world's own or a running
## dug channel's; -1 where there is neither.
func water_top(x: int, z: int) -> int:
	var top := water_surface(x, z)
	if top >= 0 or race_water.is_empty():
		return top
	var r := race_at(x, z)
	return -1 if r.is_empty() else int(r[0]) >> 1


## The current at column (x, z) in m/s (x, z), the generator's or a dug
## channel's; zero where not loaded.
func flow_at(x: int, z: int) -> Vector2:
	if not race_water.is_empty():
		var r := race_at(x, z)
		if not r.is_empty():
			return r[1]
	var v := column_flow(x, z)
	if filling_dams.is_empty() or v == Vector2.ZERO:
		return v
	var cc := Vector2i(x >> 4, z >> 4)
	if filling_dams.has(cc):
		return Dams.downstream_flow(self, Vector2i(x, z), v, filling_dams[cc])
	return v


## Record this unscaled current when a pool covers the channel.
func column_flow(x: int, z: int) -> Vector2:
	var c = column(Vector2i(x >> 4, z >> 4))
	if c == null:
		return Vector2.ZERO
	return (c[2] as PackedVector2Array)[(x & 15) + (z & 15) * 16]


## Generator water surface of column (x, z): the top water block, or -1
## where there is no water or the column isn't loaded (WaterPower).
func water_surface(x: int, z: int) -> int:
	var c = column(Vector2i(x >> 4, z >> 4))
	if c == null:
		return -1
	var i := (x & 15) + (z & 15) * 16
	var top: int = (c[4] as PackedInt32Array)[i]
	return top if wet_over(c, i, top) else -1


## True when a column's water surface `top` stands over its ground: above its
## top block, or level with a bed half block whose upper half is water (the
## shallow 0.5 m ring at the water's edge; Block, question 920).
func wet_over(c: Array, i: int, top: int) -> bool:
	var h: int = (c[0] as PackedInt32Array)[i]
	if top > h:
		return true
	if top < 0 or top != h:
		return false
	var hv: int = (c[5] as PackedInt32Array)[i]
	return hv != 0 and hv < _half_top.size() and _half_top[hv] == VoxelDefs.WATER


## Generator surface height of column (x, z) (before any edit); -1 where not
## loaded.
func gen_height(x: int, z: int) -> int:
	var c = column(Vector2i(x >> 4, z >> 4))
	if c == null:
		return -1
	return (c[0] as PackedInt32Array)[(x & 15) + (z & 15) * 16]


## Generator soil of column (x, z): (top soil block, depth, hill share
## 0-255), or Vector3i(-1, -1, -1) where not loaded.
func soil_at(x: int, z: int) -> Vector3i:
	var c = column(Vector2i(x >> 4, z >> 4))
	if c == null:
		return Vector3i(-1, -1, -1)
	var gr: PackedInt32Array = c[3]
	var i := ((x & 15) + (z & 15) * 16) * 3
	return Vector3i(gr[i], gr[i + 1], gr[i + 2])


func chunk_at(c: Vector3i) -> ChunkData:
	if c.y < 0 or c.y >= size_chunks.y or not in_map_column(c.x, c.z):
		return null
	var ch: ChunkData = _chunk_raw(c)
	if ch.pending:
		_fill(c.x, c.z)
	return ch


## The chunk at c without filling it (null outside the map). A chunk never
## asked for before is made here, pending (shared air until filled).
func _chunk_raw(c: Vector3i) -> ChunkData:
	if c.y < 0 or c.y >= size_chunks.y or not in_map_column(c.x, c.z):
		return null
	var ch = chunks.get(c)
	if ch == null:
		# Fill workers started by `prefill_start` read this dictionary: adding
		# to it while they run can move its storage under them and crash the
		# game, so let them finish first (they take a few milliseconds).
		if not _async_jobs.is_empty():
			prefill_poll(true)
		ch = ChunkData.new(c, _air)
		chunks[c] = ch
	return ch


## Open the map `west`, `north`, `east`, `south` regions (512 m) out from
## region (0, 0) on each side (east and south count region (0, 0) itself).
## Call before `generate`.
func set_span(west: int, north: int, east: int, south: int) -> void:
	var per := WorldGenerator.REGION / VoxelDefs.CHUNK
	min_chunks = Vector3i(-west * per, 0, -north * per)
	size_chunks = Vector3i(east * per, SIZE_CHUNKS.y, south * per)
	min_blocks = min_chunks * VoxelDefs.CHUNK
	size_blocks = size_chunks * VoxelDefs.CHUNK


## True for a chunk column inside the map.
func in_map_column(cx: int, cz: int) -> bool:
	return cx >= min_chunks.x and cz >= min_chunks.z and cx < size_chunks.x and cz < size_chunks.z


## True for a block column inside the map.
func in_map_xz(x: int, z: int) -> bool:
	return x >= min_blocks.x and z >= min_blocks.z and x < size_blocks.x and z < size_blocks.z


## Make the regions (512 m, WorldGenerator.REGION) within `reach` metres of
## any of `points` that aren't made yet: their terrain data, boulders,
## generated entities and camps (world generation phase 2, step 3). Each new
## region is announced with `region_built`. The authority calls this for
## every player as they move; filling a column makes its region first too.
func ensure_regions_near(points: Array, reach: float, threaded := true) -> int:
	if gen == null:
		return 0
	var made := 0
	var R := float(WorldGenerator.REGION)
	var todo: Array[Vector2i] = []
	for p in points:
		var v: Vector3 = p
		for rz in range(floori((v.z - reach) / R), floori((v.z + reach) / R) + 1):
			for rx in range(floori((v.x - reach) / R), floori((v.x + reach) / R) + 1):
				var r := Vector2i(rx, rz)
				if not gen.region_in_map(r) or (gen.is_built(r) and not gen.is_building(r)):
					continue
				# Nearest point of the region to v.
				var dx := maxf(0.0, maxf(rx * R - v.x, v.x - (rx + 1) * R))
				var dz := maxf(0.0, maxf(rz * R - v.z, v.z - (rz + 1) * R))
				if sqrt(dx * dx + dz * dz) > reach or todo.has(r):
					continue
				todo.append(r)
	for r in todo:
		LoadProgress.split(made, todo.size())
		_build_region(r, threaded)
		made += 1
	return made


## Start making the regions within `reach` metres of `points` in the
## background (faster region building, asked for by Block): they are queued
## nearest first and made a little each frame by `step_regions`, so walking
## into new land doesn't stop the game. `ensure_regions_near` still makes a
## region at once if a player gets close before it is done.
## The whole queue is put in order again each call, nearest to a player
## first, and a region no player is within `reach` of any more leaves it
## (it joins again when someone comes back): after a jump across the map (a
## respawn at a far camp, an F6 jump) the regions queued round the old place
## used to be made first, and the land ahead of the player was then made at
## once, a freeze of 6 to 14 s a region. Returns how many regions joined.
## `ahead` gives each player's point some seconds on at the speed they are
## moving (GameAuthority.region_ahead): flying at 14 to 35 m/s reached land
## before its region was begun, and it was then made in one frame (Kyle,
## 2026-12-23).
func queue_regions_near(points: Array, reach: float, ahead: Array = []) -> int:
	if gen == null:
		return 0
	var R := float(WorldGenerator.REGION)
	var near: Dictionary = {}   # region -> its place in the order (metres along a player's way, plus REGION_OFF_WAY times its distance from the way)
	for i in points.size():
		var v: Vector3 = points[i]
		# Along the way from the player to where they are heading (`ahead`,
		# a point per player; the player's own place when standing), a
		# region within reach of the way joins. The order is how soon the
		# player reaches each: the metres along the way to the spot nearest
		# it, and its distance off the way counted REGION_OFF_WAY times, so
		# land ahead comes before land beside or behind (it was the other
		# way round, and a flight along the coast met land not made).
		# Round a standing player that is nearest first.
		var to := v
		if i < ahead.size():
			to = ahead[i]
		var way := Vector2(to.x - v.x, to.z - v.z)
		var steps := ceili(way.length() / REGION_WAY_STEP_M)
		for k in steps + 1:
			var s := Vector2(v.x, v.z) + (way * (float(k) / float(steps)) if steps > 0 else Vector2.ZERO)
			var gone := way.length() * float(k) / float(maxi(1, steps))
			for rz in range(floori((s.y - reach) / R), floori((s.y + reach) / R) + 1):
				for rx in range(floori((s.x - reach) / R), floori((s.x + reach) / R) + 1):
					var r := Vector2i(rx, rz)
					if not gen.region_in_map(r) or gen.is_built(r):
						continue
					var dx := maxf(0.0, maxf(rx * R - s.x, s.x - (rx + 1) * R))
					var dz := maxf(0.0, maxf(rz * R - s.y, s.y - (rz + 1) * R))
					var d := sqrt(dx * dx + dz * dz)
					if d > reach:
						continue
					var key := gone + d * REGION_OFF_WAY
					if key < float(near.get(r, INF)):
						near[r] = key
	var found: Array = []
	var joined := 0
	for r in near:
		found.append([near[r], r])
		if not _region_queue.has(r):
			joined += 1
	found.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	_region_queue.clear()
	for f in found:
		_region_queue.append(f[1])
	# After them, the far regions a load left a save's changes for.
	if not load_regions.is_empty():
		for r in load_regions.keys():
			if gen.is_built(r) and not gen.is_building(r):
				load_regions.erase(r)
			elif not near.has(r):
				_region_queue.append(r)
	return joined


## Work on queued regions for about `budget_ms` of this frame (from the
## authority every frame): the region in progress (column data on worker
## threads, then entities a few columns at a time), then its carvings one
## outcrop at a time, then the next region in the queue.
func step_regions(budget_ms: float) -> void:
	if gen == null:
		return
	if not gen._cache_check.is_empty():   # placement caches no region still to be made reads (question 1602)
		GenPlacement.drop_some(gen, mini(GenPlacement.DROP_BUDGET_US, int(budget_ms * 1000.0)))
	if not _carve_todo.is_empty():
		_carve_next(false, mini(CARVE_BUDGET_US, int(budget_ms * 1000.0)))
		return
	if gen.job_region() == null:
		# Fill workers read what a new region lays out: start it once they
		# have run out, not by waiting for them in this frame.
		if not _region_queue.is_empty() and not fills_quiet():
			return
		while not _region_queue.is_empty():
			var r: Vector2i = _region_queue.pop_front()
			prefill_poll(true)   # none running by now (fills_quiet); kept for safety
			if gen.start_region(r):
				return   # its workers run from now on
		return
	var r: Vector2i = gen.job_region()
	var list = gen.step_job(budget_ms)
	if list != null:
		_after_region(r, list, true)


## Metres from the nearest of `points` to the nearest region still to be
## made in the background (queued or in progress; INF with none). The
## authority asks every frame: land a player is about to walk into makes the
## frame budget urgent (FrameBudget.set_urgent).
func pending_region_m(points: Array) -> float:
	if gen == null:
		return INF
	var best := INF
	var R := float(WorldGenerator.REGION)
	var rs: Array = _region_queue.duplicate()
	if gen.job_region() != null:
		rs.append(gen.job_region())
	for r in rs:
		var rv: Vector2i = r
		for p in points:
			var v: Vector3 = p
			var dx := maxf(0.0, maxf(rv.x * R - v.x, v.x - (rv.x + 1) * R))
			var dz := maxf(0.0, maxf(rv.y * R - v.z, v.z - (rv.y + 1) * R))
			best = minf(best, sqrt(dx * dx + dz * dz))
	return best


## Make the region in progress at once (a player or a fill needs it now).
func _finish_region_job() -> void:
	if gen == null or gen.job_region() == null:
		return
	var r: Vector2i = gen.job_region()
	var list = gen.step_job(-1.0)
	_after_region(r, list, false)


## Chunk column cc's region is made (filling it won't make one first).
func region_ready(cc: Vector2i) -> bool:
	if gen == null:
		return true
	var r := WorldGenerator.region_of_column(cc)
	return not gen.region_in_map(r) or (gen.is_built(r) and not gen.is_building(r))


func _ensure_region_of(cc: Vector2i) -> void:
	if gen == null:
		return
	var r := WorldGenerator.region_of_column(cc)
	if gen.region_in_map(r) and (not gen.is_built(r) or gen.is_building(r)):
		_build_region(r, true)


func _build_region(r: Vector2i, threaded: bool) -> void:
	prefill_poll(true)   # fill workers read what a new region lays out
	if gen.job_region() != null:
		var was: Vector2i = gen.job_region()
		_finish_region_job()
		if was == r:
			return
	if gen.is_built(r):
		return
	_after_region(r, gen.build_region(r, threaded), false)


## What follows a new region: refills, carvings, the announcement. Carvings
## read the region's blocks (filling chunks); `sliced` finds them one outcrop
## a frame from `step_regions` and announces the region after the last.
func _after_region(r: Vector2i, list: Array, sliced := false) -> void:
	_region_queue.erase(r)
	gen._update_stats()
	BeaverDams.place_region(self, r)   # before refills, which lay its dams
	TallGrass.add_region_trees(self, r, list)   # shade from the new trees
	# Columns of this region already filled (they were in a neighbour's ring)
	# are filled again, now with the region's boulders and camp pieces.
	var per := WorldGenerator.REGION / VoxelDefs.CHUNK
	var again: Array = []
	for cc in filled.keys():
		if cc.x >= r.x * per and cc.x < (r.x + 1) * per and cc.y >= r.y * per and cc.y < (r.y + 1) * per:
			var touched := false
			for cy in levels(cc.x, cc.y):
				if _chunk_raw(Vector3i(cc.x, cy, cc.y)).modified:
					touched = true
			if not touched:
				again.append(cc)
	if not again.is_empty():
		regenerate_columns(again)
	# Announced at once. A region made at once has its entities join the
	# world in the same step; one made in the background may have them join
	# over the next frames (GeneratedEntities.add_region), and a save takes
	# the rest in first (saves compare them with world.generated_entities).
	region_in_background = sliced
	region_built.emit(r, list)
	region_in_background = false
	# Outcrops that waited for this region can be searched now.
	var still: Array = []
	for item in _carve_wait:
		if _carve_ready(item):
			_carve_todo.append(item)
		else:
			still.append(item)
	_carve_wait = still
	var ocs := _outcrops_in(r)
	for i in ocs.size():
		if Carvings.wants(self, r, i):
			_carve_todo.append({"r": r, "i": i, "oc": ocs[i]})
	if not sliced:
		_flush_carvings()


## The chunk columns a carving search around outcrop `oc` reads: the search
## goes ring by ring over a square (Carvings.find_face_some), reading up to 2
## blocks past it, so every column the square touches, not a disc (the disc
## left its corners to be filled on the main thread mid-search, 20 ms a
## column; walking into new land on Low, 2026-12-28).
func _carve_columns(oc: Vector2) -> Array:
	return Carvings.search_columns(self, oc)


## True when every region the search around this outcrop reads is made (so
## filling its columns makes no region first).
func _carve_ready(item: Dictionary) -> bool:
	return regions_ready(_carve_columns(item["oc"]))


## The next outcrop whose carving is to be found (the frame hitches pass,
## 2026-12-19). An outcrop whose search reaches into a region not made yet
## waits for that region (`_carve_wait`) instead of making it at once, so
## finding carvings never makes a region. For a region made in the
## background the outcrop's columns are filled on the worker threads without
## waiting, and the face is looked for once they are in, a little each
## frame; `now` (a region made at once) waits for the fill and finishes the
## outcrop.
func _carve_next(now := false, budget_us := CARVE_BUDGET_US) -> void:
	var item: Dictionary = _carve_todo[0]
	if not item.has("cols"):
		if not _carve_ready(item):
			_carve_todo.pop_front()
			_carve_wait.append(item)
			return
		item["cols"] = _carve_columns(item["oc"])
	if now:
		prefill(item["cols"])
	else:
		prefill_poll()
		for cc in item["cols"]:
			if _async_fill.has(cc):
				return   # still being filled
		# Making a column's chunks waits for any fill workers running (they
		# read the chunks dictionary): start the fill once they have run out.
		for cc in item["cols"]:
			if not chunks.has(Vector3i(cc.x, 0, cc.y)) and not fills_quiet():
				return
		if prefill_start(item["cols"]) > 0:
			return   # started now (or dropped as far terrain since and started again)
	if not item.has("search"):
		item["search"] = {}
	if Carvings.place_some(self, item["r"], item["oc"], int(item["i"]), item["search"], -1 if now else budget_us):
		_carve_todo.pop_front()


func _flush_carvings() -> void:
	while not _carve_todo.is_empty():
		_carve_next(true)


## Outcrops of regions made in the background whose carvings are still to be
## found (being searched, or waiting for a region beside them).
func carvings_pending() -> int:
	return _carve_todo.size() + _carve_wait.size()


## Region r's outcrop centres.
func _outcrops_in(r: Vector2i) -> PackedVector2Array:
	var ocs := PackedVector2Array()
	for o in outcrops:
		if floori(o.x / WorldGenerator.REGION) == r.x and floori(o.y / WorldGenerator.REGION) == r.y:
			ocs.append(o)
	return ocs


## Rock carvings on region r's outcrops (read from its blocks), at once;
## an outcrop beside a region not made yet waits for it (`_carve_next`).
func _place_carvings(r: Vector2i) -> void:
	var ocs := _outcrops_in(r)
	for i in ocs.size():
		if Carvings.wants(self, r, i):
			_carve_todo.append({"r": r, "i": i, "oc": ocs[i]})
	_flush_carvings()


## How many chunks of column (cx, cz), from the bottom, can hold anything:
## one more than its highest chunk that isn't all air, has been edited or
## holds block data. The world is 384 blocks tall (24 chunks) and most of a
## column is sky, so loops over a column's chunks (meshing, unloading, the
## ground under a point) stop here. A column not filled yet answers the
## whole height, so a caller never misses a chunk. Edits only raise it.
func levels(cx: int, cz: int) -> int:
	return int(_levels.get(Vector2i(cx, cz), size_chunks.y))


## `levels` for a column the renderer queues before it is filled: from its
## generator data (highest ground or water, and room for generated pieces
## over it), without filling it. The whole height where there is no data
## yet. A fill that comes out higher marks the chunks over the guess dirty.
func levels_ahead(cx: int, cz: int) -> int:
	var k := Vector2i(cx, cz)
	var lv = _levels.get(k)
	if lv != null:
		return int(lv)
	lv = _gen_levels.get(k)
	if lv != null:
		return int(lv)
	var c = columns.get(k)
	if not (c is Array):
		return size_chunks.y   # no generator data yet, or packed (not unpacked just for this)
	var top := 0
	for h in (c as Array)[0] as PackedInt32Array:
		top = maxi(top, h)
	for t in (c as Array)[4] as PackedInt32Array:
		top = maxi(top, t)
	var n := mini(size_chunks.y, ((top + GEN_STAMP_UP) >> 4) + 1)
	_gen_levels[k] = n
	return n


## The block height (exclusive) under which column (bx, bz) of blocks can hold
## anything (`levels`); the world's height where it isn't filled yet.
func top_block_y(bx: int, bz: int) -> int:
	return levels(bx >> 4, bz >> 4) * VoxelDefs.CHUNK


func _levels_in(cc: Vector2i) -> int:
	for cy in range(size_chunks.y - 1, -1, -1):
		var c := _chunk_raw(Vector3i(cc.x, cy, cc.y))
		if c.non_air > 0 or c.modified or not c.data.is_empty():
			return cy + 1
	return 0


func _raise_levels(cd: Vector3i) -> void:
	var k := Vector2i(cd.x, cd.z)
	if _levels.has(k) and cd.y >= int(_levels[k]):
		_levels[k] = cd.y + 1


## Make every chunk of column cc (the generator's workers write into them).
func _make_column(cc: Vector2i) -> void:
	for cy in size_chunks.y:
		_chunk_raw(Vector3i(cc.x, cy, cc.y))


## Every chunk made so far (tests and tools; `fill_all` makes them all).
func all_chunks() -> Array:
	return chunks.values()


func in_bounds_block(x: int, y: int, z: int) -> bool:
	return y >= 0 and y < size_blocks.y and in_map_xz(x, z)


## Block state, or SUBDIV. Below the world is bedrock, outside is air.
## A half-height ground block (quarter-block terrain) reads as SUBDIV: its
## cells come from get_cells / get_micro like any subdivided block's.
func get_block(x: int, y: int, z: int) -> int:
	if y < 0:
		return VoxelDefs.BEDROCK
	if not in_bounds_block(x, y, z):
		return VoxelDefs.AIR
	var c: ChunkData = _chunk_raw(Vector3i(x >> 4, y >> 4, z >> 4))
	if c.pending:
		_fill(x >> 4, z >> 4)
	var b: int = c.blocks[(x & 15) + (z & 15) * 16 + (y & 15) * 256]
	var s: int = b if b < c.identity else c.state(b)
	return VoxelDefs.SUBDIV if _half[s] != 0 else s


## Block state as stored: a half-height ground block keeps its own state
## (grass_half and so on) instead of reading as SUBDIV.
func get_block_raw(x: int, y: int, z: int) -> int:
	if y < 0:
		return VoxelDefs.BEDROCK
	if not in_bounds_block(x, y, z):
		return VoxelDefs.AIR
	var c: ChunkData = _chunk_raw(Vector3i(x >> 4, y >> 4, z >> 4))
	if c.pending:
		_fill(x >> 4, z >> 4)
	var b: int = c.blocks[(x & 15) + (z & 15) * 16 + (y & 15) * 256]
	return b if b < c.identity else c.state(b)


## The ground a block is made of: a half-height block gives its full block
## (grass_half -> grass), anything else its own state (SUBDIV for cells).
func ground_block(x: int, y: int, z: int) -> int:
	var s := get_block_raw(x, y, z)
	return _half[s] if s != VoxelDefs.SUBDIV and _half[s] != 0 else s


## True when the block is a half-height ground block (top at y + 0.5).
func is_half_block(x: int, y: int, z: int) -> bool:
	var s := get_block_raw(x, y, z)
	return s != VoxelDefs.SUBDIV and _half[s] != 0


## True for a half block with water over it in its own upper half (a river,
## stream or pond bed: the shallow ring at the water's edge is one, 0.5 m
## deep; Block, question 920).
func is_wet_half(x: int, y: int, z: int) -> bool:
	var s := get_block_raw(x, y, z)
	return s != VoxelDefs.SUBDIV and _half[s] != 0 and _half_top[s] == VoxelDefs.WATER


## True when the block is a step: its upper half open (air or water) over
## some solid ground in its lower half, like a half-height ground block or a
## block dug down to half height. A piece above a step stands on it
## (HalfSteps; Block, 2026-12-20).
func is_step(x: int, y: int, z: int) -> bool:
	var s := get_block_raw(x, y, z)
	if s != VoxelDefs.SUBDIV:
		return _half[s] != 0
	var cells := get_cells(x, y, z)
	for ci in range(4, 8):
		if _solid[cells[ci]] == 1 or (cells[ci] < _shape.size() and _shape[cells[ci]] != 0):
			return false
	for ci in 4:
		if _solid[cells[ci]] == 1:
			return true
	return false


## How far the piece in state m at block (x, y, z) reaches below its block:
## 0.5 m when it stands over a step (its foot reaches down to it, or it lies
## on it), otherwise 0.
func step_drop(x: int, y: int, z: int, m: int) -> float:
	if m < 0 or m >= _step.size() or _step[m] == BlockRegistry.STEP_NONE or y <= 0:
		return 0.0
	return 0.5 if is_step(x, y - 1, z) else 0.0


## The boxes of the piece in state m at block (x, y, z), block-local, as it
## stands: over a step a reaching piece's foot boxes go 0.5 m lower, a lying
## piece lies 0.5 m lower, and a door gets a threshold (sill_box) on the step
## under its leaf (HalfSteps).
func piece_boxes(x: int, y: int, z: int, m: int) -> Array[AABB]:
	var out := VoxelDefs.shape_boxes(m)
	var drop := step_drop(x, y, z, m)
	if drop <= 0.0:
		return out
	if _step[m] == BlockRegistry.STEP_SILL:
		out.append(sill_box(m))   # a door over a threshold: walked over like any half step
		return out
	var lie := _step[m] == BlockRegistry.STEP_LIE
	for i in out.size():
		var b := out[i]
		if lie:
			b.position.y -= drop
		elif b.position.y <= 0.001:
			b.position.y -= drop
			b.size.y += drop
		out[i] = b
	return out


## The threshold under door state m over a half-height step, block-local.
func sill_box(m: int) -> AABB:
	var i := m * 6
	if i + 5 >= _sill.size():
		return AABB(Vector3(0.0, -0.5, 0.0), Vector3(1.0, 0.5, 1.0))
	return AABB(Vector3(_sill[i], _sill[i + 1], _sill[i + 2]), Vector3(_sill[i + 3] - _sill[i], _sill[i + 4] - _sill[i + 1], _sill[i + 5] - _sill[i + 2]))


## The piece reaching down into block (x, y, z) from the block above it, when
## that block is a step: [its block, its state], or [] (HalfSteps).
func piece_over_step(x: int, y: int, z: int) -> Array:
	if y + 1 >= size_blocks.y:
		return []
	var m := get_block(x, y + 1, z)
	if m < 0 or m >= _step.size() or _step[m] == BlockRegistry.STEP_NONE or not is_step(x, y, z):
		return []
	return [Vector3i(x, y + 1, z), m]


## Material of one micro cell (never SUBDIV).
func get_micro(mx: int, my: int, mz: int) -> int:
	var bx := mx >> 1
	var by := my >> 1
	var bz := mz >> 1
	if by < 0:
		return VoxelDefs.BEDROCK
	if not in_bounds_block(bx, by, bz):
		return VoxelDefs.AIR
	var c: ChunkData = _chunk_raw(Vector3i(bx >> 4, by >> 4, bz >> 4))
	if c.pending:
		_fill(bx >> 4, bz >> 4)
	var bi := (bx & 15) + (bz & 15) * 16 + (by & 15) * 256
	var b: int = c.blocks[bi]
	if b != VoxelDefs.SUBDIV:
		var s: int = b if b < c.identity else c.palette[b]
		if _half[s] != 0:
			return _half[s] if (my & 1) == 0 else _half_top[s]
		return s
	b = (c.micro[bi] as PackedByteArray)[(mx & 1) + (mz & 1) * 2 + (my & 1) * 4]
	return b if b < c.identity else c.palette[b]


## Movement solidity. Outside the map edges counts as solid (invisible wall).
func is_solid_micro(mx: int, my: int, mz: int) -> bool:
	var bx := mx >> 1
	var bz := mz >> 1
	if not in_map_xz(bx, bz):
		return true
	if (my >> 1) >= size_blocks.y:
		return false
	return _solid[get_micro(mx, my, mz)] == 1


## Movement: does cell (mx, my, mz) block an AABB `box` (world metres)? A
## solid cell or the map edge always does; a shape only where its boxes
## overlap the box.
func cell_blocks_box(mx: int, my: int, mz: int, box: AABB) -> bool:
	var bx := mx >> 1
	var bz := mz >> 1
	if not in_map_xz(bx, bz):
		return true
	if (my >> 1) >= size_blocks.y:
		return false
	var m := get_micro(mx, my, mz)
	if _solid[m] == 1:
		return true
	if m == VoxelDefs.WATER and ice_hours >= 0.0:
		return Ice.holds(self, mx, my, mz)
	var by := my >> 1
	if m >= _shape.size() or _shape[m] == 0:
		# The open upper half of a step: a piece above may reach down into it.
		if (my & 1) == 0 or by + 1 >= size_blocks.y:
			return false
		var up := get_block(bx, by + 1, bz)
		if up >= _step.size() or _step[up] == BlockRegistry.STEP_NONE:
			return false
		return _boxes_block(piece_boxes(bx, by + 1, bz, up), Vector3(bx, by + 1, bz), mx, my, mz, box)
	return _boxes_block(piece_boxes(bx, by, bz, m), Vector3(bx, by, bz), mx, my, mz, box)


## Do `boxes` (block-local to `origin`) within cell (mx, my, mz) overlap `box`?
func _boxes_block(boxes: Array[AABB], origin: Vector3, mx: int, my: int, mz: int, box: AABB) -> bool:
	var cell := AABB(Vector3(mx, my, mz) * 0.5, Vector3.ONE * 0.5)
	for sb in boxes:
		var w := AABB(origin + sb.position, sb.size).intersection(cell)
		if w.size.x > 0.0 and w.size.y > 0.0 and w.size.z > 0.0 and w.intersects(box):
			return true
	return false


## True when block state m is a shape (fast: no registry lookup).
func is_shape_state(m: int) -> bool:
	return m >= 0 and m < _shape.size() and _shape[m] > 0


## True when block state m is solid (fast: no registry lookup).
func is_solid_state(m: int) -> bool:
	return m >= 0 and m < _solid.size() and _solid[m] == 1


## States of a block's 8 cells (a full block is expanded).
func get_cells(bx: int, by: int, bz: int) -> PackedInt32Array:
	var m := get_block_raw(bx, by, bz)
	if m != VoxelDefs.SUBDIV:
		return VoxelDefs.make_cells(m)   # a half block's lower cells are its full block
	var c := chunk_at(Vector3i(bx >> 4, by >> 4, bz >> 4))
	var raw: PackedByteArray = c.micro[(bx & 15) + (bz & 15) * 16 + (by & 15) * 256]
	var out := PackedInt32Array()
	out.resize(8)
	for ci in 8:
		out[ci] = c.palette[raw[ci]]
	return out


func set_micro(mx: int, my: int, mz: int, m: int) -> bool:
	var bx := mx >> 1
	var by := my >> 1
	var bz := mz >> 1
	if not in_bounds_block(bx, by, bz):
		return false
	var c: ChunkData = _chunk_raw(Vector3i(bx >> 4, by >> 4, bz >> 4))
	if c.pending:
		_fill(bx >> 4, bz >> 4)
	var bi := (bx & 15) + (bz & 15) * 16 + (by & 15) * 256
	var idx := c.index_of(m)
	if idx < 0:
		return false
	var cur: int = c.blocks[bi]
	var cells: PackedByteArray
	if cur == VoxelDefs.SUBDIV:
		cells = c.micro[bi]
	else:
		if cur == idx:
			return false
		var states := VoxelDefs.make_cells(c.state(cur))
		cells = PackedByteArray()
		cells.resize(8)
		for k in 8:
			var ki := c.index_of(states[k])
			if ki < 0:
				return false
			cells[k] = ki
	var ci := (mx & 1) + (mz & 1) * 2 + (my & 1) * 4
	if cells[ci] == idx:
		return false
	cells[ci] = idx
	var first: int = cells[0]
	var uniform := true
	for v in cells:
		if v != first:
			uniform = false
			break
	if uniform:
		c.set_block_raw(bi, first)
	else:
		c.set_block_raw(bi, VoxelDefs.SUBDIV)
		c.micro[bi] = cells
	c.clear_data(ChunkData.CELL_KEY_BASE + bi * 8 + ci)
	_mark_edit(c, bx, by, bz)
	return true


## Turn natural ground into another ground block (grass dying back to dirt,
## a trail packing it) without changing its height: a half-height block
## becomes the new block's half state, or, when it has none, real cells
## (lower 4 the new block). Other blocks are simply replaced.
func set_ground(bx: int, by: int, bz: int, m: int) -> bool:
	if not is_half_block(bx, by, bz):
		return set_block(bx, by, bz, m)
	var hv: int = (BlockRegistry.tables()["half_variant"] as PackedInt32Array)[m] if m >= 0 and m < _half.size() else 0
	if hv != 0:
		return set_block(bx, by, bz, hv)
	var changed := false
	for ci in 4:
		changed = set_micro(bx * 2 + (ci & 1), by * 2, bz * 2 + (ci >> 1), m) or changed
	return changed


func set_block(bx: int, by: int, bz: int, m: int) -> bool:
	# SUBDIV is a marker, never a state: copying a block read with get_block
	# (a half-height or dug block reads as SUBDIV) must use get_block_raw.
	if m == VoxelDefs.SUBDIV or not in_bounds_block(bx, by, bz):
		return false
	var c: ChunkData = _chunk_raw(Vector3i(bx >> 4, by >> 4, bz >> 4))
	if c.pending:
		_fill(bx >> 4, bz >> 4)
	var bi := (bx & 15) + (bz & 15) * 16 + (by & 15) * 256
	var idx := c.index_of(m)
	if idx < 0 or c.blocks[bi] == idx:
		return false
	c.set_block_raw(bi, idx)
	# Per-block data belongs to the block that was there.
	c.clear_data(bi)
	for ci in 8:
		c.clear_data(ChunkData.CELL_KEY_BASE + bi * 8 + ci)
	_mark_edit(c, bx, by, bz)
	return true


## Edited blocks since the last call (and clears the log).
func take_edits() -> Array[Vector3i]:
	var out := edit_log
	edit_log = []
	return out


## Edited blocks since PlantSpread last looked (and clears that log).
func take_growth_edits() -> Array[Vector3i]:
	var out := growth_log
	growth_log = []
	return out


# --- per-block data (see ChunkData.data) -------------------------------------
# Values that change with game time but not the look, stored with the game
# hours they were set; readers compute the current value from both. Cleared
# when the block (or cell) is replaced. Gameplay writes go through
# GameAuthority like every other world change.

func _data_target(b: Vector3i, cell: int) -> Array:
	if not in_bounds_block(b.x, b.y, b.z):
		return []
	var c := chunk_at(Vector3i(b.x >> 4, b.y >> 4, b.z >> 4))
	var bi := (b.x & 15) + (b.z & 15) * 16 + (b.y & 15) * 256
	return [c, bi if cell < 0 else ChunkData.CELL_KEY_BASE + bi * 8 + cell]


## Set a value on block b (cell = -1) or on one of its cells (0..7).
func set_block_data(b: Vector3i, name: String, value, hours: float, cell := -1) -> bool:
	var t := _data_target(b, cell)
	if t.is_empty():
		return false
	(t[0] as ChunkData).set_data(t[1], name, value, hours)
	_raise_levels((t[0] as ChunkData).coord)
	if net_track:
		net_dirty[(t[0] as ChunkData).coord] = true
	return true


## [value, game hours when set], or [] when unset.
func get_block_data(b: Vector3i, name: String, cell := -1) -> Array:
	var t := _data_target(b, cell)
	if t.is_empty():
		return []
	return (t[0] as ChunkData).get_data(t[1], name)


func _mark_edit(c: ChunkData, bx: int, by: int, bz: int) -> void:
	_raise_levels(c.coord)
	if log_edits and not quiet_edits:
		edit_log.append(Vector3i(bx, by, bz))
		growth_log.append(Vector3i(bx, by, bz))
	if net_track:
		net_dirty[c.coord] = true
	c.modified = true
	c.version += 1
	if not quiet_edits:
		edit_count += 1
	_dirty[c.coord] = true
	var lx := bx & 15
	var ly := by & 15
	var lz := bz & 15
	var dx := -1 if lx == 0 else (1 if lx == 15 else 0)
	var dy := -1 if ly == 0 else (1 if ly == 15 else 0)
	var dz := -1 if lz == 0 else (1 if lz == 15 else 0)
	if dx != 0: _dirty_neighbor(c.coord + Vector3i(dx, 0, 0))
	if dy != 0: _dirty_neighbor(c.coord + Vector3i(0, dy, 0))
	if dz != 0: _dirty_neighbor(c.coord + Vector3i(0, 0, dz))
	# A block at the chunk's edge or corner also touches the chunks across it,
	# whose faces it shades the corners of (path edges and corner joints read
	# the ones beside it too). They are redrawn, never made or filled.
	if dx != 0 and dz != 0: _dirty_across(c.coord + Vector3i(dx, 0, dz))
	if dy != 0:
		if dx != 0: _dirty_across(c.coord + Vector3i(dx, dy, 0))
		if dz != 0: _dirty_across(c.coord + Vector3i(0, dy, dz))
		if dx != 0 and dz != 0: _dirty_across(c.coord + Vector3i(dx, dy, dz))


## _dirty_neighbor for a chunk across an edge or corner, only when it exists
## and has something to draw.
func _dirty_across(cc: Vector3i) -> void:
	var n = chunks.get(cc)
	if n != null and not (n as ChunkData).is_all_air():
		_dirty_neighbor(cc)


## Redraw the chunks holding the blocks one up and one to the side of b, where
## an edit at b doesn't reach them: a ridge beam there draws the roof piece at
## b carried on to it (`ChunkMesher.ridge_carry`).
func redraw_above_sides(b: Vector3i) -> void:
	if b.y & 15 != 15:
		return
	var up := Vector3i(b.x >> 4, (b.y >> 4) + 1, b.z >> 4)
	if b.x & 15 == 0: _dirty_neighbor(up + Vector3i(-1, 0, 0))
	if b.x & 15 == 15: _dirty_neighbor(up + Vector3i(1, 0, 0))
	if b.z & 15 == 0: _dirty_neighbor(up + Vector3i(0, 0, -1))
	if b.z & 15 == 15: _dirty_neighbor(up + Vector3i(0, 0, 1))


func _dirty_neighbor(cc: Vector3i) -> void:
	var n := _chunk_raw(cc)
	if n != null:
		n.version += 1
		_dirty[cc] = true


func mark_all_dirty() -> void:
	for c in chunks.values():
		c.version += 1
		_dirty[c.coord] = true


func pop_dirty() -> Array:
	var out := _dirty.keys()
	_dirty.clear()
	return out


## Highest y whose micro column at (mx, mz) is solid, in metres (top surface).
func ground_height_at(x: float, z: float, from_y: float) -> float:
	var mx := floori(x * 2.0)
	var mz := floori(z * 2.0)
	var my := mini(floori(from_y * 2.0), size_blocks.y * 2 - 1)   # nothing above the world's top
	if filled.has(Vector2i(mx >> 5, mz >> 5)):
		my = mini(my, levels(mx >> 5, mz >> 5) * 32 - 1)   # nothing above the column's top chunk
	while my >= 0:
		# A filled chunk of nothing but air is passed whole (animal spawns
		# start at the top of the world: 250 cells of sky, cell by cell).
		var c := _chunk_raw(Vector3i(mx >> 5, my >> 5, mz >> 5))
		if c != null and not c.pending and c.is_all_air():
			my = (my >> 5) * 32 - 1
			continue
		if _solid[get_micro(mx, my, mz)] == 1:
			return (my + 1) * 0.5
		my -= 1
	return 0.0


func surface_block_y(bx: int, bz: int) -> int:
	# Chunks of nothing but air are skipped whole (most of the column), and
	# the rest are read straight from their block arrays as get_block would
	# (code review, 2026-12-18: get_block per level cost ~35 us a column,
	# which tall grass, fire spread and animal senses ask for often).
	if not in_bounds_block(bx, 0, bz):
		return 0
	var base := (bx & 15) + (bz & 15) * 16
	if not filled.has(Vector2i(bx >> 4, bz >> 4)):
		chunk_at(Vector3i(bx >> 4, 0, bz >> 4))   # filled first, so `levels` knows its top
	for cy in range(levels(bx >> 4, bz >> 4) - 1, -1, -1):
		var c := chunk_at(Vector3i(bx >> 4, cy, bz >> 4))
		if c == null or c.is_all_air():
			continue
		for ly in range(VoxelDefs.CHUNK - 1, -1, -1):
			var b: int = c.blocks[base + ly * 256]
			var st: int = b if b < c.identity else c.state(b)
			if _half[st] != 0 or st == VoxelDefs.SUBDIV or _solid[st] == 1:
				return cy * VoxelDefs.CHUNK + ly
	return 0


## The top of each of the 16 blocks in row lz (0 to 15) of chunk column cc,
## three numbers a block: its `surface_block_y`, the ground it is there
## (`ground_block`), and flags: 1 when the block above it reads as air
## (`get_block`), 2 when it is a half-height block (`is_half_block`).
## The same answers as those four give block by block, with the column's
## chunks looked up once (tall grass scans whole columns: asked block by
## block, the look-ups were a third of its time).
func surface_row(cc: Vector2i, lz: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(48)
	var col: Array = []
	chunk_at(Vector3i(cc.x, 0, cc.y))   # filled first, so `levels` knows its top
	var top := levels(cc.x, cc.y)
	for cy in size_chunks.y:
		col.append(chunk_at(Vector3i(cc.x, cy, cc.y)) if cy < top else null)
	var x0 := cc.x * VoxelDefs.CHUNK
	var z := cc.y * VoxelDefs.CHUNK + lz
	for lx in VoxelDefs.CHUNK:
		var o := lx * 3
		if not in_map_xz(x0 + lx, z):
			out[o + 1] = VoxelDefs.AIR   # as ground_block reads outside the map
			out[o + 2] = 1
			continue
		var base := lx + lz * 16
		var y := 0
		var found := false
		for cy in range(top - 1, -1, -1):
			var c: ChunkData = col[cy]
			if c == null or c.is_all_air():
				continue
			for ly in range(VoxelDefs.CHUNK - 1, -1, -1):
				var b: int = c.blocks[base + ly * 256]
				var st: int = b if b < c.identity else c.state(b)
				if _half[st] != 0 or st == VoxelDefs.SUBDIV or _solid[st] == 1:
					y = cy * VoxelDefs.CHUNK + ly
					found = true
					break
			if found:
				break
		var at: ChunkData = col[y >> 4]
		var raw: int = VoxelDefs.AIR
		if at != null:
			var b0: int = at.blocks[base + (y & 15) * 256]
			raw = b0 if b0 < at.identity else at.state(b0)
		var half := raw != VoxelDefs.SUBDIV and _half[raw] != 0
		var flags := 2 if half else 0
		var above := VoxelDefs.AIR
		if y + 1 < size_blocks.y:
			var up: ChunkData = col[(y + 1) >> 4]
			if up != null:
				var b1: int = up.blocks[base + ((y + 1) & 15) * 256]
				var s1: int = b1 if b1 < up.identity else up.state(b1)
				above = VoxelDefs.SUBDIV if _half[s1] != 0 else s1
		if above == VoxelDefs.AIR:
			flags |= 1
		out[o] = y
		out[o + 1] = _half[raw] if half else raw
		out[o + 2] = flags
	return out


## The column of blocks each diagonal chunk (ChunkMesher.DIAG_XZ) has at the
## vertical edge it shares with chunk cc, as block states, with the cells
## (states) of a subdivided one by its y: [states, {ly: cells}], or null. A
## top at a chunk's corner sees its diagonal neighbour through it (path edges
## and corner joints, question 2060). A chunk not filled yet isn't filled here
## (that would hold the frame) and reads as air, as before.
func _diagonal_edges(cc: Vector3i) -> Array:
	var out := []
	for dg in ChunkMesher.DIAG_XZ:
		var n = chunks.get(cc + Vector3i(dg.x, 0, dg.y))
		if n == null or (n as ChunkData).pending:
			out.append(null)
			continue
		var nc: ChunkData = n
		var base := (0 if dg.x > 0 else 15) + (0 if dg.y > 0 else 15) * 16
		var st := PackedInt32Array()
		st.resize(16)
		var cells := {}
		for ly in 16:
			var bi := base + ly * 256
			var s: int = nc.state(nc.blocks[bi])
			st[ly] = s
			if s == VoxelDefs.SUBDIV and nc.micro.has(bi):
				var cs := PackedInt32Array()
				for raw in (nc.micro[bi] as PackedByteArray):
					cs.append(nc.state(raw))
				cells[ly] = cs
		out.append([st, cells])
	return out


## The blocks of the chunks that touch chunk cc along a level edge or at a
## corner (ChunkMesher.ROUND), for the shading of its faces' corners: [blocks,
## palette, cells of the subdivided ones on that edge], [] for one that is
## solid all through, or null for one that is all air, outside the world or not
## filled yet (it isn't filled here, as for `_diagonal_edges`). Along an edge
## the mesher picks the 16 blocks it needs, since a copy of the chunk's bytes is
## quicker here than looking them up; at a corner the one block is given.
func _round_blocks(cc: Vector3i) -> Array:
	var out := []
	out.resize(ChunkMesher.ROUND.size())
	for e in ChunkMesher.ROUND.size():
		var dg: Vector3i = ChunkMesher.ROUND[e]
		var n = chunks.get(cc + dg)
		if n == null:
			continue
		var nc: ChunkData = n
		if nc.pending or nc.non_air == 0:
			continue
		if nc.opaque_full == VoxelDefs.CHUNK_VOLUME:
			out[e] = []
			continue
		if e >= ChunkMesher.ROUND_EDGES:
			var ci := ChunkMesher.round_first(dg)
			var raw: int = nc.blocks[ci]
			if raw != 0:
				out[e] = [PackedByteArray([raw]), nc.palette.duplicate(),
					{0: (nc.micro[ci] as PackedByteArray).duplicate()} if nc.micro.has(ci) else {}]
			continue
		var cells := {}
		if not nc.micro.is_empty():
			var at := ChunkMesher.round_first(dg)
			for i in 16:
				if nc.micro.has(at):
					cells[at] = (nc.micro[at] as PackedByteArray).duplicate()
				at += 1 if dg.x == 0 else 16
		out[e] = [nc.blocks.duplicate(), nc.palette.duplicate(), cells]
	return out


## Snapshot used by the mesher thread. Block arrays are shared, not copied
## (GDScript packed arrays are references): an edit during meshing bumps the
## chunk version and the stale result is dropped. Palettes are copied, since
## adding an entry can reallocate one. Block tables come from BlockRegistry.
func snapshot_for_mesh(cc: Vector3i) -> Dictionary:
	var c := chunk_at(cc)
	# Copies, not references: packed arrays are shared by reference, so a block
	# edited on the main thread while a worker meshes would otherwise change
	# under it (a SUBDIV byte with no cells in the copied micro, a crash).
	var snap := {"coord": cc, "version": c.version, "center": c.blocks.duplicate(), "micro": c.micro.duplicate(true),
		"palette": c.palette.duplicate()}
	var dirs := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
	var nb := []
	var nm := []
	var np := []
	for d in dirs:
		var n := chunk_at(cc + d)
		if n == null:
			nb.append(null)
			nm.append({})
			np.append(PackedInt32Array())
		else:
			nb.append(n.blocks.duplicate())
			nm.append(n.micro.duplicate(true))
			np.append(n.palette.duplicate())
	snap["nblocks"] = nb
	snap["nmicro"] = nm
	snap["npalette"] = np
	snap["nedge"] = _diagonal_edges(cc)
	snap["nround"] = _round_blocks(cc)
	var t := BlockRegistry.tables()
	snap["solid"] = t["solid"]
	snap["crowd"] = t["crowd"]
	snap["colors"] = t["colors"]
	snap["side_as"] = t["side_as"]
	snap["shape"] = t["shape"]
	snap["half_base"] = t["half_base"]
	snap["half_top"] = t["half_top"]
	snap["piece"] = t["piece"]
	snap["roof_kind"] = t["roof_kind"]
	snap["wall"] = t["wall"]
	snap["step"] = t["step"]
	snap["sill"] = t["sill"]
	snap["worn"] = t["worn"]
	snap["box_first"] = t["box_first"]
	snap["box_count"] = t["box_count"]
	snap["boxes"] = t["boxes"]
	snap["slope_first"] = t["slope_first"]
	snap["slope_count"] = t["slope_count"]
	snap["slopes"] = t["slopes"]
	snap["quad_first"] = t["quad_first"]
	snap["quad_count"] = t["quad_count"]
	snap["quads"] = t["quads"]
	snap["below_world"] = cc.y == 0
	snap["tex"] = BlockTextures.mesh_table()   # read-only on the worker thread
	# Darkness underground (caves, question 661): the sky top of each column
	# around the chunk; empty when the chunk is wholly above the ground.
	snap["sky"] = Caves.sky_input(self, cc)
	snap["surge"] = StormSurge.mesh_input(self, cc)
	snap["tide_pools"] = TidePools.mesh_input(self, cc)
	snap["fall_sheet"] = FallSheet.for_column(self, cc.x, cc.z)
	var cv := GameData.caves_cfg()
	snap["sky_lit"] = float(cv.get("lit_m", 2.0))
	snap["sky_fade"] = float(cv.get("fade_m", 6.0))
	return snap


## True when the chunk and all six neighbours are solid or the chunk is empty:
## nothing to draw.
func chunk_needs_mesh(cc: Vector3i) -> bool:
	var c := chunk_at(cc)
	if c.is_all_air():
		return false
	if not c.is_all_opaque():
		return true
	for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		var n := chunk_at(cc + d)
		if n == null:
			if d.y == -1:
				continue   # bedrock below the world
			return true
		if not n.is_all_opaque():
			return true
	return false


func checksum() -> int:
	var h := 0
	var keys_c := chunks.keys()
	keys_c.sort()
	for ck in keys_c:
		var c: ChunkData = chunks[ck]
		if c.modified:
			var keys := c.micro.keys()
			keys.sort()
			var parts := [h, c.coord, c.blocks, c.palette, c.data]
			for k in keys:
				parts.append(k)
				parts.append(c.micro[k])
			h = hash(parts)
	return h
