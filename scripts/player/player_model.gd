class_name PlayerModel
extends RefCounted
## The player's body with what it wears, built from joined parts in real
## metres like HeldModels: a realistic adult of about 1.75 m, feet at the
## origin, facing +Z (as animals do at yaw 0). The equipment screen shows it;
## later the same node is the player other people see in co-op.
##
## Joints are pivot nodes, so a pose or animation turns a pivot and the parts
## under it follow: "hips", "torso", "neck", "shoulder_l/r" -> "elbow_l/r",
## "hip_l/r" -> "knee_l/r". Limb parts hang down -Y from their pivot.
##
## worn: slot -> item id (Block's wear slots: hat, face, shirt, jacket, belt,
## pants, gloves, shoes, back). Items without a worn model are skipped.
## The starting clothes are simple rough fibre (decided by Block): a tunic,
## leggings and foot wraps, the clothes Survival's comfort_c assumes. They
## can't be crafted, and their quality is below anything a player can make.
##
## look arrays are [texture key, flat colour, tint], as in HeldModels; mat
## turns one into a Material (PlayerModel.material by default).

const HEIGHT := 1.75

const SKIN := ["surface.skin", Color(0.77, 0.59, 0.46), Color(1, 1, 1)]
const HAIR := ["surface.hair", Color(0.24, 0.18, 0.13), Color(1, 1, 1)]
const HIDE := ["surface.hide", Color(0.52, 0.4, 0.28), Color(0.86, 0.78, 0.7)]
const HIDE_DARK := ["surface.hide", Color(0.4, 0.3, 0.21), Color(0.68, 0.6, 0.52)]
const FIBRE := ["surface.rough_fibre", Color(0.54, 0.49, 0.38), Color(1, 1, 1)]
const FIBRE_DARK := ["surface.rough_fibre", Color(0.45, 0.4, 0.31), Color(0.84, 0.82, 0.78)]
const EYES := ["", Color(0.12, 0.1, 0.09), Color(1, 1, 1)]
const CORD := HeldModels.CORD
const WOOD := HeldModels.PEELED
const BIRCH := HeldModels.BIRCH
const GRASS := ["detail.fibre", Color(0.6, 0.57, 0.36), Color(0.76, 0.72, 0.46)]
const GRASS_COIL := ["detail.fibre", Color(0.66, 0.6, 0.38), Color(0.84, 0.76, 0.5)]

## Worn items that have a model, by slot.
const MODELS := {
	"back": ["bark_basket", "grass_basket", "storage_basket", "pack_frame"],
	"belt": ["belt"],
}


static func has_model(item_id: String) -> bool:
	for slot in MODELS:
		if item_id in (MODELS[slot] as Array):
			return true
	return false


## The body with everything in `worn` on it.
static func build(worn: Dictionary, mat: Callable = Callable()) -> Node3D:
	if not mat.is_valid():
		mat = material
	var root := Node3D.new()
	root.name = "PlayerModel"
	var hips := _pivot(root, "hips", Vector3(0, 0.94, 0))
	var torso := _pivot(hips, "torso", Vector3.ZERO)
	_body(root, hips, torso, mat)
	_starting_clothes(hips, torso, root, mat)
	for slot in worn:
		var id := str(worn[slot])
		if id == "":
			continue
		match slot:
			"back":
				_back_item(torso, id, mat)
			"belt":
				_belt(hips, mat)
	return root


## A material for a look, textured from the shared array when the layer exists.
static func material(look: Array) -> Material:
	var layer := BlockTextures.entity_layer(String(look[0])) if String(look[0]) != "" else -1
	if layer < 0:
		var sm := StandardMaterial3D.new()
		sm.albedo_color = look[1]
		sm.roughness = 1.0
		return sm
	if not Engine.has_meta("player_model_textures"):
		Engine.set_meta("player_model_textures", BlockTextures.texture_array())
	var m := ShaderMaterial.new()
	m.shader = load(EntityViews.SURFACE_SHADER)
	m.set_shader_parameter("textures", Engine.get_meta("player_model_textures"))
	m.set_shader_parameter("layer", float(layer))
	m.set_shader_parameter("flat_colour", look[1])
	m.set_shader_parameter("tint", look[2])
	m.set_shader_parameter("tiles", 6.0)
	return m


# --- body -----------------------------------------------------------------------

static func _pivot(parent: Node3D, n: String, at: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = n
	p.position = at
	parent.add_child(p)
	return p


static func _ball(parent: Node3D, at: Vector3, r: float, sc: Vector3, m: Material) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 14
	sm.rings = 8
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.position = at
	mi.scale = sc
	mi.material_override = m
	parent.add_child(mi)
	return mi


static func _box(parent: Node3D, at: Vector3, sz: Vector3, m: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.position = at
	mi.material_override = m
	parent.add_child(mi)
	return mi


## A segment flattened front to back (torso, pelvis).
static func _flat_seg(parent: Node3D, a: Vector3, b: Vector3, r0: float, r1: float, depth: float, m: Material) -> void:
	var holder := Node3D.new()
	holder.scale = Vector3(1, 1, depth)
	parent.add_child(holder)
	HeldModels.seg(holder, a, b, r0, r1, m, 14)


static func _body(root: Node3D, hips: Node3D, torso: Node3D, mat: Callable) -> void:
	var skin: Material = mat.call(SKIN)
	# Pelvis and torso (hips pivot at 0.94 m).
	_flat_seg(hips, Vector3(0, -0.06, 0), Vector3(0, 0.08, 0), 0.165, 0.15, 0.68, skin)
	_flat_seg(torso, Vector3(0, 0.06, 0), Vector3(0, 0.34, 0), 0.15, 0.185, 0.62, skin)
	_flat_seg(torso, Vector3(0, 0.34, 0), Vector3(0, 0.47, 0), 0.185, 0.12, 0.62, skin)
	# Neck and head.
	var neck := _pivot(torso, "neck", Vector3(0, 0.48, 0))
	HeldModels.seg(neck, Vector3(0, -0.03, 0), Vector3(0, 0.1, 0), 0.052, 0.048, skin, 10)
	_ball(neck, Vector3(0, 0.2, 0.01), 0.11, Vector3(0.84, 1.0, 0.94), skin)
	_ball(neck, Vector3(0, 0.13, 0.035), 0.06, Vector3(1.0, 0.75, 0.9), skin)   # jaw
	_box(neck, Vector3(0, 0.19, 0.105), Vector3(0.022, 0.045, 0.03), skin)        # nose
	var eye: Material = mat.call(EYES)
	for sx in [-1.0, 1.0]:
		_ball(neck, Vector3(sx * 0.035, 0.215, 0.093), 0.011, Vector3(1, 0.7, 0.5), eye)
		_ball(neck, Vector3(sx * 0.093, 0.19, 0.0), 0.022, Vector3(0.5, 1.0, 0.8), skin)   # ears
	# Hair: a cap over the crown and back of the head.
	var hair: Material = mat.call(HAIR)
	_ball(neck, Vector3(0, 0.235, -0.008), 0.112, Vector3(0.88, 0.84, 0.98), hair)
	_ball(neck, Vector3(0, 0.17, -0.045), 0.1, Vector3(0.86, 0.9, 0.7), hair)
	# Arms: shoulder pivots, elbows below.
	for side in [["l", 1.0], ["r", -1.0]]:
		var sx: float = side[1]
		var sh := _pivot(torso, "shoulder_" + str(side[0]), Vector3(sx * 0.205, 0.42, 0))
		sh.rotation.z = sx * 0.09
		_ball(sh, Vector3.ZERO, 0.058, Vector3.ONE, skin)
		HeldModels.seg(sh, Vector3.ZERO, Vector3(0, -0.29, 0), 0.052, 0.043, skin, 10)
		var el := _pivot(sh, "elbow_" + str(side[0]), Vector3(0, -0.29, 0))
		el.rotation.x = -0.12
		HeldModels.seg(el, Vector3.ZERO, Vector3(0, -0.26, 0), 0.042, 0.033, skin, 10)
		_ball(el, Vector3(0, -0.31, 0.005), 0.045, Vector3(0.6, 1.15, 0.95), skin)   # hand
	# Legs: hip pivots, knees below; feet at the origin.
	for side in [["l", 1.0], ["r", -1.0]]:
		var sx: float = side[1]
		var hp := _pivot(hips, "hip_" + str(side[0]), Vector3(sx * 0.095, -0.03, 0))
		HeldModels.seg(hp, Vector3.ZERO, Vector3(0, -0.43, 0), 0.082, 0.058, skin, 10)
		var kn := _pivot(hp, "knee_" + str(side[0]), Vector3(0, -0.43, 0))
		HeldModels.seg(kn, Vector3.ZERO, Vector3(0, -0.4, 0), 0.056, 0.038, skin, 10)
		_box(kn, Vector3(0, -0.45, 0.04), Vector3(0.08, 0.06, 0.22), skin)   # foot


## Rough fibre starting clothes (decided by Block): a tunic to mid-thigh
## with short sleeves tied at the waist, leggings and foot wraps.
static func _starting_clothes(hips: Node3D, torso: Node3D, _root: Node3D, mat: Callable) -> void:
	var cloth: Material = mat.call(FIBRE)
	var dark: Material = mat.call(FIBRE_DARK)
	var cord: Material = mat.call(CORD)
	_flat_seg(torso, Vector3(0, 0.04, 0), Vector3(0, 0.34, 0), 0.158, 0.193, 0.64, cloth)
	_flat_seg(torso, Vector3(0, 0.34, 0), Vector3(0, 0.465, 0), 0.193, 0.128, 0.64, cloth)
	_flat_seg(hips, Vector3(0, -0.26, 0), Vector3(0, 0.1, 0), 0.215, 0.172, 0.72, cloth)   # skirt of the tunic
	var tie := Node3D.new()   # a cord tied round the waist
	tie.scale = Vector3(1, 1, 0.68)
	hips.add_child(tie)
	HeldModels.lash(tie, Vector3(0, 0.08, 0), Vector3.UP, 0.172, 0.012, 2, cord)
	for side in ["l", "r"]:
		var sh: Node3D = torso.get_node("shoulder_" + side)
		HeldModels.seg(sh, Vector3(0, 0.01, 0), Vector3(0, -0.17, 0), 0.064, 0.058, cloth, 10)
		var hp: Node3D = hips.get_node("hip_" + side)
		HeldModels.seg(hp, Vector3(0, -0.2, 0), Vector3(0, -0.43, 0), 0.075, 0.064, dark, 10)
		var kn: Node3D = hp.get_node("knee_" + side)
		HeldModels.seg(kn, Vector3.ZERO, Vector3(0, -0.36, 0), 0.064, 0.046, dark, 10)
		_box(kn, Vector3(0, -0.445, 0.04), Vector3(0.095, 0.075, 0.235), cloth)   # foot wrap
		HeldModels.lash(kn, Vector3(0, -0.36, 0), Vector3.UP, 0.046, 0.02, 3, cord)


## The container on the back, hung from the torso so it leans with it.
static func _back_item(torso: Node3D, id: String, mat: Callable) -> void:
	var back := _pivot(torso, "back_item", Vector3(0, 0.0, -0.14))
	var cord: Material = mat.call(CORD)
	match id:
		"bark_basket", "grass_basket", "storage_basket":
			var look := BIRCH
			var r := Vector2(0.15, 0.18)
			var h := Vector2(0.08, 0.44)
			if id == "grass_basket":
				look = GRASS
			elif id == "storage_basket":
				look = GRASS_COIL
				r = Vector2(0.19, 0.23)
				h = Vector2(0.02, 0.5)
			var m: Material = mat.call(look)
			HeldModels.seg(back, Vector3(0, h.x, -r.y), Vector3(0, h.y, -r.y), r.x, r.y, m, 14)
			HeldModels.lash(back, Vector3(0, h.y - 0.01, -r.y), Vector3.UP, r.y, 0.03, 2, cord)   # rim
			HeldModels.lash(back, Vector3(0, h.x + 0.02, -r.y), Vector3.UP, r.x, 0.02, 1, cord)
		"pack_frame":
			# A bent hazel rod (a U turned up) with two boards lashed across.
			var wood: Material = mat.call(WOOD)
			for sx in [-1.0, 1.0]:
				HeldModels.seg(back, Vector3(sx * 0.15, -0.12, -0.03), Vector3(sx * 0.15, 0.5, -0.03), 0.014, 0.013, wood, 8)
			HeldModels.seg(back, Vector3(-0.15, 0.5, -0.03), Vector3(0, 0.56, -0.03), 0.013, 0.013, wood, 8)
			HeldModels.seg(back, Vector3(0, 0.56, -0.03), Vector3(0.15, 0.5, -0.03), 0.013, 0.013, wood, 8)
			for y in [0.02, 0.36]:
				_box(back, Vector3(0, y, -0.045), Vector3(0.36, 0.07, 0.018), wood)
				for sx in [-1.0, 1.0]:
					HeldModels.lash(back, Vector3(sx * 0.15, y, -0.03), Vector3.UP, 0.016, 0.04, 3, cord)
			# A bundle tied on, so the frame reads as carrying something.
			HeldModels.seg(back, Vector3(-0.13, 0.22, -0.13), Vector3(0.13, 0.22, -0.13), 0.09, 0.09, mat.call(HIDE_DARK), 10)
	# Shoulder straps over the front.
	for sx in [-1.0, 1.0]:
		HeldModels.seg(back, Vector3(sx * 0.1, 0.46, 0.0), Vector3(sx * 0.11, 0.49, 0.16), 0.012, 0.012, cord, 6)
		HeldModels.seg(back, Vector3(sx * 0.11, 0.49, 0.16), Vector3(sx * 0.12, 0.2, 0.265), 0.012, 0.012, cord, 6)
		HeldModels.seg(back, Vector3(sx * 0.12, 0.2, 0.27), Vector3(sx * 0.14, 0.06, 0.05), 0.012, 0.012, cord, 6)


## A rawhide belt at the waist with a small hide pouch on the right hip.
static func _belt(hips: Node3D, mat: Callable) -> void:
	var dark: Material = mat.call(HIDE_DARK)
	var holder := Node3D.new()
	holder.name = "belt"
	holder.scale = Vector3(1, 1, 0.72)
	hips.add_child(holder)
	HeldModels.seg(holder, Vector3(0, 0.06, 0), Vector3(0, 0.1, 0), 0.178, 0.176, dark, 18)
	var pouch := _pivot(hips, "pouch", Vector3(-0.17, -0.02, 0.06))
	pouch.rotation.y = -0.5
	_ball(pouch, Vector3(0, -0.05, 0), 0.06, Vector3(0.85, 1.0, 0.55), mat.call(HIDE))
	HeldModels.lash(pouch, Vector3(0, 0.0, 0), Vector3.UP, 0.035, 0.012, 2, mat.call(CORD))
	HeldModels.seg(pouch, Vector3(0, 0.0, 0), Vector3(0, 0.09, 0), 0.008, 0.008, mat.call(CORD), 5)
