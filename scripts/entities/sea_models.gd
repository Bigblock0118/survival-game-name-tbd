class_name SeaModels
extends RefCounted
## The sea's animals drawn as small voxels in the animal's own shape and
## markings (asked for by Kyle, 2026-12-28: "we need better models for a lot
## of the sea life"). The shapes are sculpted by
## tools/animals/sea_animals_voxel.py and saved as one scene a species in
## assets/models/sea: a mesh for each part that moves, standing at its pivot,
## and "Far", the whole animal in voxels twice as big for AnimalFar. They are
## made ahead, since meshing thousands of cells is far too slow while playing.
## Every animal of a species shares its meshes and one material, so a school
## is drawn together. Look only; nothing here touches game state.

const DIR := "res://assets/models/sea/"
const META := "survival_sea_models"
const SHADER := "res://scripts/entities/sea_voxel.gdshader"
## How each species moves (AnimalRig): its gait, metres a stride, and for
## those with legs the phase of each leg in the order of its parts.
const RIG := {
	"cod": ["fish", 0.5], "herring": ["fish", 0.5], "flounder": ["fish", 0.5],
	"common_stingray": ["fish", 0.5], "conger_eel": ["fish", 0.5], "veined_squid": ["fish", 0.5],
	"basking_shark": ["fish", 7.0],
	"harbour_porpoise": ["fluke", 1.5], "white_beaked_dolphin": ["fluke", 2.6], "minke_whale": ["fluke", 7.5], "orca": ["fluke", 7.0],
	"grey_seal": ["fluke", 1.1], "harbour_seal": ["fluke", 0.8], "walrus": ["fluke", 1.2],
	"edible_crab": ["crab", 0.12, [0.0, PI, 0.0, PI, PI, 0.0, PI, 0.0]],
	"lobster": ["crab", 0.12, [0.0, PI, 0.0, PI, PI, 0.0, PI, 0.0]],
	"curled_octopus": ["crab", 0.12, [0.0, 0.8, 1.6, 2.4, 3.2, 4.0, 4.8, 5.6]],
	"eurasian_otter": ["quad", 0.21, [0.0, PI, PI, 0.0]],
}


## A whale only ever seen far out (WhaleSightings), so no animal of the game.
const FAR_OUT := "fin_whale"
## The metres a whale's model is made long.
const LENGTH_M := {"minke_whale": 7.5, "fin_whale": 18.0}


static func has(sp: String) -> bool:
	return RIG.has(sp) or LandModels.RIG.has(sp)


static func _cache() -> Dictionary:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {})
	return Engine.get_meta(META)


## A species' parts as {"v": metres a voxel, "far": Mesh, "parts": [[name,
## pivot, Mesh], ...]}, read once and kept.
static func _shape(sp: String) -> Dictionary:
	var cache := _cache()
	if cache.has(sp):
		return cache[sp]
	var out := {"v": 0.01, "far": null, "parts": []}
	var scene := load((LandModels.DIR if LandModels.RIG.has(sp) else DIR) + sp + ".scn") as PackedScene
	if scene == null:
		push_error("no sea model for " + sp)
	else:
		var root := scene.instantiate()
		out["v"] = float(root.get_meta("v"))
		for c in root.get_children():
			var mi := c as MeshInstance3D
			if mi.name == &"Far":
				out["far"] = mi.mesh
			else:
				(out["parts"] as Array).append([String(mi.name), mi.position, mi.mesh])
		root.free()
	cache[sp] = out
	return out


## Read every species behind the loading screen (EntityViews.prewarm_models).
static func prewarm() -> void:
	for sp: String in RIG:
		_shape(sp)
	for sp: String in LandModels.RIG:
		_shape(sp)
	_shape(FAR_OUT)


## The species' parts under `b`, each on its pivot, and handed to the rig (null
## for a carcass). ctx is AnimalModels.build's.
static func build(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var sp: String = ctx.get("look", ctx["sp"])
	var shape := _shape(sp)
	var v: float = shape["v"]
	var mat := material(v, bool(ctx["skinned"]), ctx["mul"])
	var legs: Array[Node3D] = []
	for p: Array in shape["parts"]:
		var pname: String = p[0]
		var at: Vector3 = p[1]
		var mi := MeshInstance3D.new()
		mi.mesh = p[2]
		mi.material_override = mat
		mi.position = -at - Vector3.ONE * v * 0.5   # cells are centred on the middle line
		var pivot := Node3D.new()
		pivot.name = pname
		pivot.position = at
		pivot.add_child(mi)
		b.add_child(pivot)
		if pname.begins_with("Leg"):
			legs.append(pivot)
		elif rig != null and pname == "Tail":
			rig.tail = pivot
		elif rig != null and pname == "Head":
			rig.head = pivot
		elif rig != null and pname.begins_with("Ear"):
			rig.ears.append(pivot)
		elif pname.begins_with("Wing"):
			pivot.visible = false   # spread in the air only (AnimalRig.flying)
			if rig != null:
				rig.wings.append(pivot)
		elif rig != null and pname == "Folded":
			rig.folded = pivot
	if rig == null:
		return
	var r: Array = LandModels.RIG[sp] if LandModels.RIG.has(sp) else RIG[sp]
	rig.gait = r[0]
	rig.stride_m = float(r[1])
	if r.size() > 2:
		rig.legs = legs
		rig.leg_phase = PackedFloat32Array(r[2] as Array)


## The parts of `sp` under `b` with no rig, `length` metres long, for a view
## that moves it itself (WhaleSightings). Returns its tail's pivot.
static func swimmer(b: Node3D, sp: String, length: float) -> Node3D:
	build(b, {"sp": sp, "skinned": false, "mul": Color.WHITE}, null)
	b.scale = Vector3.ONE * length / LENGTH_M[sp]
	return b.get_node_or_null("Tail") as Node3D


## The whole animal as one mesh for far off (AnimalFar.mesh_for).
static func far_mesh(sp: String) -> Mesh:
	var shape := _shape(sp)
	var mesh: Mesh = shape["far"]
	if mesh != null and mesh.surface_get_material(0) == null:
		mesh.surface_set_material(0, material(float(shape["v"]) * 2.0, false, Color.WHITE))
	return mesh


## One material per voxel size, going-off colour and whether it is skinned.
static func material(v: float, skinned: bool, mul: Color) -> ShaderMaterial:
	var cache := _cache()
	var key := "m|%s|%s|%s" % [v, skinned, mul.to_html()]
	if cache.has(key):
		return cache[key]
	var m := ShaderMaterial.new()
	m.shader = load(SHADER)
	if not cache.has("pages"):
		cache["pages"] = BlockTextures.entity_texture_pages()
	BlockTextures.bind_entity_pages(m, cache["pages"])
	var tone := mul * (AnimalModels.SEEN / AnimalModels.PIX_MEAN)
	if skinned:
		tone = Color(0.6, 0.53, 0.5) * mul
	m.set_shader_parameter("layer", float(BlockTextures.entity_layer("surface.flesh" if skinned else AnimalModels.PIX)))
	m.set_shader_parameter("tint", Vector3(tone.r, tone.g, tone.b))
	m.set_shader_parameter("colours", 0.0 if skinned else 1.0)
	m.set_shader_parameter("tiles", 6.0 if skinned else 1.0 / (16.0 * v))
	cache[key] = m
	return m
