extends RefCounted
## Smoke checks for the painted people on their skeleton (PeopleRig,
## PeopleClothes, PlayerFace, the player sheet; Block, 2026-12-28): every part
## lies on its own piece of the sheet, limbs taper, joints stay closed when
## bent, skirts follow a raised thigh, every garment and look has its layer,
## people share meshes and materials, each material has its own roughness, and
## the eyes blink.

const KINDS := ["fibre", "leather", "cloth"]
const BODY := ["head", "head_f", "neck", "chest", "pelvis", "upper_arm", "forearm", "hand", "thigh", "shin", "foot"]
const CLOTHES := ["tunic_", "skirt_", "sleeve_", "short_sleeve_", "cuff_", "trouser_", "shin_"]
const EXTRA := ["wrap_ankle", "wrap_foot", "shoe_ankle", "shoe_foot", "fur_foot", "apron_top", "apron_low"]
const OUTFITS := [
	{},
	{"shirt": "rough_fibre_tunic", "pants": "rough_fibre_leggings", "shoes": "rough_fibre_wraps"},
	{"shirt": "leather_tunic", "pants": "leather_leggings", "shoes": "moccasins", "belt": "leather_belt"},
	{"shirt": "cloth_tunic", "pants": "cloth_leggings", "shoes": "foot_wraps", "gloves": "fur_mitts", "jacket": "cloth_cloak"},
]


static func run(t) -> void:
	print("-- people: painted sheet, tapered limbs, closed joints, skirts that follow the legs, blinking")
	_sheet(t)
	_shapes(t)
	_joints(t)
	_drapes(t)
	_layers(t)
	_shared(t)
	_surfaces(t)
	_eyes(t)


static func _sheet(t) -> void:
	var parts: Dictionary = GameData.player_sheet().get("parts", {})
	var size := int(GameData.player_sheet().get("size", 0))
	var names: Array = BODY + EXTRA
	for c: String in CLOTHES:
		for k: String in KINDS:
			names.append(c + k)
	var missing := names.filter(func(n: String) -> bool: return not parts.has(n))
	t.check(missing.is_empty(), "every part of the body and clothes has its place on the painted sheet (missing %s)" % str(missing))
	var bad: Array = []
	var rects := {}
	for n: String in parts:
		var r: Array = parts[n]
		var rect := Rect2i(int(r[0]), int(r[1]), 2 * (int(r[2]) + int(r[3])), int(r[4]))
		if not Rect2i(0, 0, size, size).encloses(rect):
			bad.append(n)
		for o: String in rects:
			if (rects[o] as Rect2i).intersects(rect):
				bad.append("%s/%s" % [n, o])
		rects[n] = rect
	t.check(bad.is_empty(), "the parts lie on the sheet without covering each other (%s)" % str(bad))
	var img := (load(PlayerMesh.SHEET) as Texture2D).get_image()
	t.check(img.get_width() == size and img.get_height() == size and img.has_mipmaps(), "the sheet is the size its list says, with mipmaps for far people")


## Every layer's faces point outward, a face on the painted sheet stays on
## one part of it, and a right limb's outer side is its own.
static func _shapes(t) -> void:
	var size := float(GameData.player_sheet()["size"])
	var rects: Array[Rect2] = []
	for r: Array in (GameData.player_sheet()["parts"] as Dictionary).values():
		rects.append(Rect2(float(r[0]), float(r[1]), 2.0 * (float(r[2]) + float(r[3])), float(r[4])).grow(0.05))
	var inward: Array = []
	var off: Array = []
	for bd: String in PlayerModel.BODIES:
		for name: String in PeopleRig.layers(bd):
			var mesh: Mesh = PeopleRig.layers(bd)[name]["mesh"]
			for s in mesh.get_surface_count():
				var a := mesh.surface_get_arrays(s)
				var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
				var us: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
				var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
				for i in range(0, ix.size(), 3):
					var face := (vs[ix[i + 2]] - vs[ix[i]]).cross(vs[ix[i + 1]] - vs[ix[i]])
					if face.length() > 1e-8 and face.normalized().dot(ns[ix[i]]) < 0.9 and not name in inward:
						inward.append(name)
					if us[ix[i]].y >= 1.0:   # the tile alone, not the sheet
						continue
					var on := func(r: Rect2) -> bool:
						return r.has_point(us[ix[i]] * size) and r.has_point(us[ix[i + 1]] * size) and r.has_point(us[ix[i + 2]] * size)
					if not rects.any(on) and not name in off:
						off.append(name)
	t.check(inward.is_empty(), "every face of the body, clothes, heads and hair points outward (%s)" % str(inward))
	t.check(off.is_empty(), "every painted face lies on one part of the sheet (%s)" % str(off))
	var r := PlayerMesh.region("forearm")
	var astray := 0
	var seen := 0
	for f: Array in _on_part("male", "body", "forearm"):
		var outer := signf((f[0] as Vector3).x)   # +x on the left limb, -x on the right
		if (f[3] as Vector3).x * outer > 0.9:
			var u := ((f[4] as Vector2).x + (f[5] as Vector2).x + (f[6] as Vector2).x) / 3.0 - float(r[0])
			seen += 1
			astray += 0 if u >= float(r[2]) and u <= float(r[2]) + float(r[3]) else 1
	t.check(seen >= 4 and astray == 0, "both forearms show the paint of the outer side on their outer side (%d of %d faces don't)" % [astray, seen])
	# Wrists are narrower than elbows, ankles than knees, a skirt wider at its hem.
	for bd: String in PlayerModel.BODIES:
		var fa := _widths(bd, "body", "forearm")
		var sh := _widths(bd, "body", "shin")
		var sk := _widths(bd, "tunic_fibre", "skirt_fibre", false)
		t.check(fa.x > 0.0 and fa.y < fa.x * 0.85 and sh.y < sh.x * 0.85 and sk.y > sk.x * 1.1,
			"%s: arms and legs taper to the wrist and ankle and the tunic's skirt flares (%.3f to %.3f, %.3f to %.3f, %.3f to %.3f)"
			% [bd, fa.x, fa.y, sh.x, sh.y, sk.x, sk.y])


## The faces of a layer that lie on a part of the sheet: [a, b, c, normal, and
## where each corner is on the sheet in texels].
static func _on_part(body: String, layer: String, part: String) -> Array:
	var r := PlayerMesh.region(part)
	var size := float(GameData.player_sheet()["size"])
	var rect := Rect2(float(r[0]), float(r[1]), 2.0 * (float(r[2]) + float(r[3])), float(r[4]))
	var out: Array = []
	var mesh: Mesh = PeopleRig.layer(body, layer)["mesh"]
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var us: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in range(0, ix.size(), 3):
			if rect.has_point((us[ix[i]] + us[ix[i + 1]] + us[ix[i + 2]]) / 3.0 * size):
				out.append([vs[ix[i]], vs[ix[i + 1]], vs[ix[i + 2]], (a[Mesh.ARRAY_NORMAL] as PackedVector3Array)[ix[i]],
					us[ix[i]] * size, us[ix[i + 1]] * size, us[ix[i + 2]] * size])
	return out


## [width of the top, width of the foot] of what a layer has on that part of
## the sheet; one_side: of the left limb alone.
static func _widths(body: String, layer: String, part: String, one_side := true) -> Vector2:
	var at := PackedVector3Array()
	for f: Array in _on_part(body, layer, part):
		for k in 3:
			if not one_side or (f[k] as Vector3).x > 0.0:
				at.append(f[k])
	if at.is_empty():
		return Vector2.ZERO
	var lo := INF
	var hi := -INF
	for v in at:
		lo = minf(lo, v.y)
		hi = maxf(hi, v.y)
	var ends := [Vector2(INF, -INF), Vector2(INF, -INF)]
	for v in at:
		for e in 2:
			if absf(v.y - (hi if e == 0 else lo)) < 0.012:
				ends[e] = Vector2(minf(ends[e].x, v.x), maxf(ends[e].y, v.x))
	return Vector2(ends[0].y - ends[0].x, ends[1].y - ends[1].x)


## Joints bent as far as they go, bare and dressed: corners that lie together
## while standing still do, so no elbow, knee or shoulder opens.
static func _joints(t) -> void:
	var torn: Array = []
	for i in OUTFITS.size():
		for bd: String in PlayerModel.BODIES:
			var body := PlayerModel.build(OUTFITS[i], Callable(), bd)
			var rest := {}
			for n in body.get_node(PeopleRig.RIG).get_children():
				rest[n.name] = PeopleRig.posed(body, str(n.name))
			for side: String in ["l", "r"]:
				(body.get_node("hips/torso/shoulder_" + side) as Node3D).rotation.x = -1.4
				(body.get_node("hips/torso/shoulder_%s/elbow_%s" % [side, side]) as Node3D).rotation.x = -2.0
				(body.get_node("hips/hip_" + side) as Node3D).rotation.x = -1.5 if side == "l" else 0.6
				(body.get_node("hips/hip_%s/knee_%s" % [side, side]) as Node3D).rotation.x = 1.9
			for n: StringName in rest:
				var bent := PeopleRig.posed(body, str(n))
				for s in bent.size():
					var was: PackedVector3Array = rest[n][s][0]
					var now: PackedVector3Array = bent[s][0]
					var met := {}
					for k in was.size():
						var key := (was[k] * 5000.0).round()
						if not met.has(key):
							met[key] = now[k]
						elif (met[key] as Vector3).distance_to(now[k]) > 0.003:
							torn.append("%d %s %s" % [i, bd, n])
							break
			body.free()
	t.check(torn.is_empty(), "with elbows, knees and hips bent far, no limb or garment opens at a joint (%s)" % str(torn))


## Cloth over the legs (PeopleSkeleton.DRAPES): a skirt's front goes up with
## a raised thigh while its back hangs, and a leg behind pushes the back out.
static func _drapes(t) -> void:
	for bd: String in PlayerModel.BODIES:
		var body := PlayerModel.build({"shirt": "rough_fibre_tunic", "jacket": "cloth_cloak"}, Callable(), bd)
		var still := _hem(body, "tunic_fibre")
		var cloak := _hem(body, "cloak_cloth")
		for side: String in ["l", "r"]:
			(body.get_node("hips/hip_" + side) as Node3D).rotation.x = -1.5
		var sat := _hem(body, "tunic_fibre")
		var sat_cloak := _hem(body, "cloak_cloth")
		t.check(sat.x > still.x + 0.12 and absf(sat.y - still.y) < 0.06 and absf(sat_cloak.y - cloak.y) < 0.08,
			"%s: sitting lifts the skirt's front (%.2f to %.2f) and leaves its back and the cloak hanging (%.2f to %.2f, %.2f to %.2f)"
			% [bd, still.x, sat.x, still.y, sat.y, cloak.y, sat_cloak.y])
		for side: String in ["l", "r"]:
			(body.get_node("hips/hip_" + side) as Node3D).rotation.x = 0.0
		var again := _hem(body, "tunic_fibre")
		t.check(again.is_equal_approx(still), "%s: standing up again puts the skirt back" % bd)
		body.free()


## How high the front and the back of a garment's lowest edge hang, as [front, back].
static func _hem(body: Node3D, layer: String) -> Vector2:
	var rest: Array = PeopleRig.layer(str(body.get_meta("body")), layer)["mesh"].surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var now: PackedVector3Array = PeopleRig.posed(body, layer)[0][0]
	var lo := INF
	for v: Vector3 in rest:
		lo = minf(lo, v.y)
	var sum := [0.0, 0.0]
	var n := [0, 0]
	for i in rest.size():
		if (rest[i] as Vector3).y < lo + 0.02:
			var e := 0 if (rest[i] as Vector3).z > 0.0 else 1
			sum[e] += now[i].y
			n[e] += 1
	return Vector2(sum[0] / maxf(1.0, n[0]), sum[1] / maxf(1.0, n[1]))


## Everything the game can ask of the rigged models is in them: each garment,
## head, nose, brow, hair and beard is a layer, and each of its slots gets a look.
static func _layers(t) -> void:
	var bare: Array = []
	var builds := 0
	var cases: Array = []
	for bd: String in PlayerModel.BODIES:
		for slot: String in PlayerModel.MODELS:
			if slot in ["back", "belt", "neck"]:   # stiff things, not layers
				continue
			for id: String in PlayerModel.MODELS[slot]:
				if PeopleClothes.layers_of(id).is_empty():
					bare.append(id)
				cases.append([bd, {slot: id}, {}])
		for st: String in PlayerLook.STYLES:
			for hat: Dictionary in [{}, {"hat": "fur_hat"}]:
				cases.append([bd, hat, {"style": st}])
		for jw: String in PlayerLook.JAWS:
			for be: String in PlayerLook.BEARDS:
				cases.append([bd, {}, {"jaw": jw, "beard": be}])
		for no: String in PlayerLook.NOSES:
			cases.append([bd, {}, {"nose": no}])
		for br: String in PlayerLook.BROWS:
			cases.append([bd, {}, {"brow": br}])
	for c: Array in cases:
		var body := PlayerModel.build(c[1], Callable(), c[0], c[2])
		builds += 1
		for n in body.get_node(PeopleRig.RIG).get_children():
			var mi := n as MeshInstance3D
			for i in mi.get_surface_override_material_count():
				if mi.get_surface_override_material(i) == null:
					bare.append("%s %s surface %d" % [c, mi.name, i])
		body.free()
	t.check(bare.is_empty(), "every garment, face and hair style is in the rigged models with a look on each surface (%d bodies, %s)" % [builds, str(bare)])


## People alike share their meshes and materials, and the materials go with
## the last of them (the layers' meshes are kept for the session, PeopleRig).
static func _shared(t) -> void:
	var one := PlayerModel.build(OUTFITS[2])
	var two := PlayerModel.build(OUTFITS[2])
	var a: Array = t._meshes(one)
	var b: Array = t._meshes(two)
	var alike := a.size() == b.size()
	var draws := 0
	for i in mini(a.size(), b.size()):
		var x := a[i] as MeshInstance3D
		var y := b[i] as MeshInstance3D
		alike = alike and x.mesh == y.mesh and x.material_override == y.material_override
		for s in x.mesh.get_surface_count():
			draws += 1
			alike = alike and x.get_active_material(s) == y.get_active_material(s)
	t.check(alike and draws < 40, "two people dressed alike share every mesh and material (%d draws each)" % draws)
	var gone: WeakRef = weakref(PeopleRig.worn_layer(one, "tunic_leather").get_surface_override_material(0))
	a.clear()
	b.clear()
	one.free()
	var held: bool = gone.get_ref() != null
	two.free()
	t.check(held and gone.get_ref() == null, "a shared material stays while someone uses it and goes with the last of them")


static func _surfaces(t) -> void:
	var skin := PlayerModel.roughness_of(PlayerModel.SKIN)
	var hide := PlayerModel.roughness_of(PlayerModel.LEATHER_LOOKS["deer_hide"])
	var fur := PlayerModel.roughness_of(PlayerModel.FUR_WOLF)
	var bone := PlayerModel.roughness_of(PlayerModel.BONE)
	var m := PlayerModel.body_material(PlayerModel.HIDE) as ShaderMaterial
	t.check(bone < hide and hide < skin and skin < fur and is_equal_approx(float(m.get_shader_parameter("rough")), hide)
		and is_equal_approx((PlayerModel.body_material(PlayerModel.BONE) as StandardMaterial3D).roughness, bone),
		"bone shines most, then leather, and skin hardly more than fur and fibre (%.2f %.2f %.2f %.2f)" % [bone, hide, skin, fur])


static func _eyes(t) -> void:
	# A man's face and, below it, a woman's, each laid out as its head's part.
	var img := (load(PlayerFace.FACE) as Texture2D).get_image()
	var top := 0
	for part: String in ["head", "head_f"]:
		var r := PlayerMesh.region(part)
		var eyes := 0
		var even := true
		for y in int(r[4]):
			for x in int(r[2]):
				var c := img.get_pixel(x, top + y)
				var d := img.get_pixel(int(r[2]) - 1 - x, top + y)
				eyes += 1 if c.r + c.g + c.b > 0.5 else 0
				even = even and (c.r + c.g + c.b > 0.5) == (d.r + d.g + d.b > 0.5)
		t.check(eyes >= 20 and even and img.get_width() == 2 * (int(r[2]) + int(r[3])), "both eyes are drawn on the face %s, alike (%d texels)" % [part, eyes])
		top += int(r[4])
	t.check(img.get_height() == top, "the face picture holds the two faces and nothing else")
	var body := PlayerModel.build({}, Callable(), "female", {"eyes": 1})
	var head := PeopleRig.worn_layer(body, PlayerFace.HEAD_NODE)
	PlayerFace.set_blink(body, 1.0)
	var shut: float = head.get_instance_shader_parameter("blink")
	PlayerFace.set_blink(body, 0.0)
	var open: float = head.get_instance_shader_parameter("blink")
	var other := PlayerModel.build({}, Callable(), "female", {"eyes": 1})
	PlayerFace.set_blink(other, 0.5)
	t.check(shut == 1.0 and open == 0.0 and float(head.get_instance_shader_parameter("blink")) == 0.0,
		"set_blink shuts and opens one person's eyes and nobody else's")
	var bare := Node3D.new()
	PlayerFace.set_blink(bare, 1.0)
	PlayerFace.set_blink(null, 1.0)
	t.check(bare.get_child_count() == 0, "set_blink is safe on a node with no face and on none")
	bare.free()
	other.free()
	body.free()
