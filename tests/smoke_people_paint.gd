extends RefCounted
## Smoke checks for the painted, tapered bodies (PlayerMesh, PlayerFace, the
## player sheet; Block, 2026-12-28): every part lies on its own piece of the
## sheet, limbs taper, joints stay closed when bent, people share meshes and
## materials, each material has its own roughness, and the eyes blink.

const KINDS := ["fibre", "leather", "cloth"]
const BODY := ["head", "neck", "chest", "pelvis", "upper_arm", "forearm", "hand", "thigh", "shin", "foot"]
const CLOTHES := ["tunic_", "skirt_", "sleeve_", "short_sleeve_", "cuff_", "trouser_", "shin_"]
const EXTRA := ["wrap_ankle", "wrap_foot", "shoe_ankle", "shoe_foot", "fur_foot", "apron_top", "apron_low"]
const OUTFITS := [
	{},
	{"shirt": "rough_fibre_tunic", "pants": "rough_fibre_leggings", "shoes": "rough_fibre_wraps"},
	{"shirt": "leather_tunic", "pants": "leather_leggings", "shoes": "moccasins", "belt": "leather_belt"},
	{"shirt": "cloth_tunic", "pants": "cloth_leggings", "shoes": "foot_wraps", "gloves": "fur_mitts", "jacket": "cloth_cloak"},
]


static func run(t) -> void:
	print("-- people: painted sheet, tapered limbs, closed joints, blinking")
	_sheet(t)
	_shapes(t)
	_joints(t)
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


## A part's side faces point outward, its texture stays on its own piece of
## the sheet, and a right limb's outer side is its own.
static func _shapes(t) -> void:
	var holder := Node3D.new()
	var rows := [[0.0, 0.12, 0.12], [-0.3, 0.08, 0.08]]
	var left := PlayerMesh.part(holder, "forearm", Vector3.ZERO, rows, StandardMaterial3D.new())
	var right := PlayerMesh.part(holder, "forearm", Vector3.ZERO, rows, StandardMaterial3D.new(), true)
	var r := PlayerMesh.region("forearm")
	var size := float(GameData.player_sheet()["size"])
	var fault := ""
	for mi: MeshInstance3D in [left, right]:
		var a := mi.mesh.surface_get_arrays(0)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var us: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		for i in range(0, vs.size(), 3):
			var c := (vs[i] + vs[i + 1] + vs[i + 2]) / 3.0 - Vector3(0, -0.15, 0)
			if ns[i].dot(c) <= 0.0 or (vs[i + 2] - vs[i]).cross(vs[i + 1] - vs[i]).dot(ns[i]) <= 0.0:
				fault = "a face points inward"
			for k in 3:
				var px := us[i + k] * size - Vector2(float(r[0]), float(r[1]))
				if px.x < -0.01 or px.y < -0.01 or px.x > 2.0 * (float(r[2]) + float(r[3])) + 0.01 or px.y > float(r[4]) + 0.01:
					fault = "texture off its piece %s" % str(px)
			# The outer side: +x on the left limb, -x on the right.
			var outer := 1.0 if mi == left else -1.0
			if ns[i].x * outer > 0.9:
				var u := (us[i].x + us[i + 1].x + us[i + 2].x) / 3.0 * size - float(r[0])
				if u < float(r[2]) or u > float(r[2]) + float(r[3]):
					fault = "the outer side shows another side's paint"
	t.check(fault == "", "a tapered part faces outward and shows its own paint, mirrored for the right limb%s" % (" (%s)" % fault if fault != "" else ""))
	holder.free()
	# Wrists are narrower than elbows, ankles than knees, a skirt wider at its hem.
	var body := PlayerModel.build(OUTFITS[1])
	var fa := _widths(body.get_node("hips/torso/shoulder_l/elbow_l"), "forearm")
	var sh := _widths(body.get_node("hips/hip_l/knee_l"), "shin")
	var sk := _widths(body.get_node("hips"), "skirt_fibre")
	t.check(fa.y < fa.x * 0.85 and sh.y < sh.x * 0.85 and sk.y > sk.x * 1.15,
		"arms and legs taper to the wrist and ankle and the tunic's skirt flares (%.3f to %.3f, %.3f to %.3f, %.3f to %.3f)" % [fa.x, fa.y, sh.x, sh.y, sk.x, sk.y])
	body.free()


## [width of the top, width of the foot] of the child laid on that part.
static func _widths(parent: Node, name: String) -> Vector2:
	var r := PlayerMesh.region(name)
	var size := float(GameData.player_sheet()["size"])
	var rect := Rect2(float(r[0]), float(r[1]), 2.0 * (float(r[2]) + float(r[3])), float(r[4]))
	for n in parent.get_children():
		if not (n is MeshInstance3D) or (n as MeshInstance3D).mesh == null:
			continue
		var a := (n as MeshInstance3D).mesh.surface_get_arrays(0)
		var us: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		if not rect.has_point(us[0] * size):
			continue
		var box := (n as MeshInstance3D).mesh.get_aabb()
		var out := Vector2.ZERO
		for v: Vector3 in (a[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			if v.y > box.end.y - 0.001:
				out.x = maxf(out.x, absf(v.x) * 2.0)
			elif v.y < box.position.y + 0.001:
				out.y = maxf(out.y, absf(v.x) * 2.0)
		return out
	return Vector2.ZERO


## Every elbow and knee, bare or dressed, has a filler round its pivot as
## deep as the limb that turns there, so a bent joint shows no gap.
static func _joints(t) -> void:
	var gaps: Array = []
	for i in OUTFITS.size():
		for bd: String in PlayerModel.BODIES:
			var body := PlayerModel.build(OUTFITS[i], Callable(), bd)
			for side: String in ["l", "r"]:
				for path: String in ["hips/torso/shoulder_%s/elbow_%s" % [side, side], "hips/hip_%s/knee_%s" % [side, side]]:
					var pivot := body.get_node(path)
					var pin := 0.0
					var limb := 0.0
					for n in pivot.get_children():
						if not (n is MeshInstance3D):
							continue
						var mi := n as MeshInstance3D
						var bx := mi.mesh.get_aabb()
						if mi.position == Vector3.ZERO and absf(bx.get_center().y) < 0.001 and absf(bx.size.y - bx.size.z) < 0.002:
							pin = maxf(pin, bx.size.z)   # the filler: round about the pivot
						elif mi.position == Vector3.ZERO and absf(bx.end.y) < 0.001:
							for v: Vector3 in (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
								if v.y > -0.001:
									limb = maxf(limb, absf(v.z) * 2.0)
					if pin < limb * 0.95 or limb == 0.0:
						gaps.append("%d %s %s %.3f<%.3f" % [i, bd, path.get_file(), pin, limb])
			body.free()
	t.check(gaps.is_empty(), "every elbow and knee is filled to the limb's depth, so none opens when it bends (%s)" % str(gaps))


## People alike share their meshes and materials, and let them go together.
static func _shared(t) -> void:
	var one := PlayerModel.build(OUTFITS[2])
	var two := PlayerModel.build(OUTFITS[2])
	var a: Array = t._meshes(one)
	var b: Array = t._meshes(two)
	var alike := a.size() == b.size()
	for i in mini(a.size(), b.size()):
		if (a[i] as MeshInstance3D).mesh != (b[i] as MeshInstance3D).mesh or (a[i] as MeshInstance3D).material_override != (b[i] as MeshInstance3D).material_override:
			alike = false
	t.check(alike, "two people dressed alike share every mesh and material (%d meshes)" % a.size())
	var gone: WeakRef = weakref((a[0] as MeshInstance3D).mesh)
	a.clear()
	b.clear()
	one.free()
	var held: bool = gone.get_ref() != null
	two.free()
	t.check(held and gone.get_ref() == null, "a shared mesh stays while someone uses it and goes with the last of them")


static func _surfaces(t) -> void:
	var skin := PlayerModel.roughness_of(PlayerModel.SKIN)
	var hide := PlayerModel.roughness_of(PlayerModel.LEATHER_LOOKS["deer_hide"])
	var fur := PlayerModel.roughness_of(PlayerModel.FUR_WOLF)
	var bone := PlayerModel.roughness_of(PlayerModel.BONE)
	var m := PlayerModel.body_material(PlayerModel.HIDE) as ShaderMaterial
	t.check(bone < skin and skin < hide and hide < fur and is_equal_approx(float(m.get_shader_parameter("rough")), hide)
		and is_equal_approx((PlayerModel.body_material(PlayerModel.BONE) as StandardMaterial3D).roughness, bone),
		"bone shines most, then skin, then leather; fur and fibre don't (%.2f %.2f %.2f %.2f)" % [bone, skin, hide, fur])


static func _eyes(t) -> void:
	var img := (load(PlayerFace.FACE) as Texture2D).get_image()
	var r := PlayerMesh.region("head")
	var eyes := 0
	var even := true
	for y in int(r[4]):
		for x in int(r[2]):
			var c := img.get_pixel(x, y)
			var d := img.get_pixel(int(r[2]) - 1 - x, y)
			eyes += 1 if c.r + c.g + c.b > 0.5 else 0
			even = even and (c.r + c.g + c.b > 0.5) == (d.r + d.g + d.b > 0.5)
	t.check(eyes > 20 and even and img.get_width() == 2 * (int(r[2]) + int(r[3])), "both eyes are drawn on the face, alike (%d texels)" % eyes)
	var body := PlayerModel.build({}, Callable(), "female", {"eyes": 1})
	var head := body.get_node("hips/torso/neck/" + PlayerFace.HEAD_NODE) as GeometryInstance3D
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
