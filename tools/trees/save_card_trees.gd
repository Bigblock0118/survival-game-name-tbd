extends SceneTree
## Makes the card trees' shapes (Block, 2026-12-28; docs/design/card-trees.md):
## TreeModels' skeleton of each species with painted leaf cards in place of
## its leaf clumps and needle sprays, written as mesh files under
## assets/models/trees/card/ and listed in data/textures/card_trees.json (far
## views already listed there are kept; bake them again with
## `bake_voxel_trees.gd -- cards` after a change of shape or colour).
##
## Each shape has two meshes, the full one and a lighter one for further off
## and for shadows, each with the surfaces "trunk", "branch" and "leaf". A
## wood vertex's red is how much of the species' second bark it shows; a leaf
## vertex's colour is its card's light (halved), warmth and time to fall.
##
## Run: godot --headless --path . -s res://tools/trees/save_card_trees.gd
## then `godot --headless --path . --import`.

const OUT := "res://assets/models/trees/card/"
const LIST := "res://data/textures/card_trees.json"
const LOOKS := "res://data/card_trees.json"
const HEIGHT := {"alder": 16.0, "ash": 19.0, "beech": 18.0, "birch": 16.0, "crab_apple": 6.5, "elm": 17.0,
	"hornbeam": 12.0, "larch": 17.0, "linden": 17.0, "maple": 14.0, "oak": 15.0, "pine": 16.0, "spruce": 18.0,
	"wild_cherry": 12.5, "yew": 8.0}
## The tree ids the shapes are built with (the voxel trees' ones, so a species
## keeps the forms it had). A pine keeps its forest and its open-ground shape.
const IDS := [29, 2, 31]
const SHAPES := {"pine": [0, 2]}
const TWO := [0, 1]
## Card light from deep inside the crown to its outside.
const INNER := 0.62
const OUTER := 1.0
## Share of the leaf clumps left out, so limbs show between the others.
const GAPS := {"oak": 0.14, "yew": 0.0, "alder": 0.0, "birch": 0.05}
## The trunk is cut into rings this far apart up to CUT_M: the cut's outline
## and a sap tap's place are read from them.
const RING_M := 0.25
const CUT_M := 3.0
## The trunk flares out to its foot (ContactShade.foot_of) below this height.
const FLARE_M := 0.7

var _rng := RandomNumberGenerator.new()


func _initialize() -> void:
	GameData.ensure_loaded()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var looks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LOOKS))["species"]
	var old := {}
	if FileAccess.file_exists(LIST):
		old = JSON.parse_string(FileAccess.get_file_as_string(LIST))["models"]
	var models := {}
	var species: Array = HEIGHT.keys()
	species.sort()
	for sp: String in species:
		var keep: Array = SHAPES.get(sp, TWO)
		for n in keep.size():
			var h: float = HEIGHT[sp]
			var e := TreeLogic.make_tree(sp, Vector3.ZERO, h, h * 0.0125 + 0.12)
			e["id"] = IDS[keep[n]]
			var built := TreeModels.build(e)
			var name := "%s_%d" % [sp, n]
			var tris := []
			for lighter in [false, true]:
				var mesh := _mesh(sp, built, h, float(e["radius"]), looks[sp], lighter)
				var path := OUT + name + ("_mid.res" if lighter else ".res")
				var err := ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
				if err != OK:
					push_error("cannot save %s: %s" % [path, error_string(err)])
				var t := 0
				for s in mesh.get_surface_count():
					t += mesh.surface_get_array_index_len(s) / 3
				tris.append(t)
			print("%-14s %6d triangles, lighter %6d" % [name, tris[0], tris[1]])
			var entry := {"near": ["trees/card/%s.res" % name], "far": ["trees/card/%s_mid.res" % name],
				"girth": [snappedf(h * 0.3, 0.01), h], "trunk": [0.0, 0.0, snappedf(float(e["radius"]), 0.0001)]}
			var key := "tree.%s~c%d" % [sp, n]
			if old.has(key) and (old[key] as Dictionary).has("impostor"):
				entry["impostor"] = old[key]["impostor"]
			models[key] = entry
	write_list(models)
	quit()


static func write_list(models: Dictionary) -> void:
	var lines := PackedStringArray()
	for k in models:
		lines.append("\t\t%s: %s" % [JSON.stringify(k), JSON.stringify(models[k])])
	FileAccess.open(LIST, FileAccess.WRITE).store_string("{\n\t\"_about\": \"The card trees (Block, 2026-12-28; docs/design/card-trees.md), written by tools/trees/save_card_trees.gd and bake_voxel_trees.gd. A species with an entry here is drawn from it instead of its voxel trees; trunk is the trunk's middle (x, z) and radius.\",\n\t\"models\": {\n%s\n\t}\n}\n" % ",\n".join(lines))


func _mesh(species: String, local: Dictionary, height: float, radius: float, look: Dictionary, lighter: bool) -> ArrayMesh:
	_rng.seed = hash(species) + int(height * 31.0)
	var trunk := _surface()
	var branch := _surface()
	var second: Dictionary = look.get("second", {})
	var sides := [6, 3] if lighter else [10, 5]
	var foot_k := _foot_k(species, local, radius)
	for list: String in ["trunks", "branches"]:
		var top := 0.9 if list == "trunks" else 0.3
		for part in local[list]:
			var t: Transform3D = part[0]
			var a := t * Vector3(0, -0.5, 0)
			var b := t * Vector3(0, 0.5, 0)
			var r := t.basis.x.length()
			var stem := list == "trunks" and r >= radius * 0.2 \
				and maxf(Vector2(a.x, a.z).length(), Vector2(b.x, b.z).length()) < maxf(radius * 1.8, 0.45)
			if stem:
				var pieces := maxi(1, ceili(a.distance_to(b) / RING_M)) if a.y < CUT_M else 1
				for k in pieces:
					var f0 := float(k) / float(pieces)
					var f1 := float(k + 1) / float(pieces)
					var p0 := a.lerp(b, f0)
					var p1 := a.lerp(b, f1)
					_cylinder(trunk, p0, p1, r * lerpf(1.0, top, f0) * _flare(foot_k, p0.y),
						r * lerpf(1.0, top, f1) * _flare(foot_k, p1.y), sides[0], height, second)
				# Where the stem forks into thinner limbs, close its end, or
				# the sky shows through the ledge. With the limbs, since the
				# trunk's points give its thickness (TreeBark.profile).
				if not _goes_on(local, b, r * top):
					_cap(branch, a, b, r * top * _flare(foot_k, b.y), sides[0], height, second)
			elif not (lighter and r < 0.045):
				_cylinder(branch, a, b, r, r * top, sides[1], height, second)
	_roots(branch, radius * ContactShade.foot_of(species), height, second, sides[1])

	var leaves := _surface()
	if species == "spruce":
		var mid := Vector3(0, height * 0.45, 0)
		var half := Vector3(height * 0.3, height * 0.55, height * 0.3)
		for part in local["sprays"]:
			_bough(leaves, part[0], mid, half, lighter)
			if not lighter:
				# The limb inside the bough.
				var t: Transform3D = part[0]
				_cylinder(branch, t.origin, t.origin + t.basis.x * 0.6 - Vector3(0, t.basis.x.length() * 0.035, 0),
					0.045, 0.015, 3, height, second)
		_top(leaves, height, mid, half)
	else:
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		for part in local["clusters"]:
			lo = lo.min((part[0] as Transform3D).origin)
			hi = hi.max((part[0] as Transform3D).origin)
		var centre := (lo + hi) * 0.5
		var half := ((hi - lo) * 0.5).max(Vector3.ONE)
		var gaps := float(GAPS.get(species, 0.1))
		for part in local["clusters"]:
			if _rng.randf() < gaps:
				continue
			_clump(leaves, part[0], centre, half, lighter)
		# Every limb's end carries a sprig, so no bare stick pokes out.
		for part in local["branches"]:
			var tip := (part[0] as Transform3D) * Vector3(0, 0.5, 0)
			if tip.y > lo.y - 0.5 and not (lighter and _rng.randf() < 0.6):
				_sprig(leaves, tip, 0.45, centre, half, lighter)

	var mesh := ArrayMesh.new()
	for pair in [["trunk", trunk], ["branch", branch], ["leaf", leaves]]:
		var s: Dictionary = pair[1]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = s["v"]
		a[Mesh.ARRAY_NORMAL] = s["n"]
		a[Mesh.ARRAY_TEX_UV] = s["uv"]
		a[Mesh.ARRAY_COLOR] = s["c"]
		a[Mesh.ARRAY_INDEX] = s["i"]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		mesh.surface_set_name(mesh.get_surface_count() - 1, pair[0])
	return mesh


## How much the lowest ring of the stem widens to be the species' foot.
static func _foot_k(species: String, local: Dictionary, radius: float) -> float:
	var low := INF
	var at_foot := radius
	for part in local["trunks"]:
		var t: Transform3D = part[0]
		var a := t * Vector3(0, -0.5, 0)
		if a.y < low and Vector2(a.x, a.z).length() < maxf(radius * 1.8, 0.45):
			low = a.y
			at_foot = t.basis.x.length()
	return maxf(0.75, ContactShade.foot_of(species) * radius / at_foot)


static func _flare(foot_k: float, y: float) -> float:
	var up := 1.0 - smoothstep(0.0, FLARE_M, y)
	return 1.0 + (foot_k - 1.0) * up * up


static func _surface() -> Dictionary:
	return {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(),
		"c": PackedColorArray(), "i": PackedInt32Array()}


static func _point(s: Dictionary, p: Vector3, n: Vector3, uv: Vector2, c: Color) -> void:
	s["v"].append(p)
	s["n"].append(n)
	s["uv"].append(uv)
	s["c"].append(c)


## How much of the second bark shows at height share `f`.
static func _second(second: Dictionary, f: float) -> Color:
	if second.is_empty():
		return Color(0, 0, 0)
	var w := smoothstep(float(second["from"]), float(second["to"]), f)
	return Color(1.0 - w if bool(second.get("below", false)) else w, 0, 0)


## A limb segment from `a` to `b`, `r0` thick at `a` and `r1` at `b`, one bark
## picture to each metre round it and along it.
static func _cylinder(s: Dictionary, a: Vector3, b: Vector3, r0: float, r1: float, sides: int, height: float, second: Dictionary) -> void:
	var along := b - a
	var length := along.length()
	if length < 0.01:
		return
	var y := along / length
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	var around := maxf(1.0, roundf(TAU * r0))
	var from: int = s["v"].size()
	for k in sides + 1:
		var ang := TAU * float(k) / float(sides)
		var out := x * cos(ang) + z * sin(ang)
		var u := around * float(k) / float(sides)
		_point(s, a + out * r0, out, Vector2(u, -a.y), _second(second, a.y / height))
		_point(s, b + out * r1, out, Vector2(u, -a.y - length), _second(second, b.y / height))
	for k in sides:
		var i := from + k * 2
		s["i"].append_array(PackedInt32Array([i, i + 1, i + 2, i + 2, i + 1, i + 3]))


## Whether some segment carries on upward from `b` about as thick as `r`.
static func _goes_on(local: Dictionary, b: Vector3, r: float) -> bool:
	for list: String in ["trunks", "branches"]:
		for part in local[list]:
			var t: Transform3D = part[0]
			var a := t * Vector3(0, -0.5, 0)
			var end := t * Vector3(0, 0.5, 0)
			var y := b.y + 0.02
			if a.y > y or end.y <= y:
				continue
			var k := (y - a.y) / (end.y - a.y)
			var at := a.lerp(end, k)
			var thick := t.basis.x.length() * lerpf(1.0, 0.9 if list == "trunks" else 0.3, k)
			if Vector2(at.x - b.x, at.z - b.z).length() < 0.15 and thick >= r * 0.97:
				return true
	return false


## A blunt point over the end at `b` of a segment from `a`, `r` thick there,
## with `_cylinder`'s own ring.
static func _cap(s: Dictionary, a: Vector3, b: Vector3, r: float, sides: int, height: float, second: Dictionary) -> void:
	var along := b - a
	if along.length() < 0.01:
		return
	var y := along.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	var around := maxf(1.0, roundf(TAU * r))
	var from: int = s["v"].size()
	for k in sides + 1:
		var ang := TAU * float(k) / float(sides)
		var out := x * cos(ang) + z * sin(ang)
		var u := around * float(k) / float(sides)
		# Lit like the sides, so the point doesn't show as a bright tip.
		_point(s, b + out * r, out, Vector2(u, -b.y), _second(second, b.y / height))
		_point(s, b + y * r * 0.8, out, Vector2(u, -b.y - r), _second(second, b.y / height))
	for k in sides:
		var i := from + k * 2
		s["i"].append_array(PackedInt32Array([i, i + 1, i + 2]))


## Short buttresses running into the ground round a foot of radius `foot`.
func _roots(s: Dictionary, foot: float, height: float, second: Dictionary, sides: int) -> void:
	for k in 5:
		var a := TAU * float(k) / 5.0 + _rng.randf_range(-0.4, 0.4)
		var out := Vector3(cos(a), 0, sin(a))
		var from := out * foot * 0.3 + Vector3(0, foot * 1.1, 0)
		var to := out * foot * _rng.randf_range(1.1, 1.45) + Vector3(0, -0.04, 0)
		_cylinder(s, to, from, foot * 0.12, foot * 0.3, sides, height, second)


## The light's normal of a leaf at `p`: out from the crown's middle and up, so
## the crown is lit as one rounded mass.
static func _dome(p: Vector3, centre: Vector3, half: Vector3) -> Vector3:
	return (((p - centre) / half) + Vector3(0, 0.55, 0)).normalized()


## A card's colour: light (halved: a vertex colour stops at 1), warmth, and
## when it falls (mostly its clump's time, so leaves go in bunches).
func _shade(p: Vector3, centre: Vector3, half: Vector3, clump: float) -> Color:
	var out := clampf(((p - centre) / half).length(), 0.0, 1.0)
	var v := lerpf(INNER, OUTER, out) * _rng.randf_range(0.95, 1.05)
	var fall := clampf((0.6 * clump + 0.4 * _rng.randf() - 0.5) * 1.25 + 0.5, 0.0, 1.0)
	return Color(v * 0.5, _rng.randf(), fall)


static func _card(s: Dictionary, corners: Array, uvs: Array, centre: Vector3, half: Vector3, col: Color) -> void:
	var from: int = s["v"].size()
	for k in 4:
		_point(s, corners[k], _dome(corners[k], centre, half), uvs[k], col)
	s["i"].append_array(PackedInt32Array([from, from + 1, from + 2, from, from + 2, from + 3]))


## A square card of half-side `e` at `at`, facing `face`, turned by `roll`.
func _square(s: Dictionary, at: Vector3, face: Vector3, e: float, roll: float, centre: Vector3, half: Vector3, col: Color) -> void:
	var x := face.cross(Vector3.UP if absf(face.y) < 0.95 else Vector3.RIGHT).normalized()
	var y := x.cross(face)
	var rx := (x * cos(roll) + y * sin(roll)) * e
	var ry := (y * cos(roll) - x * sin(roll)) * e
	_card(s, [at - rx - ry, at + rx - ry, at + rx + ry, at - rx + ry],
		[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], centre, half, col)


## One leaf clump: cards at many angles over its ball, more of them the
## bigger it is, so a card stays near the blocks' pixel size.
func _clump(s: Dictionary, t: Transform3D, centre: Vector3, half: Vector3, lighter: bool) -> void:
	var size := t.basis.x.length()
	var tall := t.basis.y.length()
	var count := clampi(roundi(10.0 * pow(size / 0.85, 1.5)), 7, 24)
	if lighter:
		count = maxi(3, roundi(count * 0.4))
	var clump := _rng.randf()
	for k in count:
		var dir := Vector3(_rng.randfn(), _rng.randfn() * 0.7 + 0.2, _rng.randfn()).normalized()
		var at := t.origin + Vector3(dir.x * size, dir.y * tall, dir.z * size) * _rng.randf_range(0.35, 0.8)
		# Facing mostly outward, turned a little at random.
		var face := (dir + Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * 0.45).normalized()
		var e := minf(size * _rng.randf_range(0.65, 0.9), 0.95)
		if lighter:
			e = minf(size * _rng.randf_range(0.9, 1.15), 1.45)
		_square(s, at, face, e, _rng.randf() * TAU, centre, half, _shade(at, centre, half, clump))


## One small bunch at a limb's end.
func _sprig(s: Dictionary, at: Vector3, e: float, centre: Vector3, half: Vector3, lighter: bool) -> void:
	var clump := _rng.randf()
	for k in 1 if lighter else 2:
		var face := Vector3(_rng.randfn(), _rng.randfn() * 0.5, _rng.randfn()).normalized()
		_square(s, at, face, e, _rng.randf() * TAU, centre, half, _shade(at, centre, half, clump))


## The spruce's leader: narrow cards crossed at the tip.
func _top(s: Dictionary, height: float, centre: Vector3, half: Vector3) -> void:
	for k in 3:
		var a := PI * float(k) / 3.0
		var x := Vector3(cos(a), 0, sin(a)) * height * 0.05
		var lo := Vector3(0, height * 0.86, 0)
		var hi := Vector3(0, height * 1.02, 0)
		# The bough picture stood on end: its length runs up the leader.
		_card(s, [lo - x, hi - x * 0.15, hi + x * 0.15, lo + x],
			[Vector2(0.1, 0), Vector2(1, 0.35), Vector2(1, 0.65), Vector2(0.1, 1)], centre, half,
			_shade(lo, centre, half, 0.5))


## One spruce branch: two bough cards in a shallow V along it, drooping to the
## tip, and a hanging one under it (the lighter shape: just the V, unbent).
func _bough(s: Dictionary, t: Transform3D, centre: Vector3, half: Vector3, lighter: bool) -> void:
	var length := t.basis.x.length()
	var along := t.basis.x / length
	var side := along.cross(Vector3.UP).normalized()
	var up := side.cross(along).normalized()
	var spine := [t.origin, t.origin + along * length * 0.55 - Vector3(0, length * 0.03, 0),
		t.origin + along * length * 1.05 - Vector3(0, length * 0.16, 0)]
	var us := [0.0, 0.55, 1.0]
	if lighter:
		spine = [spine[0], spine[2]]
		us = [0.0, 1.0]
	var wide := length * 0.36
	var clump := _rng.randf()
	var col := _shade(t.origin + along * length * 0.55, centre, half, clump)
	if not lighter:
		var hang := Vector3(0, length * 0.17, 0)
		var from: Vector3 = (spine[0] as Vector3).lerp(spine[1], 0.3)
		_card(s, [from, spine[2], spine[2] - hang * 0.6, from - hang],
			[Vector2(0.15, 0.5), Vector2(1, 0.5), Vector2(1, 1), Vector2(0.15, 1)], centre, half, col)
	for sign_of in [-1.0, 1.0]:
		var out: Vector3 = side * sign_of * cos(0.45) - up * sin(0.45)
		var v_edge := 0.0 if sign_of < 0.0 else 1.0
		for k in spine.size() - 1:
			_card(s, [spine[k], spine[k + 1], spine[k + 1] + out * wide, spine[k] + out * wide],
				[Vector2(us[k], 0.5), Vector2(us[k + 1], 0.5), Vector2(us[k + 1], v_edge), Vector2(us[k], v_edge)],
				centre, half, col)
