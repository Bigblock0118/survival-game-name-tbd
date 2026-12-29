class_name ChunkRenderer
extends Node3D
## Keeps one MeshInstance3D per visible chunk. Dirty chunks are snapshotted on
## the main thread and meshed on WorkerThreadPool; results are uploaded a few
## per frame. Results older than the chunk's current version are re-queued.
## Streaming (world generation phase 2): with a `focus_node` (the player),
## only chunks within `stream_radius()` of it are meshed, nearest first, and
## meshes past UNLOAD_MARGIN beyond that are freed. Without one (tests, the
## benchmark) every chunk is meshed, as before.

var world: VoxelWorld
const BLOCK_SHADER := "res://scripts/world/blocks.gdshader"
const WATER_SHADER := "res://scripts/world/water.gdshader"
const FLOW_MAX := 2.0             # m/s at the ends of the flow map's range

var opaque_material: ShaderMaterial
var water_material: ShaderMaterial
## Chunk columns filled from the generator per frame at most (see _dispatch).
const FILL_BUDGET := 2
const FILL_BATCH_PER_THREAD := 4  # chunk columns filled on the worker threads at a time, ahead of meshing (_dispatch), for each worker thread
const FILL_SCAN := 48            # queued chunk columns looked at in a frame while they wait for such a fill
const FINISH_BUDGET_US := 3000   # time a frame spends finishing filled columns (VoxelWorld.prefill_poll_some), from the shared budget
const FINISH_MIN := 2            # and the fewest it finishes whatever the budget, so the next batch isn't kept waiting
const IN_FLIGHT_PER_LANE := 2    # chunks sent ahead for each mesh lane, so a lane has its next one without waiting a frame
const REGION_SCAN := 256         # and queued chunk columns passed over in a frame while their region is still being made (the land beyond them isn't kept waiting)
const REFETCH_LATER_M := 100000.0   # a chunk meshed again for its arrays queues as if this much further off
const SEND_BUDGET_US := 2500     # time a frame spends handing chunks to the mesh workers (a snapshot each), always at least one
var _flow_seed := -1              # world seed the flow map was built for
var _flow_drawn := Vector2i.ZERO   # the origin of the map the shader has now
var _flow_dirty := false          # the world's flow changed (dams): build again
var _flow_regions: Array = []     # made regions over the window when built (_flow_region_key)
var _flow_origin := Vector2i.ZERO # the flow window's north-west corner
const FLOW_BUDGET_US := 2000      # time a frame spends building the next flow map
const FLOW_LATE_M := 200.0        # nearer than this to the drawn map's edge, the next one takes all of that time
# The flow map being built (_start_flow, _flow_step); phase -1 when none.
var _fj_phase := -1
var _fj_i := 0
var _fj_bytes := PackedByteArray()
var _fj_tops := PackedInt32Array()
var _fj_wet := PackedInt32Array()
var _fj_steps := PackedInt32Array()
var _fj_white := PackedFloat32Array()
var _fj_open := PackedFloat32Array()   # the waves' share the shallows leave, by 4 m squares (SeaWaves.spread_calm)
var _fj_open_bytes := PackedByteArray()   # and as the shader reads it
const WHITE_REACH := 3            # columns white water spreads from a step in the surface
const FLOW_WIN := 1024            # metres across the flow window (a multiple of 128)
var view_distance := 160.0
var upload_budget := 24          # meshes uploaded per frame
var max_lanes := WorkerThreads.land_count()   # worker threads meshing at once (one while the debugger is attached)
var max_in_flight := max_lanes * IN_FLIGHT_PER_LANE
var fill_batch := maxi(12, WorkerThreads.land_count() * FILL_BATCH_PER_THREAD)

## The node meshes stream around (the local player); null meshes everything.
var focus_node: Node3D = null
const STREAM_MARGIN := 32.0      # metres meshed beyond the view distance
const UNLOAD_MARGIN := 48.0      # and kept a little further, so turning back doesn't remesh
var _focus_col := Vector2i(-99999, -99999)   # chunk column of the last scan
var _meshed := {}                # Vector3i -> true: meshed (with or without a mesh) and current
var _col_done := {}              # Vector2i -> true: a filled column with every chunk up to its top in `_meshed`
var _instances := {}             # Vector3i -> MeshInstance3D
var _tris := {}                  # Vector3i -> int
var _pieces := {}                # Vector3i -> Node3D of building pieces drawn from models (PieceModels)
var _in_flight := {}             # Vector3i -> true
var _pending: Array = []         # coords waiting for a worker
var _results: Array = []
var _made := 0                   # the world's `made` these meshes were built from
var _old_flight := {}            # Vector3i -> true: being meshed from a world since made again
var _mutex := Mutex.new()
var _tasks: Array[int] = []      # worker tasks not yet waited for (freed with them on exit)
var _lane_queue: Array = []      # snapshots waiting for a mesh lane (under _mutex)
var _lanes := 0                  # mesh lanes running (under _mutex)

# stats
var total_tris := 0
var last_mesh_ms := 0.0
var mesh_ms_samples: Array[float] = []
var edit_latency_ms := 0.0       # dirty -> uploaded, last edit
var _dirty_time := {}            # Vector3i -> ticks usec when first queued
## The middle distance drawn a group of chunks at a time (Q1550, the draw call
## pass): GroundGroups. A chunk keeps its opaque and water arrays here while
## it has a mesh, so its group can join them.
var groups := GroundGroups.new()
var join_ground := true           # false: every chunk drawn on its own (pixel checks of the joins)
var _arrays := {}                 # Vector3i -> [opaque arrays, water arrays]
var _bounds := {}                 # Vector3i -> its whole mesh's bounds (local)
var _unjoin := {}                 # group -> {chunk -> its whole mesh made again}: splitting
var _refetch := {}                # Vector3i -> true: meshed again for its arrays (its group wants to join)
var _drop_cam := Vector3(INF, INF, INF)   # where arrays out of every group's reach were last let go
const DROP_M := 16.0              # camera movement between those passes
var _shadows := true
var culling := ChunkCulling.new()  # chunks the camera can't see (question 1623)
var cull_hidden := true           # false: every chunk drawn whatever the search says (pixel checks)
var _cam_cc := Vector3i(-99999, -99999, -99999)   # the camera's chunk


func _init(w: VoxelWorld) -> void:
	world = w
	name = "ChunkRenderer"
	# Block faces sample the texture array (BlockTextures); untextured
	# materials use layer 0 (white) times their flat vertex colour.
	opaque_material = ShaderMaterial.new()
	opaque_material.shader = load(BLOCK_SHADER)
	opaque_material.set_shader_parameter("blocks", BlockTextures.texture_array())
	# Path edges (trails): the top texture of each wear, for the blend.
	var wl := ChunkMesher.worn_layers(BlockTextures.mesh_table(), BlockRegistry.tables()["worn"])
	opaque_material.set_shader_parameter("worn_layers", wl)
	# Diagonal paths (question 1404): their own drawings, a fixed number of layers on.
	opaque_material.set_shader_parameter("worn_diag_shift", ChunkMesher.worn_diag_shift(wl, [
		BlockTextures.entity_layer("pathdiag.trodden_grass"), BlockTextures.entity_layer("pathdiag.trail_earth"),
		BlockTextures.entity_layer("pathdiag.packed_earth")]))
	# Water ripples drift with the generator's current (moving water).
	water_material = ShaderMaterial.new()
	water_material.shader = load(WATER_SHADER)
	water_material.set_shader_parameter("flow_max", FLOW_MAX)
	if world.has_signal("flow_changed"):   # dams (world generation's branch)
		world.connect("flow_changed", func(_r) -> void: _flow_dirty = true)
	water_material.set_shader_parameter("sea_top", Basins.SEA_LEVEL + 1.0 - ChunkMesher.WATER_DROP)
	refresh_flow(Vector3(512.0, 0.0, 512.0))


## Upload the world's current as a flow map for the water shader: a
## window of FLOW_WIN metres around `center` (the map no longer has a fixed
## size, world generation phase 2). Rebuilt when the focus leaves the middle
## of the window, when a region overlapping the window is made (regions
## built on demand), when the world says its flow changed (`flow_changed`,
## dams) or when the world is generated from another seed. RG is the
## current; B is white water (`white_water`): where the surface steps down
## to a neighbour's, fading over WHITE_REACH columns, or the world's own
## `spill_at` where it has one.
## This builds it all at once (startup, tests); while playing, `_process`
## builds the next map a little each frame (`_flow_step`, FLOW_BUDGET_US)
## and the shader keeps the old one until it is done: built in one go it
## held a frame for about 300 ms.
func refresh_flow(center := Vector3.ZERO) -> void:
	_start_flow(center)
	_flow_step(-1)


## Begin building the flow map around `center`.
func _start_flow(center: Vector3) -> void:
	_flow_seed = world.world_seed
	_flow_dirty = false
	var ox := floori((center.x - FLOW_WIN * 0.5) / 128.0) * 128
	var oz := floori((center.z - FLOW_WIN * 0.5) / 128.0) * 128
	_flow_origin = Vector2i(ox, oz)
	_flow_regions = _flow_region_key(_flow_origin)
	_fj_phase = -1
	if not world.has_column_data():
		return
	# Still fresh water where no column is loaded (128, 128, 128, 255).
	_fj_bytes = PackedByteArray([128, 128, 128, 255])
	while _fj_bytes.size() < FLOW_WIN * FLOW_WIN * 4:
		_fj_bytes.append_array(_fj_bytes)
	_fj_tops = PackedInt32Array()
	_fj_tops.resize(FLOW_WIN * FLOW_WIN)
	_fj_tops.fill(-1)     # water surface y per column, -1 where dry
	_fj_wet = PackedInt32Array()
	_fj_steps = PackedInt32Array()
	_fj_white = PackedFloat32Array()
	_fj_white.resize(FLOW_WIN * FLOW_WIN)
	var ow := FLOW_WIN / SeaWaves.CALM_CELL
	_fj_open = PackedFloat32Array()
	_fj_open.resize(ow * ow)
	_fj_open.fill(1.0)
	_fj_open_bytes = PackedByteArray()
	_fj_open_bytes.resize(ow * ow)
	_fj_i = 0
	_fj_phase = 0


## Work on the flow map being built for about `budget_us` microseconds (all
## of it with a negative budget): the chunk columns' current and water
## surface, then the white water's steps and spread, then the spills, then
## the upload. Returns true when no build is left.
func _flow_step(budget_us: int) -> bool:
	var t0 := Time.get_ticks_usec()
	var n := FLOW_WIN / 16
	while _fj_phase >= 0:
		if budget_us >= 0 and Time.get_ticks_usec() - t0 >= budget_us:
			return false
		match _fj_phase:
			0:   # one chunk column
				if _fj_i >= n * n:
					_fj_phase = 1
					_fj_i = 0
					continue
				_flow_column(_flow_origin.x, _flow_origin.y, _fj_i % n, _fj_i / n)
				var bed := SeaWaves.bed_shares(world, Vector2i((_flow_origin.x >> 4) + _fj_i % n, (_flow_origin.y >> 4) + _fj_i / n))
				var at := (_fj_i % n) * 4 + (_fj_i / n) * 4 * n * 4
				for k in bed.size():
					_fj_open[at + (k & 3) + (k >> 2) * n * 4] = bed[k]
				_fj_i += 1
			1:   # where the surface steps (lips and feet)
				var to := mini(_fj_i + 2048, _fj_wet.size())
				_white_steps(_fj_tops, _fj_wet, FLOW_WIN, FLOW_WIN, _fj_i, to, _fj_steps)
				_fj_i = to
				if _fj_i >= _fj_wet.size():
					_fj_phase = 2
					_fj_i = 0
			2:   # white water fading out from them
				var to := mini(_fj_i + 64, _fj_steps.size())
				_white_spread(_fj_tops, _fj_steps, FLOW_WIN, FLOW_WIN, _fj_i, to, _fj_white)
				_fj_i = to
				if _fj_i >= _fj_steps.size():
					_fj_phase = 3
					_fj_i = 0
			3:   # the world's own spills (dams), into the blue channel
				var to := mini(_fj_i + 2048, _fj_wet.size())
				var spill := world.has_method("spill_at")
				for j in range(_fj_i, to):
					var k := _fj_wet[j]
					var b := _fj_white[k]
					if spill:
						b = maxf(b, float(world.call("spill_at", _flow_origin.x + k % FLOW_WIN, _flow_origin.y + k / FLOW_WIN)))
					_fj_bytes[k * 4 + 2] = clampi(int(round(b * 255.0)), 0, 255)
				_fj_i = to
				if _fj_i >= _fj_wet.size():
					_fj_phase = 4
					_fj_i = 0
			4:   # the calm water round the shallows (SeaWaves.open_share), a row at a time
				SeaWaves.spread_calm(_fj_open, n * 4, _fj_i)
				if _fj_i >= n * 4:   # on the way back up each row is done for good
					var row := (n * 8 - 1 - _fj_i) * n * 4
					for k in range(row, row + n * 4):
						_fj_open_bytes[k] = roundi(SeaWaves.eased(_fj_open[k]) * 255.0)
				_fj_i += 1
				if _fj_i >= n * 4 * 2:
					_fj_phase = 5
			5:
				var open_img := Image.create_from_data(n * 4, n * 4, false, Image.FORMAT_R8, _fj_open_bytes)
				water_material.set_shader_parameter("wave_open", ImageTexture.create_from_image(open_img))
				var img := Image.create_from_data(FLOW_WIN, FLOW_WIN, false, Image.FORMAT_RGBA8, _fj_bytes)
				water_material.set_shader_parameter("flow", ImageTexture.create_from_image(img))
				water_material.set_shader_parameter("world_size", Vector2(FLOW_WIN, FLOW_WIN))
				water_material.set_shader_parameter("flow_origin", Vector2(_flow_origin))
				_flow_drawn = _flow_origin
				_fj_phase = -1
				_fj_bytes = PackedByteArray()
				_fj_tops = PackedInt32Array()
				_fj_wet = PackedInt32Array()
				_fj_steps = PackedInt32Array()
				_fj_white = PackedFloat32Array()
				_fj_open = PackedFloat32Array()
				_fj_open_bytes = PackedByteArray()
	return true


## How far up the beach (metres from the sea's shore line) the flow map
## marks dry land as sea, so the tide's drop doesn't fade at the water's edge.
const SEA_EDGE_M := 2.5


## A chunk column not made yet when the map is built (land the player is
## flying into): the seed alone says where the sea is, so its alpha is
## written now. Left as fresh water, the sea there stood at high water with
## the tide out, and river mouths beside it hung above it, until the map was
## next built (Kyle, 2026-12-23: "broken sea", "it fixed after sitting there").
func _flow_sea_ahead(ox: int, oz: int, cx: int, cz: int) -> void:
	var seas := Basins.seas_for(Rect2(cx * 16, cz * 16, 16, 16), world.world_seed, Sea.TIDE_REACH)
	if seas.is_empty():
		return
	var mid_d := Basins.sea_dist(seas, cx * 16 + 8.0, cz * 16 + 8.0, world.world_seed)
	if mid_d >= 32.0:
		return
	var open := mid_d < -(float(Snow.cfg().get("sea_ice_shore_m", 40.0)) + 32.0)
	var x0: int = cx * 16 - ox
	var z0: int = cz * 16 - oz
	for lz in 16:
		for lx in 16:
			var bi := ((x0 + lx) + (z0 + lz) * FLOW_WIN) * 4 + 3
			if open:
				_fj_bytes[bi] = 0
				continue
			var sdist := Basins.sea_dist(seas, cx * 16 + lx + 0.5, cz * 16 + lz + 0.5, world.world_seed)
			if sdist < SEA_EDGE_M:
				_fj_bytes[bi] = 0 if Sea.open_at_dist(minf(sdist, -0.01), cz * 16 + lz + 0.5, cx * 16 + lx + 0.5) else 128


## The current and water surface of chunk column (i, j) of the window whose
## north-west corner is (ox, oz), into the map being built.
func _flow_column(ox: int, oz: int, i: int, j: int) -> void:
	var cx := (ox >> 4) + i
	var cz := (oz >> 4) + j
	var col = world.column(Vector2i(cx, cz))
	if col == null:
		_flow_sea_ahead(ox, oz, cx, cz)
		return
	var w := FLOW_WIN
	var fl: PackedVector2Array = col[2]
	var hs: PackedInt32Array = col[0]
	var ts: PackedInt32Array = col[4]
	var x0: int = cx * 16 - ox
	var z0: int = cz * 16 - oz
	# The sea near this column (Basins.seas_for; empty inland): its water
	# takes no ice (alpha 0), or the sea's own by the shore in the far north
	# (alpha half; Sea.open_at_dist, question 2455).
	# One look at the column's middle settles most columns (all land, or all
	# open sea); only those on a shore line ask cell by cell.
	var seas := Basins.seas_for(Rect2(cx * 16, cz * 16, 16, 16), world.world_seed, Sea.TIDE_REACH)
	var whole := 255
	var by_cell := false
	# A river's last reach, at the sea's level, takes the tide with it
	# (alpha 192 to 255, Sea.tide_alpha): asked only of such water.
	var tidal := false
	# Dry land a storm surge can flood (StormSurge) runs inland in the map,
	# so the surge's water moves and never freezes over (question 4811).
	var surge_reach := float(StormSurge.cfg()["land_reach_m"])
	var inland := Vector2.ZERO
	if not seas.is_empty():
		var mid_d := Basins.sea_dist(seas, cx * 16 + 8.0, cz * 16 + 8.0, world.world_seed)
		var edge := float(Snow.cfg().get("sea_ice_shore_m", 40.0))
		if mid_d < -(edge + 32.0):
			whole = 0
		elif mid_d < maxf(32.0, surge_reach + 12.0):
			by_cell = true
			if mid_d > -32.0:
				inland = StormSurge.landward(world, cx * 16 + 8.0, cz * 16 + 8.0) * float(StormSurge.cfg()["flow_mps"])
		tidal = whole != 0 and mid_d < Sea.TIDE_REACH + 12.0
	# A hot spring's pool never freezes: its water is marked 254, a hair under
	# fresh water's 255, which the water shader reads as open (HotSprings).
	var hot_g := HotSprings.group_at(world, cx * 16, cz * 16) if world is VoxelWorld else PackedFloat32Array()
	var muddy := by_cell and Deltas.at(world, cx * 16 + 8.0, cz * 16 + 8.0) >= Deltas.MUDDY   # no rock pools or cliffs in a river's delta (Deltas)
	for lz in 16:
		for lx in 16:
			var ci := lx + lz * 16
			var f := fl[ci]
			var k := (x0 + lx) + (z0 + lz) * w
			var bi := k * 4
			var wet := ts[ci] > hs[ci] or (ts[ci] == hs[ci] and world.wet_over(col, ci, ts[ci]))
			_fj_bytes[bi + 3] = whole
			if by_cell or (tidal and wet and ts[ci] == Basins.SEA_LEVEL):
				var sdist := Basins.sea_dist(seas, cx * 16 + lx + 0.5, cz * 16 + lz + 0.5, world.world_seed)
				if sdist < 0.0:
					_fj_bytes[bi + 3] = 0 if Sea.open_at_dist(sdist, cz * 16 + lz + 0.5, cx * 16 + lx + 0.5) else 128
				elif wet and ts[ci] == Basins.SEA_LEVEL:
					# A tide pool on a rock shelf keeps its water (TidePools).
					_fj_bytes[bi + 3] = 255 if not muddy and (TidePools.pool_depth(cx * 16 + lx, cz * 16 + lz, world.world_seed, sdist) > 0.0 or SeaPlaces.lagoon_in(seas, cx * 16 + lx + 0.5, cz * 16 + lz + 0.5, sdist, world.world_seed) >= 0.0) else Sea.tide_alpha(sdist)
					if not muddy and sdist < TidePools.CAVE_REACH_M and TidePools.cliff_h(cx * 16 + lx + 0.5, cz * 16 + lz + 0.5, world.world_seed) >= TidePools.CLIFF_MIN:
						_fj_bytes[bi + 3] = 0 if Sea.open_at_dist(-0.01, cz * 16 + lz + 0.5, cx * 16 + lx + 0.5) else 128   # a sea cave's mouth: the sea's own water
				elif not wet and sdist < SEA_EDGE_M:
					# The beach beside the sea is marked as the sea is: the
					# shader reads this map smoothed, and a "no tide" cell of
					# sand beside the water left the sea's last row half
					# lowered, sloping up to the sand (Kyle, 2026-12-24).
					_fj_bytes[bi + 3] = 0 if Sea.open_at_dist(-0.01, cz * 16 + lz + 0.5, cx * 16 + lx + 0.5) else 128
				elif not wet and not muddy and sdist < TidePools.CAVE_REACH_M and TidePools.cliff_h(cx * 16 + lx + 0.5, cz * 16 + lz + 0.5, world.world_seed) >= TidePools.CLIFF_MIN:
					# A sea cliff's ground is marked as the sea, so a sea
					# cave's water under it takes the whole tide, out to its
					# walls (TidePools).
					_fj_bytes[bi + 3] = 0 if Sea.open_at_dist(-0.01, cz * 16 + lz + 0.5, cx * 16 + lx + 0.5) else 128
				if not wet and sdist >= SEA_EDGE_M and sdist < surge_reach:
					f = inland
			_fj_bytes[bi] = clampi(int(round((0.5 + f.x / (2.0 * FLOW_MAX)) * 255.0)), 0, 255)
			_fj_bytes[bi + 1] = clampi(int(round((0.5 + f.y / (2.0 * FLOW_MAX)) * 255.0)), 0, 255)
			_fj_bytes[bi + 2] = 0
			if wet and not hot_g.is_empty() and HotSprings.pool_dist(hot_g, cx * 16 + lx, cz * 16 + lz) <= 0.5:
				_fj_bytes[bi + 3] = 254
			if wet:
				_fj_tops[k] = ts[ci]
				_fj_wet.append(k)
	# The dug channels that run (WaterRaces) lie in what the generator made dry.
	var races: Dictionary = (world as VoxelWorld).race_water.get(Vector2i(cx, cz), {}) if world is VoxelWorld else {}
	for ci: int in races:
		var v: Vector2 = races[ci][1]
		var k := (x0 + (ci & 15)) + (z0 + (ci >> 4)) * w
		_fj_bytes[k * 4] = clampi(int(round((0.5 + v.x / (2.0 * FLOW_MAX)) * 255.0)), 0, 255)
		_fj_bytes[k * 4 + 1] = clampi(int(round((0.5 + v.y / (2.0 * FLOW_MAX)) * 255.0)), 0, 255)
		if _fj_tops[k] < 0:
			_fj_tops[k] = int(races[ci][0]) >> 1
			_fj_wet.append(k)


## Which made regions overlap the flow window at origin o (a new one there
## means new water to show; one made elsewhere doesn't).
func _flow_region_key(o: Vector2i) -> Array:
	var gen = world.get("gen")
	if gen == null:
		return [world.columns.size()]
	var key: Array = []
	var R := WorldGenerator.REGION
	for rz in range(floori(float(o.y) / R), floori(float(o.y + FLOW_WIN - 1) / R) + 1):
		for rx in range(floori(float(o.x) / R), floori(float(o.x + FLOW_WIN - 1) / R) + 1):
			var r := Vector2i(rx, rz)
			key.append(gen.region_in_map(r) and gen.is_built(r) and not gen.is_building(r))
	return key


## White water from 0 to 1 per column of a w x d window, given each column's
## water surface (`tops`, -1 where dry) and the wet columns (`wet`, indices):
## 1 at a column whose surface is a block or more above a wet neighbour's
## (the lip) and at that neighbour (the foot), fading over WHITE_REACH
## columns around them.
static func white_water(tops: PackedInt32Array, wet: PackedInt32Array, w: int, d: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(w * d)
	var steps := PackedInt32Array()
	_white_steps(tops, wet, w, d, 0, wet.size(), steps)
	_white_spread(tops, steps, w, d, 0, steps.size(), out)
	return out


## The wet columns wet[from..to) whose surface steps against a wet
## neighbour's, appended to `steps`.
static func _white_steps(tops: PackedInt32Array, wet: PackedInt32Array, w: int, d: int, from: int, to: int, steps: PackedInt32Array) -> void:
	for j in range(from, to):
		var k := wet[j]
		var t := tops[k]
		var x := k % w
		var z := k / w
		if (x + 1 < w and tops[k + 1] >= 0 and absi(tops[k + 1] - t) >= 1) \
				or (x > 0 and tops[k - 1] >= 0 and absi(tops[k - 1] - t) >= 1) \
				or (z + 1 < d and tops[k + w] >= 0 and absi(tops[k + w] - t) >= 1) \
				or (z > 0 and tops[k - w] >= 0 and absi(tops[k - w] - t) >= 1):
			steps.append(k)


## White water fading out over WHITE_REACH columns from steps[from..to),
## kept at the highest value in `out`.
static func _white_spread(tops: PackedInt32Array, steps: PackedInt32Array, w: int, d: int, from: int, to: int, out: PackedFloat32Array) -> void:
	for j in range(from, to):
		var k := steps[j]
		var x := k % w
		var z := k / w
		for dz in range(-WHITE_REACH, WHITE_REACH + 1):
			for dx in range(-WHITE_REACH, WHITE_REACH + 1):
				var xx := x + dx
				var zz := z + dz
				if xx < 0 or zz < 0 or xx >= w or zz >= d:
					continue
				var q := xx + zz * w
				if tops[q] < 0:
					continue
				var v := 1.0 - Vector2(dx, dz).length() / float(WHITE_REACH + 1)
				if v > out[q]:
					out[q] = v


## Is p so near the edge of the flow map being drawn (or past it) that the
## next one can't wait for spare time? With no time to spare a frame gives it
## a tenth of its budget, a minute or more for a map: a boat or a flight gets
## past the edge by then, where the tide and the current aren't known.
func _flow_late(p: Vector3) -> bool:
	var inside := Rect2(Vector2(_flow_drawn), Vector2(FLOW_WIN, FLOW_WIN)).grow(-FLOW_LATE_M)
	return not inside.has_point(Vector2(p.x, p.z))


func _flow_stale(p: Vector3) -> bool:
	if _flow_dirty or _flow_seed != world.world_seed or _flow_region_key(_flow_origin) != _flow_regions:
		return true
	var c := Vector2(_flow_origin) + Vector2(FLOW_WIN, FLOW_WIN) * 0.5
	return absf(p.x - c.x) > FLOW_WIN * 0.25 or absf(p.z - c.y) > FLOW_WIN * 0.25


func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_step(delta)
	FrameTimes.add("chunk meshes (ChunkRenderer)", t0)   # F10 report: where frame time goes


## The world was made again from a seed (a client joining a host): nothing
## drawn belongs to it. Every mesh goes, and what is in range is queued again;
## a chunk still with the mesh workers is meshed again when it comes back.
func _check_world() -> void:
	if world.times_made == _made:
		return
	_made = world.times_made
	for cc in _instances.keys():
		_set_mesh(cc, null)
	for cc in _pieces.keys():
		_set_pieces(cc, PackedInt32Array())
	_meshed.clear()
	_col_done.clear()
	_pending.clear()
	_dirty_time.clear()
	_old_flight = _in_flight.duplicate()
	_focus_col = Vector2i(-99999, -99999)


func _process_step(_delta: float) -> void:
	_check_world()
	var fp := Vector3(512.0, 0.0, 512.0)   # no focus (tests): the first 1024 m map
	if focus_node != null and is_instance_valid(focus_node):
		fp = WorldOrigin.world_of(focus_node)
	# One flow map is built at a time; a change while it is built starts the
	# next one after it.
	if _fj_phase < 0 and _flow_stale(fp):
		_start_flow(fp)
	if _fj_phase >= 0:
		var tf := Time.get_ticks_usec()
		# From the frame's shared background budget, unless it is late.
		_flow_step(FLOW_BUDGET_US if _flow_late(fp) else FrameBudget.take(FLOW_BUDGET_US))
		FrameBudget.spend(tf)
	if focus_node != null and is_instance_valid(focus_node):
		stream_around(WorldOrigin.world_of(focus_node))
	_collect_dirty()
	# What the workers finished first, so their places are free for this
	# frame's chunks: with the upload after it, a chunk held its place for
	# two frames and half the mesh workers' frames went unused (the land
	# loading pass, 2026-12-28).
	_upload(upload_budget)
	_dispatch()
	if focus_node != null and is_instance_valid(focus_node):
		var tg := Time.get_ticks_usec()
		_step_groups(WorldOrigin.world_of(focus_node))
		tg = FrameTimes.lap("chunk meshes: ground groups", tg)
		_step_culling(_camera_pos(WorldOrigin.world_of(focus_node)))
		FrameTimes.add("chunk meshes: hidden chunks", tg)


## Metres around the focus that get meshed.
func stream_radius() -> float:
	return view_distance + STREAM_MARGIN


## True if chunk cc is close enough to the focus to be meshed (always, with
## no focus).
func _wanted(cc: Vector3i, extra := 0.0) -> bool:
	if focus_node == null or not is_instance_valid(focus_node):
		return true
	return _col_dist(cc, WorldOrigin.world_of(focus_node)) <= stream_radius() + extra


## Horizontal distance from p to the nearest point of chunk cc's column.
static func _col_dist(cc: Vector3i, p: Vector3) -> float:
	var x0 := cc.x * VoxelDefs.CHUNK
	var z0 := cc.z * VoxelDefs.CHUNK
	var dx := maxf(0.0, maxf(x0 - p.x, p.x - (x0 + VoxelDefs.CHUNK)))
	var dz := maxf(0.0, maxf(z0 - p.z, p.z - (z0 + VoxelDefs.CHUNK)))
	return sqrt(dx * dx + dz * dz)


## When the focus enters another chunk column: queue the chunks that came
## into range (nearest first) and free the meshes that fell out of it.
func stream_around(p: Vector3) -> void:
	var col := Vector2i(floori(p.x / VoxelDefs.CHUNK), floori(p.z / VoxelDefs.CHUNK))
	if col == _focus_col:
		return
	_focus_col = col
	var keep := stream_radius() + UNLOAD_MARGIN
	for cc in _meshed.keys():
		if _col_dist(cc, p) > keep:
			_meshed.erase(cc)
			_col_done.erase(Vector2i(cc.x, cc.z))
			_set_mesh(cc, null)
	# Queue what came into range and drop what fell out of it, nearest first.
	# With thousands queued while walking, a script comparator in the sort
	# took 40-70 ms each time the focus crossed into another column (the walk
	# test's slow frames, 2026-12-22): distances are worked out once a column
	# and the order comes from a packed sort of distance-and-index keys.
	var kept: Array = []
	var dist := PackedFloat32Array()
	var queued := {}
	for cc in _pending:
		var d := _col_dist(cc, p)
		if d <= keep and not queued.has(cc):
			kept.append(cc)
			# A chunk meshed again only for its arrays (its group wants to
			# join) is drawn already: new land goes first.
			dist.append(d + REFETCH_LATER_M if _refetch.has(cc) else d)
			queued[cc] = true
	var r := ceili(stream_radius() / VoxelDefs.CHUNK) + 1
	var reach := stream_radius()
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var cx := col.x + dx
			var cz := col.y + dz
			if not world.in_map_column(cx, cz):
				continue
			var d := _col_dist(Vector3i(cx, 0, cz), p)
			if d > reach:
				continue
			# A column meshed to its top already is passed whole, and the
			# others only up to their top chunk: the sky above it (most of the
			# 384 blocks) has nothing to draw (`VoxelWorld.levels_ahead`).
			var c2 := Vector2i(cx, cz)
			if _col_done.has(c2):
				continue
			var done := world.filled.has(c2)
			for cy in world.levels_ahead(cx, cz):
				var cc := Vector3i(cx, cy, cz)
				if _meshed.has(cc):
					continue
				done = false
				if _in_flight.has(cc) or queued.has(cc):
					continue
				kept.append(cc)
				dist.append(d)
				queued[cc] = true
			if done:
				_col_done[c2] = true
	_pending = nearest_first(kept, dist)


## `coords` ordered by `dist` (one each), nearest first; equal distances keep
## their order. A packed sort of (millimetres << 20 | index) keys, as a
## comparator in script is far slower for thousands of coords.
static func nearest_first(coords: Array, dist: PackedFloat32Array) -> Array:
	var n := coords.size()
	var keys := PackedInt64Array()
	keys.resize(n)
	for i in n:
		keys[i] = (int(dist[i] * 1000.0) << 20) | i
	keys.sort()
	var out: Array = []
	out.resize(n)
	for i in n:
		out[i] = coords[keys[i] & 0xFFFFF]
	return out


func pending_count() -> int:
	return _pending.size() + _in_flight.size() + _results.size()


func _collect_dirty() -> void:
	var now := Time.get_ticks_usec()
	for cc in world.pop_dirty():
		_meshed.erase(cc)
		_col_done.erase(Vector2i(cc.x, cc.z))
		if not _wanted(cc, UNLOAD_MARGIN):
			# Out of range: drop its old mesh; it is meshed again on approach.
			_set_mesh(cc, null)
			continue
		if not _dirty_time.has(cc):
			_dirty_time[cc] = now
		if not _pending.has(cc):
			# A chunk that is drawn shows its old picture until it is meshed
			# again (a player's edit): ahead of the land still coming in.
			if _instances.has(cc):
				_pending.push_front(cc)
			else:
				_pending.append(cc)


## Hand queued chunks to the mesh workers. A chunk whose columns (its own
## and the four beside it) aren't filled yet: while following a focus, they
## are filled on the worker threads first, a batch at a time, and the chunk
## waits its turn in the queue (the frame hitches pass, 2026-12-19: filling
## them here held a frame up to ~95 ms); `now` (flush), or no focus, fills
## them on this thread, at most FILL_BUDGET a call.
func _dispatch(now := false) -> void:
	var ahead := not now and focus_node != null and is_instance_valid(focus_node)
	var t0 := Time.get_ticks_usec()
	# The last batch is in and finished: the next can start (not while a
	# region step waits for the workers to run out). Its columns are finished
	# a few a frame, from the shared budget.
	var idle := false
	if ahead:
		idle = world.prefill_poll_some(FrameBudget.take(FINISH_BUDGET_US), FINISH_MIN)
		FrameBudget.spend(t0)
		idle = idle and not world.fills_held()
	var batch: Array = []
	var waiting := 0
	var i := 0
	var fills := 0
	var region_waits := 0
	var wait_x := -99999   # the chunk column last found waiting: its other chunks (next in the queue) wait with it
	var wait_z := -99999
	while i < _pending.size():
		# With every mesh worker busy the look goes on only to gather the
		# next batch of columns to fill.
		var full := _in_flight.size() >= max_in_flight
		if full and (not idle or batch.size() >= fill_batch):
			break
		var cc: Vector3i = _pending[i]
		if _in_flight.has(cc) or (cc.x == wait_x and cc.z == wait_z):
			i += 1
			continue
		if ahead and not idle and not world.mesh_columns_made(cc):
			# Looking at a chunk makes it, which waits for a fill still
			# running (VoxelWorld._chunk_raw): leave it until the fill is in.
			i += 1
			waiting += 1
			wait_x = cc.x
			wait_z = cc.z
			if waiting >= FILL_SCAN:
				break
			continue
		var need := world.columns_to_fill(cc)
		if need > 0 and ahead:
			var cols := world.mesh_columns_unfilled(cc)
			if world.regions_ready(cols):
				if idle and batch.size() < fill_batch:
					for col in cols:
						if not batch.has(col):
							batch.append(col)
				i += 1
				waiting += 1
				wait_x = cc.x
				wait_z = cc.z
				if waiting >= FILL_SCAN:
					break   # the rest of the queue is further out still
				continue
			if world.regions_coming(cols):
				# Its region is still being made in the background: the
				# chunk waits for it (the land shows a little late) rather
				# than have the region made in this frame, a stop of seconds.
				i += 1
				region_waits += 1
				wait_x = cc.x
				wait_z = cc.z
				if region_waits >= REGION_SCAN:
					break
				continue
		if full:
			i += 1
			waiting += 1
			wait_x = cc.x
			wait_z = cc.z
			if waiting >= FILL_SCAN:
				break
			continue
		# Filling a column from the generator costs a few ms: at most
		# FILL_BUDGET a frame (always at least one chunk's worth).
		if need > 0 and fills > 0 and fills + need > FILL_BUDGET:
			i += 1
			continue
		fills += need
		_pending.remove_at(i)
		if not world.chunk_needs_mesh(cc):
			_set_mesh(cc, null)
			_meshed[cc] = true
			_dirty_time.erase(cc)
			_skip_conn(cc)
			continue
		_in_flight[cc] = true
		var snap := world.snapshot_for_mesh(cc)
		_send(snap)
		if ahead and Time.get_ticks_usec() - t0 >= SEND_BUDGET_US:
			break
	if not batch.is_empty():
		world.prefill_start(batch)


## A chunk the mesher skips is open all through (all air) or shut (all opaque).
func _skip_conn(cc: Vector3i) -> void:
	var c := world.chunk_at(cc)
	culling.set_conn(cc, 0 if c != null and c.is_all_opaque() else ChunkVisibility.ALL)


## Hand a snapshot to the mesh lanes: at most `max_lanes` worker tasks, each
## meshing queued snapshots one after another until none is left, so a lane
## goes straight on to its next chunk instead of waiting for the next frame
## to be given one, and the mesher never takes more threads than its share
## (the land loading pass, asked for by Kyle, 2026-12-28).
## High priority: the pool runs low priority tasks on under a third of its
## threads (`low_priority_thread_ratio`: one of four), which held new land's
## meshes to one thread.
func _send(snap: Dictionary) -> void:
	_mutex.lock()
	_lane_queue.append(snap)
	var start := _lanes < max_lanes
	if start:
		_lanes += 1
	_mutex.unlock()
	if start:
		_tasks.append(WorkerThreadPool.add_task(_lane, true, "mesh"))


## One mesh lane (worker thread side): mesh queued snapshots until none is left.
func _lane() -> void:
	while true:
		_mutex.lock()
		if _lane_queue.is_empty():
			_lanes -= 1
			_mutex.unlock()
			return
		var snap: Dictionary = _lane_queue.pop_front()
		_mutex.unlock()
		_deliver(snap, ChunkMesher.build(snap))


## Release finished worker tasks.
func _reap_tasks() -> void:
	var i := 0
	while i < _tasks.size():
		if WorkerThreadPool.is_task_completed(_tasks[i]):
			WorkerThreadPool.wait_for_task_completion(_tasks[i])
			_tasks.remove_at(i)
		else:
			i += 1


## Leaving the tree (quitting): wait for meshing still running, which would
## otherwise deliver into a freed renderer and crash the exit (signal 11).
func _exit_tree() -> void:
	for t in _tasks:
		WorkerThreadPool.wait_for_task_completion(t)
	_tasks.clear()
	groups.wait_all()
	culling.wait()


## Queue a mesh result for upload (worker thread side).
func _deliver(snap: Dictionary, res: Dictionary) -> void:
	if not res.has("coord"):
		# The mesher failed: hand back a stale result so the chunk is queued
		# again instead of staying in flight (and never meshed) forever.
		res = {"coord": snap["coord"], "version": -1}
	_mutex.lock()
	_results.append(res)
	_mutex.unlock()


func _upload(budget: int) -> void:
	_reap_tasks()
	_mutex.lock()
	var take := _results.slice(0, budget)
	_results = _results.slice(budget)
	_mutex.unlock()
	for res in take:
		var cc: Vector3i = res["coord"]
		_in_flight.erase(cc)
		var c := world.chunk_at(cc)
		var old := _old_flight.erase(cc)   # meshed from the world before it was made again
		if old or res["version"] != c.version:
			if not _pending.has(cc):
				_pending.append(cc)
			continue
		if not _wanted(cc, UNLOAD_MARGIN):
			continue   # left behind while it was meshed
		_apply(res)
		if _dirty_time.has(cc):
			edit_latency_ms = (Time.get_ticks_usec() - int(_dirty_time[cc])) / 1000.0
			_dirty_time.erase(cc)


func _apply(res: Dictionary) -> void:
	var cc: Vector3i = res["coord"]
	_meshed[cc] = true
	last_mesh_ms = res["ms"]
	mesh_ms_samples.append(res["ms"])
	if mesh_ms_samples.size() > 256:
		mesh_ms_samples.remove_at(0)
	var op: Array = res["opaque"]
	var wa: Array = res["water"]
	_set_pieces(cc, res.get("pieces", PackedInt32Array()))
	culling.set_conn(cc, int(res.get("conn", ChunkVisibility.ALL)))
	if op.is_empty() and wa.is_empty():
		_set_mesh(cc, null, true)
		return
	var mesh := ArrayMesh.new()
	if not op.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, op)
		mesh.surface_set_material(mesh.get_surface_count() - 1, opaque_material)
	if not wa.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, wa)
		mesh.surface_set_material(mesh.get_surface_count() - 1, water_material)
	_set_mesh(cc, mesh)
	_bounds[cc] = mesh.get_aabb()
	var mid: Variant = null
	if not op.is_empty():
		mid = Vector3(cc * VoxelDefs.CHUNK) + mesh.get_aabb().get_center()
	groups.set_chunk(cc, mid)
	_refetch.erase(cc)
	if groups.keeps(GroundGroups.group_of(cc)):
		_arrays[cc] = [op, wa]
	else:
		_arrays.erase(cc)
	if groups.is_drawn(cc):
		_show_water_only(cc)
	var g := GroundGroups.group_of(cc)
	if _unjoin.has(g):
		(_unjoin[g] as Dictionary)[cc] = mesh   # this one is ready already
	total_tris += int(res["tris"]) - int(_tris.get(cc, 0))
	_tris[cc] = int(res["tris"])


## A chunk's building pieces drawn from Block's models (the mesher leaves
## them out and lists them), replacing the chunk's old ones.
func _set_pieces(cc: Vector3i, pieces: PackedInt32Array) -> void:
	var old: Node3D = _pieces.get(cc)
	if old != null:
		old.queue_free()
		_pieces.erase(cc)
	var node := PieceModels.build(pieces)
	if node == null:
		return
	node.position = Vector3(cc * VoxelDefs.CHUNK)
	for c in node.get_children():
		(c as GeometryInstance3D).visibility_range_end = view_distance
	add_child(node)
	_pieces[cc] = node


func _set_mesh(cc: Vector3i, mesh: ArrayMesh, keep_pieces := false) -> void:
	var mi: MeshInstance3D = _instances.get(cc)
	if mesh == null:
		if not keep_pieces:
			_set_pieces(cc, PackedInt32Array())
		if mi != null:
			mi.queue_free()
			_instances.erase(cc)
		total_tris -= int(_tris.get(cc, 0))
		_tris.erase(cc)
		_arrays.erase(cc)
		_bounds.erase(cc)
		_refetch.erase(cc)
		groups.set_chunk(cc, null)
		var g := GroundGroups.group_of(cc)
		if _unjoin.has(g):
			(_unjoin[g] as Dictionary).erase(cc)
		return
	if mi == null:
		mi = MeshInstance3D.new()
		mi.position = Vector3(cc * VoxelDefs.CHUNK)
		mi.visibility_range_end = view_distance
		mi.extra_cull_margin = 5.0   # the sea's waves stand over its mesh (SeaWaves)
		add_child(mi)
		_instances[cc] = mi
	mi.mesh = mesh
	mi.custom_aabb = AABB()
	mi.visible = true
	mi.cast_shadow = _cast(cc)


func set_view_distance(d: float) -> void:
	view_distance = d
	_focus_col = Vector2i(-99999, -99999)   # rescan what is in range
	for mi in _instances.values():
		(mi as MeshInstance3D).visibility_range_end = d
	for n in _pieces.values():
		for c in (n as Node3D).get_children():
			(c as GeometryInstance3D).visibility_range_end = d


func set_shadows(on: bool) -> void:
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadows = on
	for cc in _instances:
		_refresh_cast(cc)
	for n in _pieces.values():
		for c in (n as Node3D).get_children():
			(c as GeometryInstance3D).cast_shadow = mode
	for n in groups._nodes.values():
		(n as MeshInstance3D).cast_shadow = mode
	for g in groups._hidden_nodes:
		var hmi: MeshInstance3D = groups._hidden_nodes[g]
		if hmi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			hmi.cast_shadow = mode   # drawn normally until its group is joined again (_group_chunk_seen)


## Where the camera is (the engine measures visibility ranges from it), or
## the focus without one.
func _camera_pos(focus: Vector3) -> Vector3:
	var vp := get_viewport()
	var c3 := vp.get_camera_3d() if vp != null else null
	return WorldOrigin.world_of(c3) if c3 != null else focus


## Chunks the camera can't see (ChunkCulling) are drawn for their shadows
## only: they leave the passes that draw what the camera sees, and still
## cast the shadows they cast on what it does see.
func _step_culling(cam: Vector3) -> void:
	_cam_cc = ChunkCulling.cam_chunk(cam)
	if not cull_hidden:
		for cc in culling.clear():
			_refresh_cast(cc)
		for g in groups.hidden_in.keys():
			for cc in groups.hidden_in[g]:
				_group_chunk_seen(cc)
		return
	for cc in culling.step(cam, view_distance):
		_refresh_cast(cc)
		if groups.is_drawn(cc):
			_group_chunk_seen(cc)


func _cast(cc: Vector3i) -> GeometryInstance3D.ShadowCastingSetting:
	if cull_hidden and culling.hidden(cc, _cam_cc):
		return GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _refresh_cast(cc: Vector3i) -> void:
	var mi: MeshInstance3D = _instances.get(cc)
	if mi != null:
		mi.cast_shadow = _cast(cc)


## Chunks drawn for their shadows only because the camera can't see them.
func hidden_chunk_count() -> int:
	var n := 0
	for cc in _instances:
		if (_instances[cc] as MeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			n += 1
	return n


## Groups of chunks in the middle distance drawn as one mesh (GroundGroups):
## split those no longer safe to join, start joins on the workers and swap
## finished ones in.
func _step_groups(focus: Vector3) -> void:
	var cam := _camera_pos(focus)
	if not join_ground:
		for g in groups.drawn.keys():
			_split(g, true)
		groups._want.clear()
		groups._dirty.clear()
		groups._seen_dirty.clear()
		groups.recheck()
		return
	var split: Array = groups.check(cam, focus, view_distance)
	for g in split[0]:
		_split(g, true)
	for g in split[1]:
		if groups.drawn.has(g) and not _unjoin.has(g):
			_unjoin[g] = {}
	var made := 0
	for g in _unjoin.keys():
		if made < GroundGroups.SPLIT_MESHES:
			made += _split(g, false, GroundGroups.SPLIT_MESHES - made)
	for g in groups.to_build():
		if groups.room() <= 0:
			break
		var parts: Array = []
		var members := {}
		var hparts: Array = []   # chunks the camera can't see: the group's shadow-only mesh (question 1552)
		var hidden := {}
		var missing := false
		for cc in groups._chunks[g]:
			if not _arrays.has(cc):
				# Let go while far: meshed again (on the workers) for its arrays.
				missing = true
				if not _refetch.has(cc) and not _in_flight.has(cc) and not _pending.has(cc):
					_refetch[cc] = true
					_pending.append(cc)
				continue
			var a: Array = _arrays[cc]
			if (a[0] as Array).is_empty():
				continue
			members[cc] = true
			if cull_hidden and culling.hidden(cc, _cam_cc):
				hparts.append([Vector3(cc * VoxelDefs.CHUNK), a[0]])
				hidden[cc] = true
			else:
				parts.append([Vector3(cc * VoxelDefs.CHUNK), a[0]])
		if not missing:
			groups.start(g, parts, members, hparts, hidden)
	for r in groups.take_results():
		_join(r[0], r[1], r[2], r[3], r[4])
	# Let go of the arrays of chunks no group can join soon.
	if groups.checked and cam.distance_to(_drop_cam) >= DROP_M:
		_drop_cam = cam
		for cc in _arrays.keys():
			if not groups.keeps(GroundGroups.group_of(cc)):
				_arrays.erase(cc)


## A finished join: its node draws `members`, whose own nodes keep only water;
## `arrays` are the chunks the camera could see, `harrays` the `hidden` ones,
## drawn by a child node for shadows only (question 1552).
func _join(g: Vector2i, arrays: Array, members: Dictionary, harrays: Array = [], hidden: Dictionary = {}) -> void:
	_unjoin.erase(g)
	var old: Dictionary = groups.drawn.get(g, {})
	for cc in old:
		if not members.has(cc):
			_show_whole(cc, _whole_mesh(cc))
	var mi: MeshInstance3D = groups._nodes.get(g)
	var seen := not (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty()
	var unseen := not harrays.is_empty() and not (harrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty()
	if not seen and not unseen:
		if mi != null:
			mi.queue_free()
			groups._nodes.erase(g)
		groups.drawn.erase(g)
		groups.hidden_in.erase(g)
		groups._hidden_nodes.erase(g)
		return
	if mi == null:
		mi = MeshInstance3D.new()
		mi.position = Vector3(g.x * GroundGroups.GROUP * VoxelDefs.CHUNK, 0, g.y * GroundGroups.GROUP * VoxelDefs.CHUNK)
		add_child(mi)
		groups._nodes[g] = mi
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.mesh = _group_mesh(arrays) if seen else null
	var hmi: MeshInstance3D = groups._hidden_nodes.get(g)
	if unseen:
		if hmi == null:
			hmi = MeshInstance3D.new()
			hmi.name = "Hidden"
			mi.add_child(hmi)
			groups._hidden_nodes[g] = hmi
		hmi.mesh = _group_mesh(harrays)
		# A chunk may have come into sight while the join ran: then the
		# whole shadow-only mesh is drawn until the group is joined again.
		var still := true
		for cc in hidden:
			still = still and cull_hidden and culling.hidden(cc, _cam_cc)
		if still:
			hmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		else:
			hmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			groups.changed(g)
		groups.hidden_in[g] = hidden
	else:
		if hmi != null:
			hmi.queue_free()
			groups._hidden_nodes.erase(g)
		groups.hidden_in.erase(g)
	groups.drawn[g] = members
	for cc in members:
		_show_water_only(cc)


func _group_mesh(arrays: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, opaque_material)
	return mesh


## A chunk of a joined group was found seen or hidden again: if that no
## longer matches the mesh it is in, the group is joined again, and a chunk
## that came into sight while in the shadow-only mesh is drawn at once by
## drawing that whole mesh normally until then (question 1552).
func _group_chunk_seen(cc: Vector3i) -> void:
	var g := GroundGroups.group_of(cc)
	var in_hidden: bool = groups.hidden_in.has(g) and (groups.hidden_in[g] as Dictionary).has(cc)
	var hidden_now := cull_hidden and culling.hidden(cc, _cam_cc)
	if in_hidden == hidden_now:
		return
	groups.changed(g)
	if in_hidden:
		var hmi: MeshInstance3D = groups._hidden_nodes.get(g)
		if hmi != null:
			hmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Back to single chunks: makes the chunks' own meshes again, at most `budget`
## of them (all with `now`), and once all are made swaps them in for the
## group's node. Returns how many it made.
func _split(g: Vector2i, now: bool, budget := 0) -> int:
	var made := 0
	if groups.drawn.has(g):
		var ready: Dictionary = _unjoin.get(g, {})
		_unjoin[g] = ready
		for cc in groups.drawn[g]:
			if ready.has(cc):
				continue
			if not now and made >= budget:
				return made
			ready[cc] = _whole_mesh(cc)
			made += 1
		for cc in ready:
			_show_whole(cc, ready[cc])
	_unjoin.erase(g)
	groups.drawn.erase(g)
	groups.hidden_in.erase(g)
	groups._hidden_nodes.erase(g)   # a child of the group's node
	var mi: MeshInstance3D = groups._nodes.get(g)
	if mi != null:
		mi.queue_free()
		groups._nodes.erase(g)
	return made


## A chunk's whole mesh made again from its arrays.
func _whole_mesh(cc: Vector3i) -> ArrayMesh:
	var a: Array = _arrays.get(cc, [[], []])
	var op: Array = a[0]
	var wa: Array = a[1]
	if op.is_empty() and wa.is_empty():
		return null
	var mesh := ArrayMesh.new()
	if not op.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, op)
		mesh.surface_set_material(mesh.get_surface_count() - 1, opaque_material)
	if not wa.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, wa)
		mesh.surface_set_material(mesh.get_surface_count() - 1, water_material)
	return mesh


## A chunk drawn by its group: its own node keeps only its water, with the
## whole chunk's bounds so the engine hides and sorts it as before; its own
## opaque mesh is let go.
func _show_water_only(cc: Vector3i) -> void:
	var mi: MeshInstance3D = _instances.get(cc)
	if mi == null:
		return
	var wa: Array = (_arrays.get(cc, [[], []]) as Array)[1]
	if wa.is_empty():
		mi.mesh = null
		mi.visible = false
		return
	var water := ArrayMesh.new()
	water.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, wa)
	water.surface_set_material(0, water_material)
	mi.mesh = water
	mi.custom_aabb = _bounds.get(cc, AABB())
	mi.visible = true


func _show_whole(cc: Vector3i, mesh: ArrayMesh) -> void:
	var mi: MeshInstance3D = _instances.get(cc)
	if mi == null or mesh == null:
		return
	mi.mesh = mesh
	mi.custom_aabb = AABB()
	mi.visible = true


func group_count() -> int:
	return groups.group_count()


func merged_chunk_count() -> int:
	return groups.joined_chunk_count()


func chunk_mesh_count() -> int:
	return _instances.size()


## Synchronous build of everything queued (startup, headless tests, the
## benchmark): with a focus node, the chunks in range of it; without one,
## every chunk. Uses all worker threads and blocks until done.
func build_all_now() -> Dictionary:
	_check_world()
	if focus_node != null and is_instance_valid(focus_node):
		_focus_col = Vector2i(-99999, -99999)
		stream_around(WorldOrigin.world_of(focus_node))
	_collect_dirty()
	var t0 := Time.get_ticks_usec()
	# Fill the columns these chunks and their neighbours need on all threads
	# first (the world fills a column's blocks only when first touched).
	var cols := {}
	for cc in _pending:
		for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			cols[Vector2i(cc.x, cc.z) + d] = true
	world.prefill(cols.keys())
	var work: Array = []
	for cc in _pending:
		LoadProgress.at(0.6)
		if world.chunk_needs_mesh(cc):
			work.append(world.snapshot_for_mesh(cc))
		else:
			_set_mesh(cc, null)
			_meshed[cc] = true
			_skip_conn(cc)
	_pending.clear()
	var results: Array = []
	results.resize(work.size())
	var job := func(i: int) -> void:
		results[i] = ChunkMesher.build(work[i])
	var gid := WorkerThreadPool.add_group_task(job, work.size(), WorkerThreads.count(), true, "mesh_all")
	LoadProgress.wait_group(gid, work.size(), 0.6, 0.9)
	var t1 := Time.get_ticks_usec()
	var cpu_ms := 0.0
	for r in results:
		cpu_ms += r["ms"]
		_apply(r)
		LoadProgress.at(0.95)
	_dirty_time.clear()
	# The water's flow map too, when the focus is far from the one built
	# (a load, a join or an F6 jump): built a little each frame it took a
	# minute or more after a jump to the sea, while the frame's background
	# time went to the new land, and until then the sea there was drawn as
	# still fresh water outside the old map: no swell, no tide and no white
	# caps while swimming and boats felt them (Kyle, 2026-12-25: "the water
	# texture freezes not the hit box"). Behind the loading screen it costs
	# about 0.4 to 0.7 s.
	if focus_node != null and is_instance_valid(focus_node) and _flow_stale(WorldOrigin.world_of(focus_node)):
		LoadProgress.at(0.97)
		refresh_flow(WorldOrigin.world_of(focus_node))
	return {"chunks_meshed": work.size(), "wall_ms": (t1 - t0) / 1000.0,
		"upload_ms": (Time.get_ticks_usec() - t1) / 1000.0, "cpu_ms_total": cpu_ms, "tris": total_tris}


## Block until everything queued is uploaded (used after load).
func flush() -> void:
	_check_world()
	while pending_count() > 0:
		_collect_dirty()
		_dispatch(true)
		_upload(1000)
		OS.delay_msec(1)
