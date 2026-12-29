extends RefCounted
## Smoke checks for the player model's restyle from Block's 2026-12-18
## reference sheets (PlayerModel). Kept in their own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test.


static func run(t) -> void:
	print("-- player look: texels, shaggy fur, layered clothes")
	var clean := PlayerModel.FUR_HARE.duplicate()
	var painted := PlayerModel.painted_look(clean, "red")
	t.check(painted[2] != clean[2] and clean == PlayerModel.FUR_HARE, "paint colours the hide without changing the shared look")
	var handle := Node3D.new()
	var part := PlayerModel.box(handle, Vector3.ZERO, Vector3.ONE, StandardMaterial3D.new())
	var original := part.get_active_material(0) as StandardMaterial3D
	PlayerModel.paint_held(handle, "red")
	t.check(part.get_active_material(0) != original and original.albedo_color == Color.WHITE, "a painted tool has its own material")
	handle.free()
	var hide_model := HeldModels.painted_fallback("hare_rawhide")
	PlayerModel.paint_held(hide_model, "red")
	t.check(hide_model.get_child_count() > 0, "a painted hide has a held model")
	hide_model.free()
	var missing := []
	for k in ["surface.player_skin", "surface.player_hair", "surface.player_fibre", "surface.player_hide", "surface.player_fur", "surface.player_cord"]:
		if BlockTextures.entity_layer(k) < 0:
			missing.append(k)
	t.check(missing.is_empty(), "the body's crisp texture layers are in the array (missing %s)" % str(missing))
	var m := PlayerModel.body_material(PlayerModel.SKIN) as ShaderMaterial
	t.check(m != null and m.shader.resource_path == PlayerModel.PLAYER_SHADER and is_equal_approx(float(m.get_shader_parameter("tiles")), 1.0),
		"the body is drawn with the player shader, one repeat per metre")
	t.check(PlayerModel.material(PlayerModel.SKIN) is ShaderMaterial and (PlayerModel.material(PlayerModel.SKIN) as ShaderMaterial).shader.resource_path == PlayerModel.PLAYER_SHADER,
		"first-person hands in skin get the same crisp look")
	t.check((PlayerModel.material(HeldModels.CORD) as ShaderMaterial).shader.resource_path == EntityViews.SURFACE_SHADER,
		"held tools keep the smooth surface shader")
	var worn := {"jacket": "fur_cloak", "shoes": "foot_wraps", "gloves": "fur_mitts", "hat": "fur_hat", "belt": "cord_belt", "shirt": "leather_tunic"}
	var body := PlayerModel.build(worn)
	var fur := PeopleRig.worn_layer(body, "cloak_fur")
	t.check(fur != null and fur.mesh.get_faces().size() > 36 * 60, "the fur cloak is a shaggy mantle of tufts in one mesh (%d faces)" % (fur.mesh.get_faces().size() / 3 if fur != null else 0))
	t.check("bone" in (PeopleRig.layer("male", "cloak_fur")["slots"] as Array), "the fur cloak closes with a bone toggle (Block)")
	t.check(PeopleRig.worn_layer(body, "mitts") != null and "fur" in (PeopleRig.layer("male", "wraps_fur")["slots"] as Array) and PeopleRig.worn_layer(body, "wraps_fur") != null,
		"the mitts and the foot wraps' fur cuffs show")
	t.check(body.has_node("hips/belt/knot") and PeopleRig.worn_layer(body, "tunic_leather") != null and PeopleRig.worn_layer(body, "hat_fur") != null,
		"the knotted cord belt, leather tunic and fur hat show")
	# One material per look in a model, however many boxes use it.
	var seen := {}
	var meshes := 0
	var stack: Array = [body]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			meshes += maxi(1, mi.get_surface_override_material_count())
			for i in mi.get_surface_override_material_count():
				seen[mi.get_active_material(i).get_instance_id()] = true
	t.check(seen.size() < 20 and meshes < 60, "a dressed body shares its materials (%d materials, %d draws)" % [seen.size(), meshes])
	body.free()
	_check_head_faces(t)


## No two faces on the head (skin, eyes, hair, the fur hat) lie in one plane,
## facing the same way, and overlap: the depth test can't pick one, and they
## flicker (z-fighting; Block saw the hair's cap through the brow, 2026-12-23).
static func _check_head_faces(t) -> void:
	# Every hair style and beard (character customization), each body, with
	# and without the fur hat.
	var cases: Array = []
	for bd in PlayerModel.BODIES:
		for st in PlayerLook.STYLES:
			for be in PlayerLook.BEARDS:
				for worn: Dictionary in [{}, {"hat": "fur_hat"}]:
					cases.append([bd, worn, {"style": st, "beard": be}])
	# Face shapes (question 3202): every jaw with every beard, every brow with
	# every nose, every class's paint on a broad nose and long chin.
	for bd in PlayerModel.BODIES:
		for jw in PlayerLook.JAWS:
			for be in PlayerLook.BEARDS:
				cases.append([bd, {}, {"style": "short", "beard": be, "jaw": jw, "nose": "hooked", "brow": "heavy"}])
		for br in PlayerLook.BROWS:
			for no in PlayerLook.NOSES:
				cases.append([bd, {}, {"style": "shaggy", "beard": "stubble", "jaw": "square", "nose": no, "brow": br}])
		for cl in Classes.ids():
			cases.append([bd, {}, {"style": "short", "beard": "none", "jaw": "long", "nose": "broad", "brow": "arched", "class": cl}])
	# Each class's face paint (Classes) with every beard, no hat.
	for bd in PlayerModel.BODIES:
		for cl in Classes.ids():
			for be in PlayerLook.BEARDS:
				cases.append([bd, {}, {"style": "short", "beard": be, "class": cl}])
	var flat := {}   # mesh -> its faces square to an axis
	for c: Array in cases:
		var body := PlayerModel.build(c[1], Callable(), str(c[0]), c[2])
		var tris: Array = []   # [name, axis, sign, plane, a, b, c (2D)]
		# Everything on the head turns with the neck alone, so where the layers
		# lie to each other as modelled is where they lie in every pose.
		for part: String in [PlayerFace.HEAD_NODE, "nose", "brow", "hair", "beard", "hat_fur"]:
			var mi := PeopleRig.worn_layer(body, part)
			if mi == null:
				continue
			if not flat.has(mi.mesh):
				flat[mi.mesh] = _flat_faces(part, mi.mesh)
			tris.append_array(flat[mi.mesh])
		var bad := {}
		for i in tris.size():
			for j in range(i + 1, tris.size()):
				var a: Array = tris[i]
				var b: Array = tris[j]
				if a[1] != b[1] or a[2] != b[2] or absf(float(a[3]) - float(b[3])) > 0.0005:
					continue
				if _tri_in_tri(a, b) or _tri_in_tri(b, a):
					bad["%s/%s" % [a[0], b[0]]] = true
		t.check(bad.is_empty(), "no two faces of the %s head%s share a plane and flicker (%s)"
			% [c[0], (" under the fur hat" if not (c[1] as Dictionary).is_empty() else "") + " (%s, %s)" % [c[2]["style"], c[2]["beard"]], str(bad.keys())])
		body.free()


static func _flat_faces(name: String, mesh: Mesh) -> Array:
	var out: Array = []
	var f := mesh.get_faces()
	for i in range(0, f.size(), 3):
		var v0: Vector3 = f[i]
		var v1: Vector3 = f[i + 1]
		var v2: Vector3 = f[i + 2]
		var nrm := (v1 - v0).cross(v2 - v0)
		var ax := nrm.abs().max_axis_index()
		if nrm.length() < 1e-9 or absf(nrm[ax]) < nrm.length() * 0.999:
			continue
		var u := (ax + 1) % 3
		var w := (ax + 2) % 3
		out.append([name, ax, signf(nrm[ax]), v0[ax], Vector2(v0[u], v0[w]), Vector2(v1[u], v1[w]), Vector2(v2[u], v2[w])])
	return out


## Whether a point inside triangle a lies inside triangle b (both 2D): two
## triangles of one quad only meet along their diagonal, so never count.
static func _tri_in_tri(a: Array, b: Array) -> bool:
	const N := 12
	for i in range(1, N):
		for j in range(1, N - i):
			var k := N - i - j
			var p: Vector2 = (a[4] * i + a[5] * j + a[6] * k) / float(N)
			if _inside(p, b[4], b[5], b[6]):
				return true
	return false


static func _inside(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> bool:
	var d1 := (b - a).cross(p - a)
	var d2 := (c - b).cross(p - b)
	var d3 := (a - c).cross(p - c)
	const E := 1e-7
	return (d1 > E and d2 > E and d3 > E) or (d1 < -E and d2 < -E and d3 < -E)
