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
## turns one into a Material (PlayerModel.body_material by default).
##
## The look (restyled from Block's 2026-12-18 reference sheets, first draft):
## a bigger cube head with block eyes, nose and ears, and chunky texels (the
## surface.player_* layers read with nearest filtering by player_surface.gdshader,
## one texel about 1.5 cm). Fur is shaggy: rings and fringes of tufts merged
## into one mesh per piece (_tufts). Clothes are layered: hems, cuffs,
## lacing, a knotted cord belt with hanging ends, bracers on the mitts, fur
## cuffs on the foot wraps, a lashed pack frame, and a bone toggle closing
## the fur cloak (Block chose the toggle over the reference's pendant).
##
## Limbs, torso and clothes taper and carry painted detail (Block, 2026-12-28):
## PlayerMesh.part stacks a few rectangles into one shape and lays it on the
## painted sheet, PlayerMesh.joint fills the elbows, knees and shoulders so a
## bent limb shows no gap. The profiles are the rows in _body, _tunic and the
## garments below. Straps, bands and baskets stay plain boxes.
##
## body: "male" or "female" (Block, Q62). The female body is a little
## shorter (FEMALE_SCALE), with narrower shoulders, wider hips, a chest, long
## hair, and a fibre bra under everything as well as the loincloth.
##
## look (optional, PlayerLook.of; character customization, Block 2026-12-23):
## skin tone, hair colour and style, beard and eye colour. The SKIN, HAIR and
## EYES looks are swapped for the player's own wherever a part asks for them;
## PlayerHair builds the hair and beard. Height scales the whole body from the
## feet; build widens or narrows the body and limbs (the hips pivot, so every
## garment follows) and not the head (the neck pivot is scaled back). Without
## a look the body keeps the old look.

const HEIGHT := 1.75
const BODIES := ["male", "female"]
const FEMALE_SCALE := 0.945   ## about 1.65 m
const PLAYER_SHADER := "res://scripts/player/player_surface.gdshader"

## Body and clothing looks: the surface.player_* layers (tools/generator
## player_pixel.py), tinted. The fur layer is a light neutral pelt, tinted
## per species.
const SKIN := ["surface.player_skin", Color(0.8, 0.62, 0.48), Color(1, 1, 1)]
const HAIR := ["surface.player_hair", Color(0.24, 0.17, 0.12), Color(1, 1, 1)]
const HIDE := ["surface.player_hide", Color(0.5, 0.34, 0.22), Color(1.08, 1.0, 0.92)]
const HIDE_DARK := ["surface.player_hide", Color(0.36, 0.24, 0.16), Color(0.74, 0.66, 0.6)]
const FIBRE := ["surface.player_fibre", Color(0.6, 0.55, 0.44), Color(1, 1, 1)]
const FIBRE_DARK := ["surface.player_fibre", Color(0.48, 0.44, 0.35), Color(0.8, 0.78, 0.72)]
const FUR_WOLF := ["surface.player_fur", Color(0.62, 0.6, 0.56), Color(0.98, 0.96, 0.93)]
const FUR_HARE := ["surface.player_fur", Color(0.62, 0.52, 0.4), Color(1.0, 0.86, 0.68)]
## Fur and leather looks by hide material (M4.1 leftovers).
const FUR_LOOKS := {
	"wolf_hide": FUR_WOLF,
	"hare_hide": FUR_HARE,
	"beaver_hide": ["surface.player_fur", Color(0.36, 0.24, 0.16), Color(0.62, 0.42, 0.28)],
	"fox_hide": ["surface.player_fur", Color(0.66, 0.36, 0.18), Color(1.3, 0.7, 0.4)],
	"badger_hide": ["surface.player_fur", Color(0.52, 0.51, 0.48), Color(0.86, 0.85, 0.82)],
	"bear_hide": ["surface.player_fur", Color(0.36, 0.25, 0.16), Color(0.62, 0.44, 0.3)],
	"otter_hide": ["surface.player_fur", Color(0.3, 0.22, 0.16), Color(0.56, 0.42, 0.3)],
	"seal_hide": ["surface.player_fur", Color(0.46, 0.45, 0.42), Color(0.8, 0.78, 0.72)],
}
const LEATHER_LOOKS := {
	"deer_hide": ["surface.player_hide", Color(0.5, 0.36, 0.25), Color(1.04, 0.98, 0.9)],
	"boar_hide": ["surface.player_hide", Color(0.42, 0.3, 0.21), Color(0.82, 0.76, 0.7)],
}
## Woven cloth and spun thread by fibre (question 332): nettle, willow bast, wool.
const CLOTH_LOOKS := {
	"nettle": ["surface.player_fibre", Color(0.52, 0.52, 0.42), Color(0.84, 0.86, 0.74)],
	"willow_bast": ["surface.player_fibre", Color(0.5, 0.39, 0.26), Color(0.8, 0.66, 0.48)],
	"wool": ["surface.player_fibre", Color(0.66, 0.6, 0.5), Color(0.98, 0.92, 0.8)],
}
const EYES := ["", Color(0.08, 0.07, 0.06), Color(1, 1, 1)]
const CORD := ["surface.player_cord", Color(0.7, 0.58, 0.4), Color(1, 1, 1)]
const CORD_DARK := ["surface.player_cord", Color(0.5, 0.4, 0.28), Color(0.72, 0.66, 0.58)]
const BONE := ["", Color(0.86, 0.82, 0.7), Color(1, 1, 1)]
const WOOD := HeldModels.PEELED
const BIRCH := HeldModels.BIRCH
const GRASS := ["detail.fibre", Color(0.6, 0.57, 0.36), Color(0.76, 0.72, 0.46)]
const WITHY := ["surface.weave", Color(0.5, 0.42, 0.28), Color(1, 1, 1)]
const GRASS_COIL := ["detail.fibre", Color(0.66, 0.6, 0.38), Color(0.84, 0.76, 0.5)]

## Worn items that have a model, by slot.
const MODELS := {
	"back": ["bark_basket", "grass_basket", "storage_basket", "pack_frame", "withy_pack_basket", "cloth_sack"],
	"belt": ["belt", "cord_belt", "leather_belt"],
	"shirt": ["rough_fibre_tunic", "leather_tunic", "cloth_tunic", "hunter_vest", "forager_tunic", "toolmaker_tunic", "firekeeper_tunic", "herder_vest", "potter_tunic"],
	"pants": ["rough_fibre_leggings", "leather_leggings", "cloth_leggings"],
	"jacket": ["fur_cloak", "grass_rain_cape", "bark_rain_cape", "cloth_cloak"],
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
static func build(worn: Dictionary, mat: Callable = Callable(), body := "male", look: Dictionary = {}) -> Node3D:
	if not mat.is_valid():
		mat = body_material
	var female := body == "female"
	var pl := look.duplicate()
	pl["body"] = body
	pl = PlayerLook.of({"body": body, "look": pl})
	# The player's own skin, hair and eyes in place of the base looks.
	var own := {str(SKIN): PlayerLook.skin_look(pl), str(HAIR): PlayerLook.hair_look(pl), str(EYES): PlayerLook.eye_look(pl)}
	# One material per look in a model, however many boxes use it.
	var made := {}
	var base := mat
	mat = func(lk: Array) -> Material:
		var key := str(lk)
		if not made.has(key):
			made[key] = base.call(own[key] if own.has(key) else lk)
		return made[key]
	var root := Node3D.new()
	root.name = "PlayerModel"
	root.set_meta("body", "female" if female else "male")
	root.set_meta("look", PlayerLook.key(pl))
	var hips := _pivot(root, "hips", Vector3(0, 0.94, 0))
	if female:
		# The same rig scaled down about the hips, feet kept on the ground.
		hips.position.y = 0.94 * FEMALE_SCALE
		hips.scale = Vector3.ONE * FEMALE_SCALE
	var torso := _pivot(hips, "torso", Vector3.ZERO)
	_body(root, hips, torso, mat, female, pl, str(worn.get("hat", "")) != "")
	var wide := PlayerLook.width(pl)
	if not is_equal_approx(wide, 1.0):
		hips.scale *= Vector3(wide, 1.0, wide)
		var neck := torso.get_node("neck") as Node3D
		neck.scale = Vector3(1.0 / wide, 1.0, 1.0 / wide)
	root.scale = Vector3.ONE * PlayerLook.height_scale(pl)
	_loincloth(hips, mat, female)
	if female:
		_bra(torso, mat, str(worn.get("shirt", "")) == "")
	# Inner layers first, so the order of `worn` doesn't matter.
	var order := ["pants", "shirt", "shoes", "gloves", "belt", "jacket", "back", "hat", "face"]
	var mats: Dictionary = worn.get("mats", {})
	var plain := mat
	for slot in order:
		if not worn.has(slot):
			continue
		var id := str(worn[slot])
		if id == "":
			continue
		mat = painted_material(plain, str(worn.get("tints", {}).get(slot, "")))
		match slot:
			"shirt":
				if id == "rough_fibre_tunic":
					_fibre_tunic(hips, torso, mat, female)
				elif id == "leather_tunic":
					_leather_tunic(hips, torso, mat, female, leather_look(str(mats.get(slot, ""))))
				elif id == "cloth_tunic":
					_cloth_tunic(hips, torso, mat, female, cloth_look(str(mats.get(slot, ""))))
				elif ClassClothes.SHIRTS.has(id):
					ClassClothes.build(id, hips, torso, mat, female)   # a class's starting tunic (Classes)
			"pants":
				if id == "rough_fibre_leggings":
					_fibre_leggings(hips, mat)
				elif id == "leather_leggings":
					_leather_leggings(hips, mat, leather_look(str(mats.get(slot, ""))))
				elif id == "cloth_leggings":
					_cloth_leggings(hips, mat, cloth_look(str(mats.get(slot, ""))))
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
				elif id == "cloth_cloak":
					_cloth_cloak(torso, mat, cloth_look(str(mats.get(slot, ""))))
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
	# The map in the map slot hangs at the hip (Block, question 2145).
	if str(worn.get("map", "")) != "":
		_hip_map(hips, plain, str(worn["map"]))
	return root


## The fur look for a hide material (fallback when unknown or not given).
static func fur_look(material_id: String, fallback: Array) -> Array:
	return FUR_LOOKS.get(material_id, fallback)


## The cloth look for a thread's fibre (nettle by default).
static func cloth_look(material_id: String) -> Array:
	var sp := StoneLooks.split(material_id)   # "<fibre>~dye:<colour>:<how>" for dyed cloth (Dyes)
	var look: Array = CLOTH_LOOKS.get(sp[0], CLOTH_LOOKS["nettle"])
	return Dyes.dye_look(look, sp[1]) if Dyes.is_spec(sp[1]) else look


## The same look a shade darker, for hems, seams and bands.
static func cloth_dark(look: Array) -> Array:
	return [look[0], (look[1] as Color).darkened(0.22), (look[2] as Color) * 0.76]


## The leather look for a hide material (deer by default).
static func leather_look(material_id: String) -> Array:
	return LEATHER_LOOKS.get(material_id, LEATHER_LOOKS["deer_hide"])


## A material for a look, textured from the shared array when the layer
## exists. The surface.player_* layers get the body's crisp texels (body_material);
## anything else (held tools) the smooth surface shader.
static func material(look: Array) -> Material:
	if String(look[0]).begins_with("surface.player_"):
		return body_material(look)
	var layer := BlockTextures.entity_layer(String(look[0])) if String(look[0]) != "" else -1
	if layer < 0:
		return _flat(look)
	var m := ShaderMaterial.new()
	m.shader = load(EntityViews.SURFACE_SHADER)
	BlockTextures.bind_entity_pages(m, BlockTextures.entity_texture_pages())
	m.set_shader_parameter("layer", float(layer))
	m.set_shader_parameter("flat_colour", look[1])
	m.set_shader_parameter("tint", look[2])
	# Fur reads as clumps rather than noise at a coarser scale.
	m.set_shader_parameter("tiles", 2.5 if String(look[0]).begins_with("surface.fur") else 6.0)
	return m


## The body's material for a look: nearest-filtered texels, one repeat per
## metre for the surface.player_* layers (finer for other layers, such as a basket's).
static func body_material(look: Array) -> Material:
	var layer := BlockTextures.entity_layer(String(look[0])) if String(look[0]) != "" else -1
	if layer < 0:
		return _flat(look)
	var pages := BlockTextures.entity_texture_pages()
	return PlayerMesh.shared("mat|%s|%d|%s" % [look, layer, pages], func() -> Resource: return _surface(look, layer, pages)) as Material


static func _surface(look: Array, layer: int, pages: Array) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(PLAYER_SHADER)
	BlockTextures.bind_entity_pages(m, pages)
	m.set_shader_parameter("layer", float(layer))
	m.set_shader_parameter("flat_colour", look[1])
	m.set_shader_parameter("tint", look[2])
	m.set_shader_parameter("tiles", 1.0 if String(look[0]).begins_with("surface.player_") else 2.5)
	m.set_shader_parameter("rough", roughness_of(look))
	m.set_shader_parameter("sheet", load(PlayerMesh.SHEET))
	return m


## How rough a look's surface is, so skin, leather and bone catch a little
## light and fibre and fur don't (the numbers are Block's, 2026-12-28).
const ROUGH := {"surface.player_skin": 0.65, "surface.player_hide": 0.72, "surface.player_hair": 0.8}


static func roughness_of(look: Array) -> float:
	if look == BONE:
		return 0.35
	return float(ROUGH.get(String(look[0]), 0.95))


static func _flat(look: Array) -> Material:
	var sm := StandardMaterial3D.new()
	sm.albedo_color = look[1]
	sm.roughness = roughness_of(look)
	return sm


# --- body -----------------------------------------------------------------------

## The box helpers below for the body's parts built in other files (PlayerHair).
static func pivot(parent: Node3D, n: String, at: Vector3) -> Node3D:
	return _pivot(parent, n, at)


## _tunic and _dims for the helpers that draw garments (ClassClothes).
static func tunic(hips: Node3D, torso: Node3D, cloth: Material, edge: Material, female: bool, long_sleeves: bool, kind := "fibre") -> Node3D:
	return _tunic(hips, torso, cloth, edge, female, long_sleeves, kind)


static func dims(female: bool) -> Dictionary:
	return _dims(female)


static func box(parent: Node3D, at: Vector3, sz: Vector3, m: Material) -> MeshInstance3D:
	return _box(parent, at, sz, m)


static func merged(parent: Node3D, n: String, boxes: Array, m: Material) -> MeshInstance3D:
	return _merged(parent, n, boxes, m)


static func _pivot(parent: Node3D, n: String, at: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = n
	p.position = at
	parent.add_child(p)
	return p


static func _box(parent: Node3D, at: Vector3, sz: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = PlayerMesh.block(sz)
	mi.position = at
	mi.rotation = rot
	mi.material_override = m
	parent.add_child(mi)
	return mi


## A flat strap box from a to b, w wide and t thick (straps, thongs).
static func _strap(parent: Node3D, a: Vector3, b: Vector3, w: float, t: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = PlayerMesh.block(Vector3(w, a.distance_to(b), t))
	mi.material_override = m
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	if x.dot(Vector3.RIGHT) < 0.0:
		x = -x
	mi.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	parent.add_child(mi)
	return mi


## Many small boxes ([centre, size, taper, shade], the last two if wanted) merged into one
## mesh in one material: fur tufts and fringes cost one draw, not one each.
## taper narrows a box to its foot, for tufts and locks of hair; shade darkens it.
static func _merged(parent: Node3D, n: String, boxes: Array, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = PlayerMesh.shared("merged|%d|%d" % [boxes.size(), hash(boxes)], func() -> Resource:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for b: Array in boxes:
			PlayerMesh.add_box(st, b[0], (b[1] as Vector3) * 0.5, float(b[2]) if b.size() > 2 else 1.0, float(b[3]) if b.size() > 3 else 1.0)
		return st.commit()) as Mesh
	mi.material_override = m
	parent.add_child(mi)
	return mi


## A fringe of tufts hanging from a line a -> b at its height (y of a), each
## between len_lo and len_hi long, standing out by `out` (the side the tufts
## face) so they sit on the surface under them. seed makes the shapes repeat.
static func _fringe(boxes: Array, a: Vector3, b: Vector3, out: Vector3, len_lo: float, len_hi: float, seed: int, w := 0.045, t := 0.03) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var n := maxi(1, int(ceil(a.distance_to(b) / (w * 0.8))))
	for i in n + 1:
		var k := float(i) / float(n)
		var at := a.lerp(b, k)
		var ln := rng.randf_range(len_lo, len_hi)
		var ww := w * rng.randf_range(0.75, 1.2)
		var tt := t * rng.randf_range(0.8, 1.3)
		var along := (b - a).normalized()
		var sz := Vector3(absf(along.x) * ww + absf(out.x) * tt, ln, absf(along.z) * ww + absf(out.z) * tt)
		sz.x = maxf(sz.x, 0.02)
		sz.z = maxf(sz.z, 0.02)
		var jitter := out * rng.randf_range(0.0, t * 0.6) + Vector3(0, rng.randf_range(-0.012, 0.012), 0)
		boxes.append([at + Vector3(0, -ln * 0.5 + 0.02, 0) + out * (tt * 0.5) + jitter, sz, 0.55])


## A ring of tufts round a rectangle (half sizes hx, hz about c) hanging down.
static func _tuft_ring(boxes: Array, c: Vector3, hx: float, hz: float, len_lo: float, len_hi: float, seed: int, w := 0.04, t := 0.028) -> void:
	_fringe(boxes, c + Vector3(-hx, 0, hz), c + Vector3(hx, 0, hz), Vector3.BACK, len_lo, len_hi, seed, w, t)
	_fringe(boxes, c + Vector3(-hx, 0, -hz), c + Vector3(hx, 0, -hz), Vector3.FORWARD, len_lo, len_hi, seed + 1, w, t)
	_fringe(boxes, c + Vector3(hx, 0, -hz), c + Vector3(hx, 0, hz), Vector3.RIGHT, len_lo, len_hi, seed + 2, w, t)
	_fringe(boxes, c + Vector3(-hx, 0, -hz), c + Vector3(-hx, 0, hz), Vector3.LEFT, len_lo, len_hi, seed + 3, w, t)


## Body sizes: the female body is a little narrower in the shoulders and
## wider in the hips (then scaled down as a whole about the hips).
static func _dims(female: bool) -> Dictionary:
	return {
		"pelvis": Vector3(0.36 if female else 0.34, 0.2, 0.2),
		"chest": Vector3(0.35 if female else 0.4, 0.44, 0.22),
		"shoulder_x": 0.23 if female else 0.258,
		"hip_x": 0.095 if female else 0.09,
	}


## The head's size and where it sits on the neck pivot.
const HEAD := Vector3(0.27, 0.28, 0.27)
const HEAD_Y := 0.21


static func _body(root: Node3D, hips: Node3D, torso: Node3D, mat: Callable, female := false,
		look: Dictionary = {}, hatted := false) -> void:
	var skin: Material = mat.call(SKIN)
	var d := _dims(female)
	var pw: float = (d["pelvis"] as Vector3).x
	# Pelvis and chest (hips pivot at 0.94 m).
	PlayerMesh.part(hips, "pelvis", Vector3.ZERO, [[0.1, pw - 0.025, 0.185], [0.0, pw, 0.2], [-0.11, pw - 0.01, 0.195]], skin)
	if female:
		PlayerMesh.part(torso, "chest", Vector3.ZERO, [[0.485, 0.25, 0.14], [0.44, 0.335, 0.18], [0.345, 0.345, 0.235, 0.0205],
			[0.265, 0.325, 0.23, 0.0195], [0.17, 0.288, 0.175], [0.03, 0.325, 0.185]], skin)
	else:
		PlayerMesh.part(torso, "chest", Vector3.ZERO, [[0.485, 0.28, 0.14], [0.44, 0.385, 0.19], [0.33, 0.4, 0.22],
			[0.16, 0.34, 0.2], [0.03, 0.32, 0.188]], skin)
	# Neck and a big cube head with block features.
	var neck := _pivot(torso, "neck", Vector3(0, 0.46, 0))
	PlayerMesh.part(neck, "neck", Vector3.ZERO, [[0.09, 0.115, 0.115], [0.02, 0.122, 0.12], [-0.01, 0.15, 0.13]], skin)
	var hy := HEAD_Y
	var hf := HEAD.z * 0.5 + 0.01   # the face's z
	# The head with its eyes and paint, the nose and brows by the look: PlayerFace.
	var paint := str(Classes.spec(Classes.sanitize(look.get("class", Classes.DEFAULT))).get("paint", ""))
	var beard := str(look.get("beard", "none"))
	var face := PlayerFace.head_material(skin, PlayerLook.eye_look(look), PlayerLook.stubble_look(look), beard, paint)
	var jaw := PlayerFace.build_head(neck, face, hy, HEAD, str(look.get("jaw", "average")))
	PlayerFace.build_nose(neck, skin, hy, hf, str(look.get("nose", "straight")))
	PlayerFace.build_brows(neck, mat.call(HAIR), hy, hf, str(look.get("brow", "straight")))
	for sx: float in [-1.0, 1.0]:
		_box(neck, Vector3(sx * (HEAD.x * 0.5 + 0.009), hy - 0.005, 0.0), Vector3(0.024, 0.065, 0.045), skin)   # ears
	# Hair and beard by the player's look (PlayerHair).
	PlayerHair.build(neck, mat.call(HAIR), mat.call(CORD), str(look.get("style", "long" if female else "short")),
		beard, hy, HEAD, hatted, mat.call(PlayerLook.stubble_look(look)), float(jaw[0]), float(jaw[1]))
	# Arms: shoulder pivots, elbows below.
	for side in [["l", 1.0], ["r", -1.0]]:
		var sx: float = side[1]
		var right := sx < 0.0
		var sh := _pivot(torso, "shoulder_" + str(side[0]), Vector3(sx * float(d["shoulder_x"]), 0.42, 0))
		sh.rotation.z = sx * 0.03
		PlayerMesh.part(sh, "upper_arm", Vector3.ZERO, [[0.042, 0.082, 0.085], [0.008, 0.118, 0.122], [-0.1, 0.116, 0.118], [-0.29, 0.096, 0.1]], skin, right)
		var el := _pivot(sh, "elbow_" + str(side[0]), Vector3(0, -0.29, 0))
		el.rotation.x = -0.08
		PlayerMesh.joint(el, 0.05, 0.094, skin)
		PlayerMesh.part(el, "forearm", Vector3.ZERO, [[0.0, 0.096, 0.1], [-0.07, 0.106, 0.106], [-0.268, 0.074, 0.076]], skin, right)
		PlayerMesh.part(el, "hand", Vector3.ZERO, [[-0.262, 0.07, 0.074], [-0.3, 0.078, 0.092, 0.003], [-0.345, 0.074, 0.086, 0.004], [-0.375, 0.052, 0.07, 0.006]], skin, right)
		_box(el, Vector3(-sx * 0.014, -0.303, 0.054), Vector3(0.032, 0.056, 0.026), skin)   # thumb
	# Legs: hip pivots, knees below; feet at the origin.
	for side in [["l", 1.0], ["r", -1.0]]:
		var sx: float = side[1]
		var right := sx < 0.0
		var hp := _pivot(hips, "hip_" + str(side[0]), Vector3(sx * float(d["hip_x"]), -0.03, 0))
		PlayerMesh.part(hp, "thigh", Vector3.ZERO, [[0.02, 0.15, 0.168], [-0.07, 0.162, 0.17], [-0.26, 0.142, 0.148], [-0.43, 0.118, 0.126]], skin, right)
		var kn := _pivot(hp, "knee_" + str(side[0]), Vector3(0, -0.43, 0))
		PlayerMesh.joint(kn, 0.063, 0.116, skin)
		PlayerMesh.part(kn, "shin", Vector3.ZERO, [[0.0, 0.118, 0.126], [-0.1, 0.132, 0.142, -0.008], [-0.28, 0.1, 0.106, -0.002], [-0.42, 0.092, 0.1]], skin, right)
		PlayerMesh.part(kn, "foot", Vector3.ZERO, [[-0.385, 0.1, 0.116, 0.004], [-0.428, 0.136, 0.215, 0.022], [-0.48, 0.146, 0.25, 0.035]], skin, right)


## A plain fibre loincloth: always there, under whatever is worn. A band
## round the hips with a flap hanging at the front and the back.
static func _loincloth(hips: Node3D, mat: Callable, female := false) -> void:
	var p: Vector3 = _dims(female)["pelvis"]
	var cloth: Material = mat.call(FIBRE_DARK)
	_box(hips, Vector3(0, 0.03, 0), Vector3(p.x + 0.014, 0.07, p.z + 0.014), cloth)
	_box(hips, Vector3(0, -0.07, p.z * 0.5 + 0.014), Vector3(p.x * 0.55, 0.15, 0.014), cloth)
	_box(hips, Vector3(0, -0.06, -p.z * 0.5 - 0.014), Vector3(p.x * 0.55, 0.13, 0.014), cloth)


## The female body's fibre bra (Block, Q62): a band round the chest that
## covers the bust, with straps over the shoulders.
static func _bra(torso: Node3D, mat: Callable, straps := true) -> void:
	var cloth: Material = mat.call(FIBRE_DARK)
	var bra := _pivot(torso, "bra", Vector3.ZERO)
	PlayerMesh.part(bra, "", Vector3.ZERO, [[0.37, 0.352, 0.238, 0.02], [0.345, 0.357, 0.248, 0.0205], [0.255, 0.334, 0.236, 0.018]], cloth)
	if not straps:
		return   # hidden under a shirt
	for sx: float in [-1.0, 1.0]:
		_strap(bra, Vector3(sx * 0.1, 0.36, 0.13), Vector3(sx * 0.11, 0.487, 0.0), 0.03, 0.012, cloth)
		_strap(bra, Vector3(sx * 0.11, 0.487, 0.0), Vector3(sx * 0.1, 0.36, -0.1), 0.03, 0.012, cloth)


## A tunic's body in one material: the chest gathered in to the waist, a
## skirt to mid-thigh that flares to its hem, and sleeves (long to the wrist
## or short to above the elbow). The neck opening, seams, trim and hem are
## painted (the sheet's tunic_, skirt_ and sleeve_ parts), in the cut of the
## cloth: kind is "fibre", "leather" or "cloth". The front keeps its depth to
## the waist, so aprons and straps lie on it.
static func _tunic(hips: Node3D, torso: Node3D, cloth: Material, _edge: Material, female: bool, long_sleeves: bool, kind := "fibre") -> Node3D:
	var t := _pivot(torso, "tunic", Vector3.ZERO)
	if female:
		PlayerMesh.part(t, "tunic_" + kind, Vector3.ZERO, [[0.49, 0.28, 0.16], [0.45, 0.355, 0.205], [0.355, 0.366, 0.262, 0.0195],
			[0.255, 0.348, 0.258, 0.0185], [0.17, 0.318, 0.215, 0.004], [0.03, 0.345, 0.224]], cloth)
	else:
		PlayerMesh.part(t, "tunic_" + kind, Vector3.ZERO, [[0.49, 0.3, 0.165], [0.45, 0.4, 0.215], [0.35, 0.422, 0.245],
			[0.16, 0.368, 0.24], [0.03, 0.35, 0.23]], cloth)
	var p: Vector3 = _dims(female)["pelvis"]
	PlayerMesh.part(hips, "skirt_" + kind, Vector3.ZERO, [[0.09, p.x + 0.012, 0.234], [0.07, p.x + 0.014, 0.238], [-0.03, p.x + 0.046, 0.26],
		[-0.16, p.x + 0.07, 0.278], [-0.28, p.x + 0.104, 0.302]], cloth)
	for side in ["l", "r"]:
		var right: bool = side == "r"
		var sh: Node3D = torso.get_node("shoulder_" + side)
		if long_sleeves:
			PlayerMesh.part(sh, "sleeve_" + kind, Vector3.ZERO, [[0.05, 0.096, 0.105], [0.01, 0.138, 0.144], [-0.1, 0.136, 0.138], [-0.295, 0.116, 0.122]], cloth, right)
			var el: Node3D = sh.get_node("elbow_" + side)
			PlayerMesh.joint(el, 0.061, 0.114, cloth)
			PlayerMesh.part(el, "cuff_" + kind, Vector3.ZERO, [[0.0, 0.116, 0.122], [-0.06, 0.122, 0.126], [-0.21, 0.102, 0.104], [-0.245, 0.112, 0.114]], cloth, right)
		else:
			PlayerMesh.part(sh, "short_sleeve_" + kind, Vector3.ZERO, [[0.05, 0.096, 0.105], [0.01, 0.14, 0.146], [-0.1, 0.142, 0.146], [-0.188, 0.148, 0.152]], cloth, right)
	return t


## How far a band round the waist of a tunic stands: x and z of its box.
static func waist(female: bool, over := 0.02) -> Vector2:
	return Vector2((_dims(female)["pelvis"] as Vector3).x + 0.014 + over, 0.238 + over)


## Rough fibre starting tunic (decided by Block): to mid-thigh, short
## sleeves, a thin cord tied round the waist.
static func _fibre_tunic(hips: Node3D, torso: Node3D, mat: Callable, female := false) -> void:
	_tunic(hips, torso, mat.call(FIBRE), mat.call(FIBRE_DARK), female, false)
	var w := waist(female)
	_box(hips, Vector3(0, 0.08, 0), Vector3(w.x, 0.02, w.y), mat.call(CORD))   # tie


## Leggings from the waist to the ankle, loose at the thigh and gathered by
## a turned band below the knee (Block's reference trousers); knees, seams
## and the muddied hem are painted, by the kind of cloth as in _tunic.
static func _leggings(hips: Node3D, cloth: Material, band: Material, kind := "fibre") -> void:
	var female := str(hips.get_parent().get_meta("body", "male")) == "female"
	var p: Vector3 = _dims(female)["pelvis"]
	PlayerMesh.part(hips, "", Vector3.ZERO, [[0.08, p.x + 0.005, 0.212], [0.0, p.x + 0.022, 0.222], [-0.115, p.x + 0.02, 0.222]], cloth)
	for side in ["l", "r"]:
		var right: bool = side == "r"
		var hp: Node3D = hips.get_node("hip_" + side)
		PlayerMesh.part(hp, "trouser_" + kind, Vector3.ZERO, [[0.025, 0.166, 0.188], [-0.08, 0.182, 0.194], [-0.28, 0.166, 0.174], [-0.44, 0.146, 0.156]], cloth, right)
		var kn: Node3D = hp.get_node("knee_" + side)
		PlayerMesh.joint(kn, 0.077, 0.144, cloth)
		PlayerMesh.part(kn, "shin_" + kind, Vector3.ZERO, [[0.0, 0.146, 0.156], [-0.07, 0.158, 0.17, -0.004], [-0.13, 0.15, 0.162, -0.006], [-0.32, 0.12, 0.126], [-0.375, 0.126, 0.132]], cloth, right)
		_box(kn, Vector3(0, -0.068, -0.004), Vector3(0.168, 0.026, 0.18), band)   # band below the knee


## Rough fibre starting leggings.
static func _fibre_leggings(hips: Node3D, mat: Callable) -> void:
	_leggings(hips, mat.call(FIBRE_DARK), mat.call(FIBRE))


## Leather leggings: the same cut, with a laced seam down the outside.
static func _leather_leggings(hips: Node3D, mat: Callable, look: Array) -> void:
	var hide: Material = mat.call(look)
	_leggings(hips, hide, mat.call(HIDE_DARK), "leather")   # the laced seam is painted


## Cross lacing up the front of a foot: two thongs crossing at the instep
## and a ring round the ankle (foot wraps, moccasins).
static func _lacing(kn: Node3D, cord: Material, ring_y: float, half_w: float) -> void:
	for sx: float in [-1.0, 1.0]:
		_strap(kn, Vector3(-sx * half_w * 0.95, -0.425, 0.112), Vector3(sx * half_w * 0.8, ring_y - 0.004, half_w + 0.008), 0.022, 0.012, cord)
	_box(kn, Vector3(0, ring_y, 0), Vector3(half_w * 2.0 + 0.012, 0.022, half_w * 2.0 + 0.018), cord)


## A soft shoe round one foot, narrowing up to the ankle: name is the sheet's
## foot part, w and l its width and length at the sole.
static func _shoe(kn: Node3D, name: String, m: Material, w: float, l: float, right: bool) -> void:
	PlayerMesh.part(kn, name, Vector3.ZERO, [[-0.385, w * 0.8, l * 0.56, 0.004], [-0.425, w * 0.96, l * 0.88, 0.025], [-0.482, w, l, 0.036]], m, right)


## Rough fibre starting foot wraps, bound with cord.
static func _fibre_wraps(hips: Node3D, mat: Callable) -> void:
	var cloth: Material = mat.call(FIBRE)
	var cord: Material = mat.call(CORD)
	for side in ["l", "r"]:
		var kn: Node3D = hips.get_node("hip_%s/knee_%s" % [side, side])
		_shoe(kn, "wrap_foot", cloth, 0.162, 0.268, side == "r")
		PlayerMesh.part(kn, "wrap_ankle", Vector3.ZERO, [[-0.295, 0.138, 0.144], [-0.35, 0.136, 0.142], [-0.42, 0.146, 0.156, 0.002]], cloth, side == "r")
		_lacing(kn, cord, -0.34, 0.07)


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
			_box(back, Vector3(0, y0 + sz.y - 0.015, -sz.z * 0.5), Vector3(sz.x + 0.024, 0.035, sz.z + 0.024), cord)   # rim
			_box(back, Vector3(0, y0 + 0.02, -sz.z * 0.5), Vector3(sz.x + 0.014, 0.024, sz.z + 0.014), cord)
		"cloth_sack":
			# A soft sack (question 573): a full belly narrowing to a neck
			# gathered by its drawstring, the mouth folded over.
			var look := cloth_look("nettle")
			var cloth: Material = mat.call(look)
			var dark: Material = mat.call(cloth_dark(look))
			var body: Array = []
			body.append([Vector3(0, 0.17, -0.13), Vector3(0.32, 0.3, 0.24)])
			body.append([Vector3(0, 0.33, -0.13), Vector3(0.26, 0.06, 0.2)])
			body.append([Vector3(0, 0.03, -0.13), Vector3(0.28, 0.04, 0.2)])
			_merged(back, "sack", body, cloth)
			_box(back, Vector3(0, 0.39, -0.13), Vector3(0.14, 0.06, 0.12), cloth)    # gathered neck
			_box(back, Vector3(0, 0.38, -0.13), Vector3(0.152, 0.022, 0.132), cord)  # drawstring
			_box(back, Vector3(0, 0.445, -0.13), Vector3(0.2, 0.05, 0.16), dark)     # mouth folded over
			_box(back, Vector3(0, 0.17, -0.252), Vector3(0.2, 0.012, 0.006), dark)    # a seam
		"pack_frame":
			# Two uprights rising past the shoulders, three rungs lashed
			# across, a leather bag strapped on and a bedroll on top.
			var wood: Material = mat.call(WOOD)
			var lash: Array = []
			for sx: float in [-1.0, 1.0]:
				_box(back, Vector3(sx * 0.16, 0.25, -0.035), Vector3(0.04, 0.78, 0.04), wood)
			for y: float in [-0.08, 0.26, 0.6]:
				_box(back, Vector3(0, y, -0.035), Vector3(0.36, 0.034, 0.034), wood)
				for sx: float in [-1.0, 1.0]:
					lash.append([Vector3(sx * 0.16, y, -0.035), Vector3(0.056, 0.05, 0.056)])
			_merged(back, "lashing", lash, cord)
			var bag: Material = mat.call(HIDE)
			_box(back, Vector3(0, 0.18, -0.15), Vector3(0.28, 0.26, 0.18), bag)
			_box(back, Vector3(0, 0.27, -0.155), Vector3(0.29, 0.1, 0.195), mat.call(HIDE_DARK))   # flap
			_box(back, Vector3(0, 0.18, -0.15), Vector3(0.03, 0.265, 0.188), cord)
			_box(back, Vector3(0, 0.67, -0.09), Vector3(0.38, 0.1, 0.1), mat.call(FUR_HARE))   # rolled bedroll
			for sx: float in [-1.0, 1.0]:
				_box(back, Vector3(sx * 0.1, 0.67, -0.09), Vector3(0.022, 0.108, 0.108), cord)
	# Shoulder straps over the front.
	for sx: float in [-1.0, 1.0]:
		_strap(back, Vector3(sx * 0.1, 0.46, 0.0), Vector3(sx * 0.1, 0.495, 0.13), 0.042, 0.014, cord)
		_strap(back, Vector3(sx * 0.1, 0.495, 0.13), Vector3(sx * 0.11, 0.2, 0.244), 0.042, 0.014, cord)
		_strap(back, Vector3(sx * 0.11, 0.2, 0.244), Vector3(sx * 0.13, 0.06, 0.13), 0.042, 0.014, cord)


## A belt: a cord or leather band round the waist with a loop per hang
## point (Belt; Block, Q41), and the tools hanging from them, head down
## (HeldModels where the tool has one, a simple shape otherwise). A cord
## belt is knotted at the front with two hanging ends; a leather belt is
## tied with a thong.
static func _belt(hips: Node3D, mat: Callable, id := "belt", hung: Array = []) -> void:
	var leather := id == "leather_belt"
	var band: Material = mat.call(HIDE_DARK) if leather else mat.call(CORD)
	var holder := _pivot(hips, "belt", Vector3.ZERO)
	var bh := 0.05 if leather else 0.038
	var w := waist(str(hips.get_parent().get_meta("body", "male")) == "female", 0.032)
	_box(holder, Vector3(0, 0.07, 0), Vector3(w.x, bh, w.y), band)   # over a tunic skirt
	var knot: Array = []
	var fz := w.y * 0.5 + 0.012
	knot.append([Vector3(0.03, 0.07, fz + 0.01), Vector3(0.06, 0.06, 0.03)])
	knot.append([Vector3(0.018, -0.02, fz + 0.012), Vector3(0.022, 0.13, 0.018)])
	knot.append([Vector3(0.05, -0.04, fz + 0.012), Vector3(0.022, 0.16, 0.018)])
	if not leather:
		knot.append([Vector3(0.018, -0.09, fz + 0.012), Vector3(0.03, 0.03, 0.026)])   # knotted ends
		knot.append([Vector3(0.05, -0.125, fz + 0.012), Vector3(0.03, 0.03, 0.026)])
	_merged(holder, "knot", knot, mat.call(CORD_DARK) if leather else band)
	var n := Belt.hang_count(id) if id != "belt" else 0
	# Hang points: left hip, right hip, then the small of the back.
	var spots := [Vector3(0.23, 0.05, 0.03), Vector3(-0.23, 0.05, 0.03), Vector3(0.0, 0.05, -0.155)]
	for i in mini(n, spots.size()):
		var at: Vector3 = spots[i]
		var hp := _pivot(hips, "hang_%d" % i, at)
		_box(hp, Vector3(-signf(at.x) * 0.012, -0.005, 0.012 if at.z < 0.0 else 0.0), Vector3(0.05, 0.034, 0.045), band)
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


## Where the map in the map slot hangs: the outside of the right hip, behind
## the belt's right hang point, and how much smaller than in the hand.
const HIP_MAP_AT := Vector3(-0.258, -0.03, -0.07)
const HIP_MAP_SCALE := 0.72


## The item id of the map in inv's map slot, or "" (what `worn["map"]` takes).
static func hip_map_id(inv: Dictionary) -> String:
	var st = Inventory.get_slot(inv, Inventory.MAP_SLOT)
	return "" if st == null else str(st["item"])


## The map in the map slot (Inventory.MAP_SLOT) hung at the right hip like a
## belt tool, face out, on a short cord from the waist (Block, question 2145).
## Drawn with or without a belt; the map's own model (MapModels) turned flat
## against the thigh.
static func _hip_map(hips: Node3D, mat: Callable, item_id: String) -> void:
	var holder := _pivot(hips, "hip_map", HIP_MAP_AT)
	_box(holder, Vector3(0.004, 0.047, 0), Vector3(0.008, 0.11, 0.012), mat.call(CORD)).name = "cord"
	var m := MapModels.build(item_id, mat)
	if m == null:
		var c: Array = GameData.item(item_id).get("look", {}).get("color", [0.8, 0.75, 0.65])
		_box(holder, Vector3(0, -0.08, 0), Vector3(0.008, 0.13, 0.17), mat.call(["", Color(c[0], c[1], c[2]), Color(1, 1, 1)])).name = "map"
		return
	# The model's face is +Z, tilted back to be read: stand it up and turn
	# its face out to the right (-X), hanging a little forward.
	m.rotation = Vector3(0, -PI * 0.5, 0.06)
	m.scale = Vector3.ONE * HIP_MAP_SCALE
	m.position = Vector3(0, -0.075, 0)
	m.name = "map"
	holder.add_child(m)


# --- clothing (M4.1 hide work) ------------------------------------------------------

## Fur cloak: a shaggy mantle round the shoulders over a cape down the back
## to the knees, closed at the throat by a thong and a carved bone toggle
## (Block chose the toggle).
static func _fur_cloak(torso: Node3D, mat: Callable, look: Array = FUR_WOLF) -> void:
	var fur: Material = mat.call(look)
	var cloak := _pivot(torso, "cloak", Vector3.ZERO)
	var tufts: Array = []
	# The cape: a back panel from the shoulders to the knees, shaggy at the
	# hem and along its edges.
	tufts.append([Vector3(0, 0.0, -0.155), Vector3(0.5, 0.92, 0.05)])
	_fringe(tufts, Vector3(-0.25, -0.43, -0.16), Vector3(0.25, -0.43, -0.16), Vector3.FORWARD, 0.05, 0.13, 11)
	for sx: float in [-1.0, 1.0]:
		tufts.append([Vector3(sx * 0.255, 0.05, -0.1), Vector3(0.04, 0.8, 0.12)])
		_fringe(tufts, Vector3(sx * 0.275, 0.4, -0.15), Vector3(sx * 0.275, 0.4, -0.04), Vector3(sx, 0, 0), 0.5, 0.78, 21 + int(sx))
	# The mantle: a thick collar over the shoulders with tufts all round,
	# longest over the chest and back.
	tufts.append([Vector3(0, 0.49, -0.01), Vector3(0.56, 0.08, 0.34)])
	_tuft_ring(tufts, Vector3(0, 0.5, -0.01), 0.29, 0.18, 0.1, 0.24, 31, 0.05, 0.034)
	_tuft_ring(tufts, Vector3(0, 0.53, -0.01), 0.24, 0.15, 0.06, 0.15, 41, 0.05, 0.03)
	_merged(cloak, "fur", tufts, fur)
	# The tie: a thong across the throat through a bone toggle.
	var thong: Material = mat.call(HIDE_DARK)
	var fz := 0.195
	_box(cloak, Vector3(0, 0.43, fz), Vector3(0.12, 0.016, 0.014), thong)
	_box(cloak, Vector3(0, 0.425, fz + 0.012), Vector3(0.075, 0.02, 0.02), mat.call(BONE)).name = "toggle"


## Rain cape (Block, question 204; look after Block's improved rain cape
## reference; slimmed for Kyle, 2026-12-18): three tiers from the shoulders
## to the knees, each hanging just over the one below, close round the body
## and only as wide as the chest, with short flaps over the upper arms so the
## arms hang free, a low neckband and a knotted cord tie at the throat. The
## grass cape has a short, fine straw fringe at each hem; the bark cape is in
## sheets with brown cut edges and root stitches.
static func _rain_cape(torso: Node3D, mat: Callable, bark: bool) -> void:
	var look: Array = BIRCH if bark else GRASS
	var m: Material = mat.call(look)
	var cape := _pivot(torso, "cloak", Vector3.ZERO)
	var shell: Array = []
	var hang: Array = []
	var edge: Array = []
	var t := 0.022
	var w0 := 0.46
	var d0 := 0.318 if torso.has_node("bra") else 0.29   # clear of the female body's chest
	for i in 3:
		var top := 0.5 - float(i) * 0.29
		var h := 0.34
		var w := w0 + float(i) * 0.03
		var d := d0 + float(i) * 0.018
		var y := top - h * 0.5
		var bot := top - h
		shell.append([Vector3(0, y, -d * 0.5 + t * 0.5), Vector3(w, h, t)])                       # back
		for sx: float in [-1.0, 1.0]:
			shell.append([Vector3(sx * (w * 0.5 - t * 0.5), y, 0), Vector3(t, h, d)])               # sides
			shell.append([Vector3(sx * (w * 0.25 + 0.01), y, d * 0.5 - t * 0.5), Vector3(w * 0.5 - 0.02, h, t)])   # front, open down the middle
		if bark:
			# brown cut edges along the hem, and root stitches below the top
			for z: float in [-d * 0.5, d * 0.5]:
				edge.append([Vector3(0, bot + 0.01, z + signf(z) * 0.003), Vector3(w + 0.006, 0.02, t + 0.004)])
			for sx: float in [-1.0, 1.0]:
				edge.append([Vector3(sx * (w * 0.5 + 0.002), bot + 0.01, 0), Vector3(t + 0.004, 0.02, d)])
				for k in 2:
					var sxk := sx * (0.08 + float(k) * 0.14)
					edge.append([Vector3(sxk, top - 0.05, d * 0.5 + 0.003), Vector3(0.026, 0.026, 0.006)])
					edge.append([Vector3(sxk, top - 0.05, -d * 0.5 - 0.003), Vector3(0.026, 0.026, 0.006)])
		else:
			_tuft_ring(hang, Vector3(0, bot + 0.012, 0), w * 0.5 + 0.002, d * 0.5 + 0.002, 0.025, 0.05, 50 + i * 7, 0.022, 0.012)
	# Over the shoulders (short flaps over the upper arms), and a low band round the neck.
	shell.append([Vector3(0, 0.505, 0), Vector3(w0, 0.03, d0)])
	for sx: float in [-1.0, 1.0]:
		shell.append([Vector3(sx * 0.29, 0.495, 0), Vector3(0.14, 0.03, 0.17)])
		shell.append([Vector3(sx * 0.35, 0.4, 0), Vector3(0.02, 0.2, 0.17)])
		for sz: float in [-1.0, 1.0]:
			shell.append([Vector3(sx * 0.29, 0.4, sz * 0.075), Vector3(0.14, 0.2, 0.02)])
		if not bark:
			_tuft_ring(hang, Vector3(sx * 0.29, 0.31, 0), 0.07, 0.085, 0.02, 0.04, 70 + int(sx), 0.022, 0.012)
	for sx: float in [-1.0, 1.0]:
		shell.append([Vector3(sx * 0.1, 0.535, 0), Vector3(0.02, 0.04, 0.22)])
		shell.append([Vector3(sx * 0.065, 0.535, 0.1), Vector3(0.09, 0.04, 0.02)])
	shell.append([Vector3(0, 0.535, -0.1), Vector3(0.22, 0.04, 0.02)])
	_merged(cape, "cape", shell, m)
	if not hang.is_empty():
		_merged(cape, "straw", hang, m)
	if not edge.is_empty():
		_merged(cape, "edges", edge, mat.call(HIDE_DARK))
	# The tie: two loops and two hanging ends with knots, in cord.
	var cord: Material = mat.call(CORD)
	var fz := d0 * 0.5 + 0.006
	_box(cape, Vector3(-0.03, 0.47, fz), Vector3(0.04, 0.024, 0.01), cord)
	_box(cape, Vector3(0.03, 0.47, fz), Vector3(0.04, 0.024, 0.01), cord)
	_box(cape, Vector3(0, 0.47, fz + 0.003), Vector3(0.018, 0.02, 0.016), cord).name = "knot"
	for sx: float in [-1.0, 1.0]:
		_box(cape, Vector3(sx * 0.012, 0.42 - (0.01 if sx > 0 else 0.0), fz), Vector3(0.01, 0.08, 0.01), cord)
		_box(cape, Vector3(sx * 0.014, 0.375 - (0.01 if sx > 0 else 0.0), fz), Vector3(0.02, 0.018, 0.018), cord)


## Foot wraps: fur bundled round each foot, bound with a leather band and
## cross-laced thongs, with a shaggy fur cuff at the top (Block's reference
## moccasin boots).
static func _fur_foot_wraps(hips: Node3D, mat: Callable, look: Array = FUR_HARE) -> void:
	var fur: Material = mat.call(look)
	var band: Material = mat.call(HIDE_DARK)
	var cord: Material = mat.call(CORD)
	for side in ["l", "r"]:
		var kn: Node3D = hips.get_node("hip_%s/knee_%s" % [side, side])
		var wrap := _pivot(kn, "foot_wrap", Vector3.ZERO)
		_shoe(wrap, "fur_foot", fur, 0.18, 0.29, side == "r")
		PlayerMesh.part(wrap, "", Vector3.ZERO, [[-0.28, 0.158, 0.162], [-0.36, 0.15, 0.154], [-0.41, 0.156, 0.166]], band)
		var cuff: Array = []
		cuff.append([Vector3(0, -0.25, 0), Vector3(0.178, 0.08, 0.18), 0.94])
		_tuft_ring(cuff, Vector3(0, -0.215, 0), 0.086, 0.088, 0.05, 0.1, 51 + side.length(), 0.035, 0.026)
		_merged(wrap, "cuff", cuff, fur)
		_lacing(wrap, cord, -0.335, 0.077)


## Mitts: fur mittens with a thumb, and leather bracers bound round the
## forearm with two cord rings (Block's reference bracers).
static func _fur_mitts(torso: Node3D, mat: Callable, look: Array = FUR_HARE) -> void:
	var fur: Material = mat.call(look)
	var hide: Material = mat.call(HIDE)
	var dark: Material = mat.call(HIDE_DARK)
	var cord: Material = mat.call(CORD)
	for side in ["l", "r"]:
		var el: Node3D = torso.get_node("shoulder_%s/elbow_%s" % [side, side])
		var mitt := _pivot(el, "mitt", Vector3.ZERO)
		PlayerMesh.part(mitt, "", Vector3.ZERO, [[-0.25, 0.104, 0.098], [-0.31, 0.116, 0.112, 0.005], [-0.36, 0.106, 0.1, 0.006], [-0.388, 0.08, 0.078, 0.006]], fur)
		_box(mitt, Vector3(0, -0.29, 0.065), Vector3(0.045, 0.065, 0.045), fur)   # thumb
		_box(mitt, Vector3(0, -0.225, 0), Vector3(0.132, 0.066, 0.132), fur)   # cuff
		# Bracer: overlapping leather bands up the forearm.
		_box(mitt, Vector3(0, -0.165, 0), Vector3(0.126, 0.06, 0.126), dark)
		_box(mitt, Vector3(0, -0.11, 0), Vector3(0.13, 0.06, 0.132), hide)
		_box(mitt, Vector3(0, -0.055, 0), Vector3(0.136, 0.06, 0.136), dark)
		for y: float in [-0.14, -0.08]:
			_box(mitt, Vector3(0, y, 0), Vector3(0.142, 0.016, 0.142), cord)


# --- leather and the new furs (M4.1 leftovers) ---------------------------------------

## Leather tunic: to mid-thigh with sleeves to the wrist, laced at the
## throat (three ties across the slit), a thong round the waist.
static func _leather_tunic(hips: Node3D, torso: Node3D, mat: Callable, female: bool, look: Array) -> void:
	var hide: Material = mat.call(look)
	var lace: Material = mat.call(HIDE_DARK)
	var tunic := _tunic(hips, torso, hide, lace, female, true, "leather")   # the laced throat is painted
	tunic.name = "leather_tunic"
	var w := waist(female, 0.024)
	_box(hips, Vector3(0, 0.08, 0), Vector3(w.x, 0.026, w.y), lace)   # waist thong


## Moccasins: soft leather shoes round the foot with a cuff, a seam over
## the toes and cross lacing to the ankle.
static func _moccasins(hips: Node3D, mat: Callable, look: Array) -> void:
	var hide: Material = mat.call(look)
	var lace: Material = mat.call(HIDE_DARK)
	for side in ["l", "r"]:
		var kn: Node3D = hips.get_node("hip_%s/knee_%s" % [side, side])
		var shoe := _pivot(kn, "moccasin", Vector3.ZERO)
		_shoe(shoe, "shoe_foot", hide, 0.16, 0.268, side == "r")   # the toe seam is painted
		PlayerMesh.part(shoe, "shoe_ankle", Vector3.ZERO, [[-0.28, 0.146, 0.15], [-0.35, 0.136, 0.142], [-0.42, 0.146, 0.156, 0.002]], hide, side == "r")
		_box(shoe, Vector3(0, -0.29, 0), Vector3(0.154, 0.028, 0.158), lace)   # turned top
		_lacing(shoe, lace, -0.34, 0.07)


## Fur hat: a fur cap over the crown with a light cord band and a thick
## rolled brim (Block's reference hat).
static func _fur_hat(torso: Node3D, mat: Callable, look: Array) -> void:
	var neck: Node3D = torso.get_node("neck")
	var fur: Material = mat.call(look)
	var hat := _pivot(neck, "fur_hat", Vector3.ZERO)
	var top := HEAD_Y + HEAD.y * 0.5
	_box(hat, Vector3(0, top + 0.01, 0.0), Vector3(HEAD.x + 0.04, 0.1, HEAD.z + 0.04), fur)
	_box(hat, Vector3(0, top - 0.035, 0.0), Vector3(HEAD.x + 0.056, 0.018, HEAD.z + 0.056), mat.call(CORD))   # band
	_box(hat, Vector3(0, top - 0.072, 0.0), Vector3(HEAD.x + 0.06, 0.06, HEAD.z + 0.06), fur)   # brim


# --- woven cloth (question 332) ---------------------------------------------------------

## Cloth tunic: the tunic cut with sleeves to the wrist, a darker hemmed
## neck, cuffs and hem, and a woven band tied round the waist.
static func _cloth_tunic(hips: Node3D, torso: Node3D, mat: Callable, female: bool, look: Array) -> void:
	var cloth: Material = mat.call(look)
	var hem: Material = mat.call(cloth_dark(look))
	var tunic := _tunic(hips, torso, cloth, hem, female, true, "cloth")
	tunic.name = "cloth_tunic"
	# After Block's reference sheet (2026-12-18): a V neck (painted) and a
	# braided leather-brown belt with its end hanging at the front.
	var w := waist(female, 0.026)
	var braid: Material = mat.call(["surface.player_cord", Color(0.36, 0.23, 0.13), Color(0.52, 0.36, 0.24)])
	var knot: Material = mat.call(["surface.player_cord", Color(0.26, 0.16, 0.09), Color(0.38, 0.26, 0.17)])
	_box(hips, Vector3(0, 0.08, 0), Vector3(w.x, 0.036, w.y), braid)   # braided belt
	var plaits: Array = []
	for i in 7:
		plaits.append([Vector3(w.x * (-0.42 + 0.14 * float(i)), 0.08 + (0.006 if i % 2 else -0.006), w.y * 0.5 + 0.003), Vector3(0.022, 0.012, 0.006)])
	_merged(hips, "braid", plaits, knot)
	_strap(hips, Vector3(w.x * 0.18, 0.07, w.y * 0.5 + 0.008), Vector3(w.x * 0.18, -0.07, w.y * 0.5 + 0.02), 0.024, 0.012, braid).name = "belt_end"


## Cloth leggings: the leggings' cut in cloth, a drawstring at the waist and
## darker bands at the knee and ankle.
static func _cloth_leggings(hips: Node3D, mat: Callable, look: Array) -> void:
	_leggings(hips, mat.call(look), mat.call(cloth_dark(look)), "cloth")
	var female := str(hips.get_parent().get_meta("body", "male")) == "female"
	var p: Vector3 = _dims(female)["pelvis"]
	_box(hips, Vector3(0, 0.065, p.z * 0.5 + 0.01), Vector3(0.05, 0.012, 0.008), mat.call(CORD))   # drawstring knot


## Cloth cloak: a wide length of cloth over the shoulders and down the back
## to the knees, with a folded edge at the neck and a carved pin at the right
## shoulder; darker hems.
static func _cloth_cloak(torso: Node3D, mat: Callable, look: Array) -> void:
	var cloth: Material = mat.call(look)
	var hem: Material = mat.call(cloth_dark(look))
	var cloak := _pivot(torso, "cloak", Vector3.ZERO)
	var shell: Array = []
	shell.append([Vector3(0, 0.03, -0.155), Vector3(0.52, 0.94, 0.026)])     # the back, shoulders to knees
	for sx: float in [-1.0, 1.0]:
		shell.append([Vector3(sx * 0.262, 0.12, -0.08), Vector3(0.026, 0.76, 0.16)])   # falls down the sides
		shell.append([Vector3(sx * 0.2, 0.505, 0.0), Vector3(0.15, 0.03, 0.31)])        # over the shoulders
		shell.append([Vector3(sx * 0.29, 0.4, 0.0), Vector3(0.03, 0.22, 0.2)])          # over the upper arms
	shell.append([Vector3(-0.1, 0.3, 0.13), Vector3(0.2, 0.42, 0.024)])       # left front, pinned across
	_merged(cloak, "cloth", shell, cloth)
	var edges: Array = []
	edges.append([Vector3(0, -0.435, -0.155), Vector3(0.524, 0.03, 0.03)])     # hem
	edges.append([Vector3(0, 0.525, -0.02), Vector3(0.3, 0.04, 0.28)])         # folded neck edge
	for sx: float in [-1.0, 1.0]:
		edges.append([Vector3(sx * 0.262, -0.26, -0.08), Vector3(0.03, 0.03, 0.164)])
	edges.append([Vector3(0.0, 0.3, 0.143), Vector3(0.02, 0.42, 0.006)])       # the front edge
	_merged(cloak, "hems", edges, hem)
	_box(cloak, Vector3(0.14, 0.45, 0.145), Vector3(0.09, 0.016, 0.016), mat.call(BONE)).name = "pin"



static func worn_tints(inv: Dictionary) -> Dictionary:
	var out := {}
	var slots: Array = inv.get("worn", [])
	for i in slots.size():
		if slots[i] is Dictionary and slots[i].has("tint"):
			out[Inventory.WORN_SLOTS[i]] = slots[i]["tint"]
	var back = Inventory.get_slot(inv, "back:0")
	if back is Dictionary and back.has("tint"):
		out["back"] = back["tint"]
	return out


static func painted_look(lk: Array, pigment: String) -> Array:
	if pigment == "":
		return lk
	var wash := Color.WHITE.lerp(Paint.colour_of(pigment), 0.75)
	return [lk[0], lk[1] * wash, lk[2] * wash]


static func painted_material(base: Callable, pigment: String) -> Callable:
	if pigment == "":
		return base
	return func(lk: Array) -> Material: return base.call(painted_look(lk, pigment))


## Held pack meshes share materials with other items. Override only this instance.
static func paint_held(root: Node, pigment: String) -> void:
	if pigment == "" or root == null:
		return
	var wash := Color.WHITE.lerp(Paint.colour_of(pigment), 0.75)
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		var painted_mesh: Mesh
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i)
			if src == null:
				continue
			var copy := src.duplicate() as Material
			if copy is BaseMaterial3D:
				copy.albedo_color *= wash
			elif copy is ShaderMaterial:
				for key in ["tint", "flat_colour", "albedo"]:
					var c = copy.get_shader_parameter(key)
					if c is Color:
						copy.set_shader_parameter(key, c * wash)
			if mi.material_override != null:
				mi.material_override = copy
				break
			if painted_mesh == null:
				painted_mesh = mi.mesh.duplicate() as Mesh
			painted_mesh.surface_set_material(i, copy)
		if painted_mesh != null:
			mi.mesh = painted_mesh
