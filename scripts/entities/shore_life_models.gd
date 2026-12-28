class_name ShoreLifeModels
extends RefCounted
## The small life of the beaches and tide pools (asked for by Kyle,
## 2026-12-28: "small fish to the beaches minnows and stuff like that",
## "hermit crabs in the tide pools"): the lesser sand eel, three-spined
## stickleback, sand goby and common hermit crab, built from voxels of 2 to
## 3 mm (VoxelShapes) so such small animals still have a natural shape.
## `AnimalModels.build` calls `fill` for them.
##
## They live in shoals, so each is cheap to draw: a fish is two shared
## meshes (its front, and its tail part that beats), a hermit crab eight,
## all with one material a mesh, and none casts a shadow. Being a few
## centimetres long they aren't drawn at all past AnimalFar.FAR_M: their
## parts carry no material of their own, so the joined far mesh is empty.
## Look only.

const SPECIES := ["sand_eel", "stickleback", "sand_goby", "hermit_crab"]

const FINE := 0.002
## Where a fish's body splits into the still front and the beating tail, as
## a share of its length from the nose.
const TAIL_FROM := 0.58

const EYE := Color8(18, 18, 20)
const EYE_RING := Color8(206, 204, 186)
## Hermit crab colours: legs and claws, their pale joints, tips, feelers.
const CRAB := [Color8(170, 92, 56), Color8(156, 80, 48), Color8(186, 106, 66)]
const CRAB_PALE := [Color8(218, 172, 132), Color8(206, 158, 118)]
const CRAB_TIP := Color8(92, 48, 34)
const FEELER := Color8(190, 72, 46)
## The empty shells hermits live in: the edible periwinkle (dark, ridged),
## the dog whelk (cream, banded brown) and a young common whelk (sandy).
## r: the widest whorl's radius, turns: whorls, rise: how far the spire
## climbs, cols: [shell, bands or the seam between whorls, lip].
const SHELLS := [
	{"r": 0.0125, "turns": 2.6, "rise": 0.024, "cols": [[Color8(84, 78, 72), Color8(98, 90, 80), Color8(74, 68, 64)], Color8(52, 48, 46), Color8(196, 182, 160)]},
	{"r": 0.0125, "turns": 3.0, "rise": 0.032, "cols": [[Color8(214, 202, 176), Color8(224, 214, 192), Color8(202, 188, 160)], Color8(132, 92, 60), Color8(236, 226, 206)]},
	{"r": 0.014, "turns": 3.4, "rise": 0.04, "cols": [[Color8(188, 166, 128), Color8(200, 178, 142), Color8(174, 152, 116)], Color8(138, 114, 82), Color8(232, 214, 190)]},
]


static func has(species: String) -> bool:
	return species in SPECIES


## Adds the parts of `species` to body b and sets the rig (null for a
## carcass) up to move them. id picks a hermit crab's shell.
static func fill(b: Node3D, species: String, id: int, rig: AnimalRig) -> void:
	if species == "hermit_crab":
		_hermit(b, posmod(id, SHELLS.size()), rig)
		return
	var length := float(LENGTHS[species])
	_part(b, "shore." + species + ".front", _fish.bind(species, false))
	var tail := AnimalModels._pivot(b, Vector3(0, 0, _z(TAIL_FROM, length)), "Tail")
	_part(tail, "shore." + species + ".tail", _fish.bind(species, true))
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


static func _part(parent: Node3D, key: String, builder: Callable) -> MeshInstance3D:
	var mi := VoxelShapes.cached_node(key, builder)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


# --- the fish ------------------------------------------------------------

## Nose to tail tip, metres.
const LENGTHS := {"sand_eel": 0.17, "stickleback": 0.066, "sand_goby": 0.078}
## The body's outline: [share of the length from the nose, up, down, half
## width], metres from the middle line; between two rows it runs straight.
const OUTLINE := {
	"sand_eel": [[0.0, 0.0005, 0.0025, 0.001], [0.05, 0.003, 0.004, 0.0022], [0.14, 0.006, 0.006, 0.0038], [0.3, 0.0075, 0.007, 0.0048],
		[0.6, 0.007, 0.0065, 0.0042], [0.8, 0.005, 0.0045, 0.0028], [0.92, 0.0022, 0.0022, 0.0012]],
	"stickleback": [[0.0, 0.001, 0.002, 0.0012], [0.1, 0.0045, 0.004, 0.003], [0.24, 0.0075, 0.0065, 0.0042], [0.42, 0.0085, 0.008, 0.0045],
		[0.6, 0.0065, 0.0065, 0.0034], [0.74, 0.0032, 0.0032, 0.0018], [0.86, 0.0016, 0.0016, 0.0012]],
	"sand_goby": [[0.0, 0.001, 0.003, 0.0028], [0.08, 0.0045, 0.004, 0.0048], [0.2, 0.0065, 0.0045, 0.0062], [0.34, 0.006, 0.0045, 0.0052],
		[0.6, 0.0045, 0.0035, 0.0036], [0.84, 0.0028, 0.0024, 0.0018]],
}


## z of the point t of the way from the nose (t 0) to the tail tip (t 1).
static func _z(t: float, length: float) -> float:
	return length * (0.5 - t)


static func _at(rows: Array, t: float) -> Vector3:
	for i in range(1, rows.size()):
		var hi: Array = rows[i]
		if t <= float(hi[0]):
			var lo: Array = rows[i - 1]
			var f := (t - float(lo[0])) / (float(hi[0]) - float(lo[0]))
			return Vector3(lerpf(lo[1], hi[1], f), lerpf(lo[2], hi[2], f), lerpf(lo[3], hi[3], f))
	return Vector3.ZERO


static func _h(k: Vector3i) -> int:
	return absi((k.x * 73856093) ^ (k.y * 19349663) ^ (k.z * 83492791)) % 97


## The front or the tail part of a fish; the tail's mesh has its origin at
## the joint.
static func _fish(species: String, tail: bool) -> Mesh:
	var length := float(LENGTHS[species])
	var g := VoxelShapes.new(FINE)
	var rows: Array = OUTLINE[species]
	var nz := ceili(length * 0.5 / g.v)
	for zi in range(-nz, nz):
		var t := 0.5 - (zi + 0.5) * g.v / length
		var o := _at(rows, t)
		if o == Vector3.ZERO:
			continue
		for y in range(-8, 9):
			for x in range(-5, 5):
				var p := g.centre(Vector3i(x, y, zi))
				var ry := maxf(o.x if p.y > 0.0 else o.y, g.v * 0.75)
				var rx := maxf(o.z, g.v * 0.75)
				if (p.x * p.x) / (rx * rx) + (p.y * p.y) / (ry * ry) <= 1.0:
					var k := Vector3i(x, y, zi)
					g.put(k, _skin(species, k, p.y / ry, t))
	match species:
		"sand_eel":
			_sand_eel_fins(g, length)
		"stickleback":
			_stickleback_fins(g, length)
		"sand_goby":
			_goby_fins(g, length)
	var cut := roundi(_z(TAIL_FROM, length) / g.v)
	var kept := {}
	for k: Vector3i in g.cells:
		if (k.z < cut) == tail:
			kept[k - Vector3i(0, 0, cut) if tail else k] = g.cells[k]
	g.cells = kept
	return g.mesh()


## A body cell's colour: u runs from the belly (-1) to the back (1), t from
## the nose to the tail.
static func _skin(species: String, k: Vector3i, u: float, t: float) -> Color:
	var h := _h(k)
	match species:
		"sand_eel":   # yellow-green back with a blue tint, bright silver below
			if u > 0.45:
				return Color8(86, 112, 78) if h < 60 else Color8(78, 108, 104)
			if u > 0.15:
				return Color8(124, 160, 158)
			return Color8(222, 228, 230) if h < 70 else Color8(204, 212, 218)
		"stickleback":   # olive back, silver plates down the side, pale belly
			if u > 0.45:
				return Color8(74, 86, 58) if h < 55 else Color8(60, 72, 54)
			if u > -0.55:
				if posmod(k.z, 3) == 0 and t > 0.24:
					return Color8(120, 134, 126)   # the edges of its plates
				return Color8(180, 190, 180) if u > 0.0 else Color8(206, 212, 204)
			return Color8(230, 230, 218)
		"sand_goby":   # sand-coloured, netted and saddled darker
			if u < -0.35:
				return Color8(234, 226, 206)
			var saddle := posmod(k.z + 40, 7) < 2
			if u > 0.25 and saddle:
				return Color8(136, 112, 80)
			if u <= 0.25 and saddle and h < 60:
				return Color8(112, 90, 64)   # blotches along its side
			return [Color8(196, 176, 136), Color8(184, 162, 122), Color8(206, 188, 150)][h % 3]
	return Color.MAGENTA


## Cells one thick on the middle line, from share t0 to t1 of the length,
## rising (up 1) or hanging (up -1) from the body's edge, h0 to h1 tall.
static func _fin(g: VoxelShapes, species: String, length: float, t0: float, t1: float, h0: float, h1: float, up: int, col: Variant) -> void:
	var z1 := floori(_z(t0, length) / g.v)
	var z0 := floori(_z(t1, length) / g.v)
	for zi in range(z0, z1 + 1):
		var t := 0.5 - (zi + 0.5) * g.v / length
		var o := _at(OUTLINE[species], t)
		var from := o.x if up > 0 else o.y
		var f := inverse_lerp(float(z1), float(z0), float(zi)) if z1 != z0 else 0.0
		var n := maxi(1, roundi(lerpf(h0, h1, f) / g.v))
		var y0 := floori(from / g.v) if up > 0 else -floori(from / g.v) - 1
		for i in n:
			var k := Vector3i(0, y0 + i * up, zi)
			if not g.cells.has(k):
				g.put(k, col)


## A tail fin from share t0 to the tip: spread wide at the end, forked by
## `fork` cells.
static func _tail_fin(g: VoxelShapes, length: float, t0: float, half0: float, half1: float, fork: int, col: Variant) -> void:
	var z1 := floori(_z(t0, length) / g.v)
	var z0 := floori(_z(1.0, length) / g.v)
	for zi in range(z0, z1 + 1):
		var f := inverse_lerp(float(z1), float(z0), float(zi))
		var half := maxi(1, roundi(lerpf(half0, half1, f) / g.v))
		var gap := maxi(0, fork - (zi - z0))
		for y in range(-half, half):
			var from_mid := y if y >= 0 else -y - 1
			if from_mid >= gap:
				g.put(Vector3i(0, y, zi), col)


static func _eyes(g: VoxelShapes, z: int, y: int, half: int, big: bool) -> void:
	for x: int in [-half - 1, half]:
		if big:
			for d: Vector2i in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
				g.put(Vector3i(x, y + d.x, z + d.y), EYE_RING)
		g.put(Vector3i(x, y, z), EYE)


## Sand eel: a long low fin right down its back, a shorter one behind the
## vent, a small forked tail, the lower jaw longer than the upper.
static func _sand_eel_fins(g: VoxelShapes, length: float) -> void:
	var fin := [Color8(176, 178, 146), Color8(160, 164, 134)]
	_fin(g, "sand_eel", length, 0.24, 0.9, 0.002, 0.002, 1, fin)
	_fin(g, "sand_eel", length, 0.62, 0.9, 0.002, 0.002, -1, fin)
	_tail_fin(g, length, 0.91, 0.002, 0.007, 4, fin)
	_eyes(g, floori(_z(0.085, length) / g.v), 1, 1, false)
	g.put(Vector3i(0, -1, floori(_z(0.0, length) / g.v)), Color8(150, 160, 158))
	g.put(Vector3i(-1, -1, floori(_z(0.0, length) / g.v)), Color8(150, 160, 158))


## Stickleback: three free spines before the soft back fin, two spines under
## the belly, a big eye and a fan of a tail on a thin stalk.
static func _stickleback_fins(g: VoxelShapes, length: float) -> void:
	var fin := [Color8(186, 188, 160), Color8(172, 176, 148)]
	var spine := Color8(214, 212, 190)
	for s: Vector2 in [Vector2(0.3, 3.0), Vector2(0.4, 3.0), Vector2(0.52, 1.0)]:
		var top := floori(_at(OUTLINE["stickleback"], s.x).x / g.v)
		var z := floori(_z(s.x, length) / g.v)
		for i in int(s.y):
			g.put(Vector3i(0, top + i, z - i / 2), spine)
	for x: int in [-2, 1]:
		var z := floori(_z(0.42, length) / g.v)
		g.put(Vector3i(x, -5, z), spine)
		g.put(Vector3i(x, -6, z - 1), spine)
	_fin(g, "stickleback", length, 0.57, 0.8, 0.007, 0.002, 1, fin)
	_fin(g, "stickleback", length, 0.62, 0.8, 0.005, 0.002, -1, fin)
	_tail_fin(g, length, 0.87, 0.003, 0.009, 0, fin)
	for x: int in [-1, 1]:   # the clear fans it rows itself along with
		var z := floori(_z(0.32, length) / g.v)
		for i in 3:
			for j in 2:
				g.put(Vector3i((2 + i / 2) if x > 0 else (-3 - i / 2), -1 - j, z - i), fin)
	_eyes(g, floori(_z(0.13, length) / g.v), 1, 2, true)


## Sand goby: eyes close together on top of a broad head, two separate back
## fins, wide side fins it props itself on, a rounded tail.
static func _goby_fins(g: VoxelShapes, length: float) -> void:
	var fin := [Color8(206, 190, 154), Color8(206, 190, 154), Color8(160, 136, 98)]
	_fin(g, "sand_goby", length, 0.32, 0.44, 0.008, 0.004, 1, fin)
	g.put(Vector3i(0, 5, floori(_z(0.42, length) / g.v)), Color8(44, 60, 104))   # the male's blue spot
	_fin(g, "sand_goby", length, 0.52, 0.76, 0.007, 0.004, 1, fin)
	_fin(g, "sand_goby", length, 0.56, 0.76, 0.004, 0.002, -1, fin)
	_tail_fin(g, length, 0.84, 0.004, 0.007, 0, fin)
	var z0 := floori(_z(0.27, length) / g.v)
	for x: int in [-1, 1]:
		for i in 4:
			for j in range(0, 4 - absi(i - 1)):
				var out := 3 + j
				g.put(Vector3i(out if x > 0 else -out - 1, -1 - j / 3, z0 - i), fin)
	var ze := floori(_z(0.1, length) / g.v)
	for x: int in [-2, 1]:
		g.put(Vector3i(x, 2, ze), EYE_RING)
		g.put(Vector3i(x, 3, ze), EYE)
		g.put(Vector3i(x, 2, ze - 1), EYE_RING)
	for x in range(-2, 2):   # the wide mouth
		g.put(Vector3i(x, -1, floori(_z(0.0, length) / g.v)), Color8(120, 96, 70))


# --- the hermit crab -----------------------------------------------------

## A hermit crab's height off the bed (Animals: half its size's height) is
## at y 0; its feet touch down here.
const CRAB_FLOOR := -0.014


## The shell rides on its back, spire behind and to one side; two long
## walking legs a side, the right claw the bigger one, eyes on stalks and
## long red feelers. All but the shell hang on pivots that AnimalRig walks,
## and draws into the shell when the crab hides ("hermit").
static func _hermit(b: Node3D, shell: int, rig: AnimalRig) -> void:
	_part(b, "shore.hermit.shell%d" % shell, _shell.bind(shell))
	var legs: Array[Node3D] = []
	var phases: Array[float] = []
	for s: int in [-1, 1]:
		for i in 2:
			var leg := AnimalModels._pivot(b, Vector3(0.005 * s, -0.006, 0.012 - i * 0.005), "Leg%d%s" % [i, "L" if s < 0 else "R"])
			_part(leg, "shore.hermit.leg%d%d" % [i, s], _crab_leg.bind(i, s))
			legs.append(leg)
			phases.append(PI * float((i + (0 if s < 0 else 1)) % 2))
	var head := AnimalModels._pivot(b, Vector3(0, -0.005, 0.012), "Head")
	_part(head, "shore.hermit.head", _crab_head)
	if rig != null:
		rig.gait = "hermit"
		rig.stride_m = 0.03
		rig.legs = legs
		rig.leg_phase = PackedFloat32Array(phases)
		rig.head = head


static func _shell(i: int) -> Mesh:
	var d: Dictionary = SHELLS[i]
	var g := VoxelShapes.new(FINE)
	var big := float(d["r"])
	var turns := float(d["turns"])
	var cols: Array = d["cols"]
	# The spire points back, up and to its right.
	var axis := Vector3(0.45, 0.35, -1.0).normalized()
	var u := axis.cross(Vector3.UP).normalized()
	var w := axis.cross(u)
	var base := Vector3(0, 0.001, 0.004)
	var steps := int(turns * 28.0)
	for s in range(steps, -1, -1):   # from the tip to the mouth, so the big whorl lies on top
		var f := float(s) / steps
		var ang := f * turns * TAU + 0.6
		var shrink := pow(1.0 - f, 1.15)
		var r := big * (0.2 + 0.8 * shrink) * 0.78
		var c := base + axis * (float(d["rise"]) * (1.0 - shrink)) + (u * cos(ang) + w * sin(ang)) * big * 0.42 * shrink
		g.ball(c, r, cols[0])
		# The seam between whorls, or a band round them.
		g.put(g.at(c - axis * r * 0.96 + (u * cos(ang) + w * sin(ang)) * r * 0.3), cols[1])
		if i > 0:
			g.put(g.at(c + (u * cos(ang) + w * sin(ang)) * r * 0.98), cols[1])
	# The mouth: a pale lip round a dark hollow, facing forward and down.
	var mouth := Vector3(0, -0.005, 0.0115)
	g.ring(mouth, Vector3(0, -0.45, 1.0), big * 0.66, 0.001, cols[2])
	for k: Vector3i in g.cells.keys():
		var q := g.centre(k) - mouth
		if Vector2(q.x, q.y).length() < big * 0.52 and q.z > -0.004:
			g.cells[k] = Color8(52, 34, 28)
			if q.z > 0.0:
				g.cells.erase(k)
	for k: Vector3i in g.cells.keys():
		if (k.y + 0.5) * g.v < CRAB_FLOOR + 0.001:
			g.cells.erase(k)   # it is carried clear of the bed
	return g.mesh()


static func _crab_leg(i: int, s: int) -> Mesh:
	var g := VoxelShapes.new(FINE)
	var out := float(s)
	var fwd := 0.012 if i == 0 else 0.0
	var foot_y := CRAB_FLOOR + 0.006 + FINE * 0.5   # the pivot is 6 mm down
	var knee := Vector3(0.011 * out, 0.002, 0.004 + fwd * 0.5)
	var ankle := Vector3(0.017 * out, -0.003, 0.006 + fwd)
	var foot := Vector3(0.021 * out, foot_y, 0.008 + fwd * 1.3)
	g.rod(Vector3.ZERO, knee, 0.002, CRAB)
	g.rod(knee, ankle, 0.0015, CRAB)
	g.rod(ankle, foot, 0.001, CRAB)
	g.put(g.at(knee), CRAB_PALE)
	g.put(g.at(ankle), CRAB_PALE)
	g.put(g.at(foot), CRAB_TIP)
	return g.mesh()


static func _crab_head() -> Mesh:
	var g := VoxelShapes.new(FINE)
	# The front of its body, just out of the shell.
	g.ball(Vector3(0, 0.0, 0.003), 0.006, CRAB, Vector3(1.0, 0.8, 1.1))
	g.box(Vector3(-0.004, 0.003, 0.002), Vector3(0.004, 0.005, 0.008), CRAB_PALE)
	# The claws: the right one much the bigger, both turned in.
	for c: Array in [[1.0, 1.0], [-1.0, 0.68]]:
		var s: float = c[0]
		var k: float = c[1]
		var elbow := Vector3(0.010 * s, -0.003, 0.009)
		g.rod(Vector3(0.004 * s, -0.002, 0.004), elbow, 0.003 * k, CRAB)
		var palm := Vector3(0.009 * s, -0.005, 0.017)
		g.ball(palm, 0.0065 * k, CRAB, Vector3(0.85, 0.8, 1.15))
		g.rod(palm + Vector3(0.002 * s, 0.001, 0.005 * k), palm + Vector3(-0.001 * s, 0.001, 0.014 * k), 0.0016, CRAB_PALE)
		g.rod(palm + Vector3(-0.003 * s, -0.002, 0.005 * k), palm + Vector3(-0.004 * s, -0.002, 0.013 * k), 0.0014, CRAB_PALE)
		g.put(g.at(palm + Vector3(-0.001 * s, 0.001, 0.014 * k)), CRAB_TIP)
		g.put(g.at(palm + Vector3(-0.004 * s, -0.002, 0.013 * k)), CRAB_TIP)
		for q: Vector3 in [Vector3(0.002, 0.004, 0.0), Vector3(-0.001, 0.0045, 0.003), Vector3(0.001, 0.0045, -0.003)]:
			g.put(g.at(palm + Vector3(q.x * s, q.y * k, q.z)), CRAB_PALE)   # its knobbly top
	for s: float in [-1.0, 1.0]:
		g.rod(Vector3(0.003 * s, 0.004, 0.006), Vector3(0.004 * s, 0.010, 0.010), 0.0008, CRAB_PALE)
		g.put(g.at(Vector3(0.004 * s, 0.012, 0.010)), EYE)
		g.put(g.at(Vector3(0.004 * s, 0.010, 0.010)), EYE)
		g.rod(Vector3(0.005 * s, 0.003, 0.007), Vector3(0.012 * s, 0.013, 0.022), 0.0006, FEELER)
		g.rod(Vector3(0.012 * s, 0.013, 0.022), Vector3(0.021 * s, 0.009, 0.036), 0.0006, FEELER)
	return g.mesh()
