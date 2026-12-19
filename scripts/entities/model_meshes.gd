class_name ModelMeshes
extends RefCounted
## Meshes from imported .glb models (art packs such as Block's farming pack),
## named in data/textures.json "models" (BlockTextures.model). Loaded once
## by path and cached in Engine metadata. Main thread only.
##
## A model is a glTF scene whose first MeshInstance3D holds the mesh; its own
## materials (vertex colours, embedded textures) are kept.

const META := "survival_model_meshes"


static func _cache() -> Dictionary:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {})
	return Engine.get_meta(META)


## The mesh of the model at `path`, or null when it can't be loaded.
static func mesh(path: String) -> Mesh:
	var cache := _cache()
	if cache.has(path):
		return cache[path]
	var m: Mesh = null
	var n := instance(path)
	if n != null:
		var mi := first_mesh_instance(n)
		if mi != null:
			m = mi.mesh
		n.free()
	cache[path] = m
	return m


## A new instance of the model's scene, or null. "voxel:<key>" paths are
## built by VoxelItems (a voxel scene, a voxelized stand-in or a box model).
static func instance(path: String) -> Node3D:
	if path.begins_with(VoxelItems.PATH):
		var key := path.trim_prefix(VoxelItems.PATH)
		if VoxelItems.has_scene(key):
			return VoxelItems.scene(key)
		var vn := VoxelItems.node(key)
		return vn if vn != null else VoxelItems.build(key)
	if path == "" or not ResourceLoader.exists(path):
		return null
	var ps = load(path)
	if not ps is PackedScene:
		return null
	var n: Node = (ps as PackedScene).instantiate()
	if not n is Node3D:
		n.free()
		return null
	return n


## The highest point of a model's meshes, in the model's own space (its
## parts' node transforms applied, not the root's).
static func top_of(root: Node3D) -> float:
	var top := -INF
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var it: Array = stack.pop_back()
		var n: Node = it[0]
		var xf: Transform3D = it[1]
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			top = maxf(top, (xf * (n as MeshInstance3D).mesh.get_aabb()).end.y)
		for c in n.get_children():
			if c is Node3D:
				stack.append([c, xf * (c as Node3D).transform])
	return 0.0 if top == -INF else top


static func first_mesh_instance(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		return n
	for c in n.get_children():
		var f := first_mesh_instance(c)
		if f != null:
			return f
	return null


## One mesh holding every MeshInstance3D of the model at `path` (each part's
## surfaces with its node transform baked in, materials kept), for models
## made of several parts such as Block's pack trees. Cached; null when the
## model can't be loaded.
static func merged(path: String) -> Mesh:
	var cache := _cache()
	var key := path + "#merged"
	if cache.has(key):
		return cache[key]
	var out: ArrayMesh = null
	# A pack tree's widened or slimmed trunk (TreeGirth).
	if path.contains("#girth="):
		out = TreeGirth.widened(path)
		cache[key] = out
		return out
	var n := instance(path)
	if n != null:
		out = ArrayMesh.new()
		_merge_into(out, n, Transform3D.IDENTITY)
		n.free()
		if out.get_surface_count() == 0:
			out = null
	cache[key] = out
	return out


static func _merge_into(out: ArrayMesh, n: Node, xf: Transform3D) -> void:
	var here := xf
	if n is Node3D:
		here = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var m := (n as MeshInstance3D).mesh
		for s in m.get_surface_count():
			var a := m.surface_get_arrays(s)
			if not here.is_equal_approx(Transform3D.IDENTITY):
				var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				for i in v.size():
					v[i] = here * v[i]
				a[Mesh.ARRAY_VERTEX] = v
				var b := here.basis.inverse().transposed()
				if a[Mesh.ARRAY_NORMAL] != null:
					var nr: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
					for i in nr.size():
						nr[i] = (b * nr[i]).normalized()
					a[Mesh.ARRAY_NORMAL] = nr
				if a[Mesh.ARRAY_TANGENT] != null:
					var tg: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
					for i in tg.size() / 4:
						var t := (here.basis * Vector3(tg[i * 4], tg[i * 4 + 1], tg[i * 4 + 2])).normalized()
						tg[i * 4] = t.x
						tg[i * 4 + 1] = t.y
						tg[i * 4 + 2] = t.z
					a[Mesh.ARRAY_TANGENT] = tg
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			out.surface_set_material(out.get_surface_count() - 1, m.surface_get_material(s))
	for c in n.get_children():
		_merge_into(out, c, here)
