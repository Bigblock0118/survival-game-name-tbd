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
	"neck": ["copper_bead_necklace"],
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
	var order := ["pants", "shirt", "shoes", "gloves", "belt", "jacket", "back", "hat", "face", "neck"]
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
			"neck":
				if id == "copper_bead_necklace":
					_necklace(torso, mat, female)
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


## Draw the cord and copper beads on the torso.
static func _necklace(torso: Node3D, mat: Callable, female: bool) -> void:
	var cord: Material = mat.call(CORD_DARK)
	var copper: Material = mat.call(["", Color(0.69, 0.32, 0.15), Color.WHITE])
	var front := 0.16 if female else 0.145
	for side: int in [-1, 1]:
		_box(torso, Vector3(side * 0.08, 0.49, 0.02), Vector3(0.012, 0.012, front * 2.0 - 0.04), cord)
		_box(torso, Vector3(side * 0.052, 0.431, front), Vector3(0.012, 0.14, 0.012), cord, Vector3(0, 0, -side * 0.46))
	_box(torso, Vector3(0, 0.49, 0.04 - front), Vector3(0.17, 0.012, 0.012), cord)
	for i: int in [-1, 0, 1]:
		var centre := Vector3(i * 0.03, 0.367 + absi(i) * 0.012, front)
		_box(torso, centre, Vector3(0.028, 0.031, 0.026), copper).name = "CopperBead"
		_box(torso, centre + Vector3(0, 0.002, 0.014), Vector3(0.021, 0.022, 0.004), mat.call(["", Color(0.85, 0.49, 0.27), Color.WHITE]))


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
	BlockTextures.bind_entity_pages(m, _textures())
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
	var m := ShaderMaterial.new()
	m.shader = load(PLAYER_SHADER)
	BlockTextures.bind_entity_pages(m, _textures())
	m.set_shader_parameter("layer", float(layer))
	m.set_shader_parameter("flat_colour", look[1])
	m.set_shader_parameter("tint", look[2])
	m.set_shader_parameter("tiles", 1.0 if String(look[0]).begins_with("surface.player_") else 2.5)
	return m


static func _flat(look: Array) -> Material:
	var sm := StandardMaterial3D.new()
	sm.albedo_color = look[1]
	sm.roughness = 1.0
	return sm


static func _textures() -> Array:
	if not Engine.has_meta("player_model_textures"):
		Engine.set_meta("player_model_textures", BlockTextures.entity_texture_pages())
	return Engine.get_meta("player_model_textures")


# --- body -----------------------------------------------------------------------

## The box helpers below for the body's parts built in other files (PlayerHair).
static func pivot(parent: Node3D, n: String, at: Vector3) -> Node3D:
	return _pivot(parent, n, at)


## _tunic and _dims for the helpers that draw garments (ClassClothes).
static func tunic(hips: Node3D, torso: Node3D, cloth: Material, edge: Material, female: bool, long_sleeves: bool) -> Node3D:
	return _tunic(hips, torso, cloth, edge, female, long_sleeves)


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


## Many small boxes ([centre, size] pairs) merged into one mesh in one
## material: fur tufts and fringes cost one draw, not one each.
static func _merged(parent: Node3D, n: String, boxes: Array, m: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in boxes:
		var c: Vector3 = b[0]
		var h: Vector3 = (b[1] as Vector3) * 0.5
		for ax in 3:
			for sg: float in [-1.0, 1.0]:
				var nrm := Vector3.ZERO
				nrm[ax] = sg
				var u := Vector3.ZERO
				var v := Vector3.ZERO
				u[(ax + 1) % 3] = h[(ax + 1) % 3]
				v[(ax + 2) % 3] = h[(ax + 2) % 3]
				var f := c + nrm * h[ax]
				var q := [f - u - v, f + u - v, f + u + v, f - u + v]
				# Wind each face to point along its normal (front faces CW in Godot).
				var tri := [0, 2, 1, 0, 3, 2] if sg > 0.0 else [0, 1, 2, 0, 2, 3]
				for i: int in tri:
					st.set_normal(nrm)
					st.add_vertex(q[i])
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = st.commit()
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
		boxes.append([at + Vector3(0, -ln * 0.5 + 0.02, 0) + out * (tt * 0.5) + jitter, sz])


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
	# Pelvis and chest (hips pivot at 0.94 m).
	_box(hips, Vector3(0, -0.01, 0), d["pelvis"], skin)
	if female:
		_box(torso, Vector3(0, 0.15, 0), Vector3(0.32, 0.2, 0.19), skin)    # waist
		_box(torso, Vector3(0, 0.36, 0), Vector3(0.35, 0.24, 0.2), skin)
		_box(torso, Vector3(0, 0.31, 0.115), Vector3(0.26, 0.1, 0.05), skin)  # bust
	else:
		_box(torso, Vector3(0, 0.26, 0), d["chest"], skin)
	# Neck and a big cube head with block features.
	var neck := _pivot(torso, "neck", Vector3(0, 0.46, 0))
	_box(neck, Vector3(0, 0.04, 0), Vector3(0.12, 0.08, 0.12), skin)
	var hy := HEAD_Y
	var hf := HEAD.z * 0.5 + 0.01   # the face's z
	_box(neck, Vector3(0, hy, 0.01), HEAD, skin)
	# The nose, jaw, eyes (white, iris, pupil) and brows by the look: PlayerFace.
	PlayerFace.build_nose(neck, skin, hy, hf, str(look.get("nose", "straight")))
	var jaw := PlayerFace.build_jaw(neck, skin, hy, HEAD, str(look.get("jaw", "average")))
	PlayerFace.build(neck, mat, mat.call(EYES), mat.call(HAIR), hy, hf, str(look.get("brow", "straight")))
	PlayerFace.build_paint(neck, mat, str(Classes.spec(Classes.sanitize(look.get("class", Classes.DEFAULT))).get("paint", "")), hy, hf)
	for sx: float in [-1.0, 1.0]:
		_box(neck, Vector3(sx * (HEAD.x * 0.5 + 0.012), hy - 0.005, 0.0), Vector3(0.024, 0.065, 0.045), skin)   # ears
	# Hair and beard by the player's look (PlayerHair).
	PlayerHair.build(neck, mat.call(HAIR), mat.call(CORD), str(look.get("style", "long" if female else "short")),
		str(look.get("beard", "none")), hy, HEAD, hatted, mat.call(PlayerLook.stubble_look(look)), float(jaw[0]), float(jaw[1]))
	# Arms: shoulder pivots, elbows below.
	for side in [["l", 1.0], ["r", -1.0]]:
		var sx: float = side[1]
		var sh := _pivot(torso, "shoulder_" + str(side[0]), Vector3(sx * float(d["shoulder_x"]), 0.42, 0))
		sh.rotation.z = sx * 0.03
		_box(sh, Vector3(0, -0.13, 0), Vector3(0.115, 0.32, 0.115), skin)
		var el := _pivot(sh, "elbow_" + str(side[0]), Vector3(0, -0.29, 0))
		el.rotation.x = -0.08
		_box(el, Vector3(0, -0.13, 0), Vector3(0.105, 0.28, 0.105), skin)
		_box(el, Vector3(0, -0.315, 0.005), Vector3(0.09, 0.1, 0.075), skin)   # hand
	# Legs: hip pivots, knees below; feet at the origin.
	for side in [["l", 1.0], ["r", -1.0]]:
		var sx: float = side[1]
		var hp := _pivot(hips, "hip_" + str(side[0]), Vector3(sx * float(d["hip_x"]), -0.03, 0))
		_box(hp, Vector3(0, -0.21, 0), Vector3(0.155, 0.44, 0.16), skin)
		var kn := _pivot(hp, "knee_" + str(side[0]), Vector3(0, -0.43, 0))
		_box(kn, Vector3(0, -0.2, 0), Vector3(0.135, 0.42, 0.135), skin)
		_box(kn, Vector3(0, -0.44, 0.035), Vector3(0.145, 0.08, 0.25), skin)   # foot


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
	_box(bra, Vector3(0, 0.31, 0), Vector3(0.362, 0.1, 0.212), cloth)
	_box(bra, Vector3(0, 0.31, 0.117), Vector3(0.272, 0.112, 0.06), cloth)
	if not straps:
		return   # hidden under a shirt
	for sx: float in [-1.0, 1.0]:
		_strap(bra, Vector3(sx * 0.1, 0.36, 0.106), Vector3(sx * 0.11, 0.48, 0.0), 0.03, 0.012, cloth)
		_strap(bra, Vector3(sx * 0.11, 0.48, 0.0), Vector3(sx * 0.1, 0.36, -0.106), 0.03, 0.012, cloth)


## A tunic's body in one material: chest, a skirt to mid-thigh that flares a
## little at the hem, a darker neck opening, and sleeves (long to the wrist
## or short to above the elbow).
static func _tunic(hips: Node3D, torso: Node3D, cloth: Material, edge: Material, female: bool, long_sleeves: bool) -> Node3D:
	var t := _pivot(torso, "tunic", Vector3.ZERO)
	if female:
		_box(t, Vector3(0, 0.265, 0), Vector3(0.37, 0.45, 0.235), cloth)
		_box(t, Vector3(0, 0.31, 0.12), Vector3(0.28, 0.125, 0.065), cloth)
	else:
		_box(t, Vector3(0, 0.255, 0), Vector3(0.425, 0.455, 0.245), cloth)
	# Neck opening: a short dark slit at the throat.
	var front := 0.124 if not female else 0.153
	_box(t, Vector3(0, 0.44, front), Vector3(0.1, 0.035, 0.008), edge)
	_box(t, Vector3(0, 0.395, front), Vector3(0.022, 0.07, 0.008), edge)
	var p: Vector3 = _dims(female)["pelvis"]
	_box(hips, Vector3(0, -0.04, 0), Vector3(p.x + 0.06, 0.28, p.z + 0.055), cloth)    # skirt
	_box(hips, Vector3(0, -0.225, 0), Vector3(p.x + 0.09, 0.1, p.z + 0.08), cloth)     # flared hem
	_box(hips, Vector3(0, -0.272, 0), Vector3(p.x + 0.094, 0.012, p.z + 0.084), edge)  # hem edge
	for side in ["l", "r"]:
		var sh: Node3D = torso.get_node("shoulder_" + side)
		if long_sleeves:
			_box(sh, Vector3(0, -0.13, 0), Vector3(0.135, 0.33, 0.135), cloth)
			var el: Node3D = sh.get_node("elbow_" + side)
			_box(el, Vector3(0, -0.11, 0), Vector3(0.125, 0.24, 0.125), cloth)
			_box(el, Vector3(0, -0.225, 0), Vector3(0.135, 0.03, 0.135), edge)   # cuff
		else:
			_box(sh, Vector3(0, -0.07, 0), Vector3(0.14, 0.22, 0.14), cloth)
			_box(sh, Vector3(0, -0.175, 0), Vector3(0.145, 0.025, 0.145), edge)   # sleeve hem
	return t


## Rough fibre starting tunic (decided by Block): to mid-thigh, short
## sleeves, a thin cord tied round the waist.
static func _fibre_tunic(hips: Node3D, torso: Node3D, mat: Callable, female := false) -> void:
	_tunic(hips, torso, mat.call(FIBRE), mat.call(FIBRE_DARK), female, false)
	var p: Vector3 = _dims(female)["pelvis"]
	_box(hips, Vector3(0, 0.08, 0), Vector3(p.x + 0.074, 0.02, p.z + 0.068), mat.call(CORD))   # tie


## Leggings from the waist to the ankle, loose at the thigh with a turned
## band below the knee and at the ankle (Block's reference trousers).
static func _leggings(hips: Node3D, cloth: Material, band: Material) -> void:
	var female := str(hips.get_parent().get_meta("body", "male")) == "female"
	var p: Vector3 = _dims(female)["pelvis"]
	_box(hips, Vector3(0, -0.02, 0), Vector3(p.x + 0.024, 0.19, p.z + 0.024), cloth)
	for side in ["l", "r"]:
		var hp: Node3D = hips.get_node("hip_" + side)
		_box(hp, Vector3(0, -0.22, 0), Vector3(0.18, 0.47, 0.185), cloth)
		var kn: Node3D = hp.get_node("knee_" + side)
		_box(kn, Vector3(0, -0.03, 0), Vector3(0.185, 0.08, 0.19), band)   # band below the knee
		_box(kn, Vector3(0, -0.2, 0), Vector3(0.158, 0.3, 0.158), cloth)
		_box(kn, Vector3(0, -0.355, 0), Vector3(0.164, 0.03, 0.164), band)   # ankle


## Rough fibre starting leggings.
static func _fibre_leggings(hips: Node3D, mat: Callable) -> void:
	_leggings(hips, mat.call(FIBRE_DARK), mat.call(FIBRE))


## Leather leggings: the same cut, with a laced seam down the outside.
static func _leather_leggings(hips: Node3D, mat: Callable, look: Array) -> void:
	var hide: Material = mat.call(look)
	_leggings(hips, hide, hide)
	var lace: Material = mat.call(HIDE_DARK)
	for side in [["l", 1.0], ["r", -1.0]]:
		var sx: float = side[1]
		var hp: Node3D = hips.get_node("hip_" + str(side[0]))
		_box(hp, Vector3(sx * 0.091, -0.22, 0), Vector3(0.008, 0.44, 0.022), lace)


## Cross lacing up the front of a foot: two thongs crossing at the instep
## and a ring round the ankle (foot wraps, moccasins).
static func _lacing(kn: Node3D, cord: Material, ring_y: float, half_w: float) -> void:
	var front := 0.035 + 0.125 + 0.006
	_strap(kn, Vector3(-half_w, -0.42, front - 0.05), Vector3(half_w, ring_y, half_w + 0.004), 0.022, 0.012, cord)
	_strap(kn, Vector3(half_w, -0.42, front - 0.05), Vector3(-half_w, ring_y, half_w + 0.004), 0.022, 0.012, cord)
	_box(kn, Vector3(0, ring_y, 0), Vector3(half_w * 2.0 + 0.012, 0.022, half_w * 2.0 + 0.012), cord)


## Rough fibre starting foot wraps, bound with cord.
static func _fibre_wraps(hips: Node3D, mat: Callable) -> void:
	var cloth: Material = mat.call(FIBRE)
	var cord: Material = mat.call(CORD)
	for side in ["l", "r"]:
		var kn: Node3D = hips.get_node("hip_%s/knee_%s" % [side, side])
		_box(kn, Vector3(0, -0.438, 0.035), Vector3(0.16, 0.088, 0.266), cloth)
		_box(kn, Vector3(0, -0.36, 0), Vector3(0.158, 0.1, 0.158), cloth)
		_lacing(kn, cord, -0.33, 0.08)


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
	_box(holder, Vector3(0, 0.07, 0), Vector3(0.44, bh, 0.29), band)   # over a tunic skirt
	var knot: Array = []
	var fz := 0.145 + 0.012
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
		_box(hp, Vector3(0, -0.005, 0), Vector3(0.04, 0.034, 0.04), band)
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
	var d0 := 0.29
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
		_box(wrap, Vector3(0, -0.43, 0.04), Vector3(0.18, 0.1, 0.29), fur)
		_box(wrap, Vector3(0, -0.34, 0), Vector3(0.17, 0.1, 0.17), band)
		var cuff: Array = []
		cuff.append([Vector3(0, -0.25, 0), Vector3(0.18, 0.08, 0.18)])
		_tuft_ring(cuff, Vector3(0, -0.215, 0), 0.09, 0.09, 0.05, 0.1, 51 + side.length(), 0.035, 0.026)
		_merged(wrap, "cuff", cuff, fur)
		_lacing(wrap, cord, -0.31, 0.088)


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
		_box(mitt, Vector3(0, -0.32, 0.005), Vector3(0.115, 0.13, 0.1), fur)
		_box(mitt, Vector3(0, -0.29, 0.065), Vector3(0.045, 0.065, 0.045), fur)   # thumb
		_box(mitt, Vector3(0, -0.225, 0), Vector3(0.14, 0.07, 0.14), fur)   # cuff
		# Bracer: overlapping leather bands up the forearm.
		_box(mitt, Vector3(0, -0.165, 0), Vector3(0.138, 0.06, 0.138), dark)
		_box(mitt, Vector3(0, -0.11, 0), Vector3(0.132, 0.06, 0.132), hide)
		_box(mitt, Vector3(0, -0.055, 0), Vector3(0.136, 0.06, 0.136), dark)
		for y: float in [-0.14, -0.08]:
			_box(mitt, Vector3(0, y, 0), Vector3(0.146, 0.016, 0.146), cord)


# --- leather and the new furs (M4.1 leftovers) ---------------------------------------

## Leather tunic: to mid-thigh with sleeves to the wrist, laced at the
## throat (three ties across the slit), a thong round the waist.
static func _leather_tunic(hips: Node3D, torso: Node3D, mat: Callable, female: bool, look: Array) -> void:
	var hide: Material = mat.call(look)
	var lace: Material = mat.call(HIDE_DARK)
	var tunic := _tunic(hips, torso, hide, lace, female, true)
	tunic.name = "leather_tunic"
	var front := (0.124 if not female else 0.153) + 0.006
	for y: float in [0.375, 0.405, 0.435]:
		_box(tunic, Vector3(0, y, front), Vector3(0.05, 0.01, 0.006), lace)
	var p: Vector3 = _dims(female)["pelvis"]
	_box(hips, Vector3(0, 0.08, 0), Vector3(p.x + 0.078, 0.026, p.z + 0.072), lace)   # waist thong


## Moccasins: soft leather shoes round the foot with a cuff, a seam over
## the toes and cross lacing to the ankle.
static func _moccasins(hips: Node3D, mat: Callable, look: Array) -> void:
	var hide: Material = mat.call(look)
	var lace: Material = mat.call(HIDE_DARK)
	for side in ["l", "r"]:
		var kn: Node3D = hips.get_node("hip_%s/knee_%s" % [side, side])
		var shoe := _pivot(kn, "moccasin", Vector3.ZERO)
		_box(shoe, Vector3(0, -0.438, 0.035), Vector3(0.158, 0.088, 0.266), hide)
		_box(shoe, Vector3(0, -0.4, 0.11), Vector3(0.08, 0.012, 0.11), lace)   # toe seam
		_box(shoe, Vector3(0, -0.35, 0), Vector3(0.155, 0.12, 0.155), hide)   # cuff
		_box(shoe, Vector3(0, -0.292, 0), Vector3(0.165, 0.03, 0.165), lace)   # turned top
		_lacing(shoe, lace, -0.33, 0.079)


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
	var tunic := _tunic(hips, torso, cloth, hem, female, true)
	tunic.name = "cloth_tunic"
	var p: Vector3 = _dims(female)["pelvis"]
	# After Block's reference sheet (2026-12-18): a V neck and a braided
	# leather-brown belt with its end hanging at the front.
	var vee: Material = mat.call(["", (look[1] as Color).darkened(0.55), Color(1, 1, 1)])
	var front := (0.153 if female else 0.124) + 0.002
	for i in 4:
		var w := 0.09 - 0.022 * float(i)
		_box(torso, Vector3(0, 0.43 - 0.03 * float(i), front), Vector3(w, 0.03, 0.006), vee).name = "vee"
	var braid: Material = mat.call(["surface.player_cord", Color(0.36, 0.23, 0.13), Color(0.52, 0.36, 0.24)])
	var knot: Material = mat.call(["surface.player_cord", Color(0.26, 0.16, 0.09), Color(0.38, 0.26, 0.17)])
	_box(hips, Vector3(0, 0.08, 0), Vector3(p.x + 0.076, 0.036, p.z + 0.07), braid)   # braided belt
	for i in 6:
		_box(hips, Vector3(-p.x * 0.42 + p.x * 0.168 * float(i), 0.08 + (0.006 if i % 2 else -0.006), (p.z + 0.07) * 0.5 + 0.003),
			Vector3(0.022, 0.012, 0.006), knot).name = "braid"
	_box(hips, Vector3(p.x * 0.18, 0.0, (p.z + 0.07) * 0.5 + 0.006), Vector3(0.024, 0.14, 0.012), braid).name = "belt_end"


## Cloth leggings: the leggings' cut in cloth, a drawstring at the waist and
## darker bands at the knee and ankle.
static func _cloth_leggings(hips: Node3D, mat: Callable, look: Array) -> void:
	_leggings(hips, mat.call(look), mat.call(cloth_dark(look)))
	var female := str(hips.get_parent().get_meta("body", "male")) == "female"
	var p: Vector3 = _dims(female)["pelvis"]
	_box(hips, Vector3(0, 0.065, p.z * 0.5 + 0.017), Vector3(0.05, 0.012, 0.008), mat.call(CORD))   # drawstring knot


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
