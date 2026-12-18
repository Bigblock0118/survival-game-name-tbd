class_name WorldGenerator
extends RefCounted
## Deterministic map generator (same seed -> same world).
## World generation phase 1 (decided by Block): a temperate early-spring
## landscape of biome layers (lowland forest, open plains, conifer hills with
## thin soil and bare rock), a river crossing the map from north to south,
## streams that join it, and ponds in hollows. Every river reach, stream and
## pond has its own still water level; the river and streams drop in steps.
## Limestone outcrops with chert nodules, granite basement rock and a few
## granite erratic boulders (hammerstones).

## World generation phase 2 (Block, Q32: a 1024 m map): the map is laid out
## in REGION-sized squares. Each region column has its own river running north
## to south; each region has its own streams, outcrops, fords and ponds from
## the seed. Region (0, 0) keeps the phase 1 layout (OUTCROPS, STREAMS,
## FORD_Z), so the start area is unchanged. The endless map will add regions
## on demand.
const REGION := 512
const STREAM_HALF_WIDTH := 2.5  # streams; also the bank in water_dist terms
const VALLEY_HALF_WIDTH := 14.0
const RIVER_HALF_WIDTH := 5.0
## Column half marker for a bare rock top that ends halfway up its block: the
## rock itself comes from Geology (fill_column, gen_block). 255 is never a state.
const ROCK_HALF := 255
const RIVER_VALLEY := 26.0
const RIVER_TOP := 24           # river level at the north edge (z = 0)
const RIVER_STEP := 128         # the river drops a block every this many blocks (first region)
const RIVER_STEP_FAR := 256     # and every this many beyond it, so far valleys stay shallow
const RIVER_STEP_OUT := 640     # and every this many north of z 0 and south of TILT_SOUTH
                                # (rivers stay above the map floor out to SPAN_REGIONS)
const TILT_SOUTH := 1024        # the first map's south edge: the land tilts beyond it
## Regions a new game opens on each side of region (0, 0) (VoxelWorld.set_span):
## about 8 km each way: latitude runs about 5 km (Block, question 160) and the
## land keeps going past it with the climate held at its ends (Block, question
## 164); about 8 km is where single-precision positions start to show.
const SPAN_REGIONS := 16
## Latitude (Block, questions 160 and 164): degrees north of the start band,
## changing LAT_DEG_PER_KM per km north (-z), held beyond LATITUDE_M.
const LATITUDE_M := 5000.0
const LAT_DEG_PER_KM := 5.0
const STREAM_RISE := 22         # a stream may rise a block every this many blocks upstream
const POND_CELL := 128
const SPRING_RADIUS := 2.5      # the pool a stream rises from
const FORD_Z := [150, 310, 450]  # rough ford positions down the river (+/- 12)
const FORD_HALF := 5.0           # a ford is this many blocks either side of its z
const BAR_WIDTH := 3.0           # gravel bar beside the channel at a ford
const MARSH_M := 6.0
const LAKE_MIN := 20.0            # ponds wider than this are lakes (pond_r)
const LAKE_LOBE := 0.25             # marsh plants grow this far beyond a pond's edge
## The first outcrop is the original one (tests and saves know it). These are
## region (0, 0)'s; other regions get OUTCROPS_PER_REGION from the seed.
const OUTCROP_CENTER := Vector2(176, 160)
const OUTCROPS: Array[Vector2] = [Vector2(176, 160), Vector2(460, 90), Vector2(96, 455), Vector2(452, 392)]
const OUTCROP_RADIUS := 30.0
const OUTCROPS_PER_REGION := 4
## Water further than this is never the nearest water placement cares about.
const CULL_M := 96.0
## Share of bank and gravel-bar cobbles that are chert nodules washed down
## from the hills instead of hammerstones (M6 playtest: chert was hard to
## find, as it lay only on the limestone outcrops far from spawn).
const BANK_CHERT := 0.2
## Streams in region (0, 0): [side the source is on (-1 west, 1 east), z at the
## source, phase]. Other regions get STREAMS.size() streams from the seed.
const STREAMS := [[-1, 96.0, 0.0], [-1, 372.0, 2.1], [1, 236.0, 4.2]]

var world: VoxelWorld
var seed := 1
var _columns: Array = []   # per chunk column: Dictionary filled by its worker
var _solid := VoxelDefs.solid_table()   # read once per column by the workers
## Quarter-block terrain (Block): full ground block -> its half-height state,
## so dry ground rises in 0.5 m steps. Read once per column by the workers.
var _half_variant: PackedInt32Array = BlockRegistry.tables()["half_variant"]
var _half_base: PackedInt32Array = BlockRegistry.tables()["half_base"]
var _bed_half_variant: PackedInt32Array = BlockRegistry.tables()["bed_half_variant"]
## Water network, built once on the main thread before the workers run.
## Each stream: {"side", "z0", "phase", "x0", "x1", "levels": PackedInt32Array per x}.
var _streams: Array = []
## Each pond: Vector4(x, z, radius, level). Spring pools are in here too.
var _ponds: Array[Vector4] = []
var _fords := PackedInt32Array()   # z of each ford's centre
var _ford_rx := PackedInt32Array()   # the region column (river) of each ford
## Outcrop centres over the whole map (region (0, 0) first, as OUTCROPS).
var _outcrops := PackedVector2Array()
## Per-region caches of the network (see _reset_network); _streams, _ponds,
## _fords and _outcrops above list every piece laid out so far (stats, tests).
var _net_streams := {}
var _net_fords := {}
var _net_outcrops := {}
var _net_ponds := {}
var _net_n := {}
var _basins := {}      # Vector2i basin -> Basins.layout (drainage basins, Block, question 161)
var _net_chan := {}    # Vector2i region -> the basin channels reaching it
var _net_bford := {}   # Vector2i region -> the basin fords in it
var _hab_oc := PackedVector2Array()   # outcrops near the column being placed (_habitat)
## Current speeds (m/s) from data/survival.json "water", read on the main thread.
var _river_mps := 0.9
var _stream_mps := 0.6
var _outcrop_noise: FastNoiseLite   # set while placing scatter (plant habitats)
const TREE_CELL := 8.0
var _tree_grid := {}      # Vector2i cell -> trees in it (see _near_trees)
var _tree_grid_of = null  # the tree list the grid was built from
var _geo_main: Array[FastNoiseLite] = []   # gen_block's Geology.noises (main thread only)
var _geo_ids: PackedInt32Array = Geology.ids()   # [sandstone, shale, copper_ore]
## Each built region's cave passages as laid out (Caves.layout, before the
## carving lowered the mouths; Caves.STRIDE floats each), for tools and tests.
var cave_passages := {}
## Cave springs of each region built: their streams' block columns (Caves._springs).
var cave_springs := {}
var _cave_ids := PackedInt32Array()     # Caves.cave_block's [stalagmite, stalactite, clay] (main thread, for workers)
var _cave_ch := PackedFloat32Array()    # and its chances (data/caves.json "formations")
## How far a plant clump reaches from its parent (blocks), and how far
## around a column trees are looked at (sticks, deadfall, plant sites).
const CLUMP_REACH := 6
const TREE_MARGIN := 12
var _tree_cache := {}
var _built := {}          # Vector2i region -> true once build_region made it
var _col_todo: Array[Vector2i] = []   # the chunk columns _column_data(i) makes (build_region)
var _job: Dictionary = {}   # the region being made (build_region, start_region): r, stage data
var _stats := {}
var _ignore_erratics := false   # gen_block leaves erratics out (entity placement)
var _place_noises := {}  # _noises() kept for _trees_around
var _clump_cache := {}   # Vector3i(gx, gz, salt) -> a parent cell's clump stands (_clump_stands)


## Everything generated in chunk column cc except camps: trees, then sticks,
## cobbles, chert and plants, then dead fallen logs. Reads only the seed and
## the column data around cc, so a column always gets the same entities
## (ids are given by the caller, GeneratedEntities.id_for).
func entities_for_column(cc: Vector2i, n: Dictionary) -> Array:
	var r := Rect2i(cc.x * 16, cc.y * 16, 16, 16)
	var own: Array = _trees_of_column(cc, n)
	# Trees within TREE_MARGIN of the column (sticks, deadfall and plant
	# sites near trees), from the 3 x 3 columns around it.
	var near: Array = []
	var nr := r.grow(TREE_MARGIN)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for t in _trees_of_column(cc + Vector2i(dx, dz), n):
				var tp: Vector3 = t["pos"]
				if nr.has_point(Vector2i(floori(tp.x), floori(tp.z))):
					near.append(t)
	var out: Array = own.duplicate()
	out.append_array(_place_scatter(n, near, r))
	out.append_array(_place_deadfall(near, r))
	# Sandstone grinding slabs on the ford gravel bars (ground stone axes, M5).
	var fz_list := _fords_col(r)
	var frx := PackedInt32Array()
	for k in fz_list.size():
		frx.append(region_of(r.position.x))
	out.append_array(GroundStone.place_slabs(self, fz_list, frx, n["river"], r))
	out.append_array(GroundStone.place_basin_slabs(self, _bfords_of(Vector2i(floori(float(r.position.x) / REGION), floori(float(r.position.y) / REGION))), r))
	out.append_array(_cave_finds(cc))
	return out


## Finds on the floors of chunk column cc's caves (question 663): old bones,
## red ochre seams and chert stones washed out of the limestone, deep enough
## in (data/caves.json "finds"). Last in the column's list, so the ids of
## everything else stay as they were.
func _cave_finds(cc: Vector2i) -> Array:
	var out: Array = []
	var col = world.columns.get(cc)
	if col == null or (col as Array).size() < 7 or (col[6] as Dictionary).is_empty():
		return out
	var fd: Dictionary = Caves.cfg().get("finds", {})
	var bone := float(fd.get("bone_chance", 0.0))
	var ochre := float(fd.get("ochre_chance", 0.0))
	var chert := float(fd.get("chert_chance", 0.0))
	var depth := int(_cave_ch[3])
	var carves: Dictionary = col[6]
	var heights: PackedInt32Array = col[0]
	var cis: Array = carves.keys()
	cis.sort()
	for ci in cis:
		var sp: PackedInt32Array = carves[ci]
		var x: int = cc.x * 16 + (int(ci) & 15)
		var z: int = cc.y * 16 + (int(ci) >> 4)
		for s in range(0, sp.size(), 2):
			var y0 := sp[s]
			if sp[s + 1] - y0 < 1 or heights[ci] - sp[s + 1] < depth:
				continue
			if gen_block(x, y0, z) != VoxelDefs.AIR:
				continue   # a stalagmite stands there
			var roll := hash3(x, y0, z, seed + Caves.SALT + 7)
			var pos := Vector3(x + 0.5, float(y0), z + 0.5)
			if roll < bone:
				out.append(_item(Gathering.stack_of("bone", "bone", "sound"), pos))
			elif roll < bone + ochre:
				out.append(Gathering.make_plant("ochre_seam", pos))
			elif roll < bone + ochre + chert:
				out.append(_item(Gathering.stack_of("chert_nodule", "chert", "sound"), pos))
	return out


## The trees standing in chunk column cc, placed once per generation and
## shared by the columns around it (each column looks TREE_MARGIN beyond
## its edge). Cleared by run().
func _trees_of_column(cc: Vector2i, n: Dictionary) -> Array:
	if not _tree_cache.has(cc):
		_tree_cache[cc] = _place_trees(n, Rect2i(cc.x * 16, cc.y * 16, 16, 16))
	return _tree_cache[cc]


func _init(w: VoxelWorld, p_seed: int) -> void:
	world = w
	seed = p_seed
	_cave_ids = PackedInt32Array([BlockRegistry.id("stalagmite"), BlockRegistry.id("stalactite"), VoxelDefs.CLAY])
	var fm: Dictionary = Caves.cfg().get("formations", {})
	_cave_ch = PackedFloat32Array([float(fm.get("stalagmite_chance", 0.05)), float(fm.get("stalactite_chance", 0.08)),
		float(fm.get("clay_share", 0.3)), float(fm.get("formation_depth", 4))])


static func hash3(x: int, y: int, z: int, s: int) -> float:
	var h: int = (x * 374761393 + y * 668265263 + z * 1442695041 + s * 144665) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	return float(h & 0xFFFF) / 65536.0


func _noises() -> Dictionary:
	var mk := func(freq: float, off: int, octaves: int) -> FastNoiseLite:
		var n := FastNoiseLite.new()
		n.seed = seed + off
		n.frequency = freq
		n.fractal_octaves = octaves
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		return n
	return {
		"large": mk.call(0.006, 11, 3),
		"detail": mk.call(0.035, 23, 2),
		"stream": mk.call(0.02, 37, 2),
		"clay": mk.call(0.08, 41, 1),
		"bed": mk.call(0.12, 53, 1),
		"outcrop": mk.call(0.05, 67, 2),
		"strata": mk.call(0.02, 71, 1),
		"forest": mk.call(0.012, 83, 2),
		"species": mk.call(0.02, 97, 2),
		"hills": mk.call(0.0045, 101, 2),
		"ridge": mk.call(0.018, 103, 3),
		"plains": mk.call(0.005, 107, 2),
		"river": mk.call(0.008, 109, 2),
	}


## Static on purpose: worker threads must not call methods on script objects
## (see ChunkMesher's threading rule).
## Region column rx's river (rx 0 is the phase 1 river). It stays between
## 230 and 370 m into its region, so its valley never crosses a region edge.
static func river_center(z: float, s: int, river: FastNoiseLite, rx := 0) -> float:
	return rx * REGION + 300.0 + sin(z * 0.011 + float((s + rx * 3) % 5)) * 45.0 + river.get_noise_1d(z + rx * 7919.0) * 25.0


## The river's water level at z. Rivers run south (+z) for ever: north of
## the first map (z < 0) they come from higher up, and south of it (z past
## TILT_SOUTH) they keep dropping, at RIVER_STEP_OUT; the land tilts with
## them (`tilt`) so valleys keep their depth.
static func river_level(z: int) -> int:
	if z < 0:
		return RIVER_TOP + (-z) / RIVER_STEP_OUT
	if z < REGION:
		return RIVER_TOP - z / RIVER_STEP
	if z < TILT_SOUTH:
		return RIVER_TOP - REGION / RIVER_STEP - (z - REGION) / RIVER_STEP_FAR
	return RIVER_TOP - REGION / RIVER_STEP - (TILT_SOUTH - REGION) / RIVER_STEP_FAR - (z - TILT_SOUTH) / RIVER_STEP_OUT


## Degrees north of the start band at z (north is -z), 0 in the middle of the
## first 1024 m map: about 5 km each way,
## held at its ends beyond that (Block, questions 160 and 164). Climate's
## `latitude_at` reads this. Static, so workers can call it.
static func latitude_deg(z: float) -> float:
	return clampf(TILT_SOUTH * 0.5 - z, -LATITUDE_M, LATITUDE_M) / 1000.0 * LAT_DEG_PER_KM


## Stable keys for the water network's pieces, used to salt placement so a
## piece's cobbles and plants don't depend on the order the network was
## built in (regions on demand). Distinct for pieces in the same place.
static func stream_key(s: Dictionary) -> int:
	return (int(s["rx"]) * 7919 + int(floor(float(s["z0"])))) & 0xFFFF


static func ford_key(fz: int, rx: int) -> int:
	return (rx * 7919 + fz) & 0xFFFF


static func pond_key(p: Vector4) -> int:
	return (int(p.x) * 31 + int(p.y) * 977) & 0xFFFF


## A pond's radius toward (x, z): a lake (radius over LAKE_MIN) has a
## lobed shore, up to LAKE_LOBE wider or narrower; smaller ponds are round.
## Static: workers call it.
static func pond_r(p: Vector4, x: float, z: float) -> float:
	if p.z <= LAKE_MIN:
		return p.z
	var k := pond_key(p)
	var a := atan2(z - p.y, x - p.x)
	return p.z * (1.0 + LAKE_LOBE * (0.65 * sin(3.0 * a + float(k % 7)) + 0.35 * sin(5.0 * a + float(k % 11))))


## Region column of block column x (the river that x drains to).
static func region_of(x: float) -> int:
	return int(floor(x / REGION))


static func stream_z(x: float, z0: float, phase: float, stream: FastNoiseLite) -> float:
	return z0 + sin(x * 0.025 + phase) * 12.0 + stream.get_noise_1d(x + phase * 100.0) * 6.0


## 0 on low ground, 1 in the hills.
static func hill_mask(x: float, z: float, hills: FastNoiseLite) -> float:
	return smoothstep(0.08, 0.42, hills.get_noise_2d(x, z))


## Ground height before valleys, ponds and outcrops are cut in. t: how far
## the land is raised there (`Basins.tilt_at`, 0 over the first map).
static func natural_height(x: float, z: float, large: FastNoiseLite, detail: FastNoiseLite,
		hills: FastNoiseLite, ridge: FastNoiseLite, t: float) -> float:
	var hm := hill_mask(x, z, hills)
	var rg := 1.0 - absf(ridge.get_noise_2d(x, z)) * 2.0
	return 30.0 + t + large.get_noise_2d(x, z) * 6.0 + detail.get_noise_2d(x, z) * 2.0 + hm * (20.0 + rg * 12.0)


## Distance from (x, z) to the nearest outcrop centre, in outcrop radii (with noise).
static func outcrop_r(x: float, z: float, outcrop: FastNoiseLite, centres: PackedVector2Array) -> float:
	var best := 1e9
	for c in centres:
		best = minf(best, Vector2(x, z).distance_to(c))
	return best / OUTCROP_RADIUS + outcrop.get_noise_2d(x, z) * 0.3


## 0 where trees grow normally, up to 1 in the middle of open plains.
static func plains_mask(x: float, z: float, plains: FastNoiseLite) -> float:
	return smoothstep(0.0, 0.3, plains.get_noise_2d(x, z))


## The biome layer at a column, for the player's Surroundings panel:
## "conifer_hills", "open_plains" or "lowland_forest" (the same masks the
## terrain and tree placement use).
func biome_at(x: float, z: float) -> String:
	var n := _noises()
	if hill_mask(x, z, n["hills"]) > 0.5:
		return "conifer_hills"
	if plains_mask(x, z, n["plains"]) > 0.5:
		return "open_plains"
	return "lowland_forest"


func run(threaded: bool, all_regions := true) -> void:
	var t0 := Time.get_ticks_usec()
	_columns.clear()
	_col_todo.clear()
	_tree_cache.clear()
	_clump_cache.clear()
	_built.clear()
	cave_passages.clear()
	cave_springs.clear()
	_job = {}
	world.generated_entities = []
	world.set_meta(Camps.META, [])
	_reset_network()
	_place_noises = _noises()
	_stats = {"terrain_ms": 0.0, "features_ms": (Time.get_ticks_usec() - t0) / 1000.0}
	if all_regions:
		var lo := region_min()
		var rs := regions_across()
		for rz in range(lo.y, rs.y):
			for rx in range(lo.x, rs.x):
				build_region(Vector2i(rx, rz), threaded)
	_update_stats()


## The region past the map's east and south edges (x, z): regions run from
## region_min() up to this, exclusive.
func regions_across() -> Vector2i:
	return Vector2i(ceili(float(world.size_blocks.x) / REGION), ceili(float(world.size_blocks.z) / REGION))


## The map's north-west region (0, 0 or negative; VoxelWorld.set_span).
func region_min() -> Vector2i:
	return Vector2i(floori(float(world.min_blocks.x) / REGION), floori(float(world.min_blocks.z) / REGION))


func region_in_map(r: Vector2i) -> bool:
	var lo := region_min()
	var hi := regions_across()
	return r.x >= lo.x and r.y >= lo.y and r.x < hi.x and r.y < hi.y


## The region of chunk column cc.
static func region_of_column(cc: Vector2i) -> Vector2i:
	return Vector2i(floori(cc.x * VoxelDefs.CHUNK / float(REGION)), floori(cc.y * VoxelDefs.CHUNK / float(REGION)))

## The regions made so far, in the order they were made.
func built_regions() -> Array:
	return _built.keys()


func is_built(r: Vector2i) -> bool:
	return _built.has(r)


## Make region r (world generation phase 2, step 3: regions on demand): the
## generator's data for its chunk columns and the ring of columns around it
## (placement near its edge looks a little way out), its erratic boulders,
## then its generated entities column by column and its camps. Returns the
## new entities (also appended to world.generated_entities). Deterministic:
## a region comes out the same whichever regions were made before it, and
## whether it was made at once here or a little each frame (`start_region`).
func build_region(r: Vector2i, threaded: bool) -> Array:
	if _job.has("r"):
		return []   # finish the region in progress first (VoxelWorld does)
	if _built.has(r) or not region_in_map(r):
		return []
	_begin(r)
	if threaded and _col_todo.size() > 1:
		var gid := WorkerThreadPool.add_group_task(_column_data, _col_todo.size(), WorkerThreads.count(), true, "worldgen")
		WorkerThreadPool.wait_for_group_task_completion(gid)
	else:
		for i in _col_todo.size():
			_column_data(i)
	_columns_done()
	_place_some(-1)
	return _finish_job()


## Start making region r in the background (faster region building, asked
## for by Block): its column data is worked out on worker threads while the
## game runs, then `step_job` places its entities a few columns a frame.
## One region at a time; false when one is already being made, r is made or
## outside the map.
func start_region(r: Vector2i) -> bool:
	if _job.has("r") or _built.has(r) or not region_in_map(r):
		return false
	_begin(r)
	if _col_todo.size() > 0:
		_job["gid"] = WorkerThreadPool.add_group_task(_column_data, _col_todo.size(), WorkerThreads.count(), true, "worldgen")
	else:
		_columns_done()
	return true


## The region being made in the background, or null.
func job_region() -> Variant:
	return _job.get("r")


## True while region r is being made in the background.
func is_building(r: Vector2i) -> bool:
	return _job.has("r") and _job["r"] == r


## Work on the region in progress for about `budget_ms` of this frame.
## Returns its entities once it is finished (as build_region does), else
## null. `budget_ms` < 0 finishes it now, waiting for its workers.
func step_job(budget_ms: float) -> Variant:
	if not _job.has("r"):
		return null
	if _job.has("gid"):
		var gid: int = _job["gid"]
		if budget_ms >= 0.0 and not WorkerThreadPool.is_group_task_completed(gid):
			return null
		WorkerThreadPool.wait_for_group_task_completion(gid)
		_job.erase("gid")
		_columns_done()
		if budget_ms >= 0.0:
			return null   # assembling took this frame's share
	if not _place_some(budget_ms):
		return null
	return _finish_job()


## Lay out the network around r and list the chunk columns to work out
## (main thread). The column workers read only what this made.
func _begin(r: Vector2i) -> void:
	_built[r] = true
	_job = {"r": r, "t0": Time.get_ticks_usec(), "k": 0, "by_col": {}, "order": [], "trees": []}
	var per := REGION / VoxelDefs.CHUNK
	var c0 := r * per
	# The water network and outcrops of every region whose columns are made
	# here or read by them (workers read the caches only).
	_ensure_nets(r, 2)
	_col_todo.clear()
	for cz in range(c0.y - 1, c0.y + per + 1):
		for cx in range(c0.x - 1, c0.x + per + 1):
			var cc := Vector2i(cx, cz)
			if not world.in_map_column(cx, cz) or world.columns.has(cc):
				continue
			_col_todo.append(cc)
	_columns.clear()
	for i in _col_todo.size():
		_columns.append({})
	var order: Array = _job["order"]
	for cz in range(c0.y, c0.y + per):
		for cx in range(c0.x, c0.x + per):
			if world.in_map_column(cx, cz):
				order.append(Vector2i(cx, cz))


## The column data is in: hand it to the world and place the boulders.
func _columns_done() -> void:
	# A background fill (VoxelWorld.prefill_start) may still be reading the
	# world's columns and erratics, which this writes: let it finish first.
	world.prefill_poll(true)
	_assemble(range(_col_todo.size()))
	_col_todo.clear()
	_columns.clear()
	var t1 := Time.get_ticks_usec()
	_stats["terrain_ms"] = float(_stats.get("terrain_ms", 0.0)) + (t1 - int(_job["t0"])) / 1000.0
	_job["t1"] = t1
	# Karst caves (world generation phase 3): carved into the region's
	# column data before anything is placed on it.
	var segs := Caves.carve_region(self, _job["r"])
	cave_passages[_job["r"]] = segs
	_stats["cave_passages"] = int(_stats.get("cave_passages", 0)) + segs.size() / Caves.STRIDE
	_stats["caves_ms"] = float(_stats.get("caves_ms", 0.0)) + (Time.get_ticks_usec() - t1) / 1000.0
	_place_erratics(_job["r"])


## Place the generated entities of the next chunk columns, for about
## `budget_ms` (all of them when < 0). True when every column is done.
## Each column's from the seed and the column data around it alone, with ids
## from the column (GeneratedEntities.id_for). Erratics are left out while
## placing (they belong to their own region, which may not be made yet) and
## anything that would stand in one is dropped afterwards.
func _place_some(budget_ms: float) -> bool:
	var order: Array = _job["order"]
	var by_col: Dictionary = _job["by_col"]
	var trees: Array = _job["trees"]
	var k: int = _job["k"]
	var t0 := Time.get_ticks_usec()
	var n := _place_noises
	_ignore_erratics = true
	while k < order.size():
		var cc: Vector2i = order[k]
		var list: Array = []
		for e in entities_for_column(cc, n):
			if not _in_erratic(e["pos"]):
				list.append(e)
		by_col[cc] = list
		for e in list:
			if e["type"] == "tree":
				trees.append(e)
		k += 1
		if budget_ms >= 0.0 and (Time.get_ticks_usec() - t0) / 1000.0 >= budget_ms:
			break
	_ignore_erratics = false
	_job["k"] = k
	_job["feat_us"] = int(_job.get("feat_us", 0)) + (Time.get_ticks_usec() - t0)
	return k >= order.size()


## Camps, ids and the region's entity list, last.
func _finish_job() -> Array:
	var r: Vector2i = _job["r"]
	var order: Array = _job["order"]
	var by_col: Dictionary = _job["by_col"]
	var t2 := Time.get_ticks_usec()
	# Abandoned camps (Block's progression aids): found per region, each
	# camp's entities going to its column, last.
	for e in Camps.place_region(self, r, _job["trees"]):
		var p: Vector3 = e["pos"]
		var cc := Vector2i(floori(p.x) >> 4, floori(p.z) >> 4)
		if by_col.has(cc):
			(by_col[cc] as Array).append(e)
	var out: Array = []
	for cc in order:
		var list: Array = by_col[cc]
		for k in list.size():
			(list[k] as Dictionary)["id"] = GeneratedEntities.id_for(cc, k)
		out.append_array(list)
	world.generated_entities.append_array(out)
	_stats["features_ms"] = float(_stats.get("features_ms", 0.0)) + (int(_job.get("feat_us", 0)) + Time.get_ticks_usec() - t2) / 1000.0
	_job = {}
	return out


## True when an erratic boulder stands in the column under p.
func _in_erratic(p: Vector3) -> bool:
	var e = world.erratics.get(Vector2i(floori(p.x), floori(p.z)))
	return e != null and p.y >= float((e as Vector2i).x) - 0.01


func _update_stats() -> void:
	world.gen_stats = {"terrain_ms": _stats.get("terrain_ms", 0.0), "features_ms": _stats.get("features_ms", 0.0),
		"entities": world.generated_entities.size(), "streams": _streams.size(), "ponds": _ponds.size(),
		"springs": world.springs.size(), "fords": _fords.size(), "ford_z": Array(_fords),
		"ford_x": _ford_centres(), "regions": regions_across(), "built_regions": _built.size(),
		"outcrops": _outcrops.size()}


## The river's centre x at each ford (for tests and debugging).
func _ford_centres() -> Array:
	var river: FastNoiseLite = _noises()["river"]
	var out: Array = []
	for k in _fords.size():
		out.append(int(round(river_center(_fords[k], seed, river, _ford_rx[k]))))
	return out


## The water network (rivers, streams, spring pools, ponds, fords) and the
## limestone outcrops are laid out region by region, each from the seed and
## its region alone (world generation phase 2, step 3: regions on demand),
## and cached: `_streams_of`, `_fords_of`, `_outcrops_of`, `_ponds_of`. A
## region's pieces only ever look at its neighbours' streams and outcrops,
## so a region comes out the same whichever regions were laid out first.
## Worker threads read the caches only after `_ensure_nets` filled them.
func _reset_network() -> void:
	var wc := GameData.survival_cfg("water")
	_river_mps = float(wc.get("river_mps", 0.9))
	_stream_mps = float(wc.get("stream_mps", 0.6))
	_net_streams.clear()
	_net_fords.clear()
	_net_outcrops.clear()
	_net_ponds.clear()
	_basins.clear()
	_net_chan.clear()
	_net_bford.clear()
	_streams.clear()
	_ponds.clear()
	_fords = PackedInt32Array()
	_ford_rx = PackedInt32Array()
	_outcrops = PackedVector2Array()
	world.springs = PackedVector3Array()
	world.falls = {}
	world.fall_spots = PackedVector3Array()
	world.outcrops = PackedVector2Array()
	_net_n = {}


func _region_ok(r: Vector2i) -> bool:
	return region_in_map(r)


## Lay out the network of every region within `reach` of r (main thread),
## so workers can read it.
func _ensure_nets(r: Vector2i, reach: int) -> void:
	_streams_of(r)
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			_chans_of(r + Vector2i(dx, dz))
			_ponds_of(r + Vector2i(dx, dz))
			_fords_of(r + Vector2i(dx, dz))


## Streams run from a spring near their region's edge to its river. Their
## level is set from the river upward: it rises a block at most every
## STREAM_RISE blocks, and only while the ground beside it is at least 2
## blocks higher, so water always runs downhill and rarely needs a raised
## bank. `levels` is indexed by x - `lo` (the region's west edge).
func _streams_of(r: Vector2i) -> Array:
	if _net_streams.has(r):
		return _net_streams[r]
	var out: Array = []
	_net_streams[r] = out
	if not _region_ok(r):
		return out
	var n := _net_noises()
	var large: FastNoiseLite = n["large"]
	var detail: FastNoiseLite = n["detail"]
	var hills: FastNoiseLite = n["hills"]
	var ridge: FastNoiseLite = n["ridge"]
	var river: FastNoiseLite = n["river"]
	var stream: FastNoiseLite = n["stream"]
	var w := world.size_blocks.x
	var d := world.size_blocks.z
	for sp in _stream_specs(r, d):
		var side: int = sp[0]
		var z0: float = sp[1]
		var phase: float = sp[2]
		var rx: int = sp[3]
		var lo := rx * REGION
		var hi := mini(lo + REGION, w) - 1
		var levels := PackedInt32Array()
		levels.resize(REGION)
		levels.fill(-1)
		# The stream rises from a spring a little way in from its region's
		# edge (world generation phase 1 details, asked for by Block).
		var inset := 24 + int(hash3(int(z0), 90, 0, seed) * 32.0)
		var x_src := lo + inset if side < 0 else hi - inset
		# Walk from the spring toward the river to find the junction.
		var x := x_src
		var x_end := x
		while x >= lo and x <= hi:
			var zc := stream_z(x, z0, phase, stream)
			var rc := river_center(zc, seed, river, rx)
			if (side < 0 and x >= rc) or (side > 0 and x <= rc):
				break
			x_end = x
			x -= side
		# Levels from the junction back up to the source.
		var lev := river_level(clampi(floori(stream_z(x_end, z0, phase, stream)), world.min_blocks.z, d - 1))
		var run_len := 0
		x = x_end
		while (side < 0 and x >= x_src) or (side > 0 and x <= x_src):
			var zc := stream_z(x, z0, phase, stream)
			run_len += 1
			if run_len >= STREAM_RISE and natural_height(x, zc, large, detail, hills, ridge, Basins.tilt_at(x, zc, seed)) - 3.0 > lev:
				lev += 1
				run_len = 0
			levels[x - lo] = lev
			x += side
		var x0 := mini(x_end, x_src)
		var x1 := maxi(x_end, x_src)
		var st := {"side": side, "z0": z0, "phase": phase, "rx": rx, "lo": lo, "x0": x0, "x1": x1, "levels": levels,
			"junction_z": stream_z(x_end, z0, phase, stream),
			"spring": Vector3(x_src + 0.5, float(levels[x_src - lo]), stream_z(x_src, z0, phase, stream))}
		out.append(st)
		_streams.append(st)
		world.springs.append(Vector3(x_src + 0.5, float(levels[x_src - lo]) + 1.0, st["spring"].z))
	return out


## Fords: shallow, wide crossings with gravel bars, away from the river's
## steps and from stream mouths; FORD_Z.size() in each region's river.
func _fords_of(r: Vector2i) -> PackedInt32Array:
	if _net_fords.has(r):
		return _net_fords[r]
	var out := PackedInt32Array()
	_net_fords[r] = out
	if not _region_ok(r) or not in_first_map(r):
		return out
	var d := world.size_blocks.z
	for k in FORD_Z.size():
		var fz: int = r.y * REGION + FORD_Z[k] + int(hash3(k, 91, r.x * 101 + r.y, seed) * 24.0) - 12
		if fz > world.min_blocks.z + 8 and fz < d - 8 and river_level(fz - 9) == river_level(fz + 8) and not _junction_near(r.x, fz):
			out.append(fz)
			_fords.append(fz)
			_ford_rx.append(r.x)
	_net_fords[r] = out
	return out


## Ponds sit in hollows away from running water, at the ground's level
## there; a region's spring pools come first.
func _ponds_of(r: Vector2i) -> Array[Vector4]:
	if _net_ponds.has(r):
		return _net_ponds[r]
	var out: Array[Vector4] = []
	_net_ponds[r] = out
	if not _region_ok(r):
		return out
	var n := _net_noises()
	var large: FastNoiseLite = n["large"]
	var detail: FastNoiseLite = n["detail"]
	var hills: FastNoiseLite = n["hills"]
	var ridge: FastNoiseLite = n["ridge"]
	var river: FastNoiseLite = n["river"]
	var stream: FastNoiseLite = n["stream"]
	var outcrop: FastNoiseLite = n["outcrop"]
	var springs: Array[Vector2] = []
	for st in _streams_of(r):
		var sp: Vector3 = st["spring"]
		out.append(Vector4(sp.x, sp.z, SPRING_RADIUS, sp.y))
		springs.append(Vector2(sp.x, sp.z))
	# Drainage basins: the spring pools of their rivers and streams, and lakes.
	var rr := Rect2(r.x * REGION, r.y * REGION, REGION, REGION)
	for ch in _chans_of(r):
		var p0: Vector2 = (ch["pts"] as PackedVector2Array)[0]
		if rr.has_point(p0) and not ch.has("outflow"):   # an outflow starts in its lake
			out.append(Vector4(p0.x, p0.y, SPRING_RADIUS, float((ch["lev"] as PackedInt32Array)[0])))
			springs.append(p0)
	for b in _basins_near(r):
		var lk: Vector4 = _basin(b)["lake"]
		if rr.has_point(Vector2(lk.x, lk.y)):
			out.append(lk)
			springs.append(Vector2(lk.x, lk.y))
	var near_oc := _outcrops_near(r)
	var per := REGION / POND_CELL
	var gz1 := mini((r.y + 1) * per, floori(float(world.size_blocks.z) / POND_CELL))
	var gx1 := mini((r.x + 1) * per, floori(float(world.size_blocks.x) / POND_CELL))
	for gz in range(maxi(r.y * per, floori(float(world.min_blocks.z) / POND_CELL)), gz1):
		for gx in range(maxi(r.x * per, floori(float(world.min_blocks.x) / POND_CELL)), gx1):
			for k in 2:
				if hash3(gx, 80 + k, gz, seed) > 0.55:
					continue
				var px := gx * POND_CELL + 20 + int(hash3(gx, 82 + k, gz, seed) * (POND_CELL - 40))
				var pz := gz * POND_CELL + 20 + int(hash3(gx, 84 + k, gz, seed) * (POND_CELL - 40))
				var rad := 5.0 + hash3(gx, 86 + k, gz, seed) * 6.0
				if hill_mask(px, pz, hills) > 0.35 or outcrop_r(px, pz, outcrop, near_oc) < 1.6:
					continue
				if _channel_dist(px, pz, river, stream) < rad + 24.0:
					continue
				var clash := false
				for sp in springs:
					if sp.distance_to(Vector2(px, pz)) < rad + 20.0:
						clash = true
				if _lake_dist(px, pz) < rad + 24.0:
					clash = true
				for p in out:
					if Vector2(p.x, p.y).distance_to(Vector2(px, pz)) < p.z + rad + 12.0:
						clash = true
				if clash:
					continue
				var lev := int(floor(natural_height(px, pz, large, detail, hills, ridge, Basins.tilt_at(px, pz, seed)))) - 1
				out.append(Vector4(px, pz, rad, lev))
				_ponds.append(Vector4(px, pz, rad, lev))
	return out


## True if a stream joins region column rx's river within a ford's reach of z
## (a ford stays knee-deep only away from a stream mouth).
func _junction_near(rx: int, z: int) -> bool:
	var rz := floori(float(z) / REGION)
	for dz in range(-1, 2):
		for st in _streams_of(Vector2i(rx, rz + dz)):
			if absf(float(st["junction_z"]) - z) < FORD_HALF + VALLEY_HALF_WIDTH:
				return true
	return false


## True for the four regions of the first 1024 m map, which keep the strip
## layout (a river per region column, STREAMS-style streams, FORD_Z fords).
static func in_first_map(r: Vector2i) -> bool:
	return r.x >= 0 and r.y >= 0 and r.x * REGION < Basins.FIRST and r.y * REGION < Basins.FIRST


## Drainage basin b, laid out once (main thread); its springs in the map go
## to world.springs.
func _basin(b: Vector2i) -> Dictionary:
	if _basins.has(b):
		return _basins[b]
	var bas := Basins.layout(self, b)
	_basins[b] = bas
	for ch in bas["chans"]:
		_note_falls(ch)
		if ch.has("outflow"):
			continue   # starts in its lake, not at a spring
		var p0: Vector2 = (ch["pts"] as PackedVector2Array)[0]
		if world.in_map_xz(floori(p0.x), floori(p0.y)):
			world.springs.append(Vector3(p0.x + 0.5, float((ch["lev"] as PackedInt32Array)[0]) + 1.0, p0.y))
			_streams.append(ch)
	return bas


## Channel ch's waterfalls into world.falls: the block columns across the
## channel where the water drops, with their drop (Vector3(1, drop in
## metres, -1: the river's own water), read like a dam's spill.
func _note_falls(ch: Dictionary) -> void:
	var pts: PackedVector2Array = ch["pts"]
	var hw: float = ch["hw"]
	for f in ch.get("falls", []):
		var i: int = f[0]
		var a := pts[i]
		var b := pts[i + 1]
		var mid := (a + b) * 0.5
		var dir := (b - a).normalized()
		var across := Vector2(-dir.y, dir.x)
		world.fall_spots.append(Vector3(mid.x, float(f[1]), mid.y))
		var k := -hw
		while k <= hw:
			for along in [-1.0, 0.0, 1.0]:
				var p: Vector2 = mid + across * k + dir * along
				world.falls[Vector2i(floori(p.x), floori(p.y))] = Vector3(1.0, float(f[1]), -1.0)
			k += 0.5


## The basins whose channels can reach region r.
func _basins_near(r: Vector2i) -> Array:
	var c := Basins.cell_of(r.x * REGION + REGION * 0.5, r.y * REGION + REGION * 0.5)
	var out: Array = []
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			out.append(c + Vector2i(dx, dz))
	return out


## The basin channels (rivers, streams) reaching region r, rivers first
## (main thread; workers read the cache after _ensure_nets).
func _chans_of(r: Vector2i) -> Array:
	if _net_chan.has(r):
		return _net_chan[r]
	var rr := Rect2(r.x * REGION, r.y * REGION, REGION, REGION).grow(8.0)
	var rivers: Array = []
	var streams: Array = []
	var fords: Array = []
	for b in _basins_near(r):
		var bas := _basin(b)
		for ch in bas["chans"]:
			if (ch["rect"] as Rect2).intersects(rr):
				if int(ch["kind"]) == Basins.RIVER:
					rivers.append(ch)
				else:
					streams.append(ch)
		for f in bas["fords"]:
			if Rect2(r.x * REGION, r.y * REGION, REGION, REGION).has_point(f["pos"]):
				fords.append(f)
	rivers.append_array(streams)
	_net_chan[r] = rivers
	_net_bford[r] = fords
	return rivers


## The basin fords in region r.
func _bfords_of(r: Vector2i) -> Array:
	_chans_of(r)
	return _net_bford[r]


## Distance from (x, z) to the nearest lake's edge.
func _lake_dist(x: float, z: float) -> float:
	var best := INF
	for b in _basins_near(Vector2i(floori(x / REGION), floori(z / REGION))):
		var lk: Vector4 = _basin(b)["lake"]
		best = minf(best, Vector2(x, z).distance_to(Vector2(lk.x, lk.y)) - lk.z * (1.0 + LAKE_LOBE))
	return best


## The streams to lay out in region r: [side, z0, phase, region column].
## Region (0, 0) keeps STREAMS; every other region gets as many, one in
## each third of its north-south span, rising on a side picked from the seed.
func _stream_specs(r: Vector2i, d: int) -> Array:
	var out: Array = []
	if not in_first_map(r):
		return out   # drainage basins lay out the rest (Basins)
	if r == Vector2i.ZERO:
		for st in STREAMS:
			out.append([int(st[0]), float(st[1]), float(st[2]), 0])
		return out
	for k in STREAMS.size():
		var h := r.x * 131 + r.y * 17 + k
		var side := -1 if hash3(h, 92, 0, seed) < 0.5 else 1
		var z0 := r.y * REGION + 40.0 + k * 150.0 + hash3(h, 93, 0, seed) * 100.0
		if z0 > d - 24:
			continue
		out.append([side, z0, hash3(h, 94, 0, seed) * TAU, r.x])
	return out


## Outcrop centres: region (0, 0) keeps OUTCROPS; every other region gets
## OUTCROPS_PER_REGION, kept clear of its river and streams and of each other.
func _outcrops_of(r: Vector2i) -> PackedVector2Array:
	if _net_outcrops.has(r):
		return _net_outcrops[r]
	var out := PackedVector2Array()
	_net_outcrops[r] = out
	if not _region_ok(r):
		return out
	if r == Vector2i.ZERO:
		out = PackedVector2Array(OUTCROPS)
	else:
		var n := _net_noises()
		var river: FastNoiseLite = n["river"]
		var w := world.size_blocks.x
		var d := world.size_blocks.z
		for k in OUTCROPS_PER_REGION:
			for attempt in 8:
				var h := (r.x * 131 + r.y * 17) * 16 + k * 8 + attempt
				var c := Vector2(r.x * REGION + 40.0 + hash3(h, 95, 0, seed) * (REGION - 80.0),
					r.y * REGION + 40.0 + hash3(h, 96, 0, seed) * (REGION - 80.0))
				if c.x > w - 40 or c.y > d - 40:
					continue
				if _channel_dist(c.x, c.y, river, n["stream"]) < OUTCROP_RADIUS + 30.0:
					continue
				var clash := false
				for o in out:
					if o.distance_to(c) < OUTCROP_RADIUS * 4.0:
						clash = true
				if not clash:
					out.append(c)
					break
	_net_outcrops[r] = out
	_outcrops.append_array(out)
	world.outcrops.append_array(out)
	return out


## The outcrops of region r and the eight around it.
func _outcrops_near(r: Vector2i) -> PackedVector2Array:
	var out := PackedVector2Array()
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			out.append_array(_outcrops_of(r + Vector2i(dx, dz)))
	return out


## The outcrops around block column (x, z) (its region and the eight around).
func _outcrops_at(x: float, z: float) -> PackedVector2Array:
	return _outcrops_near(Vector2i(floori(x / REGION), floori(z / REGION)))


## The streams of region r and the eight around it.
func _streams_near(r: Vector2i) -> Array:
	var out: Array = []
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			out.append_array(_streams_of(r + Vector2i(dx, dz)))
	return out


## The ponds and spring pools of region r and the eight around it.
func _ponds_near(r: Vector2i) -> Array[Vector4]:
	var out: Array[Vector4] = []
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			out.append_array(_ponds_of(r + Vector2i(dx, dz)))
	return out


## The streams whose region is r's or above or below it (a chunk column's
## stream banks); r is a chunk column's rect.
func _streams_col(r: Rect2i) -> Array:
	var reg := Vector2i(floori(float(r.position.x) / REGION), floori(float(r.position.y) / REGION))
	var out: Array = []
	for dz in range(-1, 2):
		out.append_array(_streams_of(reg + Vector2i(0, dz)))
	return out


## The ford z's of the river through chunk column rect r (its region and
## the regions above and below).
func _fords_col(r: Rect2i) -> PackedInt32Array:
	var reg := Vector2i(floori(float(r.position.x) / REGION), floori(float(r.position.y) / REGION))
	var out := PackedInt32Array()
	for dz in range(-1, 2):
		out.append_array(_fords_of(reg + Vector2i(0, dz)))
	return out


func _net_noises() -> Dictionary:
	if _net_n.is_empty():
		_net_n = _noises()
	return _net_n


## Distance from (x, z) to the nearest river or stream centre line.
func _channel_dist(x: float, z: float, river: FastNoiseLite, stream: FastNoiseLite) -> float:
	var rx := region_of(x)
	var rz := floori(z / REGION)
	var best := INF
	# The first map's strip rivers (Basins: the rest are basin channels).
	if z >= 0.0 and z < Basins.FIRST:
		for k in [rx, rx + (1 if fposmod(x, REGION) >= REGION * 0.5 else -1)]:
			if k >= 0 and k * REGION < Basins.FIRST and k * REGION >= world.min_blocks.x and k * REGION < world.size_blocks.x:
				best = minf(best, absf(x - river_center(z, seed, river, k)))
	var p := Vector2(x, z)
	for ch in _chans_of(Vector2i(rx, rz)):
		if (ch["rect"] as Rect2).grow(40.0).has_point(p):
			best = minf(best, Basins.dist_to(ch, p))
	for dz in range(-1, 2):
		for s in _streams_of(Vector2i(rx, rz + dz)):
			if x >= int(s["x0"]) and x <= int(s["x1"]):
				best = minf(best, absf(z - stream_z(x, s["z0"], s["phase"], stream)))
	return best


## Hand each worker's column data to the world (copies: packed arrays in a
## Dictionary are shared by reference).
func _assemble(indices: Array) -> void:
	for i in indices:
		var col: Dictionary = _columns[i]
		var hs: PackedInt32Array = col["heights"]
		var wd: PackedFloat32Array = col["water_dist"]
		var fl: PackedVector2Array = col["water_flow"]
		var gr: PackedByteArray = col["grounds"]
		var tp: PackedInt32Array = col["tops"]
		var hv: PackedByteArray = col["halves"]
		world.set_column(_col_todo[i],
			hs.duplicate(), wd.duplicate(), fl.duplicate(), gr.duplicate(), tp.duplicate(), hv.duplicate())
		col.clear()


## Worker: the generator's data for chunk column i (index cx + cz * size_x):
## surface heights, water distance, current, soil and water surface per
## column. The blocks come later, from this data (`fill_column`).
func _column_data(i: int) -> void:
	var n := _noises()
	var cx := _col_todo[i].x
	var cz := _col_todo[i].y
	var tops := PackedInt32Array()
	tops.resize(256)
	# Quarter-block terrain: the half-height state of each column's top block
	# (0 when the top is a whole block).
	var halves := PackedByteArray()
	halves.resize(256)
	var half_of: PackedInt32Array = _half_variant
	var bed_half_of: PackedInt32Array = _bed_half_variant
	var heights := PackedInt32Array()
	heights.resize(256)
	var wdists := PackedFloat32Array()
	wdists.resize(256)
	var flows := PackedVector2Array()
	flows.resize(256)
	# Soil per column (Block, Q54): the generated top soil block (0 = bare
	# rock), its depth in blocks, and how far into the hills (0-255).
	var grounds := PackedByteArray()
	grounds.resize(256 * 3)
	var river_mps := _river_mps
	var stream_mps := _stream_mps
	var large: FastNoiseLite = n["large"]
	var detail: FastNoiseLite = n["detail"]
	var clayn: FastNoiseLite = n["clay"]
	var bedn: FastNoiseLite = n["bed"]
	var streamn: FastNoiseLite = n["stream"]
	var outn: FastNoiseLite = n["outcrop"]
	var hillsn: FastNoiseLite = n["hills"]
	var ridgen: FastNoiseLite = n["ridge"]
	var rivern: FastNoiseLite = n["river"]
	var sd := seed
	# Thread-local packed copies of the water network (see ChunkMesher's rule).
	# A chunk column never straddles a region edge, so one river serves it.
	var rx := region_of(cx * 16)
	var reg := Vector2i(rx, floori(cz * 16.0 / REGION))
	# The network of the regions around, read from the caches build_region
	# filled first (_ensure_nets); thread-local packed copies.
	var near_streams: Array = []
	var near_ponds: Array = []
	var near_oc := PackedVector2Array()
	var fords := PackedInt32Array()
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var nr := reg + Vector2i(dx, dz)
			near_streams.append_array(_net_streams.get(nr, []))
			near_ponds.append_array(_net_ponds.get(nr, []))
			near_oc.append_array(_net_outcrops.get(nr, PackedVector2Array()))
			if dx == 0:
				fords.append_array(_net_fords.get(nr, PackedInt32Array()))
	var ns := near_streams.size()
	var s_x0 := PackedInt32Array()
	var s_x1 := PackedInt32Array()
	var s_lo := PackedInt32Array()
	var s_z0 := PackedFloat32Array()
	var s_ph := PackedFloat32Array()
	var s_side := PackedInt32Array()
	var s_lv: Array[PackedInt32Array] = []
	for s in near_streams:
		s_x0.append(int(s["x0"]))
		s_x1.append(int(s["x1"]))
		s_lo.append(int(s["lo"]))
		s_z0.append(float(s["z0"]))
		s_ph.append(float(s["phase"]))
		s_side.append(int(s["side"]))
		var lv: PackedInt32Array = s["levels"]
		s_lv.append(lv)
	# Only ponds near enough to shape this column or to be its nearest water
	# within placement range (CULL_M) are looked at; further ones can't
	# change anything placement reads.
	var centre := Vector2(cx * 16 + 8, cz * 16 + 8)
	var ponds := PackedVector4Array()
	for p in near_ponds:
		if centre.distance_to(Vector2(p.x, p.y)) < p.z * (2.0 + 2.0 * LAKE_LOBE) + CULL_M:
			ponds.append(p)
	var outcrops := PackedVector2Array()
	for o in near_oc:
		if centre.distance_to(o) < OUTCROP_RADIUS * 1.6 + 24.0:
			outcrops.append(o)
	# Drainage basins (Block, question 161): the land's tilt, and the basin
	# channels and fords near this chunk column as packed copies. The first
	# map keeps its strip river and streams and no basin channel reaches it.
	var crect := Rect2(cx * 16, cz * 16, 16, 16)
	var cones := Basins.cones_for(crect, sd)
	var strip := in_first_map(reg)
	var c_seg0 := PackedInt32Array()   # per channel: its first segment in the seg arrays
	var c_hw := PackedFloat32Array()
	var c_valley := PackedFloat32Array()
	var c_deep := PackedFloat32Array()
	var c_kind := PackedInt32Array()
	var seg_a := PackedVector2Array()
	var seg_b := PackedVector2Array()
	var seg_la := PackedInt32Array()
	var seg_lb := PackedInt32Array()
	var bf_pos := PackedVector2Array()
	var bf_dir := PackedVector2Array()
	var bf_hw := PackedFloat32Array()
	if not strip:
		for ch in _net_chan.get(reg, []):
			var reach: float = float(ch["valley"]) + 1.0
			var cr := crect.grow(reach)
			if not (ch["rect"] as Rect2).intersects(cr):
				continue
			var pts: PackedVector2Array = ch["pts"]
			var lev: PackedInt32Array = ch["lev"]
			var first := seg_a.size()
			for pi in pts.size() - 1:
				var a := pts[pi]
				var b := pts[pi + 1]
				if minf(a.x, b.x) > cr.end.x or maxf(a.x, b.x) < cr.position.x or minf(a.y, b.y) > cr.end.y or maxf(a.y, b.y) < cr.position.y:
					continue
				seg_a.append(a)
				seg_b.append(b)
				seg_la.append(lev[pi])
				seg_lb.append(lev[pi + 1])
			if seg_a.size() == first:
				continue
			c_seg0.append(first)
			c_hw.append(float(ch["hw"]))
			c_valley.append(float(ch["valley"]))
			c_deep.append(float(ch["deep"]))
			c_kind.append(int(ch["kind"]))
		for f in _net_bford.get(reg, []):
			if crect.grow(FORD_HALF + 12.0).has_point(f["pos"]):
				bf_pos.append(f["pos"])
				bf_dir.append(f["dir"])
				bf_hw.append(float(f["hw"]))
	var nch := c_seg0.size()
	c_seg0.append(seg_a.size())
	for lz in 16:
		var z := cz * 16 + lz
		var rc := river_center(z, sd, rivern, rx)
		var rl := river_level(z)
		# The river runs south (+z) along its own bends.
		var rdir := Vector2(river_center(z + 1, sd, rivern, rx) - river_center(z - 1, sd, rivern, rx), 2.0).normalized()
		var at_ford := false
		for fz in fords:
			if absf(float(z - fz)) <= FORD_HALF:
				at_ford = true
		for lx in 16:
			var x := cx * 16 + lx
			var fh := natural_height(x, z, large, detail, hillsn, ridgen, Basins.tilt_from(cones, x, z))
			var hm := hill_mask(x, z, hillsn)
			var surface := VoxelDefs.GRASS
			var sub := VoxelDefs.DIRT
			var soil := 3 + int(detail.get_noise_2d(x + 500, z) * 1.5)
			if hm > 0.5:
				# Thin, stony soil on the hills; bare rock on the high ridges.
				soil = maxi(1, soil - 1)
				if hm > 0.85 and ridgen.get_noise_2d(x, z) * ridgen.get_noise_2d(x, z) < 0.004:
					soil = 0
			# Limestone outcrops (bare rock in the middle, thin soil at the rim).
			var r := outcrop_r(x, z, outn, outcrops)
			if r < 1.0:
				fh += (1.0 - r) * (1.0 - r) * 14.0
				if r < 0.8:
					soil = 0
				else:
					soil = 1
			# Valleys: each river reach, stream and pond pulls the ground down
			# to just above its own water level and keeps it from dipping below.
			var wd := 1e9
			var ch_level := -1
			var ch_depth := 1.0   # water depth in metres, rounded to 0.5 m below
			var ch_kind := 0   # 1 river, 2 stream, 3 pond
			var flow := Vector2.ZERO
			var dr := absf(float(x) - rc) if strip else INF
			if dr < RIVER_VALLEY:
				var t := smoothstep(RIVER_HALF_WIDTH, RIVER_VALLEY, dr)
				fh = maxf(lerpf(rl + 1.0, fh, t), rl + 1.0)
			wd = dr - RIVER_HALF_WIDTH + STREAM_HALF_WIDTH
			if dr < RIVER_HALF_WIDTH:
				ch_kind = 1
				ch_level = rl
				# Deepening smoothly toward the middle, in half-metre steps (Block, question 192).
				ch_depth = lerpf(3.0, 1.0, smoothstep(0.3, 0.85, dr / RIVER_HALF_WIDTH))
				if at_ford:
					ch_depth = 1.0   # knee to waist deep all the way across
				# Fastest mid-channel, slower toward the banks.
				var e := dr / RIVER_HALF_WIDTH
				flow = rdir * river_mps * (1.0 - 0.6 * e * e)
			for si in ns:
				if x < s_x0[si] or x > s_x1[si]:
					continue
				var sl: int = s_lv[si][x - s_lo[si]]
				var ds := absf(float(z) - stream_z(x, s_z0[si], s_ph[si], streamn))
				if ds < VALLEY_HALF_WIDTH:
					var t := smoothstep(STREAM_HALF_WIDTH, VALLEY_HALF_WIDTH, ds)
					fh = maxf(lerpf(sl + 1.0, fh, t), sl + 1.0)
				wd = minf(wd, ds)
				if ds < STREAM_HALF_WIDTH and ch_kind == 0:
					ch_kind = 2
					ch_level = sl
					ch_depth = lerpf(2.0, 1.0, smoothstep(0.7, 1.9, ds))
					# Streams run from their source edge toward the river (-side in x).
					var sdz := stream_z(x + 1, s_z0[si], s_ph[si], streamn) - stream_z(x - 1, s_z0[si], s_ph[si], streamn)
					var e := ds / STREAM_HALF_WIDTH
					flow = Vector2(2.0, sdz).normalized() * (-1.0 if s_side[si] > 0 else 1.0) * stream_mps * (1.0 - 0.6 * e * e)
			# Basin channels: each pulls the ground down to its nearest
			# point's level like the strip river and streams; rivers first.
			var bbar := false
			var bford := false
			var bford_lev := -1
			var pc := Vector2(x + 0.5, z + 0.5)
			var curtain := -1   # a waterfall's sheet: water up to the fall's top just below its lip
			for ci in nch:
				var best := INF
				var bl := 0
				var bdir := Vector2.ZERO
				var bcurt := -1
				for si in range(c_seg0[ci], c_seg0[ci + 1]):
					var a := seg_a[si]
					var ab := seg_b[si] - a
					var t := clampf((pc - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
					var dd := pc.distance_to(a + ab * t)
					if dd < best:
						best = dd
						bl = seg_la[si] if t < 0.5 else seg_lb[si]
						bdir = ab
						# Just below a waterfall's lip (Basins "falls"), the water
						# stands to the top of the fall, a sheet over the drop.
						bcurt = seg_la[si] if seg_la[si] - seg_lb[si] >= 3 and t >= 0.5 and (t - 0.5) * ab.length() <= 1.0 else -1
				var hw := c_hw[ci]
				var vw := c_valley[ci]
				if best < vw:
					var t := smoothstep(hw, vw, best)
					fh = maxf(lerpf(bl + 1.0, fh, t), bl + 1.0)
				wd = minf(wd, best - hw + STREAM_HALF_WIDTH)
				var ford_here := false
				if c_kind[ci] == 1:
					for fi in bf_pos.size():
						var rel := pc - bf_pos[fi]
						var fd := bf_dir[fi]
						if absf(rel.dot(fd)) <= FORD_HALF and absf(rel.dot(Vector2(-fd.y, fd.x))) < bf_hw[fi] + BAR_WIDTH:
							ford_here = true
					if ford_here and best >= hw and best < hw + BAR_WIDTH and ch_kind == 0:
						bbar = true
						bford_lev = bl
				if best < hw and ch_kind == 0:
					ch_kind = c_kind[ci]
					ch_level = bl
					curtain = bcurt
					var e := best / hw
					if c_kind[ci] == 1:
						ch_depth = lerpf(c_deep[ci], 1.0, smoothstep(0.3, 0.85, e))
						if ford_here:
							ch_depth = 1.0
							bford = true
						flow = bdir.normalized() * river_mps * (1.0 - 0.6 * e * e)
					else:
						ch_depth = lerpf(2.0, 1.0, smoothstep(0.7, 1.9, best))
						flow = bdir.normalized() * stream_mps * (1.0 - 0.6 * e * e)
			for p in ponds:
				var pr := pond_r(p, x, z)
				var dp := Vector2(x, z).distance_to(Vector2(p.x, p.y)) / pr
				# Distance to water counts every pond, near or far (small spring
				# pools too), so marsh and other placement read it right.
				wd = minf(wd, (dp - 1.0) * pr + STREAM_HALF_WIDTH)
				if dp > 2.0:
					continue
				var pl := int(p.w)
				var t := smoothstep(1.0, 2.0, dp)
				fh = maxf(lerpf(pl + 1.0, fh, t), pl + 1.0)
				if dp < 1.0 and ch_kind == 0:
					ch_kind = 3
					ch_level = pl
					ch_depth = lerpf(3.0, 1.0, smoothstep(0.3, 0.8, dp))
			var h := int(round(fh))
			var water_top := -1
			var bed_half := false
			var bar := at_ford and ch_kind == 0 and dr >= RIVER_HALF_WIDTH and dr < RIVER_HALF_WIDTH + BAR_WIDTH
			var bar_lev := rl
			if bbar and ch_kind == 0:
				bar = true
				bar_lev = bford_lev
			if bar:
				# A gravel bar flush with the water, a step down from the bank.
				h = bar_lev
				surface = VoxelDefs.GRAVEL
				sub = VoxelDefs.GRAVEL
				soil = 2
			if ch_kind != 0:
				# Half-metre steps on the bed too (Block, question 192): a depth
				# of k + 0.5 m ends on a half block with water in its upper half.
				var d2 := clampi(int(round(ch_depth * 2.0)), 2, 6)
				h = ch_level - (d2 >> 1)
				bed_half = (d2 & 1) == 1
				water_top = maxi(ch_level, curtain)
				if ch_kind == 3:
					surface = VoxelDefs.CLAY if clayn.get_noise_2d(x, z) > -0.1 else VoxelDefs.SAND
				elif ch_kind == 1 and (at_ford or bford):
					surface = VoxelDefs.GRAVEL
				else:
					surface = VoxelDefs.SAND if bedn.get_noise_2d(x, z) > 0.0 else VoxelDefs.GRAVEL
				sub = surface
				soil = 2
			elif bar:
				pass
			elif wd < 6.0 and clayn.get_noise_2d(x, z) > -0.25:
				surface = VoxelDefs.CLAY
				sub = VoxelDefs.CLAY
				soil = 3
			# Quarter-block terrain (Block, playtest notes): dry soil keeps its
			# height to the nearest 0.5 m, the top block a half block when the
			# ground ends halfway up it. Bare rock does too (ROCK_HALF: the rock
			# comes from Geology when the column is filled) and so do river,
			# stream and pond beds (Block, question 192); gravel bars keep 1 m.
			if ch_kind == 0 and not bar and (soil == 0 or half_of[surface] != 0):
				var s2 := int(round(fh * 2.0))
				h = (s2 + 1) >> 1
				if (s2 & 1) == 1:
					halves[lx + lz * 16] = ROCK_HALF if soil == 0 else half_of[surface]
			elif bed_half and bed_half_of[surface] != 0:
				halves[lx + lz * 16] = bed_half_of[surface]
			heights[lx + lz * 16] = h
			wdists[lx + lz * 16] = wd
			grounds[(lx + lz * 16) * 3] = surface if soil > 0 else 0
			grounds[(lx + lz * 16) * 3 + 1] = clampi(soil, 0, 255)
			grounds[(lx + lz * 16) * 3 + 2] = clampi(int(hm * 255.0), 0, 255)
			flows[lx + lz * 16] = flow
			tops[lx + lz * 16] = water_top
	(_columns[i] as Dictionary)["heights"] = heights
	(_columns[i] as Dictionary)["water_dist"] = wdists
	(_columns[i] as Dictionary)["water_flow"] = flows
	(_columns[i] as Dictionary)["grounds"] = grounds
	(_columns[i] as Dictionary)["tops"] = tops
	(_columns[i] as Dictionary)["halves"] = halves


## Fill chunk column cc's chunks with blocks from its column data
## (VoxelWorld.columns) and the erratics: bedrock, granite below the
## limestone strata (with chert), soil, water up to each column's water
## surface. Safe on a worker thread for distinct columns: it reads only the
## column data and writes only that column's chunks (VoxelWorld finishes them
## on the main thread).
func fill_column(cc: Vector2i) -> void:
	var col: Array = world.columns[cc]
	var heights: PackedInt32Array = col[0]
	var grounds: PackedByteArray = col[3]
	var tops: PackedInt32Array = col[4]
	var halves: PackedByteArray = col[5]
	var geo := Geology.noises(seed)
	var strata: FastNoiseLite = geo[0]
	var fold: FastNoiseLite = geo[1]
	var geo_ids := _geo_ids
	var half_of: PackedInt32Array = _half_variant
	var sd := seed
	var max_y := world.size_blocks.y
	var solid: PackedByteArray = _solid   # block states are written as identity-palette bytes
	var cols: Array[ChunkData] = []
	for cy in world.size_chunks.y:
		cols.append(world.chunks[Vector3i(cc.x, cy, cc.y)])
	var bufs: Array[PackedByteArray] = []
	var non_air := PackedInt32Array()
	var opaque := PackedInt32Array()
	non_air.resize(cols.size())
	opaque.resize(cols.size())
	for c in cols:
		var fresh := PackedByteArray()
		fresh.resize(VoxelDefs.CHUNK_VOLUME)
		bufs.append(fresh)
	var er: Dictionary = world.erratics
	var carves: Dictionary = (col[6] as Dictionary) if col.size() > 6 else {}
	var pools: Dictionary = (col[7] as Dictionary) if col.size() > 7 else {}
	var cave_ids := _cave_ids
	var cave_ch := _cave_ch
	for lz in 16:
		var z := cc.y * 16 + lz
		for lx in 16:
			var x := cc.x * 16 + lx
			var ci := lx + lz * 16
			var h := heights[ci]
			var cave := PackedInt32Array()
			if not carves.is_empty():
				var cs = carves.get(ci)
				if cs != null:
					cave = cs
			var soil := int(grounds[ci * 3 + 1])
			var surface := int(grounds[ci * 3])
			var sub := VoxelDefs.DIRT if surface == VoxelDefs.GRASS else surface
			var water_top := tops[ci]
			var half := int(halves[ci])
			var beds := Geology.column(x, z, sd, strata, fold)
			var top := maxi(h, water_top)
			for y in range(0, mini(top + 1, max_y)):
				var m: int
				if y == 0:
					m = VoxelDefs.BEDROCK
				elif y > h:
					m = VoxelDefs.WATER
				elif y > h - soil:
					m = (half if half != 0 else surface) if y == h else sub
				else:
					m = Geology.rock(x, y, z, sd, beds, geo_ids)
					if y == h and half == ROCK_HALF and half_of[m] != 0:
						m = half_of[m]
				if not cave.is_empty() and y <= h:
					var cm := Caves.cave_block(x, y, z, sd, cave, h, cave_ids, cave_ch)
					if cm == VoxelDefs.AIR or cm >= BlockRegistry.IDENTITY_MAX:
						if pools.is_empty() or y > int(pools.get(ci, -1)):
							continue   # formations are shapes outside the identity palette: Caves.stamp lays them
						m = VoxelDefs.WATER   # a still cave pool (question 666)
					elif cm > 0:
						m = cm
				var cy := y >> 4
				bufs[cy][ci + (y & 15) * 256] = m
				non_air[cy] += 1
				if solid[m] == 1:
					opaque[cy] += 1
			var e = er.get(Vector2i(x, z))
			if e != null:
				var span: Vector2i = e
				for y in range(span.x, mini(span.y + 1, max_y)):
					var cy := y >> 4
					var bi := ci + (y & 15) * 256
					var old: int = bufs[cy][bi]
					if old == VoxelDefs.AIR:
						non_air[cy] += 1
					if solid[old] == 1:
						opaque[cy] -= 1
					bufs[cy][bi] = VoxelDefs.GRANITE
					if solid[VoxelDefs.GRANITE] == 1:
						opaque[cy] += 1
	for k in cols.size():
		cols[k].blocks = bufs[k]
		cols[k].blocks_shared = false
		cols[k].micro = {}
		cols[k].version += 1
		cols[k].non_air = non_air[k]
		cols[k].opaque_full = opaque[k]


## The ground gen_block's block is made of: a half-height top gives its full
## block (grass_half -> grass), like VoxelWorld.ground_block.
func gen_ground(x: int, y: int, z: int) -> int:
	var b := gen_block(x, y, z)
	return _half_base[b] if b < _half_base.size() and _half_base[b] != 0 else b


## True when the generator's block at (x, y, z) is a half-height top.
func gen_is_half(x: int, y: int, z: int) -> bool:
	var b := gen_block(x, y, z)
	return b < _half_base.size() and _half_base[b] != 0


## The block the generator puts at (x, y, z), from the column data and the
## erratics, without filling the chunk: placement reads this, so generating
## the entities needs no blocks. Matches fill_column (camp pieces, stamped
## later, are not included).
func gen_block(x: int, y: int, z: int) -> int:
	if y < 0:
		return VoxelDefs.BEDROCK
	if y >= world.size_blocks.y:
		return VoxelDefs.AIR
	var col = world.columns.get(Vector2i(x >> 4, z >> 4))
	if col == null:
		return VoxelDefs.AIR
	var ci := (x & 15) + (z & 15) * 16
	var e = null if _ignore_erratics else world.erratics.get(Vector2i(x, z))
	if e != null and y >= (e as Vector2i).x and y <= (e as Vector2i).y:
		return VoxelDefs.GRANITE
	var h: int = (col[0] as PackedInt32Array)[ci]
	var gr: PackedByteArray = col[3]
	if y == 0:
		return VoxelDefs.BEDROCK
	if y > h:
		return VoxelDefs.WATER if y <= (col[4] as PackedInt32Array)[ci] else VoxelDefs.AIR
	if (col as Array).size() > 6:
		var cs = (col[6] as Dictionary).get(ci)
		if cs != null:
			var cm := Caves.cave_block(x, y, z, seed, cs, h, _cave_ids, _cave_ch)
			if cm >= 0:
				if (cm == VoxelDefs.AIR or cm >= BlockRegistry.IDENTITY_MAX) and (col as Array).size() > 7 \
						and y <= int((col[7] as Dictionary).get(ci, -1)):
					return VoxelDefs.WATER
				return cm
	var soil := int(gr[ci * 3 + 1])
	var surface := int(gr[ci * 3])
	if y > h - soil:
		if y == h:
			var hv := int((col[5] as PackedByteArray)[ci])
			return hv if hv != 0 else surface
		return VoxelDefs.DIRT if surface == VoxelDefs.GRASS else surface
	if _geo_main.is_empty():
		_geo_main = Geology.noises(seed)
	var r := Geology.rock(x, y, z, seed, Geology.column(x, z, seed, _geo_main[0], _geo_main[1]), _geo_ids)
	if y == h and int((col[5] as PackedByteArray)[ci]) == ROCK_HALF and _half_variant[r] != 0:
		return _half_variant[r]
	return r


func _surface(x: int, z: int) -> int:
	return world.gen_height(x, z)


## Generator distance from column (x, z) to water (2.5 at a stream's bank).
func _wdist(x: int, z: int) -> float:
	return world.wdist(x, z)


## Erratic boulders of region r: one chance per 40 m cell, kept wholly
## inside the region so a region's boulders never reach a column of another.
func _place_erratics(r: Vector2i) -> void:
	var cell := 40
	var w := world.size_blocks.x
	var d := world.size_blocks.z
	var lo := r * REGION
	var hi := Vector2i(mini(lo.x + REGION, w), mini(lo.y + REGION, d))
	for gz in range(floori(float(lo.y) / cell), ceili(float(hi.y) / cell)):
		for gx in range(floori(float(lo.x) / cell), ceili(float(hi.x) / cell)):
			if hash3(gx, 1, gz, seed) > 0.6:
				continue
			var x := gx * cell + 4 + int(hash3(gx, 2, gz, seed) * (cell - 8))
			var z := gz * cell + 4 + int(hash3(gx, 3, gz, seed) * (cell - 8))
			if x < lo.x or z < lo.y or x + 1 >= hi.x or z + 1 >= hi.y:
				continue
			if _wdist(x, z) < 5.0:
				continue
			var base := _surface(x, z)
			var tall := 1 + int(hash3(gx, 4, gz, seed) * 2.0)
			for dz in 2:
				for dx in 2:
					var own := _surface(x + dx, z + dz)
					var b := mini(own, base)
					if own == b and gen_is_half(x + dx, own, z + dz):
						b -= 1   # the boulder replaces a half-height top block
					if b + 1 <= base + tall:
						world.erratics[Vector2i(x + dx, z + dz)] = Vector2i(b + 1, base + tall)


## Trees standing in the block rectangle r (one chance per 5 m cell, the
## tree's cell kept in its position: floor(pos / 5)).
func _place_trees(n: Dictionary, r: Rect2i) -> Array:
	var out: Array = []
	var cell := 5
	var forest: FastNoiseLite = n["forest"]
	var species_n: FastNoiseLite = n["species"]
	var plains: FastNoiseLite = n["plains"]
	var w := world.size_blocks.x
	var d := world.size_blocks.z
	var tree_oc := _outcrops_at(float(r.get_center().x), float(r.get_center().y))
	for gz in range(floori(r.position.y / float(cell)), floori((r.end.y - 1) / float(cell)) + 1):
		for gx in range(floori(r.position.x / float(cell)), floori((r.end.x - 1) / float(cell)) + 1):
			var x := gx * cell + int(hash3(gx, 10, gz, seed) * cell)
			var z := gz * cell + int(hash3(gx, 11, gz, seed) * cell)
			if not r.has_point(Vector2i(x, z)):
				continue
			if not _inside(x, z, 2):
				continue
			if not world.columns.has(Vector2i(x >> 4, z >> 4)):
				continue
			var y := _surface(x, z)
			if gen_ground(x, y, z) != VoxelDefs.GRASS or gen_block(x, y + 1, z) != VoxelDefs.AIR:
				continue
			if _wdist(x, z) < 7.0 or outcrop_r(x, z, n["outcrop"], tree_oc) < 1.05:
				continue
			# Open plains keep only a few lone trees.
			var p := clampf(0.35 + forest.get_noise_2d(x, z) * 0.6, 0.0, 0.85) * (1.0 - 0.92 * plains_mask(x, z, plains))
			if hash3(gx, 12, gz, seed) > p:
				continue
			var hs := hash3(gx, 13, gz, seed)
			var sp: String
			var height: float
			# Pine and spruce on higher ground and the hills, oak and birch below.
			if species_n.get_noise_2d(x, z) + (y - 32) * 0.03 > 0.05:
				sp = "pine" if hs < 0.5 else "spruce"
				height = 11.0 + hash3(gx, 14, gz, seed) * 6.0
			else:
				sp = "oak" if hs < 0.55 else "birch"
				height = 9.0 + hash3(gx, 14, gz, seed) * 5.0
			# Bow woods (M4.1): elms along the lowland waters, the odd yew
			# under the forest canopy. A separate hash, so every other tree
			# keeps its place and size.
			var hb := hash3(gx, 18, gz, seed)
			if sp == "oak" or sp == "birch":
				if hb < 0.3 and _wdist(x, z) < 40.0:
					sp = "elm"
					height = 12.0 + hash3(gx, 14, gz, seed) * 5.0
				elif hb > 0.93:
					sp = "yew"
					height = 6.0 + hash3(gx, 14, gz, seed) * 4.0
			elif hb > 0.95:
				sp = "yew"
				height = 6.0 + hash3(gx, 14, gz, seed) * 4.0
			# Thicker trunks for real (suggested by Kyle, decided by Block, Q91):
			# 0.2-0.45 m radius, so big trees take more chops and give more timber.
			var radius := 0.2 + hash3(gx, 15, gz, seed) * 0.25
			var lean_dir := hash3(gx, 16, gz, seed) * TAU
			var lean := hash3(gx, 17, gz, seed) * 8.0
			out.append(TreeLogic.make_tree(sp, Vector3(x + 0.5, _top_of(x, y, z), z + 0.5), height, radius, lean_dir, lean))
	return out


## M4 fire (decided by Kyle): dead fallen logs lie in the woods, so dry
## wood (for a fire drill's hearth board and good fuel) exists on day 1.
## Fresh-felled wood is green and takes 2 game days to season. Placed after
## the scatter so the rest of the world stays as it was for the same seed.
func _place_deadfall(trees: Array, r: Rect2i) -> Array:
	var out: Array = []
	for t in trees:
		var tp: Vector3 = t["pos"]
		var gx := floori(tp.x / 5.0)
		var gz := floori(tp.z / 5.0)
		if hash3(gx, 70, gz, seed) > 0.14:
			continue
		var ang := hash3(gx, 71, gz, seed) * TAU
		var start := tp + Vector3(cos(ang), 0.0, sin(ang)) * (2.0 + hash3(gx, 72, gz, seed) * 2.0)
		if not r.has_point(Vector2i(floori(start.x), floori(start.z))):
			continue
		var dir_ang := hash3(gx, 73, gz, seed) * TAU
		var dir := Vector3(cos(dir_ang), 0.0, sin(dir_ang))
		var length := snappedf(2.5 + hash3(gx, 74, gz, seed) * 2.5, 0.25)
		var g0 := _ground(int(floor(start.x)), int(floor(start.z)), fposmod(start.x, 1.0), fposmod(start.z, 1.0))
		var end := start + dir * length
		var g1 := _ground(int(floor(end.x)), int(floor(end.z)), fposmod(end.x, 1.0), fposmod(end.z, 1.0))
		if g0 == Vector3.INF or g1 == Vector3.INF or absf(g0.y - g1.y) > 0.6:
			continue
		var radius := 0.1 + hash3(gx, 75, gz, seed) * 0.08
		var species: String = t["species"]
		var cond := "punky" if hash3(gx, 76, gz, seed) < 0.25 else "deadwood"
		out.append({"type": "log", "species": species, "condition": cond, "pos": Vector3(g0.x, maxf(g0.y, g1.y) + radius, g0.z),
			"dir": dir, "length": length, "radius": radius, "bark": 0})
	return out


## The first of start, start + step, ... that is at least lo.
## True for block column (x, z) at least `margin` blocks inside the map.
func _inside(x: int, z: int, margin: int) -> bool:
	return x >= world.min_blocks.x + margin and z >= world.min_blocks.z + margin \
		and x < world.size_blocks.x - margin and z < world.size_blocks.z - margin


static func _first_step(start: int, step: int, lo: int) -> int:
	if lo <= start:
		return start
	return start + ceili(float(lo - start) / step) * step


## Ground position on top of column (x, z), or Vector3.INF if it's water or
## not open ground.
func _ground(x: int, z: int, fx := 0.5, fz := 0.5) -> Vector3:
	if not _inside(x, z, 1):
		return Vector3.INF
	var y := _surface(x, z)
	var top := gen_block(x, y, z)
	if top == VoxelDefs.WATER or gen_block(x, y + 1, z) != VoxelDefs.AIR:
		return Vector3.INF
	return Vector3(x + fx, _top_of(x, y, z), z + fz)


## Height of the ground's top surface in column (x, z), whose top block is y
## (half a block lower on a half-height block: quarter-block terrain).
func _top_of(x: int, y: int, z: int) -> float:
	return y + 0.5 if gen_is_half(x, y, z) else y + 1.0


static func _item(st: Dictionary, pos: Vector3) -> Dictionary:
	st["type"] = "item"
	st["pos"] = pos
	return st


## Milestone 2 gathering: fallen sticks under trees, cobbles (hammerstones)
## along the stream, chert nodules on the limestone hill, nettle patches in
## the damp valley. Deterministic from the seed.
## Cobbles along the banks of the drainage basins' rivers and streams (a
## sample every 5 m along each channel, either side) and on their fords'
## gravel bars, in chunk column rect r of region reg.
func _basin_cobbles(r: Rect2i, reg: Vector2i) -> Array:
	var out: Array = []
	if in_first_map(reg):
		return out
	var rf := Rect2(r).grow(8.0)
	for ch in _chans_of(reg):
		if not (ch["rect"] as Rect2).intersects(rf):
			continue
		var pts: PackedVector2Array = ch["pts"]
		var hw: float = ch["hw"]
		var salt := int(ch["key"]) * 1000
		var along := 0.0
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			var seg := a.distance_to(b)
			if seg <= 0.0:
				continue
			var d := (b - a) / seg
			var nrm := Vector2(-d.y, d.x)
			var t := fposmod(-along, 5.0)
			while t < seg:
				var c := a + d * t
				var key := int(along + t)
				t += 5.0
				if not rf.has_point(c):
					continue
				for side in [-1, 1]:
					var hz := hash3(key + salt, 40 + side, 1, seed)
					if hz > 0.7:
						continue
					var q: Vector2 = c + nrm * float(side) * (hw + 0.5 + hash3(key + salt, 42, side, seed) * 2.5)
					var x := floori(q.x)
					var z := floori(q.y)
					if not r.has_point(Vector2i(x, z)):
						continue
					var g := _ground(x, z, 0.3 + hz * 0.4, 0.5)
					if g == Vector3.INF:
						continue
					if hash3(key + salt, 49, side, seed) < BANK_CHERT:
						var hc := hash3(key + salt, 54, side, seed)
						out.append(_item(Gathering.stack_of("chert_nodule", "chert", "flawed" if hc < 0.25 else ("weathered" if hc < 0.6 else "sound")), g))
						continue
					var mat := "limestone" if hash3(key + salt, 43, side, seed) < 0.3 else "granite"
					var cond := "weathered" if hash3(key + salt, 44, side, seed) < 0.3 else "sound"
					out.append(_item(Gathering.stack_of("hammerstone", mat, cond), g))
			along += seg
	for f in _bfords_of(reg):
		var fp: Vector2 = f["pos"]
		if not rf.grow(8.0).has_point(fp):
			continue
		var fd: Vector2 = f["dir"]
		var nrm := Vector2(-fd.y, fd.x)
		var fi: int = f["key"]
		var hw: float = f["hw"]
		for j in 8:
			var side := -1.0 if j % 2 == 0 else 1.0
			var q := fp + fd * (hash3(fi, 45, j, seed) * 9.0 - 4.5) + nrm * side * (hw + 0.3 + hash3(fi, 46, j, seed) * (BAR_WIDTH - 0.6))
			var x := floori(q.x)
			var z := floori(q.y)
			if not r.has_point(Vector2i(x, z)) or _wdist(x, z) > BAR_WIDTH + STREAM_HALF_WIDTH:
				continue
			var g := _ground(x, z, 0.2 + hash3(fi, 47, j, seed) * 0.6, 0.5)
			if g == Vector3.INF:
				continue
			if hash3(fi, 49, j, seed) < BANK_CHERT:
				out.append(_item(Gathering.stack_of("chert_nodule", "chert", "weathered"), g))
				continue
			out.append(_item(Gathering.stack_of("hammerstone", "limestone" if hash3(fi, 48, j, seed) < 0.3 else "granite", "sound"), g))
	return out


func _place_scatter(n: Dictionary, trees: Array, r: Rect2i) -> Array:
	var out: Array = []
	for t in trees:
		var tp: Vector3 = t["pos"]
		var gx := floori(tp.x / 5.0)
		var gz := floori(tp.z / 5.0)
		var h := hash3(gx, 30, gz, seed)
		if h > 0.55:
			continue
		var ang := hash3(gx, 31, gz, seed) * TAU
		var dist := 1.2 + hash3(gx, 32, gz, seed) * 2.0
		var px := tp.x + cos(ang) * dist
		var pz := tp.z + sin(ang) * dist
		if not r.has_point(Vector2i(floori(px), floori(pz))):
			continue
		var g := _ground(int(floor(px)), int(floor(pz)), fposmod(px, 1.0), fposmod(pz, 1.0))
		if g == Vector3.INF:
			continue
		var cond := "punky" if hash3(gx, 33, gz, seed) < 0.2 else "deadwood"
		out.append(_item(Gathering.stack_of("stick", t["species"], cond, 1 + int(h < 0.2)), g))
	var river: FastNoiseLite = n["river"]
	var stream: FastNoiseLite = n["stream"]
	# Cobbles (hammerstones) along both banks of the river and every stream.
	var banks: Array = []   # [x, z, half width, salt]
	var rx := region_of(r.position.x)
	var reg := Vector2i(rx, floori(float(r.position.y) / REGION))
	# Only the sample points inside r (every 5 blocks from 4 along the river,
	# from x0 + 2 along a stream), stepped to directly.
	if in_first_map(reg):
		for z in range(_first_step(world.min_blocks.z + 4, 5, r.position.y), mini(world.size_blocks.z - 4, r.end.y), 5):
			banks.append([river_center(z, seed, river, rx), float(z), RIVER_HALF_WIDTH, rx * 100000, true])
	for s in _streams_col(r):
		var x0 := int(s["x0"]) + 2
		for x in range(_first_step(x0, 5, r.position.x), mini(int(s["x1"]) - 1, r.end.x), 5):
			banks.append([float(x), stream_z(x, s["z0"], s["phase"], stream), STREAM_HALF_WIDTH, 1000 * stream_key(s), false])
	for b in banks:
		var bx: float = b[0]
		var bz: float = b[1]
		var hw: float = b[2]
		var salt: int = b[3]
		var along_z: bool = b[4]
		var key := int(bz) if along_z else int(bx)
		for side in [-1, 1]:
			var hz := hash3(key + salt, 40 + side, 0, seed)
			if hz > 0.7:
				continue
			var off: float = side * (hw + 0.5 + hash3(key + salt, 42, side, seed) * 2.5)
			var x := int(round(bx + off)) if along_z else int(round(bx))
			var z := int(round(bz)) if along_z else int(round(bz + off))
			if not r.has_point(Vector2i(x, z)):
				continue
			var g := _ground(x, z, 0.3 + hz * 0.4, 0.5)
			if g == Vector3.INF:
				continue
			var mat := "limestone" if hash3(key + salt, 43, side, seed) < 0.3 else "granite"
			var cond := "weathered" if hash3(key + salt, 44, side, seed) < 0.3 else "sound"
			if hash3(key + salt, 49, side, seed) < BANK_CHERT:
				# Chert washed out of the limestone hills: river-worn, so
				# more often weathered or flawed than hill nodules.
				var hc := hash3(key + salt, 54, side, seed)
				out.append(_item(Gathering.stack_of("chert_nodule", "chert", "flawed" if hc < 0.25 else ("weathered" if hc < 0.6 else "sound")), g))
				continue
			out.append(_item(Gathering.stack_of("hammerstone", mat, cond), g))
	# Cobbles pile up on the gravel bars at the fords.
	for fz in _fords_col(r):
		if fz + 5 < r.position.y or fz - 5 >= r.end.y:
			continue
		var fi := ford_key(fz, rx)
		for j in 8:
			var side := -1 if j % 2 == 0 else 1
			var z := fz - 4 + int(hash3(fi, 45, j, seed) * 9.0)
			var x := int(floor(river_center(z, seed, river, rx) + side * (RIVER_HALF_WIDTH + 0.3 + hash3(fi, 46, j, seed) * (BAR_WIDTH - 0.6))))
			if not r.has_point(Vector2i(x, z)):
				continue
			# Only on the bar itself (the river bends, so a column can fall just past it).
			if _wdist(x, z) > BAR_WIDTH + STREAM_HALF_WIDTH:
				continue
			var g := _ground(x, z, 0.2 + hash3(fi, 47, j, seed) * 0.6, 0.5)
			if g == Vector3.INF:
				continue
			var mat := "limestone" if hash3(fi, 48, j, seed) < 0.3 else "granite"
			if hash3(fi, 49, j, seed) < BANK_CHERT:
				out.append(_item(Gathering.stack_of("chert_nodule", "chert", "weathered"), g))
				continue
			out.append(_item(Gathering.stack_of("hammerstone", mat, "sound"), g))
	out.append_array(_basin_cobbles(r, reg))
	var outcrop: FastNoiseLite = n["outcrop"]
	_outcrop_noise = outcrop
	var cell := 5
	var near_oc := PackedVector2Array()
	var centre := Vector2(r.get_center())
	_hab_oc = _outcrops_at(r.get_center().x, r.get_center().y)
	for oc in _hab_oc:
		if centre.distance_to(oc) < OUTCROP_RADIUS * 1.6 + 24.0:
			near_oc.append(oc)
	if not near_oc.is_empty():
		for gz in range(floori(r.position.y / float(cell)), floori((r.end.y - 1) / float(cell)) + 1):
			for gx in range(floori(r.position.x / float(cell)), floori((r.end.x - 1) / float(cell)) + 1):
				var x := gx * cell + int(hash3(gx, 50, gz, seed) * cell)
				var z := gz * cell + int(hash3(gx, 51, gz, seed) * cell)
				if not r.has_point(Vector2i(x, z)):
					continue
				if outcrop_r(x, z, outcrop, near_oc) > 0.95 or hash3(gx, 52, gz, seed) > 0.45:
					continue
				var g := _ground(x, z)
				if g == Vector3.INF:
					continue
				var hc := hash3(gx, 53, gz, seed)
				var cond := "flawed" if hc < 0.15 else ("weathered" if hc < 0.4 else "sound")
				out.append(_item(Gathering.stack_of("chert_nodule", "chert", cond), g))
	cell = 7
	var spi := 0
	var species: Array = GameData.plants_cfg("species").keys()
	species.sort()
	# Plants grow in patches and clumps (PlantPlacement); one stand per block.
	var taken := {}
	for sp in species:
		var pd := GameData.plant(sp)
		# A species added later names its own place_salt, so the species
		# before it keep their salts (and their stands where they were).
		if not pd.has("place_salt"):
			spi += 1
		var where: String = pd["where"]
		var dens := float(pd["density"])
		var salt := int(pd.get("place_salt", 100 * spi))
		if where == "stream_edge":
			out.append_array(_place_pond_shallows(sp, dens, salt, taken, r))
		if where == "marsh":
			out.append_array(_place_marsh(sp, dens, salt, taken, r))
			continue
		# Parents whose clumps can reach r (CLUMP_REACH); stands are kept
		# only inside r, after every earlier claim on the same block.
		var pr := r.grow(CLUMP_REACH)
		for gz in range(maxi(floori(world.min_blocks.z / float(cell)), floori(pr.position.y / float(cell))), floori((pr.end.y - 1) / float(cell)) + 1):
			for gx in range(maxi(floori(world.min_blocks.x / float(cell)), floori(pr.position.x / float(cell))), floori((pr.end.x - 1) / float(cell)) + 1):
				# The clump's stands are worked out once per parent and kept
				# (a parent near a column edge serves up to 4 columns); each
				# column then claims the ones inside it in the same order.
				# Clumps reach at most CLUMP_REACH, so a parent outside pr
				# has no stand in r and needs no check.
				var key := Vector3i(gx, gz, salt)
				var stands = _clump_cache.get(key)
				if stands == null:
					var x := gx * cell + int(hash3(gx, 60 + salt, gz, seed) * cell)
					var z := gz * cell + int(hash3(gx, 61 + salt, gz, seed) * cell)
					stands = [] if not _inside(x, z, 0) else _clump_stands(sp, pd, where, dens, x, z, gx, gz, salt, trees)
					_clump_cache[key] = stands
				for e in stands:
					var ep: Vector3 = e["pos"]
					var b := Vector2i(floori(ep.x), floori(ep.z))
					if r.has_point(b) and not taken.has(b):
						taken[b] = true
						out.append(e)
	return out


## Every stand the clump of parent cell (gx, gz) can have, before claims:
## [] when the parent cell has no clump. Stand positions are block centres.
func _clump_stands(sp: String, pd: Dictionary, where: String, dens: float, x: int, z: int, gx: int, gz: int, salt: int, trees: Array) -> Array:
	var p := _habitat(where, x, z) * dens
	if p <= 0.0:
		return []
	if hash3(gx, 62 + salt, gz, seed) > p * PlantPlacement.parent_weight(pd, x, z, salt, seed):
		return []
	var g := _plant_site(where, x, z, trees)
	if g == Vector3.INF:
		return []
	return _plant_clump(sp, pd, where, x, z, g, salt, trees, {})


## How suitable column (x, z) is for a plant of this `where`: 1 in its
## habitat, a trickle (0.08) outside it for valley and meadow plants, else 0.
func _habitat(where: String, x: int, z: int) -> float:
	var dist := _wdist(x, z)
	match where:
		"valley":
			return 1.0 if dist > 5.0 and dist < 14.0 else 0.08
		"meadow":
			return 1.0 if dist >= 14.0 else 0.08
		"bank":
			return 1.0 if dist >= STREAM_HALF_WIDTH and dist < 6.0 else 0.0
		"stream_edge":
			return 1.0 if dist >= 1.3 and dist < STREAM_HALF_WIDTH - 0.2 else 0.0
		"forest", "under_oak":
			return 1.0
		"outcrop_edge":
			var orr := outcrop_r(x, z, _outcrop_noise, _hab_oc)
			return 1.0 if orr >= 0.95 and orr < 1.4 else 0.0
	return 0.0


## Where a stand of this `where` goes at column (x, z), or Vector3.INF: the
## stream bed under shallow water for stream_edge, else a grass block top
## (near trees for forest, near an oak for under_oak).
func _plant_site(where: String, x: int, z: int, trees: Array) -> Vector3:
	if not _inside(x, z, 1):
		return Vector3.INF
	if where == "stream_edge":
		return _shallow_bed(x, z)
	var g := _ground(x, z)
	if g == Vector3.INF or gen_ground(x, _surface(x, z), z) != VoxelDefs.GRASS:
		return Vector3.INF
	if where == "forest" and _trees_around(g, 4.0, false) == 0:
		return Vector3.INF
	if where == "under_oak" and _trees_around(g, 3.0, true) == 0:
		return Vector3.INF
	return g


## A clump: the first stand at g, more around it on suitable ground that no
## other plant has taken (PlantPlacement.clump_offsets).
func _plant_clump(sp: String, pd: Dictionary, where: String, x: int, z: int, g: Vector3, salt: int, trees: Array, taken: Dictionary) -> Array:
	var out: Array = []
	if not taken.has(Vector2i(x, z)):
		taken[Vector2i(x, z)] = true
		out.append(PlantPlacement.maybe_young(Gathering.make_plant(sp, g), x, z, salt, seed))
	for o in PlantPlacement.clump_offsets(pd, x, z, salt, seed):
		var cx: int = x + o.x
		var cz: int = z + o.y
		if not _inside(cx, cz, 1):
			continue
		if taken.has(Vector2i(cx, cz)) or _habitat(where, cx, cz) <= 0.0:
			continue
		var cg := _plant_site(where, cx, cz, trees)
		if cg == Vector3.INF:
			continue
		taken[Vector2i(cx, cz)] = true
		out.append(PlantPlacement.maybe_young(Gathering.make_plant(sp, cg), cx, cz, salt, seed))
	return out


## Marsh edges (asked for by Block): wet ground in a ring up to MARSH_M
## beyond the water's edge of every pond and spring pool, on grass or clay,
## thicker close to the water and in patches along the shore.
func _place_marsh(sp: String, dens: float, salt: int, taken: Dictionary, r: Rect2i) -> Array:
	var out: Array = []
	var pd := GameData.plant(sp)
	var near_ponds := _ponds_near(Vector2i(floori(float(r.position.x) / REGION), floori(float(r.position.y) / REGION)))
	for pi in near_ponds.size():
		var p := near_ponds[pi]
		var pk := pond_key(p)
		var reach := int(p.z * (1.0 + LAKE_LOBE) + MARSH_M) + 1
		if not Rect2i(floori(p.x) - reach - 2, floori(p.y) - reach - 2, reach * 2 + 5, reach * 2 + 5).intersects(r):
			continue
		for dz in range(-reach, reach + 1, 2):
			for dx in range(-reach, reach + 1, 2):
				var x := floori(p.x) + dx + int(hash3(dx, 64 + salt, dz + pk, seed) * 2.0)
				var z := floori(p.y) + dz + int(hash3(dx, 65 + salt, dz + pk, seed) * 2.0)
				if not r.has_point(Vector2i(x, z)):
					continue
				var beyond := Vector2(x + 0.5, z + 0.5).distance_to(Vector2(p.x, p.y)) - pond_r(p, x + 0.5, z + 0.5)
				if beyond < 0.5 or beyond > MARSH_M or taken.has(Vector2i(x, z)):
					continue
				# Thicker close to the water, and in patches along the shore.
				var w := dens * (1.0 - 0.6 * beyond / MARSH_M) * PlantPlacement.parent_weight(pd, x, z, salt, seed) * PlantPlacement.mean_clump(pd)
				if hash3(dx, 66 + salt, dz + pk, seed) > w:
					continue
				var g := _ground(x, z)
				# Only low, wet ground: not the banks of a spring's ravine.
				if g == Vector3.INF or g.y > p.w + 3.0:
					continue
				var top := gen_ground(x, _surface(x, z), z)
				if top != VoxelDefs.GRASS and top != VoxelDefs.CLAY:
					continue
				taken[Vector2i(x, z)] = true
				out.append(PlantPlacement.maybe_young(Gathering.make_plant(sp, g), x, z, salt, seed))
	return out


## Cattails and other shallow-water plants also stand in the shallows
## around every pond (marsh edges, asked for by Block), in dense stands
## with open water between them.
func _place_pond_shallows(sp: String, dens: float, salt: int, taken: Dictionary, r: Rect2i) -> Array:
	var out: Array = []
	var pd := GameData.plant(sp)
	var near_ponds := _ponds_near(Vector2i(floori(float(r.position.x) / REGION), floori(float(r.position.y) / REGION)))
	for pi in near_ponds.size():
		var p := near_ponds[pi]
		var pk := pond_key(p)
		var reach := int(p.z * (1.0 + LAKE_LOBE)) + 1
		if not Rect2i(floori(p.x) - reach - 1, floori(p.y) - reach - 1, reach * 2 + 3, reach * 2 + 3).intersects(r):
			continue
		for dz in range(-reach, reach + 1, 2):
			for dx in range(-reach, reach + 1, 2):
				var x := floori(p.x) + dx
				var z := floori(p.y) + dz
				if not r.has_point(Vector2i(x, z)):
					continue
				var inside := pond_r(p, x + 0.5, z + 0.5) - Vector2(x + 0.5, z + 0.5).distance_to(Vector2(p.x, p.y))
				if inside < 0.0 or inside > 3.0 or taken.has(Vector2i(x, z)):
					continue
				var w := dens * PlantPlacement.parent_weight(pd, x, z, salt + 7, seed) * PlantPlacement.mean_clump(pd)
				if hash3(dx, 67 + salt, dz + pk, seed) > w:
					continue
				var gb := _shallow_bed(x, z)
				if gb != Vector3.INF:
					taken[Vector2i(x, z)] = true
					out.append(PlantPlacement.maybe_young(Gathering.make_plant(sp, gb), x, z, salt, seed))
	return out


## Top of the bed at column (x, z) under shallow water (exactly a block
## deep), or Vector3.INF. Works for any river, stream or pond level.
func _shallow_bed(x: int, z: int) -> Vector3:
	if not _inside(x, z, 1):
		return Vector3.INF
	var y := _surface(x, z) + 1
	if gen_block(x, y, z) != VoxelDefs.WATER:
		return Vector3.INF
	while gen_block(x, y + 1, z) == VoxelDefs.WATER:
		y += 1
	var depth := 0
	while y > 0 and gen_block(x, y, z) == VoxelDefs.WATER:
		y -= 1
		depth += 1
	if depth < 1 or depth > 1 or gen_block(x, y, z) == VoxelDefs.AIR:
		return Vector3.INF
	return Vector3(x + 0.5, y + 1, z + 0.5)


## Trees (oaks only if `oaks`) within r of p, through a grid of TREE_CELL
## squares built once per tree list (the scatter asks this for every plant
## site, so scanning every tree made a 1024 m map's placement quadratic).
## Trees (oaks only if `oaks`) within r of p, from the per-column tree
## cache (_trees_of_column), so the answer doesn't depend on which column
## asks. r up to 16.
func _trees_around(p: Vector3, r: float, oaks: bool) -> int:
	if _place_noises.is_empty():
		_place_noises = _noises()
	var n := 0
	for cz in range(floori(p.z - r) >> 4, (floori(p.z + r) >> 4) + 1):
		for cx in range(floori(p.x - r) >> 4, (floori(p.x + r) >> 4) + 1):
			for t in _trees_of_column(Vector2i(cx, cz), _place_noises):
				if oaks and t.get("species", "") != "oak":
					continue
				if Vector2((t["pos"] as Vector3).x - p.x, (t["pos"] as Vector3).z - p.z).length() <= r:
					n += 1
	return n


func _near_trees(trees: Array, p: Vector3, r: float, oaks: bool) -> int:
	if not is_same(_tree_grid_of, trees):
		_tree_grid_of = trees
		_tree_grid = {}
		for t in trees:
			var tp: Vector3 = t["pos"]
			var key := Vector2i(floori(tp.x / TREE_CELL), floori(tp.z / TREE_CELL))
			if not _tree_grid.has(key):
				_tree_grid[key] = []
			(_tree_grid[key] as Array).append(t)
	var n := 0
	for gz in range(floori((p.z - r) / TREE_CELL), floori((p.z + r) / TREE_CELL) + 1):
		for gx in range(floori((p.x - r) / TREE_CELL), floori((p.x + r) / TREE_CELL) + 1):
			for t in _tree_grid.get(Vector2i(gx, gz), []):
				if oaks and t.get("species", "") != "oak":
					continue
				if Vector2((t["pos"] as Vector3).x - p.x, (t["pos"] as Vector3).z - p.z).length() <= r:
					n += 1
	return n


static func oak_near(trees: Array, p: Vector3, r: float) -> bool:
	for t in trees:
		if t.get("species", "") == "oak" and Vector2((t["pos"] as Vector3).x - p.x, (t["pos"] as Vector3).z - p.z).length() <= r:
			return true
	return false


static func trees_near(trees: Array, p: Vector3, r: float) -> int:
	var n := 0
	for t in trees:
		if Vector2((t["pos"] as Vector3).x - p.x, (t["pos"] as Vector3).z - p.z).length() <= r:
			n += 1
	return n
