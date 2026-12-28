extends RefCounted
## The card-tree trial (Block, 2026-12-28): an oak and a spruce built from
## TreeModels' skeletons, with painted leaf cluster cards in place of the leaf
## clumps and no dark cores, and the trial bark. A developer tool: nothing in
## the game loads it, and `tools/*` is left out of exports.

const HERE := "res://tools/trees/card_proto/"
## Card light from deep inside the crown to its outside (the audit's numbers).
const INNER := 0.65
const OUTER := 1.05
const BARK_M := 1.2   # metres of trunk one bark picture covers


static func _picture(name_of: String) -> ImageTexture:
	var img := Image.load_from_file(ProjectSettings.globalize_path(HERE + name_of))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## A whole tree: one mesh with a wood surface and a leaf surface.
static func build(species: String, height: float, radius: float, id: int) -> MeshInstance3D:
	var local := TreeModels.build({"species": species, "height": height, "radius": radius, "id": id})
	var rng := RandomNumberGenerator.new()
	rng.seed = id * 31 + 7
	var mesh := ArrayMesh.new()

	var wood := _surface()
	for part in local["trunks"]:
		_cylinder(wood, part[0], 0.9, 8)
	for part in local["branches"]:
		_cylinder(wood, part[0], 0.3, 5)
	_commit(mesh, wood)
	var bark := ShaderMaterial.new()
	bark.shader = load(HERE + "card_bark.gdshader")
	bark.set_shader_parameter("albedo_tex", _picture("bark_%s.png" % species))
	mesh.surface_set_material(0, bark)

	var leaves := _surface()
	var picture := "oak_cluster.png"
	if species == "spruce":
		picture = "spruce_bough.png"
		var spot := Vector3(0, height * 0.45, 0)
		var half := Vector3(height * 0.3, height * 0.55, height * 0.3)
		for part in local["sprays"]:
			_bough(leaves, part[0], spot, half, rng)
	else:
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		for part in local["clusters"]:
			lo = lo.min((part[0] as Transform3D).origin)
			hi = hi.max((part[0] as Transform3D).origin)
		var centre := (lo + hi) * 0.5
		var half := ((hi - lo) * 0.5).max(Vector3.ONE)
		for part in local["clusters"]:
			# Some clumps left out, so limbs show between the others.
			if rng.randf() < 0.18:
				continue
			_clump(leaves, part[0], centre, half, rng)
	_commit(mesh, leaves)
	var leaf := ShaderMaterial.new()
	leaf.shader = load(HERE + "card_leaf.gdshader")
	leaf.set_shader_parameter("albedo_tex", _picture(picture))
	mesh.surface_set_material(1, leaf)

	var out := MeshInstance3D.new()
	out.mesh = mesh
	return out


static func triangles(tree: MeshInstance3D) -> int:
	var n := 0
	for i in tree.mesh.get_surface_count():
		n += (tree.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return n


static func _surface() -> Dictionary:
	return {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(),
		"c": PackedColorArray(), "i": PackedInt32Array()}


static func _commit(mesh: ArrayMesh, s: Dictionary) -> void:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = s["v"]
	a[Mesh.ARRAY_NORMAL] = s["n"]
	a[Mesh.ARRAY_TEX_UV] = s["uv"]
	a[Mesh.ARRAY_COLOR] = s["c"]
	a[Mesh.ARRAY_INDEX] = s["i"]
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)


static func _point(s: Dictionary, p: Vector3, n: Vector3, uv: Vector2, c: Color) -> void:
	s["v"].append(p)
	s["n"].append(n)
	s["uv"].append(uv)
	s["c"].append(c)


## A limb segment: unit height along y, radius 1 at the foot and `top` at the top.
static func _cylinder(s: Dictionary, t: Transform3D, top: float, sides: int) -> void:
	var r := t.basis.x.length()
	var length := t.basis.y.length()
	var around := maxf(1.0, roundf(TAU * r / BARK_M))
	var from: int = s["v"].size()
	var y0 := (t * Vector3(0, -0.5, 0)).y
	var y1 := (t * Vector3(0, 0.5, 0)).y
	for k in sides + 1:
		var a := TAU * float(k) / float(sides)
		var ring := Vector3(cos(a), 0, sin(a))
		var n := (t.basis * ring).normalized()
		var u := around * float(k) / float(sides)
		_point(s, t * (ring + Vector3(0, -0.5, 0)), n, Vector2(u, y0 / BARK_M), Color.WHITE)
		_point(s, t * (ring * top + Vector3(0, 0.5, 0)), n, Vector2(u, (y0 + length * signf(y1 - y0)) / BARK_M), Color.WHITE)
	for k in sides:
		var b := from + k * 2
		s["i"].append_array(PackedInt32Array([b, b + 1, b + 2, b + 2, b + 1, b + 3]))


## The light's normal of a leaf at `p`: out from the crown's middle and up.
static func _dome(p: Vector3, centre: Vector3, half: Vector3) -> Vector3:
	return (((p - centre) / half) + Vector3(0, 0.55, 0)).normalized()


static func _shade(p: Vector3, centre: Vector3, half: Vector3, rng: RandomNumberGenerator) -> Color:
	var out := clampf(((p - centre) / half).length(), 0.0, 1.0)
	var v := lerpf(INNER, OUTER, out) * rng.randf_range(0.95, 1.05)
	return Color(v * 0.5, v * 0.5, v * 0.5)   # halved: a vertex colour stops at 1


static func _card(s: Dictionary, corners: Array, uvs: Array, centre: Vector3, half: Vector3, col: Color) -> void:
	var from: int = s["v"].size()
	for k in 4:
		_point(s, corners[k], _dome(corners[k], centre, half), uvs[k], col)
	s["i"].append_array(PackedInt32Array([from, from + 1, from + 2, from, from + 2, from + 3]))


## One leaf clump: cluster cards at many angles over its ball.
static func _clump(s: Dictionary, t: Transform3D, centre: Vector3, half: Vector3, rng: RandomNumberGenerator) -> void:
	var size := t.basis.x.length()
	var tall := t.basis.y.length()
	for k in 10:
		var dir := Vector3(rng.randfn(), rng.randfn() * 0.7 + 0.2, rng.randfn()).normalized()
		var at := t.origin + Vector3(dir.x * size, dir.y * tall, dir.z * size) * rng.randf_range(0.35, 0.8)
		# Facing mostly outward, turned a little at random.
		var face := (dir + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.45).normalized()
		var x := face.cross(Vector3.UP if absf(face.y) < 0.95 else Vector3.RIGHT).normalized()
		var y := x.cross(face)
		var roll := rng.randf() * TAU
		var e := size * rng.randf_range(0.65, 0.9)
		var rx := (x * cos(roll) + y * sin(roll)) * e
		var ry := (y * cos(roll) - x * sin(roll)) * e
		_card(s, [at - rx - ry, at + rx - ry, at + rx + ry, at - rx + ry],
			[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], centre, half, _shade(at, centre, half, rng))


## One spruce branch: two bough cards in a shallow V along it, drooping to the tip.
static func _bough(s: Dictionary, t: Transform3D, centre: Vector3, half: Vector3, rng: RandomNumberGenerator) -> void:
	var length := t.basis.x.length()
	var along := t.basis.x / length
	var side := along.cross(Vector3.UP).normalized()
	var up := side.cross(along).normalized()
	var spine := [t.origin, t.origin + along * length * 0.55 - Vector3(0, length * 0.03, 0),
		t.origin + along * length * 1.05 - Vector3(0, length * 0.16, 0)]
	var us := [0.0, 0.55, 1.0]
	var wide := length * 0.36
	var col := _shade(spine[1], centre, half, rng)
	for sign_of in [-1.0, 1.0]:
		var out: Vector3 = side * sign_of * cos(0.45) - up * sin(0.45)
		var v_edge := 0.0 if sign_of < 0.0 else 1.0
		for k in 2:
			_card(s, [spine[k], spine[k + 1], spine[k + 1] + out * wide, spine[k] + out * wide],
				[Vector2(us[k], 0.5), Vector2(us[k + 1], 0.5), Vector2(us[k + 1], v_edge), Vector2(us[k], v_edge)],
				centre, half, col)
