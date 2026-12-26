class_name PressVoxels
extends RefCounted
## The hand-cranked juice press as voxel cubes (JuicePress; Block's voxel
## rule): a plank trough with a spout, a slatted basket on it, two uprights
## and a crossbeam, the wooden screw through the beam and the crank bar on
## top. Built facing +z (crank and spout toward whoever set it down) and
## turned by the entity's yaw on the node. The mesh is cached per look: how
## far the crank has turned (in eighths), how full the basket is, the juice
## in the trough.

const CELL := 0.025
const WOOD := [Color8(150, 112, 74), Color8(138, 102, 66), Color8(160, 122, 82)]
const WOOD_DARK := [Color8(108, 78, 50), Color8(96, 70, 44)]
const SCREW := [Color8(124, 92, 60), Color8(84, 60, 38)]
const SLAT := [Color8(170, 134, 92), Color8(150, 116, 78)]
const LASH := Color8(150, 128, 84)
const JUICE := {
	"berry_juice": Color8(128, 24, 52),
	"elderberry_juice": Color8(54, 22, 66),
	"berry_wine": Color8(100, 22, 44),
	"crab_apple_juice": Color8(196, 168, 84),
	"crab_apple_wine": Color8(206, 176, 96),
	"cherry_juice": Color8(104, 14, 34),
	"cherry_wine": Color8(84, 12, 30),
	"vinegar": Color8(150, 104, 60),
}
const MASH := {
	"berry_mash": [Color8(168, 34, 58), Color8(142, 26, 48), Color8(120, 22, 44)],
	"elderberry_mash": [Color8(66, 30, 80), Color8(52, 24, 66), Color8(44, 20, 54)],
	"crab_apple_mash": [Color8(196, 192, 104), Color8(184, 180, 92), Color8(176, 168, 84)],
	"cherry_mash": [Color8(134, 24, 40), Color8(118, 18, 34), Color8(100, 14, 30)],
}
const STEPS := 8


static func aabb(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	return AABB(p - Vector3(0.36, 0, 0.36), Vector3(0.72, 1.12, 0.72))


## The look key of a press entity.
static func look_key(e: Dictionary) -> String:
	var crank := int(e.get("turns", 0)) % STEPS
	var mash := ""
	var rows := 0
	if JuicePress.loaded(e) > 0:
		mash = str(e["load"]["item"])
		rows = clampi(JuicePress.loaded(e), 1, int(JuicePress.cfg().get("max_load", 6)))
	var tr: Dictionary = e.get("trough", {})
	var juice := Liquids.kind(tr)
	var level := 0
	if juice != "":
		level = clampi(ceili(Liquids.amount(tr) / JuicePress.trough_l() * 3.0), 1, 3)
	return "press.%d.%s.%d.%s.%d" % [crank, mash, rows, juice, level]


static func mesh(e: Dictionary) -> Mesh:
	var key := look_key(e)
	var bits := key.split(".")
	return VoxelShapes.cached(key, _build.bind(int(bits[1]), bits[2], int(bits[3]), bits[4], int(bits[5])))


static func _build(crank: int, mash: String, rows: int, juice: String, level: int) -> Mesh:
	var g := VoxelShapes.new(CELL)
	# The trough: a plank box with a hollow top and a spout toward the front.
	g.box(Vector3(-0.3, 0.0, -0.25), Vector3(0.3, 0.1, 0.25), WOOD_DARK)
	g.clear_box(Vector3(-0.26, 0.05, -0.21), Vector3(0.26, 0.11, 0.21))
	g.box(Vector3(-0.04, 0.05, 0.25), Vector3(0.04, 0.08, 0.36), WOOD_DARK)
	if juice != "" and level > 0:
		var top := 0.05 + 0.0125 * float(level)
		g.box(Vector3(-0.25, 0.05, -0.2), Vector3(0.25, top, 0.2), JUICE.get(juice, JUICE["berry_juice"]))
	# The slatted basket on the trough.
	g.tube(Vector3(0, 0.1, 0), Vector3(0, 0.4, 0), 0.17, 0.17, SLAT, 0.03, false, true)
	for i in 6:
		var a := TAU * float(i) / 6.0
		var c := Vector3(cos(a) * 0.17, 0.0, sin(a) * 0.17)
		g.clear_box(c + Vector3(-0.02, 0.14, -0.02), c + Vector3(0.02, 0.36, 0.02))   # gaps between the slats
	var fill := 0.1
	if mash != "" and rows > 0:
		fill = 0.1 + 0.27 * float(rows) / float(JuicePress.cfg().get("max_load", 6))
		g.tube(Vector3(0, 0.1, 0), Vector3(0, fill, 0), 0.14, 0.14, MASH.get(mash, MASH["berry_mash"]))
	# The pressing board rests on the mash, a little narrower, so the mash shows round it.
	g.tube(Vector3(0, fill, 0), Vector3(0, fill + 0.04, 0), 0.08, 0.08, WOOD)
	# Frame: two uprights and the crossbeam.
	g.box(Vector3(-0.32, 0.0, -0.05), Vector3(-0.25, 0.92, 0.05), WOOD)
	g.box(Vector3(0.25, 0.0, -0.05), Vector3(0.32, 0.92, 0.05), WOOD)
	g.box(Vector3(-0.32, 0.8, -0.06), Vector3(0.32, 0.92, 0.06), WOOD)
	# The screw from the board up through the beam.
	g.rod(Vector3(0, fill + 0.04, 0), Vector3(0, 1.0, 0), 0.03, SCREW)
	# The crank bar through the screw head, turned by eighths, with handles.
	var ang := TAU * float(crank) / float(STEPS)
	var dir := Vector3(cos(ang), 0.0, sin(ang))
	g.box(Vector3(-0.04, 0.98, -0.04), Vector3(0.04, 1.04, 0.04), LASH)
	g.rod(Vector3(0, 1.01, 0) - dir * 0.26, Vector3(0, 1.01, 0) + dir * 0.26, 0.018, WOOD_DARK)
	for s in [-1.0, 1.0]:
		var h: Vector3 = Vector3(0, 1.01, 0) + dir * 0.25 * s
		g.rod(h, h + Vector3(0, 0.1, 0), 0.016, WOOD_DARK)
	return g.mesh()
