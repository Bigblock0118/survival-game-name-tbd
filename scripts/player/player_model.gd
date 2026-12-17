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
## worn["mats"] (optional, Clothing.worn_materials): slot -> the material of
## the piece's main part, so a cloak of beaver fur looks like beaver.
## The starting clothes are simple rough fibre (decided by Block): a tunic,
## leggings and foot wraps, worn items like any other (Inventory.create puts
## them on). Under everything the body has a plain fibre loincloth.
##
## look arrays are [texture key, flat colour, tint], as in HeldModels; mat
## turns one into a Material (PlayerModel.material by default).
##
## body: "male" or "female" (Block, Q62). The female body is a little
## shorter (FEMALE_SCALE), with narrower shoulders, wider hips, a chest, long
## hair, and a fibre bra under everything as well as the loincloth.

const HEIGHT := 1.75
const BODIES := ["male", "female"]
const FEMALE_SCALE := 0.945   ## about 1.65 m

const SKIN := ["surface.skin", Color(0.77, 0.59, 0.46), Color(1, 1, 1)]
const HAIR := ["surface.hair", Color(0.24, 0.18, 0.13), Color(1, 1, 1)]
const HIDE := ["surface.hide", Color(0.52, 0.4, 0.28), Color(0.86, 0.78, 0.7)]
const HIDE_DARK := ["surface.hide", Color(0.4, 0.3, 0.21), Color(0.68, 0.6, 0.52)]
const FIBRE := ["surface.rough_fibre", Color(0.54, 0.49, 0.38), Color(1, 1, 1)]
const FIBRE_DARK := ["surface.rough_fibre", Color(0.45, 0.4, 0.31), Color(0.84, 0.82, 0.78)]
const FUR_WOLF := ["surface.fur_wolf", Color(0.46, 0.43, 0.38), Color(1, 1, 1)]
const FUR_HARE := ["surface.fur_hare", Color(0.6, 0.52, 0.42), Color(1, 1, 1)]
## Fur and leather looks by hide material (M4.1 leftovers): the same fur and
## hide layers, tinted per species like AnimalModels.
const FUR_LOOKS := {
	"wolf_hide": FUR_WOLF,
	"hare_hide": FUR_HARE,
	"beaver_hide": ["surface.fur_hare", Color(0.36, 0.26, 0.18), Color(0.62, 0.46, 0.36)],
	"fox_hide": ["surface.fur_hare", Color(0.62, 0.36, 0.18), Color(1.35, 0.78, 0.45)],
}
const LEATHER_LOOKS := {
	"deer_hide": ["surface.hide", Color(0.62, 0.48, 0.33), Color(1.02, 0.92, 0.8)],
	"boar_hide": ["surface.hide", Color(0.48, 0.37, 0.27), Color(0.8, 0.7, 0.6)],
}
const EYES := ["", Color(0.12, 0.1, 0.09), Color(1, 1, 1)]
const CORD := HeldModels.CORD
const WOOD := HeldModels.PEELED
const BIRCH := HeldModels.BIRCH
const GRASS := ["detail.fibre", Color(0.6, 0.57, 0.36), Color(0.76, 0.72, 0.46)]
const WITHY := ["surface.weave", Color(0.5, 0.42, 0.28), Color(1, 1, 1)]
const GRASS_COIL := ["detail.fibre", Color(0.66, 0.6, 0.38), Color(0.84, 0.76, 0.5)]

## Worn items that have a model, by slot.
const MODELS := {
	"back": ["bark_basket", "grass_basket", "storage_basket", "pack_frame", "withy_pack_basket"],
	"belt": ["belt", "cord_belt", "leather_belt"],
	"shirt": ["rough_fibre_tunic", "leather_tunic"],
	"pants": ["rough_fibre_leggings", "leather_leggings"],
	"jacket": ["fur_cloak"],
	"shoes": ["rough_fibre_wraps", "foot_wraps", "moccasins"],
	"gloves": ["fur_mitts"],
	"hat": ["fur_hat"],
}


static func has_model(item_id: String) -> bool:
	for slot in MODELS:
		if item_id in (MODELS[slot] as Array):
			return true
	return false


## The body with everything in `worn` on it.
static func build(worn: Dictionary, mat: Callable = Callable(), body := "male") -> Node3D:
	if not mat.is_valid():
		mat = material
	var female := body == "female"
	var root := Node3D.new()
	root.name = "PlayerModel"
	root.set_meta("body", "female" if female else "male")
	var hips := _pivot(root, "hips", Vector3(0, 0.94, 0))
	if female:
		# The same rig scaled down about the hips, feet kept on the ground.
		hips.position.y = 0.94 * FEMALE_SCALE
		hips.scale = Vector3.ONE * FEMALE_SCALE
	var torso := _pivot(hips, "torso", Vector3.ZERO)
	_body(root, hips, torso, mat, female)
	_loincloth(hips, mat, female)
	if female:
		_bra(torso, mat)
	# Inner layers first, so the order of `worn` doesn't matter.
	var order := ["pants", "shirt", "shoes", "gloves", "belt", "jacket", "back", "hat", "face"]
	var mats: Dictionary = worn.get("mats", {})
	for slot in order:
		if not worn.has(slot):
			continue
		var id := str(worn[slot])
		if id == "":
			continue
		match slot:
			"shirt":
				if id == "rough_fibre_tunic":
					_fibre_tunic(hips, torso, mat, female)
				elif id == "leather_tunic":
					_leather_tunic(hips, torso, mat, female, leather_look(str(mats.get(slot, ""))))
			"pants":
				if id == "rough_fibre_leggings":
					_fibre_leggings(hips, mat)
				elif id == "leather_leggings":
					_leggings(hips, mat.call(leather_look(str(mats.get(slot, "")))))
			"back":
				_back_item(torso, id, mat)
			"belt":
				var hung: Array = worn.get("hangs", [])
				_belt(hips, mat, id, hung)
			"jacket":
				if id == "fur_cloak":
					_fur_cloak(torso, mat, fur_look(str(mats.get(slot, "")), FUR_WOLF))
			"shoes":
				if id == "foot_wraps":
					_fur_foot_wraps(hips, mat, fur_look(str(mats.get(slot, "")), FUR_HARE))
				elif id == "rough_fibre_wraps":
					_fibre_wraps(hips, mat)
				elif id == "moccasins":
					_moccasins(hips, mat, leather_look(str(mats.get(slot, ""))))
			"gloves":
				if id == "fur_mitts":
					_fur_mitts(torso, mat, fur_look(str(mats.get(slot, "")), FUR_HARE))
			"hat":
				if id == "fur_hat":
					_fur_hat(torso, mat, fur_look(str(mats.get(slot, "")), FUR_LOOKS["beaver_hide"]))
	return root


## The fur look for a hide material (fallback when unknown or not given).
static func fur_look(material_id: String, fallback: Array) -> Array:
	return FUR_LOOKS.get(material_id, fallback)


## The leather look for a hide material (deer by default).
static func leather_look(material_id: String) -> Array:
	return LEATHER_LOOKS.get(material_id, LEATHER_LOOKS["deer_hide"])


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
	# Fur reads as clumps rather than noise at a coarser scale.
	m.set_shader_parameter("tiles", 2.5 if String(look[0]).begins_with("surface.fur") else 6.0)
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


static func _body(root: Node3D, hips: Node3D, torso: Node3D, mat: Callable, female := false) -> void:
	var skin: Material = mat.call(SKIN)
	# Pelvis and torso (hips pivot at 0.94 m).
	if female:
		_flat_seg(hips, Vector3(0, -0.06, 0), Vector3(0, 0.08, 0), 0.178, 0.15, 0.7, skin)
		_flat_seg(torso, Vector3(0, 0.06, 0), Vector3(0, 0.2, 0), 0.15, 0.138, 0.62, skin)   # waist
		_flat_seg(torso, Vector3(0, 0.2, 0), Vector3(0, 0.34, 0), 0.138, 0.168, 0.62, skin)
		_flat_seg(torso, Vector3(0, 0.34, 0), Vector3(0, 0.47, 0), 0.168, 0.112, 0.62, skin)
		for sx in [-1.0, 1.0]:
			_ball(torso, Vector3(sx * 0.068, 0.315, 0.072), 0.062, Vector3(1.0, 0.92, 0.85), skin)
	else:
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
	if female:
		# Long hair: falls behind the neck to between the shoulder blades.
		var long := Node3D.new()
		long.name = "long_hair"
		long.scale = Vector3(1, 1, 0.45)
		neck.add_child(long)
		HeldModels.seg(long, Vector3(0, 0.17, -0.12), Vector3(0, -0.2, -0.22), 0.098, 0.085, hair, 12)
		for sx in [-1.0, 1.0]:
			HeldModels.seg(neck, Vector3(sx * 0.085, 0.2, -0.01), Vector3(sx * 0.09, 0.07, -0.04), 0.03, 0.026, hair, 8)
	# Arms: shoulder pivots, elbows below.
	for side in [["l", 1.0], ["r", -1.0]]:
		var sx: float = side[1]
		var sh := _pivot(torso, "shoulder_" + str(side[0]), Vector3(sx * (0.188 if female else 0.205), 0.42, 0))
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
		var hp := _pivot(hips, "hip_" + str(side[0]), Vector3(sx * (0.1 if female else 0.095), -0.03, 0))
		HeldModels.seg(hp, Vector3.ZERO, Vector3(0, -0.43, 0), 0.082, 0.058, skin, 10)
		var kn := _pivot(hp, "knee_" + str(side[0]), Vector3(0, -0.43, 0))
		HeldModels.seg(kn, Vector3.ZERO, Vector3(0, -0.4, 0), 0.056, 0.038, skin, 10)
		_box(kn, Vector3(0, -0.45, 0.04), Vector3(0.08, 0.06, 0.22), skin)   # foot


## A plain fibre loincloth: always there, under whatever is worn.
static func _loincloth(hips: Node3D, mat: Callable, female := false) -> void:
	var r := 0.185 if female else 0.172
	_flat_seg(hips, Vector3(0, -0.1, 0), Vector3(0, 0.03, 0), r, r - 0.004, 0.72 if female else 0.7, mat.call(FIBRE_DARK))


## The female body's fibre bra (Block, Q62): a band round the chest that
## covers the breasts, with straps over the shoulders.
static func _bra(torso: Node3D, mat: Callable) -> void:
	var cloth: Material = mat.call(FIBRE_DARK)
	var bra := _pivot(torso, "bra", Vector3.ZERO)
	_flat_seg(bra, Vector3(0, 0.27, 0), Vector3(0, 0.33, 0), 0.153, 0.163, 0.66, cloth)
	for sx in [-1.0, 1.0]:
		_ball(bra, Vector3(sx * 0.068, 0.315, 0.074), 0.066, Vector3(1.0, 0.9, 0.85), cloth)
		HeldModels.seg(bra, Vector3(sx * 0.075, 0.35, 0.09), Vector3(sx * 0.1, 0.47, -0.02), 0.009, 0.009, cloth, 5)
		HeldModels.seg(bra, Vector3(sx * 0.1, 0.47, -0.02), Vector3(sx * 0.08, 0.33, -0.09), 0.009, 0.009, cloth, 5)


## Rough fibre starting tunic (decided by Block): to mid-thigh, short
## sleeves, a cord tied round the waist.
static func _fibre_tunic(hips: Node3D, torso: Node3D, mat: Callable, female := false) -> void:
	var cloth: Material = mat.call(FIBRE)
	if female:
		for sx in [-1.0, 1.0]:
			_ball(torso, Vector3(sx * 0.068, 0.315, 0.077), 0.07, Vector3(1.0, 0.92, 0.85), cloth)
	_flat_seg(torso, Vector3(0, 0.04, 0), Vector3(0, 0.34, 0), 0.158, 0.193, 0.64, cloth)
	_flat_seg(torso, Vector3(0, 0.34, 0), Vector3(0, 0.465, 0), 0.193, 0.128, 0.64, cloth)
	_flat_seg(hips, Vector3(0, -0.26, 0), Vector3(0, 0.1, 0), 0.215, 0.172, 0.72, cloth)   # skirt of the tunic
	var tie := Node3D.new()
	tie.scale = Vector3(1, 1, 0.68)
	hips.add_child(tie)
	HeldModels.lash(tie, Vector3(0, 0.08, 0), Vector3.UP, 0.172, 0.012, 2, mat.call(CORD))
	for side in ["l", "r"]:
		var sh: Node3D = torso.get_node("shoulder_" + side)
		HeldModels.seg(sh, Vector3(0, 0.01, 0), Vector3(0, -0.17, 0), 0.064, 0.058, cloth, 10)


## Rough fibre starting leggings.
static func _fibre_leggings(hips: Node3D, mat: Callable) -> void:
	_leggings(hips, mat.call(FIBRE_DARK))


## Leggings from the waist to the ankle in one material.
static func _leggings(hips: Node3D, dark: Material) -> void:
	_flat_seg(hips, Vector3(0, -0.12, 0), Vector3(0, 0.06, 0), 0.176, 0.172, 0.7, dark)
	for side in ["l", "r"]:
		var hp: Node3D = hips.get_node("hip_" + side)
		HeldModels.seg(hp, Vector3(0, 0.02, 0), Vector3(0, -0.43, 0), 0.087, 0.064, dark, 10)
		var kn: Node3D = hp.get_node("knee_" + side)
		HeldModels.seg(kn, Vector3.ZERO, Vector3(0, -0.36, 0), 0.064, 0.046, dark, 10)


## Rough fibre starting foot wraps, tied at the ankle.
static func _fibre_wraps(hips: Node3D, mat: Callable) -> void:
	for side in ["l", "r"]:
		var kn: Node3D = hips.get_node("hip_%s/knee_%s" % [side, side])
		_box(kn, Vector3(0, -0.445, 0.04), Vector3(0.095, 0.075, 0.235), mat.call(FIBRE))
		HeldModels.seg(kn, Vector3(0, -0.41, 0), Vector3(0, -0.34, 0), 0.05, 0.048, mat.call(FIBRE), 10)
		HeldModels.lash(kn, Vector3(0, -0.36, 0), Vector3.UP, 0.048, 0.02, 3, mat.call(CORD))


## The container on the back, hung from the torso so it leans with it.
static func _back_item(torso: Node3D, id: String, mat: Callable) -> void:
	var back := _pivot(torso, "back_item", Vector3(0, 0.0, -0.14))
	var cord: Material = mat.call(CORD)
	match id:
		"bark_basket", "grass_basket", "storage_basket", "withy_pack_basket":
			var look := BIRCH
			var r := Vector2(0.15, 0.18)
			var h := Vector2(0.08, 0.44)
			if id == "grass_basket":
				look = GRASS
			elif id == "withy_pack_basket":
				look = WITHY
				r = Vector2(0.17, 0.2)
				h = Vector2(0.0, 0.48)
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
## A belt: a cord or leather band round the waist with a loop per hang
## point (Belt; Block, Q41), and the tools hanging from them, head down
## (HeldModels where the tool has one, a simple shape otherwise).
static func _belt(hips: Node3D, mat: Callable, id := "belt", hung: Array = []) -> void:
	var band: Material = mat.call(CORD) if id == "cord_belt" else mat.call(HIDE_DARK)
	var holder := Node3D.new()
	holder.name = "belt"
	holder.scale = Vector3(1, 1, 0.72)
	hips.add_child(holder)
	var r := 0.176 if id == "cord_belt" else 0.178
	HeldModels.seg(holder, Vector3(0, 0.06, 0), Vector3(0, 0.08 if id == "cord_belt" else 0.1, 0), r + 0.002, r, band, 18)
	var n := Belt.hang_count(id) if id != "belt" else 0
	# Hang points: left hip, right hip, then the small of the back.
	var spots := [Vector3(0.17, 0.05, 0.03), Vector3(-0.17, 0.05, 0.03), Vector3(0.0, 0.05, -0.13)]
	for i in mini(n, spots.size()):
		var at: Vector3 = spots[i]
		var hp := _pivot(hips, "hang_%d" % i, at)
		HeldModels.lash(hp, Vector3.ZERO, Vector3.UP, 0.018, 0.012, 2, band)
		if i >= hung.size() or str(hung[i]) == "":
			continue
		var tid := str(hung[i])
		var t := HeldModels.build(tid, mat)
		if t != null:
			t.rotation = Vector3(PI, 0, 0.12 if at.x > 0.0 else -0.12)
			t.position = Vector3(0, -0.02, 0)
			t.name = "tool"
			hp.add_child(t)
		else:
			var c: Array = GameData.item(tid).get("look", {}).get("color", [0.5, 0.45, 0.4])
			var box := _box(hp, Vector3(0, -0.09, 0), Vector3(0.04, 0.16, 0.03), mat.call(["", Color(c[0], c[1], c[2]), Color(1, 1, 1)]))
			box.name = "tool"


# --- clothing (M4.1 hide work) ------------------------------------------------------

## A tube open at the front: `arc` radians of a tapered cylinder round +Y,
## centred on the back (-Z), drawn from both sides. depth flattens it front
## to back like the torso.
static func _open_tube(parent: Node3D, y0: float, y1: float, r0: float, r1: float, arc: float, depth: float, m: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 16
	for side in [1.0, -1.0]:
		for i in n:
			var a0 := PI - arc * 0.5 + arc * float(i) / float(n)
			var a1 := PI - arc * 0.5 + arc * float(i + 1) / float(n)
			var p00 := Vector3(sin(a0) * r0, y0, cos(a0) * r0 * depth)
			var p01 := Vector3(sin(a1) * r0, y0, cos(a1) * r0 * depth)
			var p10 := Vector3(sin(a0) * r1, y1, cos(a0) * r1 * depth)
			var p11 := Vector3(sin(a1) * r1, y1, cos(a1) * r1 * depth)
			var quad: Array = [p00, p10, p11, p00, p11, p01] if side > 0.0 else [p00, p11, p10, p00, p01, p11]
			for vv in quad:
				var v: Vector3 = vv
				var nrm: Vector3 = Vector3(v.x, 0, v.z / maxf(depth, 0.01)).normalized() * -side
				st.set_normal(nrm)
				st.set_uv(Vector2(atan2(v.x, v.z), v.y))
				st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	parent.add_child(mi)
	return mi


## Fur cloak: a wolf-fur cape from the shoulders to mid-thigh, open at the
## front, tied at the neck with a thong.
static func _fur_cloak(torso: Node3D, mat: Callable, look: Array = FUR_WOLF) -> void:
	var fur: Material = mat.call(look)
	var cloak := _pivot(torso, "cloak", Vector3.ZERO)
	_open_tube(cloak, 0.47, -0.36, 0.15, 0.27, PI * 1.45, 0.78, fur)
	# Shoulders: a fur collar over the top of the cape.
	var collar := Node3D.new()
	collar.scale = Vector3(1, 1, 0.7)
	cloak.add_child(collar)
	HeldModels.seg(collar, Vector3(0, 0.38, 0), Vector3(0, 0.5, 0), 0.23, 0.11, fur, 16)
	# The thong at the throat.
	var thong: Material = mat.call(HIDE_DARK)
	HeldModels.seg(cloak, Vector3(-0.06, 0.47, 0.085), Vector3(0.06, 0.47, 0.085), 0.008, 0.008, thong, 5)
	_ball(cloak, Vector3(0, 0.465, 0.09), 0.016, Vector3.ONE, thong)
	HeldModels.seg(cloak, Vector3(0, 0.46, 0.09), Vector3(0.01, 0.38, 0.1), 0.006, 0.005, thong, 5)


## Foot wraps: bulky hare-fur bundles round each foot and ankle, laced.
static func _fur_foot_wraps(hips: Node3D, mat: Callable, look: Array = FUR_HARE) -> void:
	var fur: Material = mat.call(look)
	var lace: Material = mat.call(HIDE_DARK)
	for side in ["l", "r"]:
		var kn: Node3D = hips.get_node("hip_%s/knee_%s" % [side, side])
		var wrap := _pivot(kn, "foot_wrap", Vector3.ZERO)
		_ball(wrap, Vector3(0, -0.43, 0.045), 0.085, Vector3(0.78, 0.62, 1.55), fur)
		HeldModels.seg(wrap, Vector3(0, -0.43, 0), Vector3(0, -0.3, 0), 0.07, 0.06, fur, 10)
		HeldModels.lash(wrap, Vector3(0, -0.36, 0), Vector3.UP, 0.066, 0.03, 3, lace)


## Mitts: hare-fur mittens with a separate thumb and a fur cuff at the wrist.
static func _fur_mitts(torso: Node3D, mat: Callable, look: Array = FUR_HARE) -> void:
	var fur: Material = mat.call(look)
	for side in ["l", "r"]:
		var el: Node3D = torso.get_node("shoulder_%s/elbow_%s" % [side, side])
		var mitt := _pivot(el, "mitt", Vector3.ZERO)
		HeldModels.seg(mitt, Vector3(0, -0.2, 0), Vector3(0, -0.26, 0), 0.05, 0.052, fur, 10)   # cuff
		_ball(mitt, Vector3(0, -0.315, 0.005), 0.054, Vector3(0.72, 1.2, 1.0), fur)
		_ball(mitt, Vector3(0, -0.29, 0.045), 0.022, Vector3(1.0, 1.5, 1.0), fur)   # thumb


# --- leather and the new furs (M4.1 leftovers) ---------------------------------------

## Leather tunic: to mid-thigh with sleeves to the wrist, laced at the
## throat, a thong round the waist.
static func _leather_tunic(hips: Node3D, torso: Node3D, mat: Callable, female: bool, look: Array) -> void:
	var hide: Material = mat.call(look)
	var lace: Material = mat.call(HIDE_DARK)
	var tunic := _pivot(torso, "leather_tunic", Vector3.ZERO)
	if female:
		for sx in [-1.0, 1.0]:
			_ball(tunic, Vector3(sx * 0.068, 0.315, 0.079), 0.071, Vector3(1.0, 0.92, 0.85), hide)
	_flat_seg(tunic, Vector3(0, 0.04, 0), Vector3(0, 0.34, 0), 0.16, 0.195, 0.65, hide)
	_flat_seg(tunic, Vector3(0, 0.34, 0), Vector3(0, 0.468, 0), 0.195, 0.13, 0.65, hide)
	_flat_seg(hips, Vector3(0, -0.28, 0), Vector3(0, 0.1, 0), 0.22, 0.174, 0.72, hide)
	var tie := Node3D.new()
	tie.scale = Vector3(1, 1, 0.68)
	hips.add_child(tie)
	HeldModels.lash(tie, Vector3(0, 0.08, 0), Vector3.UP, 0.175, 0.012, 2, lace)
	# Lacing at the throat.
	HeldModels.seg(tunic, Vector3(0, 0.46, 0.085), Vector3(0, 0.38, 0.11), 0.006, 0.006, lace, 5)
	for side in ["l", "r"]:
		var sh: Node3D = torso.get_node("shoulder_" + side)
		HeldModels.seg(sh, Vector3(0, 0.01, 0), Vector3(0, -0.29, 0), 0.066, 0.056, hide, 10)
		var el: Node3D = sh.get_node("elbow_" + side)
		HeldModels.seg(el, Vector3.ZERO, Vector3(0, -0.24, 0), 0.056, 0.045, hide, 10)


## Moccasins: soft leather shoes gathered round the foot, with a cuff tied
## at the ankle.
static func _moccasins(hips: Node3D, mat: Callable, look: Array) -> void:
	var hide: Material = mat.call(look)
	var lace: Material = mat.call(HIDE_DARK)
	for side in ["l", "r"]:
		var kn: Node3D = hips.get_node("hip_%s/knee_%s" % [side, side])
		var shoe := _pivot(kn, "moccasin", Vector3.ZERO)
		_box(shoe, Vector3(0, -0.447, 0.04), Vector3(0.092, 0.07, 0.232), hide)
		_ball(shoe, Vector3(0, -0.43, 0.14), 0.05, Vector3(0.9, 0.6, 1.0), hide)   # gathered toe
		HeldModels.seg(shoe, Vector3(0, -0.42, 0), Vector3(0, -0.32, 0), 0.056, 0.054, hide, 10)
		HeldModels.lash(shoe, Vector3(0, -0.35, 0), Vector3.UP, 0.055, 0.015, 2, lace)


## Fur hat: a round fur cap over the crown with a thick rolled brim.
static func _fur_hat(torso: Node3D, mat: Callable, look: Array) -> void:
	var neck: Node3D = torso.get_node("neck")
	var fur: Material = mat.call(look)
	var hat := _pivot(neck, "fur_hat", Vector3.ZERO)
	_ball(hat, Vector3(0, 0.25, -0.006), 0.118, Vector3(0.9, 0.78, 1.0), fur)
	var brim := Node3D.new()
	brim.scale = Vector3(1, 1, 1.08)
	hat.add_child(brim)
	HeldModels.seg(brim, Vector3(0, 0.21, -0.006), Vector3(0, 0.26, -0.006), 0.118, 0.112, fur, 16)
