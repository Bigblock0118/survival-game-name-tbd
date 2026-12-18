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
var _flow_seed := -1              # world seed the flow map was built for
var _flow_cols := -1              # world.columns.size() then (new regions change it)
var _flow_origin := Vector2i.ZERO # the flow window's north-west corner
const WHITE_REACH := 3            # columns white water spreads from a step in the surface
const FLOW_WIN := 1024            # metres across the flow window (a multiple of 128)
var view_distance := 160.0
var upload_budget := 24          # meshes uploaded per frame
var max_in_flight := WorkerThreads.count()   # 1 while the debugger is attached

## The node meshes stream around (the local player); null meshes everything.
var focus_node: Node3D = null
const STREAM_MARGIN := 32.0      # metres meshed beyond the view distance
const UNLOAD_MARGIN := 48.0      # and kept a little further, so turning back doesn't remesh
var _focus_col := Vector2i(-99999, -99999)   # chunk column of the last scan
var _meshed := {}                # Vector3i -> true: meshed (with or without a mesh) and current
var _instances := {}             # Vector3i -> MeshInstance3D
var _tris := {}                  # Vector3i -> int
var _pieces := {}                # Vector3i -> Node3D of building pieces drawn from models (PieceModels)
var _in_flight := {}             # Vector3i -> true
var _pending: Array = []         # coords waiting for a worker
var _results: Array = []
var _mutex := Mutex.new()
var _tasks: Array[int] = []      # worker tasks not yet waited for (freed with them on exit)

# stats
var total_tris := 0
var last_mesh_ms := 0.0
var mesh_ms_samples: Array[float] = []
var edit_latency_ms := 0.0       # dirty -> uploaded, last edit
var _dirty_time := {}            # Vector3i -> ticks usec when first queued


func _init(w: VoxelWorld) -> void:
	world = w
	name = "ChunkRenderer"
	# Block faces sample the texture array (BlockTextures); untextured
	# materials use layer 0 (white) times their flat vertex colour.
	opaque_material = ShaderMaterial.new()
	opaque_material.shader = load(BLOCK_SHADER)
	opaque_material.set_shader_parameter("blocks", BlockTextures.texture_array())
	# Water ripples drift with the generator's current (moving water).
	water_material = ShaderMaterial.new()
	water_material.shader = load(WATER_SHADER)
	water_material.set_shader_parameter("flow_max", FLOW_MAX)
	if world.has_signal("flow_changed"):   # dams (world generation's branch)
		world.connect("flow_changed", func(_r) -> void: _flow_cols = -1)
	refresh_flow(Vector3(512.0, 0.0, 512.0))


## Upload the world's current as a flow map for the water shader: a
## window of FLOW_WIN metres around `center` (the map no longer has a fixed
## size, world generation phase 2). Rebuilt when the focus leaves the middle
## of the window, when new column data is made (regions built on demand),
## when the world says its flow changed (`flow_changed`, dams) or when the
## world is generated from another seed. RG is the current; B is white water
## (`white_water`): where the surface steps down to a neighbour's, fading
## over WHITE_REACH columns, or the world's own `spill_at` where it has one.
func refresh_flow(center := Vector3.ZERO) -> void:
	var w := FLOW_WIN
	var d := FLOW_WIN
	_flow_seed = world.world_seed
	_flow_cols = world.columns.size()
	var ox := floori((center.x - FLOW_WIN * 0.5) / 128.0) * 128
	var oz := floori((center.z - FLOW_WIN * 0.5) / 128.0) * 128
	_flow_origin = Vector2i(ox, oz)
	if not world.has_column_data():
		return
	var bytes := PackedByteArray()
	bytes.resize(w * d * 3)
	bytes.fill(128)   # still water where no column is loaded
	var tops := PackedInt32Array()
	tops.resize(w * d)
	tops.fill(-1)     # water surface y per column, -1 where dry
	var wet := PackedInt32Array()
	for cz in range(oz >> 4, (oz + d) >> 4):
		for cx in range(ox >> 4, (ox + w) >> 4):
			var col = world.columns.get(Vector2i(cx, cz))
			if col == null:
				continue
			var fl: PackedVector2Array = col[2]
			var hs: PackedInt32Array = col[0]
			var ts: PackedInt32Array = col[4]
			var x0: int = cx * 16 - ox
			var z0: int = cz * 16 - oz
			for lz in 16:
				for lx in 16:
					var ci := lx + lz * 16
					var f := fl[ci]
					var k := (x0 + lx) + (z0 + lz) * w
					var i := k * 3
					bytes[i] = clampi(int(round((0.5 + f.x / (2.0 * FLOW_MAX)) * 255.0)), 0, 255)
					bytes[i + 1] = clampi(int(round((0.5 + f.y / (2.0 * FLOW_MAX)) * 255.0)), 0, 255)
					bytes[i + 2] = 0
					if ts[ci] > hs[ci]:
						tops[k] = ts[ci]
						wet.append(k)
	var white := white_water(tops, wet, w, d)
	var spill := world.has_method("spill_at")
	for k in wet:
		var b := white[k]
		if spill:
			b = maxf(b, float(world.call("spill_at", ox + k % w, oz + k / w)))
		bytes[k * 3 + 2] = clampi(int(round(b * 255.0)), 0, 255)
	var img := Image.create_from_data(w, d, false, Image.FORMAT_RGB8, bytes)
	water_material.set_shader_parameter("flow", ImageTexture.create_from_image(img))
	water_material.set_shader_parameter("world_size", Vector2(w, d))
	water_material.set_shader_parameter("flow_origin", Vector2(ox, oz))


## White water from 0 to 1 per column of a w x d window, given each column's
## water surface (`tops`, -1 where dry) and the wet columns (`wet`, indices):
## 1 at a column whose surface is a block or more above a wet neighbour's
## (the lip) and at that neighbour (the foot), fading over WHITE_REACH
## columns around them.
static func white_water(tops: PackedInt32Array, wet: PackedInt32Array, w: int, d: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(w * d)
	var steps := PackedInt32Array()
	for k in wet:
		var t := tops[k]
		var x := k % w
		var z := k / w
		if (x + 1 < w and tops[k + 1] >= 0 and absi(tops[k + 1] - t) >= 1) \
				or (x > 0 and tops[k - 1] >= 0 and absi(tops[k - 1] - t) >= 1) \
				or (z + 1 < d and tops[k + w] >= 0 and absi(tops[k + w] - t) >= 1) \
				or (z > 0 and tops[k - w] >= 0 and absi(tops[k - w] - t) >= 1):
			steps.append(k)
	for k in steps:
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
	return out


func _flow_stale(p: Vector3) -> bool:
	if _flow_seed != world.world_seed or _flow_cols != world.columns.size():
		return true
	var c := Vector2(_flow_origin) + Vector2(FLOW_WIN, FLOW_WIN) * 0.5
	return absf(p.x - c.x) > FLOW_WIN * 0.25 or absf(p.z - c.y) > FLOW_WIN * 0.25


func _process(_delta: float) -> void:
	var fp := Vector3(512.0, 0.0, 512.0)   # no focus (tests): the first 1024 m map
	if focus_node != null and is_instance_valid(focus_node):
		fp = focus_node.global_position
	if _flow_stale(fp):
		refresh_flow(fp)
	if focus_node != null and is_instance_valid(focus_node):
		stream_around(focus_node.global_position)
	_collect_dirty()
	_dispatch()
	_upload(upload_budget)


## Metres around the focus that get meshed.
func stream_radius() -> float:
	return view_distance + STREAM_MARGIN


## True if chunk cc is close enough to the focus to be meshed (always, with
## no focus).
func _wanted(cc: Vector3i, extra := 0.0) -> bool:
	if focus_node == null or not is_instance_valid(focus_node):
		return true
	return _col_dist(cc, focus_node.global_position) <= stream_radius() + extra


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
			_set_mesh(cc, null)
	var r := ceili(stream_radius() / VoxelDefs.CHUNK) + 1
	var add: Array = []
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var cx := col.x + dx
			var cz := col.y + dz
			if not world.in_map_column(cx, cz):
				continue
			for cy in world.size_chunks.y:
				var cc := Vector3i(cx, cy, cz)
				if _meshed.has(cc) or _in_flight.has(cc) or _col_dist(cc, p) > stream_radius():
					continue
				add.append(cc)
	# Drop queued chunks that fell out of range, then put the nearest first.
	var queued := {}
	var kept: Array = []
	for cc in _pending:
		if _col_dist(cc, p) <= keep:
			kept.append(cc)
			queued[cc] = true
	for cc in add:
		if not queued.has(cc):
			kept.append(cc)
			queued[cc] = true
	kept.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return _col_dist(a, p) < _col_dist(b, p))
	_pending = kept


func pending_count() -> int:
	return _pending.size() + _in_flight.size() + _results.size()


func _collect_dirty() -> void:
	var now := Time.get_ticks_usec()
	for cc in world.pop_dirty():
		_meshed.erase(cc)
		if not _wanted(cc, UNLOAD_MARGIN):
			# Out of range: drop its old mesh; it is meshed again on approach.
			_set_mesh(cc, null)
			continue
		if not _dirty_time.has(cc):
			_dirty_time[cc] = now
		if not _pending.has(cc):
			_pending.append(cc)


func _dispatch() -> void:
	var i := 0
	var fills := 0
	while i < _pending.size() and _in_flight.size() < max_in_flight:
		var cc: Vector3i = _pending[i]
		if _in_flight.has(cc):
			i += 1
			continue
		# Filling a column from the generator costs a few ms: at most
		# FILL_BUDGET a frame (always at least one chunk's worth).
		var need := world.columns_to_fill(cc)
		if need > 0 and fills > 0 and fills + need > FILL_BUDGET:
			i += 1
			continue
		fills += need
		_pending.remove_at(i)
		if not world.chunk_needs_mesh(cc):
			_set_mesh(cc, null)
			_meshed[cc] = true
			_dirty_time.erase(cc)
			continue
		_in_flight[cc] = true
		var snap := world.snapshot_for_mesh(cc)
		_tasks.append(WorkerThreadPool.add_task(_work.bind(snap), false, "mesh"))


func _work(snap: Dictionary) -> void:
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
		if res["version"] != c.version:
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
		return
	if mi == null:
		mi = MeshInstance3D.new()
		mi.position = Vector3(cc * VoxelDefs.CHUNK)
		mi.visibility_range_end = view_distance
		add_child(mi)
		_instances[cc] = mi
	mi.mesh = mesh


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
	for mi in _instances.values():
		(mi as MeshInstance3D).cast_shadow = mode
	for n in _pieces.values():
		for c in (n as Node3D).get_children():
			(c as GeometryInstance3D).cast_shadow = mode


func chunk_mesh_count() -> int:
	return _instances.size()


## Synchronous build of everything queued (startup, headless tests, the
## benchmark): with a focus node, the chunks in range of it; without one,
## every chunk. Uses all worker threads and blocks until done.
func build_all_now() -> Dictionary:
	if focus_node != null and is_instance_valid(focus_node):
		_focus_col = Vector2i(-99999, -99999)
		stream_around(focus_node.global_position)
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
		if world.chunk_needs_mesh(cc):
			work.append(world.snapshot_for_mesh(cc))
		else:
			_set_mesh(cc, null)
			_meshed[cc] = true
	_pending.clear()
	var results: Array = []
	results.resize(work.size())
	var job := func(i: int) -> void:
		results[i] = ChunkMesher.build(work[i])
	var gid := WorkerThreadPool.add_group_task(job, work.size(), WorkerThreads.count(), true, "mesh_all")
	WorkerThreadPool.wait_for_group_task_completion(gid)
	var t1 := Time.get_ticks_usec()
	var cpu_ms := 0.0
	for r in results:
		cpu_ms += r["ms"]
		_apply(r)
	_dirty_time.clear()
	return {"chunks_meshed": work.size(), "wall_ms": (t1 - t0) / 1000.0,
		"upload_ms": (Time.get_ticks_usec() - t1) / 1000.0, "cpu_ms_total": cpu_ms, "tris": total_tris}


## Block until everything queued is uploaded (used after load).
func flush() -> void:
	while pending_count() > 0:
		_collect_dirty()
		_dispatch()
		_upload(1000)
		OS.delay_msec(1)
