class_name AnimalFar
extends RefCounted
## An animal seen from far off, drawn as one joined mesh (Block, 2026-12-21,
## question 1613). A model from AnimalModels is 20 to 40 box and sphere parts
## in five or six materials, so a herd in view made hundreds of draws at Low
## (309 for 59 animals in the census view). Past FAR_M the parts are hidden
## and the animal is drawn from this mesh instead: its parts joined in their
## rest pose, one surface per material. The mesh is built once per species
## and age (the models vary by nothing else) and shared by every animal of it,
## so the renderer draws them together, and so are its materials.
##
## The picture does not change. The fur and skin textures are projected in
## each part's own object space (surface_textured.gdshader), so every joined
## vertex keeps its part's local position and normal in CUSTOM0 and CUSTOM1,
## and surface_baked.gdshader projects from those. Near animals keep their
## moving parts (AnimalRig): legs, head, tail and ears don't move far off.
## Visual only; nothing here touches game state.

const FAR_M := 30.0        # past this from the camera an animal is drawn joined
const BACK_M := 27.0       # and nearer than this it gets its parts back (no flicker at the edge)
const META := "survival_animal_far"
const BAKED_SHADER := "res://scripts/entities/surface_baked.gdshader"
const CUSTOM_FORMAT := (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)


## The shared joined mesh for a live animal (by species and whether it is
## young), built the first time one is wanted; null for a species without a
## model.
static func mesh_for(e: Dictionary) -> Mesh:
	var sp := String(e.get("species", ""))
	if not AnimalModels.has_model(sp):
		return null
	var cache := _cache()
	var key := "%s|%s" % [sp, Husbandry.is_young(e)]
	if cache.has(key):
		return cache[key]
	var model := AnimalModels.build(e)
	var mesh: Mesh = null
	if model != null:
		mesh = bake(model)
		model.free()   # never added to the tree
	cache[key] = mesh
	return mesh


## Join the mesh parts under `root` (as they stand: the rest pose of a model
## nobody has animated) into one mesh with a surface per material.
static func bake(root: Node3D) -> ArrayMesh:
	var groups := {}   # material -> {"pos", "nrm", "uv", "loc", "lnrm", "idx"} packed arrays
	var order: Array[Material] = []
	_gather(root, Transform3D.IDENTITY, groups, order)
	var out := ArrayMesh.new()
	for m in order:
		var g: Dictionary = groups[m]
		var textured := m is ShaderMaterial
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = g["pos"]
		a[Mesh.ARRAY_NORMAL] = g["nrm"]
		a[Mesh.ARRAY_TEX_UV] = g["uv"]
		a[Mesh.ARRAY_INDEX] = g["idx"]
		var flags := 0
		if textured:
			a[Mesh.ARRAY_CUSTOM0] = g["loc"]
			a[Mesh.ARRAY_CUSTOM1] = g["lnrm"]
			flags = CUSTOM_FORMAT
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flags)
		out.surface_set_material(out.get_surface_count() - 1, far_material(m))
	return out


static func _gather(n: Node3D, xf: Transform3D, groups: Dictionary, order: Array[Material]) -> void:
	for c in n.get_children():
		if not c is Node3D or not (c as Node3D).visible:
			continue
		var cx := xf * (c as Node3D).transform
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			if mi.mesh != null and mi.material_override != null:
				_add_part(mi.mesh, mi.material_override, cx, groups, order)
		_gather(c as Node3D, cx, groups, order)


static func _add_part(mesh: Mesh, m: Material, xf: Transform3D, groups: Dictionary, order: Array[Material]) -> void:
	if not groups.has(m):
		groups[m] = {"pos": PackedVector3Array(), "nrm": PackedVector3Array(), "uv": PackedVector2Array(),
			"loc": PackedFloat32Array(), "lnrm": PackedFloat32Array(), "idx": PackedInt32Array()}
		order.append(m)
	var g: Dictionary = groups[m]
	var arr := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var base := (g["pos"] as PackedVector3Array).size()
	var nb := xf.basis.inverse().transposed()   # a part can be squashed unevenly (the blobs)
	var pos: PackedVector3Array = g["pos"]
	var nrm: PackedVector3Array = g["nrm"]
	var uv: PackedVector2Array = g["uv"]
	var loc: PackedFloat32Array = g["loc"]
	var lnrm: PackedFloat32Array = g["lnrm"]
	for i in verts.size():
		var v := verts[i]
		var nv := norms[i]
		pos.append(xf * v)
		nrm.append((nb * nv).normalized())
		uv.append(uvs[i] if i < uvs.size() else Vector2.ZERO)
		loc.append(v.x)
		loc.append(v.y)
		loc.append(v.z)
		lnrm.append(nv.x)
		lnrm.append(nv.y)
		lnrm.append(nv.z)
	var ix: PackedInt32Array = g["idx"]
	for i in idx:
		ix.append(base + i)
	g["pos"] = pos
	g["nrm"] = nrm
	g["uv"] = uv
	g["loc"] = loc
	g["lnrm"] = lnrm
	g["idx"] = ix


## A textured part material's twin for the joined mesh: the same parameters on
## the baked shader, one per source material. A flat material is shared as it is.
static func far_material(src: Material) -> Material:
	if not src is ShaderMaterial:
		return src
	var cache := _cache()
	var ck := src.get_instance_id()
	if cache.has(ck):
		return cache[ck]
	var s := src as ShaderMaterial
	var w := ShaderMaterial.new()
	w.shader = load(BAKED_SHADER)
	for k in ["textures", "layer", "tint", "flat_colour", "tiles"]:
		w.set_shader_parameter(k, s.get_shader_parameter(k))
	cache[ck] = w
	return w


static func _cache() -> Dictionary:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {})
	return Engine.get_meta(META)
