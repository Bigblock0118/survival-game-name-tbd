class_name AnimalFar
extends RefCounted
## An animal seen from far off, drawn as one joined mesh (Block, 2026-12-21,
## question 1613). A model from AnimalModels is 20 to 40 box and sphere parts
## in five or six materials, so a herd in view made hundreds of draws at Low
## (309 for 59 animals in the census view). Past FAR_M the parts are hidden
## and the animal is drawn from this mesh instead: its parts joined in their
## rest pose, one surface per material. The mesh is built once per species,
## age, coat and gear (AnimalModels.look_key: the models vary by nothing else) and shared by every animal of it,
## so the renderer draws them together, and so are its materials: parts that
## differ only by colour share one (question 1712), so a goose is 6 surfaces,
## not 10.
##
## The picture does not change. The fur and skin textures are projected in
## each part's own object space (surface_textured.gdshader), so every joined
## vertex keeps its part's local position and normal in CUSTOM0 and CUSTOM1,
## and surface_baked.gdshader projects from those; its tint or flat colour
## and roughness are in CUSTOM2. Near animals keep their
## moving parts (AnimalRig): legs, head, tail and ears don't move far off.
## Visual only; nothing here touches game state.

const FAR_M := 30.0        # past this from the camera an animal is drawn joined
const BACK_M := 27.0       # and nearer than this it gets its parts back (no flicker at the edge)
## One that came out of the woods to a field or a store (WalkIns) is watched from
## afar: it keeps its walk and its lowered head this far (Block, 2026-12-29, on
## the crop raids: "looked good other than animals not having animations").
const WATCHED_M := 64.0
const WATCHED_BACK_M := 60.0
const META := "survival_animal_far"
const BAKED_SHADER := "res://scripts/entities/surface_baked.gdshader"
const CUSTOM_FORMAT := (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) \
	| (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)


## How far from the camera animal `e`, drawn by node `n`, keeps its moving parts;
## `far`: it is drawn joined now.
static func parts_m(n: Node3D, e: Dictionary, far: bool) -> float:
	if e.has("walk_in") and not n.has_meta("watched"):
		n.set_meta("watched", true)   # and on its way back
	if n.has_meta("watched"):
		return WATCHED_BACK_M if far else WATCHED_M
	return BACK_M if far else FAR_M


## The shared joined mesh for a live animal (by species and whether it is
## young), built the first time one is wanted; null for a species without a
## model.
static func mesh_for(e: Dictionary) -> Mesh:
	var sp := String(e.get("species", ""))
	if not AnimalModels.has_model(sp):
		return null
	if SeaModels.has(sp):
		return SeaModels.far_mesh(LandModels.look(e))   # made ahead, in bigger voxels
	var cache := _cache()
	var key := AnimalModels.look_key(e)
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
## nobody has animated) into one mesh with a surface per shared material.
## Parts that differ only by colour share a surface (Block, question 1712): a
## textured part's tint and a flat part's colour and roughness ride on each
## vertex (CUSTOM2, linear, as the material's uniform would have been), so
## every flat colour of an animal (eyes, nose) is one surface, and so is every
## textured part of one texture (bill, legs and claws in the same pixels).
static func bake(root: Node3D) -> ArrayMesh:
	var groups := {}   # far material -> {"pos", "nrm", "uv", "loc", "lnrm", "col", "idx"} packed arrays
	var order: Array[Material] = []
	_gather(root, Transform3D.IDENTITY, groups, order)
	var out := ArrayMesh.new()
	for m in order:
		var g: Dictionary = groups[m]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = g["pos"]
		a[Mesh.ARRAY_NORMAL] = g["nrm"]
		a[Mesh.ARRAY_TEX_UV] = g["uv"]
		a[Mesh.ARRAY_INDEX] = g["idx"]
		a[Mesh.ARRAY_CUSTOM0] = g["loc"]
		a[Mesh.ARRAY_CUSTOM1] = g["lnrm"]
		a[Mesh.ARRAY_CUSTOM2] = g["col"]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, CUSTOM_FORMAT)
		out.surface_set_material(out.get_surface_count() - 1, m)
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


static func _add_part(mesh: Mesh, src: Material, xf: Transform3D, groups: Dictionary, order: Array[Material]) -> void:
	var m := far_material(src)
	if not groups.has(m):
		groups[m] = {"pos": PackedVector3Array(), "nrm": PackedVector3Array(), "uv": PackedVector2Array(),
			"loc": PackedFloat32Array(), "lnrm": PackedFloat32Array(), "col": PackedFloat32Array(), "idx": PackedInt32Array()}
		order.append(m)
	var g: Dictionary = groups[m]
	var tone := vertex_colour(src)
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
	var col: PackedFloat32Array = g["col"]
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
		col.append(tone.r)
		col.append(tone.g)
		col.append(tone.b)
		col.append(tone.a)
	var ix: PackedInt32Array = g["idx"]
	for i in idx:
		ix.append(base + i)
	g["pos"] = pos
	g["nrm"] = nrm
	g["uv"] = uv
	g["loc"] = loc
	g["lnrm"] = lnrm
	g["col"] = col
	g["idx"] = ix


## Whether a part's material is a flat colour (no texture): a plain
## StandardMaterial3D, or the textured shader with no texture layer.
static func is_flat(src: Material) -> bool:
	return AnimalModels.is_glass(src) or not src is ShaderMaterial or float((src as ShaderMaterial).get_shader_parameter("layer")) < 0.0


## What a part's vertices carry in CUSTOM2 for the shared material: a
## textured part's tint, or a flat part's colour, in linear light as the
## renderer turns a `source_color` uniform (so the picture is the same), and
## the roughness in alpha.
static func vertex_colour(src: Material) -> Color:
	var c := Color.WHITE
	var rough := 1.0
	if AnimalModels.is_glass(src):
		pass   # its own material carries its colour (far_material)
	elif src is StandardMaterial3D:
		c = (src as StandardMaterial3D).albedo_color
		rough = (src as StandardMaterial3D).roughness
	elif src is ShaderMaterial:
		var s := src as ShaderMaterial
		var v: Variant = s.get_shader_parameter("flat_colour" if is_flat(src) else "tint")
		if v is Color:
			c = v
	var lin := c.srgb_to_linear()
	return Color(lin.r, lin.g, lin.b, rough)


## The shared material of the joined mesh for a part's material: one for
## every flat colour, and one per texture layer and repeat (the parts' tints
## ride on the vertices, `vertex_colour`), all on the baked shader.
static func far_material(src: Material) -> Material:
	if AnimalModels.is_glass(src):
		return src   # a jellyfish stays see-through and fades by the water over it
	var cache := _cache()
	var ck := "flat"
	var s: ShaderMaterial = null
	if not is_flat(src):
		s = src as ShaderMaterial
		var tex: Variant = s.get_shader_parameter("textures")
		ck = "tex|%d|%s|%s" % [(tex as Object).get_instance_id() if tex is Object else 0, s.get_shader_parameter("layer"), s.get_shader_parameter("tiles")]
	if cache.has(ck):
		return cache[ck]
	var w := ShaderMaterial.new()
	w.shader = load(BAKED_SHADER)
	if s != null:
		BlockTextures.bind_entity_pages(w, BlockTextures.entity_pages_of(s))
		for k in ["layer", "tiles"]:
			w.set_shader_parameter(k, s.get_shader_parameter(k))
	else:
		w.set_shader_parameter("layer", -1.0)
	cache[ck] = w
	return w


static func _cache() -> Dictionary:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {})
	return Engine.get_meta(META)
