class_name PlayerModel
extends RefCounted
## The player's body with what it wears, in real metres (in the spirit of
## Vintage Story's characters, asked for by Block): an adult of about 1.75 m,
## feet at the origin, facing +Z (as animals do at yaw 0). The equipment
## screen, the character creator, other players, camp people and the dead in
## the ground are all this model.
##
## Joints are pivot nodes, so a pose or animation turns a pivot and the parts
## under it follow: "hips", "torso", "neck", "shoulder_l/r" -> "elbow_l/r",
## "hip_l/r" -> "knee_l/r". The body, clothes, head and hair are skinned layers
## on a skeleton whose bones copy the joints (PeopleRig, PeopleSkeleton;
## Block, 2026-12-28), so a bent elbow is one surface and a skirt follows the
## legs. Belts, what hangs from them, packs and the map at the hip are stiff
## and are built here from boxes under the joint they hang from.
##
## worn: slot -> item id (Block's wear slots: hat, face, shirt, jacket, belt,
## pants, gloves, shoes, neck, back). PeopleClothes says which layers an item puts
## on; items without a worn model are skipped.
## worn["mats"] (optional, Clothing.worn_materials): slot -> the material of
## the piece's main part, so a cloak of beaver fur looks like beaver.
## The starting clothes are simple rough fibre (decided by Block): a tunic,
## leggings and foot wraps, worn items like any other (Inventory.create puts
## them on). Under everything the body has a plain fibre loincloth.
##
## Looks are arrays [texture key, flat colour, tint], as in HeldModels:
## rig_material turns one into a layer's Material, body_material into a stiff
## part's. The surface.player_* textures are read with nearest filtering by
## player_surface.gdshader, one texel about 1.5 cm, and the painted detail
## (seams, hems, mud, shading) comes from the player sheet on top.
##
## body: "male" or "female" (Block, Q62). The female body is a little
## shorter (FEMALE_SCALE), with narrower shoulders, wider hips, a chest, long
## hair, and a fibre bra under everything as well as the loincloth.
##
## look (optional, PlayerLook.of; character customization, Block 2026-12-23):
## skin tone, hair colour and style, beard, eye colour and face shape. Height
## scales the whole body from the feet; build widens or narrows the body and
## limbs (the hips pivot, so every garment follows) and not the head (the neck
## pivot is scaled back). Without a look the body keeps the old look.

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
	"shirt": ["rough_fibre_tunic", "leather_tunic", "cloth_tunic", "hunter_vest", "forager_tunic", "toolmaker_tunic", "firekeeper_tunic", "herder_vest", "potter_tunic",
		"smith_tunic", "miller_tunic", "carpenter_tunic", "padded_tunic"],
	"pants": ["rough_fibre_leggings", "leather_leggings", "cloth_leggings"],
	"jacket": ["fur_cloak", "grass_rain_cape", "bark_rain_cape", "cloth_cloak", "hide_armour"],
	"shoes": ["rough_fibre_wraps", "foot_wraps", "moccasins"],
	"gloves": ["fur_mitts"],
	"hat": ["fur_hat"],
}


static func has_model(item_id: String) -> bool:
	for slot in MODELS:
		if item_id in (MODELS[slot] as Array):
			return true
	return false


## The body with everything in `worn` on it. `_mat` is no longer used: the
## layers take their looks through rig_material.
static func build(worn: Dictionary, _mat: Callable = Callable(), body := "male", look: Dictionary = {}) -> Node3D:
	var female := body == "female"
	var sex := "female" if female else "male"
	var pl := look.duplicate()
	pl["body"] = body
	pl = PlayerLook.of({"body": body, "look": pl})
	# The player's own skin, hair and eyes in place of the base looks.
	var own := {str(SKIN): PlayerLook.skin_look(pl), str(HAIR): PlayerLook.hair_look(pl), str(EYES): PlayerLook.eye_look(pl)}
	var plain := func(lk: Array) -> Material: return body_material(own.get(str(lk), lk))
	var root := Node3D.new()
	root.name = "PlayerModel"
	root.set_meta("body", sex)
	root.set_meta("look", PlayerLook.key(pl))
	_joints(root, female, PlayerLook.width(pl))
	root.scale = Vector3.ONE * PlayerLook.height_scale(pl)
	var hips := root.get_node("hips") as Node3D
	var torso := hips.get_node("torso") as Node3D
	var sk := PeopleRig.skeleton(root)
	_person(sk, sex, pl, str(worn.get("hat", "")) != "", str(worn.get("shirt", "")) != "")
	var mats: Dictionary = worn.get("mats", {})
	for slot: String in ["pants", "shirt", "shoes", "gloves", "belt", "jacket", "back", "hat", "face", "neck"]:
		var id := str(worn.get(slot, ""))
		if id == "":
			continue
		var tint := str(worn.get("tints", {}).get(slot, ""))
		match slot:
			"neck":
				if id == "copper_bead_necklace":
					_necklace(torso, plain, female)
			"back":
				_back_item(torso, id, painted_material(plain, tint))
			"belt":
				var hung: Array = worn.get("hangs", [])
				_belt(hips, painted_material(plain, tint), id, hung)
			_:
				for l: Array in PeopleClothes.layers_of(id, str(mats.get(slot, ""))):
					var looks := {}
					for k: String in l[1]:
						looks[k] = rig_material(painted_look(l[1][k], tint))
					PeopleRig.wear(sk, sex, str(l[0]), looks)
	# The map in the map slot hangs at the hip (Block, question 2145).
	if str(worn.get("map", "")) != "":
		_hip_map(hips, plain, str(worn["map"]))
	sk.follow()
	return root


## The joints everything turns about. wide: the build's breadth, which the
## head doesn't share.
static func _joints(root: Node3D, female: bool, wide: float) -> void:
	var d := _dims(female)
	var hips := _pivot(root, "hips", Vector3(0, 0.94, 0))
	if female:
		# The same rig scaled down about the hips, feet kept on the ground.
		hips.position.y = 0.94 * FEMALE_SCALE
		hips.scale = Vector3.ONE * FEMALE_SCALE
	var torso := _pivot(hips, "torso", Vector3.ZERO)
	var neck := _pivot(torso, "neck", Vector3(0, 0.46, 0))
	for side: Array in [["l", 1.0], ["r", -1.0]]:
		var sx: float = side[1]
		var sh := _pivot(torso, "shoulder_" + str(side[0]), Vector3(sx * float(d["shoulder_x"]), 0.42, 0))
		sh.rotation.z = sx * 0.03
		_pivot(sh, "elbow_" + str(side[0]), Vector3(0, -0.29, 0)).rotation.x = -0.08
		var hp := _pivot(hips, "hip_" + str(side[0]), Vector3(sx * float(d["hip_x"]), -0.03, 0))
		_pivot(hp, "knee_" + str(side[0]), Vector3(0, -0.43, 0))
	if not is_equal_approx(wide, 1.0):
		hips.scale *= Vector3(wide, 1.0, wide)
		neck.scale = Vector3(1.0 / wide, 1.0, 1.0 / wide)


## The person under the clothes: the body, the head by the look, hair, beard
## and the plain fibre underclothes everyone has.
static func _person(sk: Skeleton3D, sex: String, look: Dictionary, hatted: bool, shirted: bool) -> void:
	var skin := rig_material(PlayerLook.skin_look(look))
	var hair := rig_material(PlayerLook.hair_look(look))
	var under := {"trim": rig_material(FIBRE_DARK)}
	PeopleRig.wear(sk, sex, "body", {"skin": skin})
	PeopleRig.wear(sk, sex, "loincloth", under)
	if sex == "female":
		PeopleRig.wear(sk, sex, "bra_band" if shirted else "bra", under, "bra")   # no straps under a shirt
	var beard := str(look.get("beard", "none"))
	var jaw := str(look.get("jaw", "average"))
	var paint := str(Classes.spec(Classes.sanitize(look.get("class", Classes.DEFAULT))).get("paint", ""))
	var face := PlayerFace.head_material(skin, PlayerLook.eye_look(look), PlayerLook.stubble_look(look), beard, paint, sex)
	PeopleRig.wear(sk, sex, "head_" + jaw, {"face": face}, PlayerFace.HEAD_NODE)
	PeopleRig.wear(sk, sex, "nose_" + str(look.get("nose", "straight")), {"skin": skin}, "nose")
	PeopleRig.wear(sk, sex, "brow_" + str(look.get("brow", "straight")), {"hair": hair}, "brow")
	var style := str(look.get("style", "long" if sex == "female" else "short"))
	var cut := style + ("_hat" if hatted and style in ["tied", "topknot"] else "")   # no bun or knot under a hat
	PeopleRig.wear(sk, sex, "hair_" + cut, {"hair": hair, "cord": rig_material(CORD), "stubble": rig_material(PlayerLook.stubble_look(look))}, "hair")
	if beard != "none" and beard != "stubble":   # stubble is painted on the head
		var on_jaw := "_" + jaw if beard in ["short", "full", "shaggy"] and jaw in ["square", "long"] else ""
		PeopleRig.wear(sk, sex, "beard_" + beard + on_jaw, {"hair": hair}, "beard")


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
	return _shared_look(look, false)


## The same look for a layer of the rigged body (PeopleRig), whose every face
## says where it lies on the painted sheet.
static func rig_material(look: Array) -> Material:
	return _shared_look(look, true)


static func _shared_look(look: Array, rigged: bool) -> Material:
	var layer := BlockTextures.entity_layer(String(look[0])) if String(look[0]) != "" else -1
	if layer < 0:
		return _flat(look)
	var pages := BlockTextures.entity_texture_pages()
	return PlayerMesh.shared("mat|%s|%d|%s|%s" % [look, layer, pages, rigged], func() -> Resource: return _surface(look, layer, pages, rigged)) as Material


static func _surface(look: Array, layer: int, pages: Array, rigged := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(PLAYER_SHADER)
	BlockTextures.bind_entity_pages(m, pages)
	m.set_shader_parameter("layer", float(layer))
	m.set_shader_parameter("flat_colour", look[1])
	m.set_shader_parameter("tint", look[2])
	m.set_shader_parameter("tiles", 1.0 if String(look[0]).begins_with("surface.player_") else 2.5)
	m.set_shader_parameter("rough", roughness_of(look))
	m.set_shader_parameter("grim", float(GRIM.get(String(look[0]), 0.45)))
	m.set_shader_parameter("rim_light", float(RIM.get(String(look[0]), 0.3)))
	m.set_shader_parameter("tile_share", float(TILE_SHARE.get(String(look[0]), 1.0)))
	m.set_shader_parameter("rigged", rigged)
	m.set_shader_parameter("sheet", load(PlayerMesh.SHEET))
	return m


## How much of a tile shows over its plain colour, where not all of it: a face
## and hair are plain squares of the painted sheet (Block, 2026-12-28).
const TILE_SHARE := {"surface.player_skin": 0.5, "surface.player_hair": 0.3}

## How rough a look's surface is, so skin, leather and bone catch a little
## light and fibre and fur don't (the numbers are Block's, 2026-12-28).
const ROUGH := {"surface.player_skin": 0.88, "surface.player_hide": 0.72, "surface.player_hair": 0.8}


## How much light the edges catch: skin hardly any, or a head's corners look
## like frosted plastic (Block, 2026-12-28).
const RIM := {"surface.player_skin": 0.1}

## How far a look is drained of colour (0 as painted): clothes the most, skin
## less, so faces stay warm (Block's reference sheet, 2026-12-28).
const GRIM := {"surface.player_skin": 0.18}


static func roughness_of(look: Array) -> float:
	if look == BONE:
		return 0.35
	return float(ROUGH.get(String(look[0]), 0.95))


static func _flat(look: Array) -> Material:
	return PlayerMesh.shared("flat|%s" % [look], func() -> Resource:
		var sm := StandardMaterial3D.new()
		sm.albedo_color = look[1]
		sm.roughness = roughness_of(look)
		return sm) as Material


# --- body -----------------------------------------------------------------------

## The box helpers below for parts built in other files (first-person hands, FpHands).
static func pivot(parent: Node3D, n: String, at: Vector3) -> Node3D:
	return _pivot(parent, n, at)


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


## How far a band round the waist of a tunic stands: x and z of its box.
static func waist(female: bool, over := 0.02) -> Vector2:
	return Vector2((_dims(female)["pelvis"] as Vector3).x + 0.014 + over, 0.238 + over)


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
