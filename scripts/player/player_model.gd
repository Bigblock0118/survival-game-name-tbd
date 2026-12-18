class_name PlayerModel
extends RefCounted
## The player's body with what it wears, built from boxes in real metres
## (in the spirit of Vintage Story's characters, asked for by Block, like the
## wildlife in AnimalModels): an adult of about 1.75 m, feet at the origin,
## facing +Z (as animals do at yaw 0). The equipment screen shows it;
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
	"jacket": ["fur_cloak", "grass_rain_cape", "bark_rain_cape"],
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
		_bra(torso, mat, str(worn.get("shirt", "")) == "")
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
				elif id == "grass_rain_cape" or id == "bark_rain_cape":
					_rain_cape(torso, mat, id == "bark_rain_cape")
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


static func _box(parent: Node3D, at: Vector3, sz: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.position = at
	mi.rotation = rot
	mi.material_override = m
	parent.add_child(mi)
	return mi


## A flat strap box from a to b, w wide and t thick (straps, thongs).
static func _strap(parent: Node3D, a: Vector3, b: Vector3, w: float, t: float, m: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = Vector3(w, a.distance_to(b), t)
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = m
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	if x.dot(Vector3.RIGHT) < 0.0:
		x = -x
	mi.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	parent.add_child(mi)
	return mi


## Body sizes: the female body is a little narrower in the shoulders and
## wider in the hips (then scaled down as a whole about the hips).
static func _dims(female: bool) -> Dictionary:
	return {
		"pelvis": Vector3(0.35 if female else 0.33, 0.2, 0.2),
		"chest": Vector3(0.34 if female else 0.38, 0.42, 0.22),
		"shoulder_x": 0.225 if female else 0.245,
		"hip_x": 0.095 if female else 0.088,
	}


static func _body(root: Node3D, hips: Node3D, torso: Node3D, mat: Callable, female := false) -> void:
	var skin: Material = mat.call(SKIN)
	var d := _dims(female)
	# Pelvis and chest (hips pivot at 0.94 m).
	_box(hips, Vector3(0, -0.01, 0), d["pelvis"], skin)
	if female:
		_box(torso, Vector3(0, 0.15, 0), Vector3(0.31, 0.18, 0.19), skin)    # waist
		_box(torso, Vector3(0, 0.36, 0), Vector3(0.34, 0.24, 0.2), skin)
		_box(torso, Vector3(0, 0.31, 0.115), Vector3(0.25, 0.1, 0.05), skin)  # bust
	else:
		_box(torso, Vector3(0, 0.27, 0), d["chest"], skin)
	# Neck and a cube head.
	var neck := _pivot(torso, "neck", Vector3(0, 0.48, 0))
	_box(neck, Vector3(0, 0.03, 0), Vector3(0.11, 0.09, 0.11), skin)
	_box(neck, Vector3(0, 0.19, 0.01), Vector3(0.23, 0.25, 0.24), skin)
	_box(neck, Vector3(0, 0.17, 0.142), Vector3(0.035, 0.055, 0.03), skin)   # nose
	var eye: Material = mat.call(EYES)
	for sx: float in [-1.0, 1.0]:
		_box(neck, Vector3(sx * 0.052, 0.21, 0.131), Vector3(0.035, 0.024, 0.01), eye)
		_box(neck, Vector3(sx * 0.122, 0.18, 0.0), Vector3(0.018, 0.06, 0.045), skin)   # ears
	# Hair: a cap over the crown and down the back of the head.
	var hair: Material = mat.call(HAIR)
	_box(neck, Vector3(0, 0.3, -0.005), Vector3(0.245, 0.075, 0.26), hair)
	_box(neck, Vector3(0, 0.2, -0.115), Vector3(0.245, 0.2, 0.04), hair)
	for sx: float in [-1.0, 1.0]:
		_box(neck, Vector3(sx * 0.12, 0.25, -0.03), Vector3(0.012, 0.09, 0.19), hair)   # over the ears
	if female:
		# Long hair: falls behind the neck to between the shoulder blades.
		var long := _pivot(neck, "long_hair", Vector3.ZERO)
		_box(long, Vector3(0, -0.02, -0.14), Vector3(0.25, 0.4, 0.05), hair)
		for sx: float in [-1.0, 1.0]:
			_box(neck, Vector3(sx * 0.12, 0.13, -0.02), Vector3(0.02, 0.14, 0.14), hair)
	# Arms: shoulder pivots, elbows below.
	for side in [["l", 1.0], ["r", -1.0]]:
		var sx: float = side[1]
		var sh := _pivot(torso, "shoulder_" + str(side[0]), Vector3(sx * float(d["shoulder_x"]), 0.42, 0))
		sh.rotation.z = sx * 0.04
		_box(sh, Vector3(0, -0.13, 0), Vector3(0.11, 0.32, 0.11), skin)
		var el := _pivot(sh, "elbow_" + str(side[0]), Vector3(0, -0.29, 0))
		el.rotation.x = -0.12
		_box(el, Vector3(0, -0.13, 0), Vector3(0.1, 0.28, 0.1), skin)
		_box(el, Vector3(0, -0.315, 0.005), Vector3(0.085, 0.1, 0.07), skin)   # hand
	# Legs: hip pivots, knees below; feet at the origin.
	for side in [["l", 1.0], ["r", -1.0]]:
		var sx: float = side[1]
		var hp := _pivot(hips, "hip_" + str(side[0]), Vector3(sx * float(d["hip_x"]), -0.03, 0))
		_box(hp, Vector3(0, -0.21, 0), Vector3(0.15, 0.44, 0.16), skin)
		var kn := _pivot(hp, "knee_" + str(side[0]), Vector3(0, -0.43, 0))
		_box(kn, Vector3(0, -0.21, 0), Vector3(0.13, 0.42, 0.13), skin)
		_box(kn, Vector3(0, -0.445, 0.04), Vector3(0.13, 0.07, 0.25), skin)   # foot


## A plain fibre loincloth: always there, under whatever is worn.
static func _loincloth(hips: Node3D, mat: Callable, female := false) -> void:
	var p: Vector3 = _dims(female)["pelvis"]
	_box(hips, Vector3(0, -0.04, 0), Vector3(p.x + 0.012, 0.15, p.z + 0.012), mat.call(FIBRE_DARK))


## The female body's fibre bra (Block, Q62): a band round the chest that
## covers the bust, with straps over the shoulders.
static func _bra(torso: Node3D, mat: Callable, straps := true) -> void:
	var cloth: Material = mat.call(FIBRE_DARK)
	var bra := _pivot(torso, "bra", Vector3.ZERO)
	_box(bra, Vector3(0, 0.31, 0), Vector3(0.352, 0.1, 0.212), cloth)
	_box(bra, Vector3(0, 0.31, 0.117), Vector3(0.262, 0.112, 0.06), cloth)
	if not straps:
		return   # hidden under a shirt
	for sx: float in [-1.0, 1.0]:
		_strap(bra, Vector3(sx * 0.1, 0.36, 0.106), Vector3(sx * 0.11, 0.48, 0.0), 0.03, 0.012, cloth)
		_strap(bra, Vector3(sx * 0.11, 0.48, 0.0), Vector3(sx * 0.1, 0.36, -0.106), 0.03, 0.012, cloth)


## Rough fibre starting tunic (decided by Block): to mid-thigh, short
## sleeves, a cord tied round the waist.
static func _fibre_tunic(hips: Node3D, torso: Node3D, mat: Callable, female := false) -> void:
	var cloth: Material = mat.call(FIBRE)
	if female:
		_box(torso, Vector3(0, 0.27, 0), Vector3(0.36, 0.44, 0.23), cloth)
		_box(torso, Vector3(0, 0.31, 0.12), Vector3(0.27, 0.12, 0.06), cloth)
	else:
		_box(torso, Vector3(0, 0.265, 0), Vector3(0.4, 0.43, 0.24), cloth)
	var p: Vector3 = _dims(female)["pelvis"]
	_box(hips, Vector3(0, -0.08, 0), Vector3(p.x + 0.05, 0.36, p.z + 0.045), cloth)   # skirt of the tunic
	_box(hips, Vector3(0, 0.08, 0), Vector3(p.x + 0.064, 0.022, p.z + 0.058), mat.call(CORD))   # tie
	for side in ["l", "r"]:
		var sh: Node3D = torso.get_node("shoulder_" + side)
		_box(sh, Vector3(0, -0.06, 0), Vector3(0.128, 0.19, 0.128), cloth)


## Rough fibre starting leggings.
static func _fibre_leggings(hips: Node3D, mat: Callable) -> void:
	_leggings(hips, mat.call(FIBRE_DARK))


## Leggings from the waist to the ankle in one material (fibre or leather).
static func _leggings(hips: Node3D, dark: Material) -> void:
	var female := str(hips.get_parent().get_meta("body", "male")) == "female"
	var p: Vector3 = _dims(female)["pelvis"]
	_box(hips, Vector3(0, -0.02, 0), Vector3(p.x + 0.02, 0.19, p.z + 0.02), dark)
	for side in ["l", "r"]:
		var hp: Node3D = hips.get_node("hip_" + side)
		_box(hp, Vector3(0, -0.21, 0), Vector3(0.163, 0.45, 0.173), dark)
		var kn: Node3D = hp.get_node("knee_" + side)
		_box(kn, Vector3(0, -0.18, 0), Vector3(0.143, 0.37, 0.143), dark)


## Rough fibre starting foot wraps, tied at the ankle.
static func _fibre_wraps(hips: Node3D, mat: Callable) -> void:
	var cloth: Material = mat.call(FIBRE)
	for side in ["l", "r"]:
		var kn: Node3D = hips.get_node("hip_%s/knee_%s" % [side, side])
		_box(kn, Vector3(0, -0.443, 0.04), Vector3(0.146, 0.082, 0.266), cloth)
		_box(kn, Vector3(0, -0.375, 0), Vector3(0.146, 0.09, 0.146), cloth)
		_box(kn, Vector3(0, -0.36, 0), Vector3(0.152, 0.018, 0.152), mat.call(CORD))


## The container on the back, hung from the torso so it leans with it.
static func _back_item(torso: Node3D, id: String, mat: Callable) -> void:
	var back := _pivot(torso, "back_item", Vector3(0, 0.0, -0.11))
	var cord: Material = mat.call(CORD)
	match id:
		"bark_basket", "grass_basket", "storage_basket", "withy_pack_basket":
			var look := ["bark.birch", Color(0.82, 0.8, 0.74), Color(0.72, 0.7, 0.65)]
			var sz := Vector3(0.3, 0.38, 0.24)
			var y0 := 0.08
			if id == "grass_basket":
				look = GRASS
			elif id == "withy_pack_basket":
				look = WITHY
				sz = Vector3(0.34, 0.48, 0.28)
				y0 = 0.0
			elif id == "storage_basket":
				look = GRASS_COIL
				sz = Vector3(0.36, 0.48, 0.3)
				y0 = 0.02
			var m: Material = mat.call(look)
			_box(back, Vector3(0, y0 + sz.y * 0.5, -sz.z * 0.5), sz, m)
			_box(back, Vector3(0, y0 + sz.y - 0.015, -sz.z * 0.5), Vector3(sz.x + 0.02, 0.03, sz.z + 0.02), cord)   # rim
			_box(back, Vector3(0, y0 + 0.02, -sz.z * 0.5), Vector3(sz.x + 0.012, 0.02, sz.z + 0.012), cord)
		"pack_frame":
			# Two uprights joined at the top, with two boards lashed across.
			var wood: Material = mat.call(WOOD)
			for sx: float in [-1.0, 1.0]:
				_box(back, Vector3(sx * 0.15, 0.2, -0.03), Vector3(0.03, 0.66, 0.03), wood)
			_box(back, Vector3(0, 0.545, -0.03), Vector3(0.33, 0.03, 0.03), wood)
			for y: float in [0.02, 0.36]:
				_box(back, Vector3(0, y, -0.05), Vector3(0.36, 0.07, 0.018), wood)
				for sx: float in [-1.0, 1.0]:
					_box(back, Vector3(sx * 0.15, y, -0.03), Vector3(0.042, 0.04, 0.042), cord)
			# A bundle tied on, so the frame reads as carrying something.
			_box(back, Vector3(0, 0.22, -0.15), Vector3(0.28, 0.2, 0.18), mat.call(HIDE_DARK))
			_box(back, Vector3(0, 0.22, -0.15), Vector3(0.02, 0.21, 0.19), cord)
	# Shoulder straps over the front.
	for sx: float in [-1.0, 1.0]:
		_strap(back, Vector3(sx * 0.1, 0.46, 0.0), Vector3(sx * 0.1, 0.495, 0.13), 0.04, 0.012, cord)
		_strap(back, Vector3(sx * 0.1, 0.495, 0.13), Vector3(sx * 0.11, 0.2, 0.236), 0.04, 0.012, cord)
		_strap(back, Vector3(sx * 0.11, 0.2, 0.236), Vector3(sx * 0.13, 0.06, 0.12), 0.04, 0.012, cord)


## A belt: a cord or leather band round the waist with a loop per hang
## point (Belt; Block, Q41), and the tools hanging from them, head down
## (HeldModels where the tool has one, a simple shape otherwise).
static func _belt(hips: Node3D, mat: Callable, id := "belt", hung: Array = []) -> void:
	var band: Material = mat.call(CORD) if id == "cord_belt" else mat.call(HIDE_DARK)
	var holder := _pivot(hips, "belt", Vector3.ZERO)
	var bh := 0.025 if id == "cord_belt" else 0.045
	_box(holder, Vector3(0, 0.07, 0), Vector3(0.42, bh, 0.27), band)   # over a tunic skirt
	var n := Belt.hang_count(id) if id != "belt" else 0
	# Hang points: left hip, right hip, then the small of the back.
	var spots := [Vector3(0.22, 0.05, 0.03), Vector3(-0.22, 0.05, 0.03), Vector3(0.0, 0.05, -0.145)]
	for i in mini(n, spots.size()):
		var at: Vector3 = spots[i]
		var hp := _pivot(hips, "hang_%d" % i, at)
		_box(hp, Vector3(0, -0.005, 0), Vector3(0.036, 0.03, 0.036), band)
		if i >= hung.size() or str(hung[i]) == "":
			continue
		var tid := str(hung[i])
		if Belt.is_pouch(tid):
			# A pouch (Block, Q45): a small bag with a flap, hung by its loop.
			var pc: Array = GameData.item(tid).get("look", {}).get("color", [0.5, 0.45, 0.4])
			var pm: Material = mat.call(["", Color(pc[0], pc[1], pc[2]), Color(1, 1, 1)])
			var bag := _box(hp, Vector3(0, -0.07, 0.012 if at.z >= 0.0 else -0.012), Vector3(0.09, 0.1, 0.045), pm)
			bag.name = "tool"
			_box(bag, Vector3(0, 0.035, 0.024 if at.z >= 0.0 else -0.024), Vector3(0.092, 0.04, 0.006), pm)
			continue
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

## Fur cloak: a wolf-fur cape from the shoulders to mid-thigh, open at the
## front, tied at the neck with a thong.
static func _fur_cloak(torso: Node3D, mat: Callable, look: Array = FUR_WOLF) -> void:
	var fur: Material = mat.call(look)
	var cloak := _pivot(torso, "cloak", Vector3.ZERO)
	_box(cloak, Vector3(0, 0.06, -0.15), Vector3(0.48, 0.84, 0.05), fur)          # back panel
	for sx: float in [-1.0, 1.0]:
		_box(cloak, Vector3(sx * 0.235, 0.06, -0.035), Vector3(0.05, 0.84, 0.21), fur)   # sides
		_box(cloak, Vector3(sx * 0.175, 0.06, 0.1), Vector3(0.12, 0.84, 0.05), fur)      # front edges, open between
	_box(cloak, Vector3(0, 0.47, -0.02), Vector3(0.5, 0.1, 0.3), fur)               # collar over the shoulders
	var thong: Material = mat.call(HIDE_DARK)
	_box(cloak, Vector3(0, 0.45, 0.13), Vector3(0.12, 0.016, 0.012), thong)
	_box(cloak, Vector3(0, 0.45, 0.136), Vector3(0.03, 0.03, 0.02), thong)
	_box(cloak, Vector3(0.008, 0.4, 0.136), Vector3(0.01, 0.09, 0.01), thong)


## Rain cape (Block, question 204): a cape from the shoulders to the knees,
## wider at the hem, in tiers that overlap like thatch: twined grass, or birch
## bark sheets stitched with root. Tied at the neck.
static func _rain_cape(torso: Node3D, mat: Callable, bark: bool) -> void:
	var look: Array = BIRCH if bark else GRASS
	var m: Material = mat.call(look)
	var cape := _pivot(torso, "cloak", Vector3.ZERO)
	# Three tiers, each a little wider and further out than the one above.
	for i in 3:
		var y := 0.34 - float(i) * 0.33
		var w := 0.5 + float(i) * 0.06
		var d := 0.05 + float(i) * 0.015
		_box(cape, Vector3(0, y, -0.15 - float(i) * 0.012), Vector3(w, 0.36, d), m)          # back
		for sx: float in [-1.0, 1.0]:
			_box(cape, Vector3(sx * (w * 0.5 - 0.02), y, -0.03), Vector3(0.05, 0.36, 0.24 + float(i) * 0.02), m)   # sides
			_box(cape, Vector3(sx * (w * 0.5 - 0.06), y, 0.1 + float(i) * 0.012), Vector3(0.1, 0.36, d), m)       # front edges
	_box(cape, Vector3(0, 0.49, -0.02), Vector3(0.52, 0.1, 0.3), m)   # over the shoulders
	var tie: Material = mat.call(HIDE_DARK)
	_box(cape, Vector3(0, 0.45, 0.13), Vector3(0.12, 0.016, 0.012), tie)


## Foot wraps: bulky hare-fur bundles round each foot and ankle, laced.
static func _fur_foot_wraps(hips: Node3D, mat: Callable, look: Array = FUR_HARE) -> void:
	var fur: Material = mat.call(look)
	var lace: Material = mat.call(HIDE_DARK)
	for side in ["l", "r"]:
		var kn: Node3D = hips.get_node("hip_%s/knee_%s" % [side, side])
		var wrap := _pivot(kn, "foot_wrap", Vector3.ZERO)
		_box(wrap, Vector3(0, -0.432, 0.04), Vector3(0.165, 0.1, 0.28), fur)
		_box(wrap, Vector3(0, -0.34, 0), Vector3(0.16, 0.13, 0.16), fur)
		_box(wrap, Vector3(0, -0.35, 0), Vector3(0.166, 0.02, 0.166), lace)
		_box(wrap, Vector3(0, -0.31, 0), Vector3(0.166, 0.02, 0.166), lace)


## Mitts: hare-fur mittens with a separate thumb and a fur cuff at the wrist.
static func _fur_mitts(torso: Node3D, mat: Callable, look: Array = FUR_HARE) -> void:
	var fur: Material = mat.call(look)
	for side in ["l", "r"]:
		var el: Node3D = torso.get_node("shoulder_%s/elbow_%s" % [side, side])
		var mitt := _pivot(el, "mitt", Vector3.ZERO)
		_box(mitt, Vector3(0, -0.235, 0), Vector3(0.125, 0.07, 0.125), fur)   # cuff
		_box(mitt, Vector3(0, -0.32, 0.005), Vector3(0.105, 0.12, 0.09), fur)
		_box(mitt, Vector3(0, -0.29, 0.06), Vector3(0.04, 0.06, 0.04), fur)   # thumb


# --- leather and the new furs (M4.1 leftovers) ---------------------------------------

## Leather tunic: to mid-thigh with sleeves to the wrist, laced at the
## throat, a thong round the waist.
static func _leather_tunic(hips: Node3D, torso: Node3D, mat: Callable, female: bool, look: Array) -> void:
	var hide: Material = mat.call(look)
	var lace: Material = mat.call(HIDE_DARK)
	var tunic := _pivot(torso, "leather_tunic", Vector3.ZERO)
	if female:
		_box(tunic, Vector3(0, 0.27, 0), Vector3(0.365, 0.45, 0.235), hide)
		_box(tunic, Vector3(0, 0.31, 0.12), Vector3(0.275, 0.125, 0.065), hide)
	else:
		_box(tunic, Vector3(0, 0.265, 0), Vector3(0.405, 0.435, 0.245), hide)
	var p: Vector3 = _dims(female)["pelvis"]
	_box(hips, Vector3(0, -0.1, 0), Vector3(p.x + 0.055, 0.4, p.z + 0.05), hide)   # skirt to mid-thigh
	_box(hips, Vector3(0, 0.08, 0), Vector3(p.x + 0.07, 0.026, p.z + 0.064), lace)   # waist thong
	_box(tunic, Vector3(0, 0.43, 0.125), Vector3(0.012, 0.07, 0.01), lace)   # throat lacing
	_box(tunic, Vector3(0, 0.45, 0.127), Vector3(0.05, 0.012, 0.01), lace)
	for side in ["l", "r"]:
		var sh: Node3D = torso.get_node("shoulder_" + side)
		_box(sh, Vector3(0, -0.13, 0), Vector3(0.128, 0.33, 0.128), hide)
		var el: Node3D = sh.get_node("elbow_" + side)
		_box(el, Vector3(0, -0.12, 0), Vector3(0.118, 0.25, 0.118), hide)


## Moccasins: soft leather shoes round the foot, with a cuff tied at the
## ankle.
static func _moccasins(hips: Node3D, mat: Callable, look: Array) -> void:
	var hide: Material = mat.call(look)
	var lace: Material = mat.call(HIDE_DARK)
	for side in ["l", "r"]:
		var kn: Node3D = hips.get_node("hip_%s/knee_%s" % [side, side])
		var shoe := _pivot(kn, "moccasin", Vector3.ZERO)
		_box(shoe, Vector3(0, -0.443, 0.04), Vector3(0.145, 0.08, 0.265), hide)
		_box(shoe, Vector3(0, -0.37, 0), Vector3(0.145, 0.1, 0.145), hide)   # cuff
		_box(shoe, Vector3(0, -0.35, 0), Vector3(0.151, 0.016, 0.151), lace)


## Fur hat: a fur cap over the crown with a thick rolled brim.
static func _fur_hat(torso: Node3D, mat: Callable, look: Array) -> void:
	var neck: Node3D = torso.get_node("neck")
	var fur: Material = mat.call(look)
	var hat := _pivot(neck, "fur_hat", Vector3.ZERO)
	_box(hat, Vector3(0, 0.325, -0.005), Vector3(0.25, 0.1, 0.265), fur)
	_box(hat, Vector3(0, 0.27, -0.005), Vector3(0.27, 0.06, 0.285), fur)   # brim
