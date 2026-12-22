class_name KilnModels
extends RefCounted
## The updraft kiln's look (Kiln; Block, 2026-12-22), in the blocky voxel
## style of the placed pieces (VoxelShapes, question 961): pale buff fireclay
## bricks in courses, each brick its own tone, round the fire pit. It rises
## with the bricks laid: the firebox walls with a stoke hole at the front
## (+z), the pierced floor the heat comes up through, the chamber walls with
## a loading hole above the stoke hole, and a stepped dome with a flue. Its
## joints show dark until sealed with fireclay, then pale; once fired, soot
## streaks the stoke hole and the flue. One cached mesh per look (stage,
## sealed, sooted: at most 4 x 2 x 2 meshes), so every kiln shares them.
## Origin at the pit's centre on the ground. Cell 5 cm.

const CELL := 0.05
const R := 0.6        # outer half width
const T := 0.15       # wall thickness
const FLOOR_Y := 0.5  # the pierced floor's underside
const ROOF_Y := 1.2   # where the dome starts
const HOLE_W := 0.2   # half width of the stoke and loading holes

const BRICK := [Color8(214, 180, 140), Color8(206, 170, 130), Color8(220, 188, 150), Color8(198, 162, 124), Color8(210, 176, 138)]
const JOINT_OPEN := Color8(150, 128, 104)
const JOINT_SEALED := Color8(196, 170, 140)
const SOOT := [Color8(58, 52, 48), Color8(74, 66, 58), Color8(46, 42, 40)]
const FLOOR := [Color8(178, 140, 104), Color8(168, 132, 98)]


## The kiln's look for this fire, or null when no brick is laid.
static func node(e: Dictionary) -> MeshInstance3D:
	var st := Kiln.stage(e)
	if not Kiln.built(e) or Kiln.bricks(e) <= 0:
		return null
	var sealed := Kiln.complete(e)
	var soot := int(Kiln.of(e).get("fired_n", 0)) > 0
	var key := "kiln.%d.%d.%d" % [maxi(st, 1), int(sealed), int(soot)]
	return VoxelShapes.cached_node(key, build.bind(maxi(st, 1), sealed, soot))


## Brick colour for cell k: courses 2 cells (10 cm) high, bricks 5 cells
## (25 cm) long in running bond along whichever face the cell is on, each
## brick its own tone, and a joint cell between bricks.
static func _brick_col(k: Vector3i, sealed: bool) -> Color:
	var course := floori(float(k.y) / 2.0)
	var run := k.z if absi(k.x) > absi(k.z) else k.x   # along the face the cell is on
	var off := (course % 2) * 2
	var along := posmod(run + off, 5)
	if along == 0:
		return JOINT_SEALED if sealed else JOINT_OPEN
	var brick := floori(float(run + off) / 5.0)
	var h := absi((brick * 73856093) ^ (course * 19349663) ^ 83492791)
	return BRICK[h % BRICK.size()]


static func _ring(g: VoxelShapes, y0: float, y1: float, outer: float, inner: float, col: Callable) -> void:
	g.box(Vector3(-outer, y0, -outer), Vector3(outer, y1, -inner), col)
	g.box(Vector3(-outer, y0, inner), Vector3(outer, y1, outer), col)
	g.box(Vector3(-outer, y0, -inner), Vector3(-inner, y1, inner), col)
	g.box(Vector3(inner, y0, -inner), Vector3(outer, y1, inner), col)


## Builds the look for stage st (1 firebox ... 4 dome).
static func build(st: int, sealed: bool, soot: bool) -> Mesh:
	var g := VoxelShapes.new(CELL)
	var col := _brick_col.bind(sealed)
	var inner := R - T
	# The firebox, with its stoke hole at the front.
	_ring(g, 0.0, FLOOR_Y, R, inner, col)
	g.clear_box(Vector3(-HOLE_W, 0.0, inner - 0.01), Vector3(HOLE_W, 0.3, R + 0.01))
	if st >= 2:   # the pierced floor: a grid of brick with flue holes
		g.box(Vector3(-inner, FLOOR_Y, -inner), Vector3(inner, FLOOR_Y + 0.1, inner), FLOOR)
		_ring(g, FLOOR_Y, FLOOR_Y + 0.1, R, inner, col)
		for ix in range(-3, 3):
			for iz in range(-3, 3):
				var cx := (float(ix) + 0.5) * 0.15
				var cz := (float(iz) + 0.5) * 0.15
				g.clear_box(Vector3(cx - 0.03, FLOOR_Y, cz - 0.03), Vector3(cx + 0.03, FLOOR_Y + 0.1, cz + 0.03))
	if st >= 3:   # the chamber walls, with a loading hole over the stoke hole
		_ring(g, FLOOR_Y + 0.1, ROOF_Y, R, inner, col)
		g.clear_box(Vector3(-HOLE_W, 0.7, inner - 0.01), Vector3(HOLE_W, 1.05, R + 0.01))
	if st >= 4:   # the dome, stepped in course by course, with a flue at the top
		_ring(g, ROOF_Y, ROOF_Y + 0.1, R - 0.05, 0.3, col)
		_ring(g, ROOF_Y + 0.1, ROOF_Y + 0.2, R - 0.15, 0.2, col)
		_ring(g, ROOF_Y + 0.2, ROOF_Y + 0.3, R - 0.25, 0.1, col)
		_ring(g, ROOF_Y + 0.3, ROOF_Y + 0.4, R - 0.4, 0.1, col)   # the flue's lip
	if soot:   # streaks up the face from the stoke hole, and round the flue's lip
		for k: Vector3i in g.cells.keys():
			var p := g.centre(k)
			var col_h := float(absi((k.x * 73856093) ^ (k.z * 83492791)) % 1000) / 1000.0
			if p.z > inner - 0.02 and absf(p.x) < HOLE_W + 0.08 and p.y > 0.29:
				if p.y - 0.3 < 0.06 + 0.22 * col_h * (1.0 - absf(p.x) / (HOLE_W + 0.08)):
					g.put(k, SOOT)
			elif st >= 4 and p.y > ROOF_Y + 0.35 and col_h > 0.25:
				g.put(k, SOOT)   # the flue's lip
			elif st >= 4 and p.y > ROOF_Y + 0.25 and col_h > 0.8:
				g.put(k, SOOT)
			elif p.y > FLOOR_Y + 0.05 and p.y < ROOF_Y and absf(p.x) < inner + 0.01 and absf(p.z) < inner + 0.01:
				g.put(k, SOOT)   # inside the chamber
	return g.mesh()


## Where the n-th piece of the chamber sits (pots and limestone stood on the
## pierced floor, front row last so it shows through the loading hole).
static func slot(i: int) -> Vector3:
	var row := i / 4
	var col := i % 4
	return Vector3(-0.27 + 0.18 * col, FLOOR_Y + 0.1, -0.25 + 0.17 * row)
