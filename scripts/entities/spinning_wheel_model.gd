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


## The wheel round its own axle (the pivot): rim, spokes and hub.
static func _wheel_mesh() -> Mesh:
	var g := VoxelShapes.new(CELL)
	g.ring(Vector3.ZERO, Vector3(0, 0, 1), WHEEL_R, 0.022, WOOD)
	for k in 8:
		var ang := TAU * k / 8.0
		g.rod(Vector3.ZERO, Vector3(cos(ang), sin(ang), 0.0) * (WHEEL_R - 0.02), 0.012, DARK)
	g.box(Vector3(-0.05, -0.05, -0.04), Vector3(0.05, 0.05, 0.04), DARK)
	return g.mesh()
