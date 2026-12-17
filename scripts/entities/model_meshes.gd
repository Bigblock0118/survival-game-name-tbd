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


## A new instance of the model's scene, or null.
static func instance(path: String) -> Node3D:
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


static func first_mesh_instance(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		return n
	for c in n.get_children():
		var f := first_mesh_instance(c)
		if f != null:
			return f
	return null
