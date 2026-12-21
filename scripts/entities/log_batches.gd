class_name LogBatches
extends RefCounted
## The world's lying logs drawn a block of ground at a time (the draw call
## pass, question 1551, asked for by Block, 2026-12-21).
##
## A generated world holds thousands of fallen logs. Each used to be a
## Node3D with its own CylinderMesh (its radii differ, so nothing shared),
## the lines it splits along and its broken-off limbs: about three draws a
## log, 340 of them in view at High, with no visibility range.
## Here the logs of one BLOCK_M square join into
##
## - one MultiMeshInstance3D of a unit cylinder: each instance's transform is
##   the log's turn and place, and its INSTANCE_CUSTOM holds the radius and
##   length, the bark and end grain layers (log_textured.gdshader does the
##   sizing, so the picture matches the log's own mesh), and
## - one mesh of the split lines and limbs of all of them, baked to world
##   space (marks_material, no shadows, as before).
##
## The logs keep a record each (their instance floats and their marks'
## arrays), so one added, changed or taken away joins its block again, at most
## once a frame and within a time budget. A log being felled (the animated
## fall) or of a species without bark art stays a Node3D in EntityViews.

const BLOCK_M := 256.0
const STRIDE := 20           # floats per instance: 12 transform, 4 colour, 4 custom data

var parent: Node3D           # the batches' nodes go under this
var material: Material       # the shared bark and end grain material (batched = 1)
var marks_material: Material
## Log id -> {"block": Vector2i, "pos": Vector3, "inst": PackedFloat32Array, "lo": Vector3, "hi": Vector3,
##   "strips": [verts, colours] or [], "stubs": [verts, normals, colours] or []}.
var _logs := {}
## Block -> {"ids": {id: true}, "mmi": MultiMeshInstance3D, "marks": MeshInstance3D}.
var _blocks := {}
var _dirty := {}             # block -> true
var _cylinder: CylinderMesh


func _init(p: Node3D, mat: Material, marks: Material) -> void:
	parent = p
	material = mat
	marks_material = marks
	# The same rings and segments as EntityViews makes a log with, at unit size.
	_cylinder = CylinderMesh.new()
	_cylinder.top_radius = 0.85
	_cylinder.bottom_radius = 1.0
	_cylinder.height = 1.0
	_cylinder.radial_segments = 12


## True when log `id` is drawn here.
func has(id: int) -> bool:
	return _logs.has(id)


## Ids of the logs drawn here (a copy: safe to remove from while looping).
func ids() -> Array:
	return _logs.keys()


## Where log `id` lies (its entity's position).
func pos_of(id: int) -> Vector3:
	return _logs[id]["pos"]


## Logs drawn here.
func log_count() -> int:
	return _logs.size()


## Batches drawn now: each block's cylinders and its marks (tests, the F10 report).
func node_count() -> int:
	var n := 0
	for b in _blocks.values():
		if b["mmi"] != null:
			n += 1
		if b["marks"] != null:
			n += 1
	return n


## Draw log `e` here. `flat` is the species' bark colour (the cut faces' colour
## when its end grain has no art); `bark` and `end` its texture layers.
func add(e: Dictionary, flat: Color, bark: int, end: int, marks: ArrayMesh, stubs: ArrayMesh) -> void:
	var id: int = e["id"]
	if _logs.has(id):
		remove(id)
	var r := float(e["radius"])
	var length := float(e["length"])
	var dir: Vector3 = e["dir"]
	var axis := Vector3.UP.cross(dir).normalized()
	var lying := Basis(Quaternion(axis, PI * 0.5))
	var origin: Vector3 = e["pos"]
	var mid := origin + lying * Vector3(0, length * 0.5, 0)
	var lin := flat.srgb_to_linear()
	var inst := PackedFloat32Array([
		lying.x.x, lying.y.x, lying.z.x, mid.x,
		lying.x.y, lying.y.y, lying.z.y, mid.y,
		lying.x.z, lying.y.z, lying.z.z, mid.z,
		lin.r, lin.g, lin.b, 1.0,
		r, length, float(bark), float(end)])
	var reach := length * 0.5 + r
	var rec := {"pos": origin, "inst": inst, "lo": mid - Vector3.ONE * reach, "hi": mid + Vector3.ONE * reach,
		"strips": _bake(marks, origin, lying), "stubs": _bake(stubs, origin, lying)}
	var block := Vector2i(floori(origin.x / BLOCK_M), floori(origin.z / BLOCK_M))
	rec["block"] = block
	_logs[id] = rec
	var b: Dictionary = _blocks.get(block, {})
	if b.is_empty():
		b = {"ids": {}, "mmi": null, "marks": null}
		_blocks[block] = b
	(b["ids"] as Dictionary)[id] = true
	_dirty[block] = true


## Stop drawing log `id` here (no-op when it isn't).
func remove(id: int) -> void:
	if not _logs.has(id):
		return
	var block: Vector2i = _logs[id]["block"]
	_logs.erase(id)
	var b: Dictionary = _blocks[block]
	(b["ids"] as Dictionary).erase(id)
	_dirty[block] = true


## Drop everything (a world reset).
func clear() -> void:
	for b in _blocks.values():
		if b["mmi"] != null:
			(b["mmi"] as Node).queue_free()
		if b["marks"] != null:
			(b["marks"] as Node).queue_free()
	_blocks.clear()
	_logs.clear()
	_dirty.clear()


## Once a frame: join the blocks that changed. `budget_us` caps the time (at
## least one block is joined, so a long queue keeps moving); < 0 joins all.
func update(budget_us := -1) -> void:
	if _dirty.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	for block in _dirty.keys():
		_join(block)
		_dirty.erase(block)
		if budget_us >= 0 and Time.get_ticks_usec() - t0 >= budget_us:
			break


## A log's marks mesh baked into world space as arrays (empty when none):
## [vertices, colours] for the lines (the mesh has no normals) or
## [vertices, normals, colours] for the limbs.
static func _bake(m: ArrayMesh, origin: Vector3, lying: Basis) -> Array:
	if m == null or m.get_surface_count() == 0:
		return []
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var n: Variant = a[Mesh.ARRAY_NORMAL]
	var out := PackedVector3Array()
	out.resize(v.size())
	for i in v.size():
		out[i] = origin + lying * v[i]
	if n == null:
		return [out, c]
	var nn := PackedVector3Array()
	nn.resize(v.size())
	var src: PackedVector3Array = n
	for i in v.size():
		nn[i] = lying * src[i]
	return [out, nn, c]


## Join block `block`: its instances into the MultiMesh, its marks into a mesh.
func _join(block: Vector2i) -> void:
	var b: Dictionary = _blocks[block]
	var ids: Dictionary = b["ids"]
	if ids.is_empty():
		if b["mmi"] != null:
			(b["mmi"] as Node).queue_free()
		if b["marks"] != null:
			(b["marks"] as Node).queue_free()
		_blocks.erase(block)
		return
	var buf := PackedFloat32Array()
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	var sv := PackedVector3Array()
	var sc := PackedColorArray()
	var tv := PackedVector3Array()
	var tn := PackedVector3Array()
	var tc := PackedColorArray()
	for id in ids:
		var rec: Dictionary = _logs[id]
		buf.append_array(rec["inst"])
		lo = lo.min(rec["lo"])
		hi = hi.max(rec["hi"])
		var s: Array = rec["strips"]
		if not s.is_empty():
			sv.append_array(s[0])
			sc.append_array(s[1])
		var t: Array = rec["stubs"]
		if not t.is_empty():
			tv.append_array(t[0])
			tn.append_array(t[1])
			tc.append_array(t[2])
	var mmi: MultiMeshInstance3D = b["mmi"]
	if mmi == null:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = _cylinder
		mmi = MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = material
		mmi.name = "Logs"
		parent.add_child(mmi)
		b["mmi"] = mmi
	var n := buf.size() / STRIDE
	if mmi.multimesh.instance_count != n:
		mmi.multimesh.instance_count = n
	mmi.multimesh.buffer = buf
	# The engine bounds a MultiMesh by its mesh at each instance's transform,
	# which doesn't know the size the shader gives each one.
	mmi.multimesh.custom_aabb = AABB(lo, hi - lo)
	var mk: MeshInstance3D = b["marks"]
	if sv.is_empty() and tv.is_empty():
		if mk != null:
			mk.queue_free()
			b["marks"] = null
		return
	var mesh := ArrayMesh.new()
	if not sv.is_empty():
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = sv
		arr[Mesh.ARRAY_COLOR] = sc
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if not tv.is_empty():
		var arr2 := []
		arr2.resize(Mesh.ARRAY_MAX)
		arr2[Mesh.ARRAY_VERTEX] = tv
		arr2[Mesh.ARRAY_NORMAL] = tn
		arr2[Mesh.ARRAY_COLOR] = tc
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr2)
	if mk == null:
		mk = MeshInstance3D.new()
		mk.material_override = marks_material
		mk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mk.name = "LogMarks"
		parent.add_child(mk)
		b["marks"] = mk
	mk.mesh = mesh
