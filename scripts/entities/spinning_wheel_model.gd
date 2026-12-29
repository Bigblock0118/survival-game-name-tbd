class_name SpinningWheelModel
extends RefCounted
## The great wheel in voxel cubes (SpinningWheels; Block, question 1490),
## built like the racks and the loom (RackModels): a plank bench on three
## splayed legs, a post at one end carrying the big spoked wheel on its axle,
## and at the other end the spindle head, a short post with the spindle lying
## along the bench, its whorl joined to the wheel's rim by the drive band.
## Fibre kept on the distaff shows as a bundle on a stick by the spindle,
## thread as balls under the bench. The wheel itself turns: it sits on a
## pivot ("Pivot") set to the entity's "turns" times TURN_STEP, eased round
## from the turn before over TURN_S, so it goes round while someone spins.
##
## Local frame as the racks': x along the bench, y up, z toward the front
## (the side facing whoever set it up).

const CELL := 0.02
const BENCH_Y := 0.5
const BENCH_HALF := 0.62
const WHEEL_X := 0.3
const AXLE_Y := 1.05
const WHEEL_R := 0.5
const SPINDLE_X := -0.5
const SPINDLE_Y := 0.82
const TURN_STEP := 2.2      ## radians the wheel goes round per turn (request_wheel_spin)
const TURN_S := 0.45
const WOOD := [Color8(150, 112, 74), Color8(132, 98, 64), Color8(150, 112, 74), Color8(168, 128, 86)]
const DARK := [Color8(104, 78, 52), Color8(92, 68, 46)]
const BAND := [Color8(196, 164, 112), Color8(176, 146, 98)]


static func size() -> Vector3:
	return Vector3(BENCH_HALF + 0.08, AXLE_Y + WHEEL_R + 0.05, 0.3)


static func build(root: Node3D, e: Dictionary, items: Array) -> void:
	root.add_child(VoxelShapes.cached_node("rack.wheel_frame", _frame_mesh))
	var pivot := Node3D.new()
	pivot.name = "Pivot"
	pivot.position = Vector3(WHEEL_X, AXLE_Y, 0.0)
	root.add_child(pivot)
	pivot.add_child(VoxelShapes.cached_node("rack.wheel_wheel", _wheel_mesh))
	var turns := int(e.get("turns", 0))
	pivot.rotation.z = -TURN_STEP * float(turns)
	if turns > 0:
		var tw := pivot.create_tween()
		tw.tween_property(pivot, "rotation:z", -TURN_STEP * float(turns), TURN_S).from(-TURN_STEP * float(turns - 1))
	# What is on the distaff: fibre as a bundle on a stick, thread as balls.
	var fibre := 0
	var thread := 0
	for st in items:
		var mat := Cords.fibre(st)
		if str(st["item"]) == "thread":
			if thread < 3:
				var ball := RackModels._box(root, Vector3(-0.15 + 0.11 * thread, 0.06, 0.12), Vector3(0.08, 0.08, 0.08), PlayerModel.material(RackModels.thread_look(mat)))
				ball.name = "thread_%d" % thread
			thread += 1
		elif fibre == 0:
			var look := RackModels.thread_look(mat if mat != "" else "nettle")
			var bundle := RackModels._box(root, Vector3(SPINDLE_X + 0.12, SPINDLE_Y + 0.26, -0.12), Vector3(0.09, 0.2, 0.09), PlayerModel.material(look))
			bundle.name = "distaff_fibre"
			fibre += 1


static func _frame_mesh() -> Mesh:
	var g := VoxelShapes.new(CELL)
	# Bench and legs.
	g.box(Vector3(-BENCH_HALF, BENCH_Y - 0.04, -0.12), Vector3(BENCH_HALF, BENCH_Y + 0.02, 0.12), WOOD)
	for leg in [Vector3(-BENCH_HALF + 0.08, 0, -0.08), Vector3(-BENCH_HALF + 0.08, 0, 0.08), Vector3(BENCH_HALF - 0.08, 0, 0.0)]:
		var foot: Vector3 = leg + Vector3(signf(leg.x) * 0.08, 0.0, signf(leg.z) * 0.06)
		g.rod(Vector3(leg.x, BENCH_Y - 0.04, leg.z), Vector3(foot.x, 0.0, foot.z), 0.025, DARK)
	# The wheel post and its axle.
	g.box(Vector3(WHEEL_X - 0.04, BENCH_Y, -0.1), Vector3(WHEEL_X + 0.04, AXLE_Y + 0.05, -0.05), WOOD)
	g.rod(Vector3(WHEEL_X, AXLE_Y, -0.12), Vector3(WHEEL_X, AXLE_Y, 0.05), 0.018, DARK)
	# The spindle head: a short post, the spindle along the bench, its whorl.
	g.box(Vector3(SPINDLE_X - 0.03, BENCH_Y, -0.04), Vector3(SPINDLE_X + 0.03, SPINDLE_Y + 0.03, 0.04), WOOD)
	g.rod(Vector3(SPINDLE_X + 0.1, SPINDLE_Y, 0.0), Vector3(SPINDLE_X - 0.24, SPINDLE_Y, 0.0), 0.008, DARK, 0.5)
	g.box(Vector3(SPINDLE_X + 0.03, SPINDLE_Y - 0.035, -0.035), Vector3(SPINDLE_X + 0.07, SPINDLE_Y + 0.035, 0.035), DARK)
	# The drive band from the whorl round the top and bottom of the rim.
	var wx := SPINDLE_X + 0.05
	g.rod(Vector3(wx, SPINDLE_Y + 0.035, 0.0), Vector3(WHEEL_X, AXLE_Y + WHEEL_R, 0.0), 0.006, BAND)
	g.rod(Vector3(wx, SPINDLE_Y - 0.035, 0.0), Vector3(WHEEL_X, AXLE_Y - WHEEL_R, 0.0), 0.006, BAND)
	# The distaff: a stick standing by the spindle head.
	g.rod(Vector3(SPINDLE_X + 0.12, BENCH_Y, -0.12), Vector3(SPINDLE_X + 0.12, SPINDLE_Y + 0.4, -0.12), 0.012, DARK)
	return g.mesh()


const IRON := [Color8(104, 102, 106), Color8(92, 90, 96), Color8(122, 122, 128)]
const IRON_BRIGHT := [Color8(172, 174, 180), Color8(152, 154, 160)]
const T_WHEEL_X := 0.22
const T_AXLE_Y := 0.78
const T_WHEEL_R := 0.30
const T_FLYER_X := -0.32
const T_FLYER_Y := 0.86
const T_BENCH_Y := 0.44
const T_BENCH_HALF := 0.46
const T_TURN_S := 0.30


static func treadle_size() -> Vector3:
	return Vector3(T_BENCH_HALF + 0.1, T_AXLE_Y + T_WHEEL_R + 0.16, 0.28)


## The iron-age treadle wheel (Block, question 1562): a compact Saxony-style
## bench on three splayed legs, twin posts holding a spoked drive wheel on an
## iron crank axle, a foot treadle below linked by a pitman rod, an upright
## iron flyer and wooden bobbin driven by a cord band, and a distaff for fibre.
static func build_treadle(root: Node3D, e: Dictionary, items: Array) -> void:
	root.add_child(VoxelShapes.cached_node("rack.treadle_frame", _treadle_frame_mesh))
	var pivot := Node3D.new()
	pivot.name = "Pivot"
	pivot.position = Vector3(T_WHEEL_X, T_AXLE_Y, 0.0)
	root.add_child(pivot)
	pivot.add_child(VoxelShapes.cached_node("rack.treadle_wheel", _treadle_wheel_mesh))
	var treadle := Node3D.new()
	treadle.name = "Treadle"
	treadle.position = Vector3(-0.28, 0.12, 0.0)
	root.add_child(treadle)
	treadle.add_child(VoxelShapes.cached_node("rack.treadle_pedal", _treadle_pedal_mesh))
	var turns := int(e.get("turns", 0))
	pivot.rotation.z = -TURN_STEP * float(turns)
	var rock := 0.14 if turns % 2 == 1 else -0.06
	treadle.rotation.z = rock
	if turns > 0:
		var prev_rock := 0.14 if (turns - 1) % 2 == 1 else -0.06
		var tw := pivot.create_tween()
		tw.tween_property(pivot, "rotation:z", -TURN_STEP * float(turns), T_TURN_S).from(-TURN_STEP * float(turns - 1))
		var tw2 := treadle.create_tween()
		tw2.tween_property(treadle, "rotation:z", rock, T_TURN_S).from(prev_rock)
	var fibre := 0
	var thread := 0
	for st in items:
		var mat := Cords.fibre(st)
		if str(st["item"]) == "thread":
			if thread < 3:
				var ball := RackModels._box(root, Vector3(-0.12 + 0.11 * thread, 0.06, 0.15), Vector3(0.08, 0.08, 0.08), PlayerModel.material(RackModels.thread_look(mat)))
				ball.name = "thread_%d" % thread
			thread += 1
		elif fibre == 0:
			var look := RackModels.thread_look(mat if mat != "" else "nettle")
			var bundle := RackModels._box(root, Vector3(T_FLYER_X + 0.1, T_FLYER_Y + 0.3, -0.13), Vector3(0.09, 0.2, 0.09), PlayerModel.material(look))
			bundle.name = "distaff_fibre"
			fibre += 1


static func _treadle_frame_mesh() -> Mesh:
	var g := VoxelShapes.new(CELL)
	# Bench and three splayed legs with a cross stretcher.
	g.box(Vector3(-T_BENCH_HALF, T_BENCH_Y - 0.04, -0.13), Vector3(T_BENCH_HALF, T_BENCH_Y + 0.02, 0.13), WOOD)
	var legs := [Vector3(-T_BENCH_HALF + 0.08, 0.0, -0.09), Vector3(-T_BENCH_HALF + 0.08, 0.0, 0.09), Vector3(T_BENCH_HALF - 0.08, 0.0, 0.0)]
	for leg in legs:
		var foot: Vector3 = leg + Vector3(signf(leg.x) * 0.06, 0.0, signf(leg.z) * 0.06)
		g.rod(Vector3(leg.x, T_BENCH_Y - 0.04, leg.z), Vector3(foot.x, 0.0, foot.z), 0.024, DARK)
	g.rod(Vector3(-T_BENCH_HALF + 0.1, 0.12, -0.11), Vector3(-T_BENCH_HALF + 0.1, 0.12, 0.11), 0.018, DARK)
	g.rod(Vector3(-T_BENCH_HALF + 0.1, 0.12, 0.0), Vector3(T_BENCH_HALF - 0.08, 0.12, 0.0), 0.016, DARK)
	# Twin wheel uprights and iron crank axle bearings.
	for z in [-0.09, 0.09]:
		g.box(Vector3(T_WHEEL_X - 0.035, T_BENCH_Y, z - 0.025), Vector3(T_WHEEL_X + 0.035, T_AXLE_Y + 0.05, z + 0.025), WOOD)
		g.box(Vector3(T_WHEEL_X - 0.025, T_AXLE_Y - 0.025, z - 0.03), Vector3(T_WHEEL_X + 0.025, T_AXLE_Y + 0.025, z + 0.03), IRON)
	g.rod(Vector3(T_WHEEL_X, T_AXLE_Y, -0.12), Vector3(T_WHEEL_X, T_AXLE_Y, 0.16), 0.014, IRON)
	# Mother-of-all riser, maiden posts, iron flyer, wooden bobbin and whorl.
	g.box(Vector3(T_FLYER_X - 0.1, T_BENCH_Y, -0.06), Vector3(T_FLYER_X + 0.12, T_BENCH_Y + 0.12, 0.06), WOOD)
	for x in [T_FLYER_X - 0.09, T_FLYER_X + 0.09]:
		g.box(Vector3(x - 0.022, T_BENCH_Y + 0.12, -0.028), Vector3(x + 0.022, T_FLYER_Y + 0.05, 0.028), WOOD)
	# Iron spindle shaft through the maidens.
	g.rod(Vector3(T_FLYER_X - 0.15, T_FLYER_Y, 0.0), Vector3(T_FLYER_X + 0.16, T_FLYER_Y, 0.0), 0.01, IRON_BRIGHT)
	# Iron U-shaped flyer arms wrapping the wooden bobbin.
	g.box(Vector3(T_FLYER_X + 0.05, T_FLYER_Y - 0.08, -0.022), Vector3(T_FLYER_X + 0.08, T_FLYER_Y + 0.08, 0.022), IRON)
	g.rod(Vector3(T_FLYER_X + 0.065, T_FLYER_Y + 0.075, 0.0), Vector3(T_FLYER_X - 0.07, T_FLYER_Y + 0.075, 0.0), 0.01, IRON_BRIGHT)
	g.rod(Vector3(T_FLYER_X + 0.065, T_FLYER_Y - 0.075, 0.0), Vector3(T_FLYER_X - 0.07, T_FLYER_Y - 0.075, 0.0), 0.01, IRON_BRIGHT)
	# Wooden bobbin on the flyer shaft and iron drive whorl.
	g.box(Vector3(T_FLYER_X - 0.05, T_FLYER_Y - 0.036, -0.036), Vector3(T_FLYER_X + 0.03, T_FLYER_Y + 0.036, 0.036), WOOD)
	g.box(Vector3(T_FLYER_X + 0.09, T_FLYER_Y - 0.045, -0.045), Vector3(T_FLYER_X + 0.12, T_FLYER_Y + 0.045, 0.045), IRON)
	# Double-band cord drive from the flyer whorl to the rim.
	g.rod(Vector3(T_FLYER_X + 0.105, T_FLYER_Y + 0.04, 0.0), Vector3(T_WHEEL_X, T_AXLE_Y + T_WHEEL_R, 0.0), 0.006, BAND)
	g.rod(Vector3(T_FLYER_X + 0.105, T_FLYER_Y - 0.04, 0.0), Vector3(T_WHEEL_X, T_AXLE_Y - T_WHEEL_R, 0.0), 0.006, BAND)
	# Pitman rod (footman) rising from treadle iron wear plate to iron crank arm, clearing the bench front.
	g.rod(Vector3(T_WHEEL_X - 0.02, 0.14, 0.07), Vector3(T_WHEEL_X - 0.02, 0.14, 0.16), 0.012, IRON)
	g.rod(Vector3(T_WHEEL_X - 0.02, 0.14, 0.16), Vector3(T_WHEEL_X + 0.05, T_AXLE_Y - 0.06, 0.16), 0.012, DARK)
	# Distaff stick standing behind the flyer head.
	g.rod(Vector3(T_FLYER_X + 0.1, T_BENCH_Y, -0.13), Vector3(T_FLYER_X + 0.1, T_FLYER_Y + 0.44, -0.13), 0.013, DARK)
	return g.mesh()


## The treadle wheel's spoked flywheel with an iron hub and crank arm.
static func _treadle_wheel_mesh() -> Mesh:
	var g := VoxelShapes.new(CELL)
	g.ring(Vector3.ZERO, Vector3(0, 0, 1), T_WHEEL_R, 0.022, WOOD)
	for k in 8:
		var ang := TAU * k / 8.0
		g.rod(Vector3.ZERO, Vector3(cos(ang), sin(ang), 0.0) * (T_WHEEL_R - 0.02), 0.012, DARK)
	g.box(Vector3(-0.045, -0.045, -0.04), Vector3(0.045, 0.045, 0.04), IRON)
	g.rod(Vector3(0.0, 0.0, 0.09), Vector3(0.06, -0.06, 0.16), 0.014, IRON_BRIGHT)
	return g.mesh()


## The hinged wooden foot treadle bar (origin at its hinge).
static func _treadle_pedal_mesh() -> Mesh:
	var g := VoxelShapes.new(CELL)
	g.box(Vector3(-0.02, -0.016, -0.07), Vector3(0.56, 0.016, 0.07), WOOD)
	g.box(Vector3(0.46, -0.02, -0.075), Vector3(0.54, 0.02, 0.075), IRON)
	return g.mesh()


## The wheel round its own axle (the pivot): rim, spokes and hub.
static func _wheel_mesh() -> Mesh:
	var g := VoxelShapes.new(CELL)
	g.ring(Vector3.ZERO, Vector3(0, 0, 1), WHEEL_R, 0.022, WOOD)
	for k in 8:
		var ang := TAU * k / 8.0
		g.rod(Vector3.ZERO, Vector3(cos(ang), sin(ang), 0.0) * (WHEEL_R - 0.02), 0.012, DARK)
	g.box(Vector3(-0.05, -0.05, -0.04), Vector3(0.05, 0.05, 0.04), DARK)
	return g.mesh()
