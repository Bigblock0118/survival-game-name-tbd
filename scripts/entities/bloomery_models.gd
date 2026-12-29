class_name BloomeryModels
extends RefCounted
## The bloomery's look (Bloomery; asked for by Block, 2026-12-27), in the
## blocky voxel style of the placed pieces (VoxelShapes): a round shaft of
## straw-tempered clay, tapering as it rises, built course by course round
## the fire pit. Unfired clay is grey-brown with pale straw flecks; once smelted
## in, it bakes orange-red and soots round the top. A clay tuyere pipe goes
## in low on the left (-x) for the bellows, and the arch at the front (+z)
## shows broken open after a bloom is pulled, or freshly daubed shut. While
## it is hot a white glow shows in its mouth. One cached mesh per look (at
## most 4 x 2 x 3 x 2 x 2), so every bloomery shares them. Origin at the
## pit's centre on the ground. Cell 5 cm.

const CELL := 0.05
const R := 0.45          # outer radius at the foot
const R_TOP := 0.32      # outer radius at the mouth
const WALL := 0.12
const COURSE_H := 0.3
const ARCH_W := 0.14     # half width of the front arch
const ARCH_H := 0.3

const CLAY := [Color8(198, 186, 166), Color8(188, 176, 156), Color8(206, 194, 174), Color8(180, 168, 148)]   # the straw-tempered clay item, as drawn in the world
const STRAW := Color8(232, 208, 142)
const FIRED := [Color8(214, 138, 94), Color8(204, 128, 86), Color8(222, 148, 102), Color8(196, 120, 80)]
const MEND := [Color8(206, 194, 174), Color8(196, 184, 164)]
const SOOT := [Color8(58, 50, 46), Color8(72, 62, 54), Color8(46, 40, 38)]
const TUYERE := [Color8(214, 180, 140), Color8(204, 170, 130)]
const DARK := Color8(30, 24, 22)
const GLOW := [Color8(255, 236, 170), Color8(255, 214, 120), Color8(255, 190, 90)]


## The look's parts for this fire: [courses, tuyere, fired, front, hot, ruin];
## front is 0 never broken, 1 broken open, 2 daubed shut after a smelt; ruin
## is an old site's stump, baked and broken off unevenly.
static func parts(e: Dictionary) -> Array:
	var b := Bloomery.of(e)
	var ruin := b.has("ruin")
	var fired := ruin or int(b.get("smelts", 0)) > 0 or b.has("baked")
	var front := 1 if Bloomery.is_open(e) else (2 if int(b.get("smelts", 0)) > 0 else 0)
	return [clampi(Bloomery.courses(e), 1, 4), int(bool(b.get("tuyere", false))), int(fired), front, int(float(b.get("t", 0.0)) > 900.0), int(ruin)]


## The cache key of this fire's bloomery look ("" with none).
static func key(e: Dictionary) -> String:
	if not Bloomery.built(e) or Bloomery.courses(e) <= 0:
		return ""
	var p := parts(e)
	return "bloomery.%d.%d.%d.%d.%d.%d" % [p[0], p[1], p[2], p[3], p[4], p[5]]


## The bloomery's look for this fire, or null when no course is laid.
static func node(e: Dictionary) -> MeshInstance3D:
	var k := key(e)
	if k == "":
		return null
	var p := parts(e)
	return VoxelShapes.cached_node(k, build.bind(int(p[0]), bool(p[1]), bool(p[2]), int(p[3]), bool(p[4]), bool(p[5])))


static func _radius(y: float) -> float:
	return lerpf(R, R_TOP, clampf(y / (COURSE_H * 4.0), 0.0, 1.0))


static func _clay_col(k: Vector3i, fired: bool) -> Color:
	var h := absi((k.x * 73856093) ^ (k.y * 19349663) ^ (k.z * 83492791))
	if not fired and h % 9 == 0:
		return STRAW   # chopped straw showing in the raw clay
	var pal: Array = FIRED if fired else CLAY
	return pal[(h >> 4) % pal.size()]


## Builds the look: n courses, the tuyere set, baked by a smelt, the front
## (0 whole, 1 broken open, 2 daubed shut) and hot.
static func build(n: int, tuyere: bool, fired: bool, front: int, hot: bool, ruin := false) -> Mesh:
	var g := VoxelShapes.new(CELL)
	var col := _clay_col.bind(fired)
	var top := COURSE_H * float(n)
	# The shaft: one tapering ring per course, a little lip where each sits on the last.
	for i in n:
		var y0 := COURSE_H * float(i)
		var y1 := y0 + COURSE_H
		g.tube(Vector3(0, y0, 0), Vector3(0, y1, 0), _radius(y0), _radius(y1), col, WALL, true, true)
	# The arch at the front, at the foot, where the bloom comes out.
	var rf := _radius(0.0)
	if front == 1:
		g.clear_box(Vector3(-ARCH_W, 0.0, rf - WALL - 0.06), Vector3(ARCH_W, ARCH_H, rf + 0.06))
		g.box(Vector3(-ARCH_W + 0.05, 0.0, rf - WALL - 0.02), Vector3(ARCH_W - 0.05, 0.08, rf - WALL + 0.04), DARK)
	else:
		for k: Vector3i in g.cells.keys():
			var p := g.centre(k)
			if p.z > 0.0 and absf(p.x) < ARCH_W and p.y < ARCH_H:
				g.put(k, MEND if front == 2 else col.call(k))
	# The tuyere, low on the left side, pointing in.
	if tuyere and n >= 1:
		var rt := _radius(0.15)
		g.tube(Vector3(-rt - 0.22, 0.17, 0), Vector3(-rt + WALL * 0.5, 0.12, 0), 0.06, 0.05, TUYERE, 0.03, true, true)
	# Soot round the mouth once it has been used.
	if fired:
		for k: Vector3i in g.cells.keys():
			var p := g.centre(k)
			var hh := float(absi((k.x * 73856093) ^ (k.z * 83492791)) % 1000) / 1000.0
			if p.y > top - 0.12 - 0.2 * hh:
				g.put(k, SOOT)
	# An old stump's top is broken off unevenly, lower toward one side.
	if ruin:
		for k: Vector3i in g.cells.keys():
			var p := g.centre(k)
			var hh := float(absi((k.x * 19349663) ^ (k.z * 73856093)) % 1000) / 1000.0
			if p.y > top - COURSE_H * (0.15 + 0.9 * clampf(p.x / R + 0.3, 0.0, 1.0)) - 0.08 * hh:
				g.cells.erase(k)
	# A glow in its mouth while hot.
	if hot:
		var ri := _radius(top) - WALL - 0.01
		var ky := g.at(Vector3(0, top - 0.08, 0)).y
		var kr := ceili(ri / CELL)
		for kx in range(-kr, kr + 1):
			for kz in range(-kr, kr + 1):
				var k := Vector3i(kx, ky, kz)
				var c := g.centre(k)
				if c.x * c.x + c.z * c.z <= ri * ri:
					g.put(k, GLOW)
	return g.mesh()
