class_name ChunkRenderer
extends Node3D
## Keeps one MeshInstance3D per visible chunk. Dirty chunks are snapshotted on
## the main thread and meshed on WorkerThreadPool; results are uploaded a few
## per frame. Results older than the chunk's current version are re-queued.

var world: VoxelWorld
const BLOCK_SHADER := "res://scripts/world/blocks.gdshader"

var opaque_material: ShaderMaterial
var water_material: StandardMaterial3D
var view_distance := 160.0
var upload_budget := 24          # meshes uploaded per frame
var max_in_flight := WorkerThreads.count()   # 1 while the debugger is attached

var _instances := {}             # Vector3i -> MeshInstance3D
var _tris := {}                  # Vector3i -> int
var _in_flight := {}             # Vector3i -> true
var _pending: Array = []         # coords waiting for a worker
var _results: Array = []
var _mutex := Mutex.new()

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
	water_material = StandardMaterial3D.new()
	water_material.vertex_color_use_as_albedo = true
	water_material.vertex_color_is_srgb = true
	water_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_material.roughness = 0.1
	water_material.metallic_specular = 0.6
	water_material.cull_mode = BaseMaterial3D.CULL_DISABLED


func _process(_delta: float) -> void:
	_collect_dirty()
	_dispatch()
	_upload(upload_budget)


func pending_count() -> int:
	return _pending.size() + _in_flight.size() + _results.size()


func _collect_dirty() -> void:
	var now := Time.get_ticks_usec()
	for cc in world.pop_dirty():
		if not _dirty_time.has(cc):
			_dirty_time[cc] = now
		if not _pending.has(cc):
			_pending.append(cc)


func _dispatch() -> void:
	var i := 0
	while i < _pending.size() and _in_flight.size() < max_in_flight:
		var cc: Vector3i = _pending[i]
		if _in_flight.has(cc):
			i += 1
			continue
		_pending.remove_at(i)
		if not world.chunk_needs_mesh(cc):
			_set_mesh(cc, null)
			_dirty_time.erase(cc)
			continue
		_in_flight[cc] = true
		var snap := world.snapshot_for_mesh(cc)
		WorkerThreadPool.add_task(_work.bind(snap), false, "mesh")


func _work(snap: Dictionary) -> void:
	_deliver(snap, ChunkMesher.build(snap))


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
		_apply(res)
		if _dirty_time.has(cc):
			edit_latency_ms = (Time.get_ticks_usec() - int(_dirty_time[cc])) / 1000.0
			_dirty_time.erase(cc)


func _apply(res: Dictionary) -> void:
	var cc: Vector3i = res["coord"]
	last_mesh_ms = res["ms"]
	mesh_ms_samples.append(res["ms"])
	if mesh_ms_samples.size() > 256:
		mesh_ms_samples.remove_at(0)
	var op: Array = res["opaque"]
	var wa: Array = res["water"]
	if op.is_empty() and wa.is_empty():
		_set_mesh(cc, null)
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


func _set_mesh(cc: Vector3i, mesh: ArrayMesh) -> void:
	var mi: MeshInstance3D = _instances.get(cc)
	if mesh == null:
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
	for mi in _instances.values():
		(mi as MeshInstance3D).visibility_range_end = d


func set_shadows(on: bool) -> void:
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mi in _instances.values():
		(mi as MeshInstance3D).cast_shadow = mode


func chunk_mesh_count() -> int:
	return _instances.size()


## Synchronous full build (startup in headless tests, benchmark). Uses all
## worker threads and blocks until done.
func build_all_now() -> Dictionary:
	_collect_dirty()
	var t0 := Time.get_ticks_usec()
	var work: Array = []
	for cc in _pending:
		if world.chunk_needs_mesh(cc):
			work.append(world.snapshot_for_mesh(cc))
		else:
			_set_mesh(cc, null)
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
