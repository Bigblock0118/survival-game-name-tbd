class_name ForgeModels
extends RefCounted
## The smith's forge hearth's look (Forge; Block, question 99801 (b),
## 2026-12-27: a raised stone hearth with a hood), in the blocky voxel style
## of the placed pieces (VoxelShapes): a square, waist-high hearth of dressed
## stone or fired brick laid in courses round a fire pit, a fire bowl sunk in
## its top, a clay tuyere coming in low through the left side (-x) where the
## blower stands, and over it a hood on a back wall (-z) narrowing into a
## chimney. Stone is grey with darker joints; brick is buff with pale mortar.
## Once fired in, soot blackens the bowl and the inside of the hood; while it
## is hot a glow shows in the bowl. One cached mesh per look (at most
## 3 x 2 x 2 x 2 x 2 x 2), so every forge shares them. Origin at the pit's
## centre on the ground; the smith stands at the front (+z). Cell 5 cm.

const CELL := 0.05
const HALF := 0.5          # half the hearth's width and depth
const COURSE_H := 0.3
const COURSES := 3
const TOP := COURSE_H * COURSES   # the fire bed's rim, waist high
const BOWL := 0.25         # half the fire bowl's width
const BOWL_D := 0.15
const COALS_M := TOP - BOWL_D + CELL * 2.0 - 0.02   # where metal is laid: a little into the coals as they glow, so it shows above them (Smithing)
const BACK := 0.25         # the back wall's thickness
const HOOD_Y := 1.5        # where the hood's front edge hangs
const STACK_TOP := 2.6

const STONE := [Color8(228, 224, 214), Color8(218, 214, 204), Color8(236, 230, 218), Color8(210, 206, 196)]
const STONE_JOINT := Color8(184, 180, 170)
const BRICK := [Color8(232, 190, 148), Color8(222, 178, 136), Color8(238, 198, 156), Color8(214, 172, 132)]
const MORTAR := Color8(236, 230, 216)
const TUYERE := [Color8(214, 180, 140), Color8(204, 170, 130)]
const SOOT := [Color8(58, 50, 46), Color8(72, 62, 54), Color8(46, 40, 38)]
const COAL := [Color8(40, 36, 34), Color8(54, 48, 44)]
const GLOW := [Color8(255, 236, 170), Color8(255, 214, 120), Color8(255, 190, 90)]


## The look's parts for this fire: [courses, brick, tuyere, hood, fired, hot].
static func parts(e: Dictionary) -> Array:
	var f := Forge.of(e)
	return [clampi(Forge.courses(e), 1, COURSES), int(str(f.get("mat", "stone")) == "brick"), int(bool(f.get("tuyere", false))),
		int(bool(f.get("hood", false))), int(f.has("fired")), int(Forge.hot(e))]


## The cache key of this fire's forge look ("" with none).
static func key(e: Dictionary) -> String:
	if not Forge.built(e) or Forge.courses(e) <= 0:
		return ""
	var p := parts(e)
	return "forge.%d.%d.%d.%d.%d.%d" % [p[0], p[1], p[2], p[3], p[4], p[5]]


## The forge's look for this fire, or null when no course is laid.
static func node(e: Dictionary) -> MeshInstance3D:
	var k := key(e)
	if k == "":
		return null
	var p := parts(e)
	return VoxelShapes.cached_node(k, build.bind(int(p[0]), bool(p[1]), bool(p[2]), bool(p[3]), bool(p[4]), bool(p[5])))


static func _hash(k: Vector3i) -> int:
	return absi((k.x * 73856093) ^ (k.y * 19349663) ^ (k.z * 83492791))


## Dressed stone: blocks 30 cm long and one course high, joints staggered
## course by course; brick: 25 cm bricks two cells high, half-bond.
static func _wall_col(k: Vector3i, brick: bool) -> Color:
	var y := k.y
	var along := k.x + k.z   # runs round the corners well enough at this size
	if brick:
		var row := floori(float(y) / 2.0)
		if posmod(y, 2) == 0:
			return MORTAR
		if posmod(along + (row % 2) * 2, 5) == 0:
			return MORTAR
		return BRICK[(_hash(k) >> 4) % BRICK.size()]
	var course := floori(float(y) * CELL / COURSE_H)
	if posmod(y, int(COURSE_H / CELL)) == 0 and y > 0:
		return STONE_JOINT
	if posmod(along + (course % 2) * 3, 6) == 0:
		return STONE_JOINT
	return STONE[(_hash(k) >> 4) % STONE.size()]


## Builds the look: n courses, of brick or stone, the tuyere set, the hood
## built, fired in once, and hot now.
static func build(n: int, brick: bool, tuyere: bool, hood: bool, fired: bool, hot: bool) -> Mesh:
	var g := VoxelShapes.new(CELL)
	var col := func(k: Vector3i) -> Color: return _wall_col(k, brick)
	var top := COURSE_H * float(n)
	g.box(Vector3(-HALF, 0.0, -HALF), Vector3(HALF, top, HALF), col)
	var done := n >= COURSES
	if done:
		# The fire bowl sunk in the top, its floor a bed of coal and ash.
		g.clear_box(Vector3(-BOWL, top - BOWL_D, -BOWL), Vector3(BOWL, top + 0.01, BOWL))
		g.box(Vector3(-BOWL, top - BOWL_D, -BOWL), Vector3(BOWL, top - BOWL_D + CELL, BOWL), GLOW if hot else (SOOT if fired else COAL))
		if hot:
			g.box(Vector3(-BOWL + CELL, top - BOWL_D + CELL, -BOWL + CELL), Vector3(BOWL - CELL, top - BOWL_D + 2.0 * CELL, BOWL - CELL), GLOW)
		if fired:
			for k: Vector3i in g.cells.keys():
				var p := g.centre(k)
				if p.y > top - BOWL_D - 0.05 and absf(p.x) < BOWL + 0.08 and absf(p.z) < BOWL + 0.08 and _hash(k) % 3 != 0:
					g.put(k, SOOT)
	# The tuyere through the left side, low into the bowl, its mouth out for the blower.
	if tuyere and done:
		g.tube(Vector3(-HALF - 0.2, top - 0.2, 0), Vector3(-BOWL + 0.02, top - BOWL_D + 0.06, 0), 0.06, 0.05, TUYERE, 0.03, true, true)
	# The hood: a back wall up from the hearth, a sloping canopy over the bowl, then the chimney.
	if hood and done:
		g.box(Vector3(-HALF, top, -HALF), Vector3(HALF, HOOD_Y + 0.4, -HALF + BACK), col)
		var steps := int((HOOD_Y + 0.6 - HOOD_Y) / CELL)
		for i in steps + 6:
			var y := HOOD_Y + float(i) * CELL
			var front := lerpf(HALF, -HALF + BACK + 0.05, clampf(float(i) / float(steps + 5), 0.0, 1.0))
			var side := lerpf(HALF, 0.22, clampf(float(i) / float(steps + 5), 0.0, 1.0))
			g.box(Vector3(-side, y, -HALF), Vector3(side, y + CELL, front), col)
			g.clear_box(Vector3(-side + 0.1, y - 0.01, -HALF + BACK - 0.05), Vector3(side - 0.1, y + CELL + 0.01, front - 0.1))
		# The cheeks down the sides of the canopy to the back wall.
		g.box(Vector3(-HALF, HOOD_Y - 0.15, -HALF + BACK), Vector3(-HALF + 0.1, HOOD_Y, HALF), col)
		g.box(Vector3(HALF - 0.1, HOOD_Y - 0.15, -HALF + BACK), Vector3(HALF, HOOD_Y, HALF), col)
		g.box(Vector3(-HALF, HOOD_Y - 0.15, HALF - 0.1), Vector3(HALF, HOOD_Y, HALF), col)
		# The chimney stack, hollow.
		var sy := HOOD_Y + float(steps + 6) * CELL
		g.box(Vector3(-0.22, sy, -HALF), Vector3(0.22, STACK_TOP, -HALF + 0.44), col)
		g.clear_box(Vector3(-0.12, sy - 0.2, -HALF + 0.1), Vector3(0.12, STACK_TOP + 0.01, -HALF + 0.34))
		if fired:
			for k: Vector3i in g.cells.keys():
				var p := g.centre(k)
				var under := not g.cells.has(k - Vector3i(0, 1, 0)) or not g.cells.has(k + Vector3i(0, 0, 1)) and p.z < -HALF + BACK + 0.02
				if p.y > top + 0.2 and p.y < sy and under and absf(p.x) < HALF - 0.08 and _hash(k) % 4 != 0:
					g.put(k, SOOT)   # soot on the underside of the hood and up the back wall
			for k: Vector3i in g.cells.keys():
				var p := g.centre(k)
				if p.y > STACK_TOP - 0.12 and _hash(k) % 2 == 0:
					g.put(k, SOOT)
	return g.mesh()
