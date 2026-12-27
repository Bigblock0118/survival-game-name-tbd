class_name LadderVoxels
extends RefCounted
## A hung rope ladder as voxel cubes (RopeLadders; Block's voxel rule): two
## laid ropes down the face with stick rungs knotted between them, the ropes
## running back over the edge to a peg driven into the top. Built with the
## top edge at the origin and hanging out toward +z (the entity's yaw turns
## it on the node). One mesh per length, in half-metre steps.

const CELL := 0.025
const ROPE := [Color8(196, 168, 112), Color8(176, 148, 96), Color8(158, 130, 84)]
const KNOT := [Color8(150, 124, 80), Color8(138, 112, 72)]
const RUNG := [Color8(150, 112, 74), Color8(138, 102, 66), Color8(160, 122, 82)]
const PEG := [Color8(120, 88, 56), Color8(104, 76, 48)]
const HALF_W := 0.2
const FACE_Z := 0.04


const POLE := [Color8(170, 132, 90), Color8(158, 120, 80), Color8(180, 142, 98)]
const WOOD_PEG := [Color8(196, 168, 124), Color8(178, 150, 108)]


static func mesh(e: Dictionary) -> Mesh:
	var steps := maxi(1, roundi(float(e.get("len", 1.0)) * 2.0))
	var rung := float(RopeLadders.cfg().get("rung_m", 0.4))
	if RopeLadders.is_wooden(RopeLadders.item_of(e)):
		return VoxelShapes.cached("ladder.wood.%d.%d" % [steps, roundi(rung * 100.0)], _build_wood.bind(float(steps) * 0.5, rung))
	return VoxelShapes.cached("ladder.%d.%d" % [steps, roundi(rung * 100.0)], _build.bind(float(steps) * 0.5, rung))


static func mesh_hook(_ev: EntityViews, e: Dictionary, _root: Node3D, mi: MeshInstance3D, _mat: StandardMaterial3D) -> Material:
	mi.mesh = mesh(e)
	mi.rotation.y = float(e.get("yaw", 0.0))
	return mi.mesh.surface_get_material(0) if mi.mesh != null else null


static func _build(length: float, rung: float) -> Mesh:
	var g := VoxelShapes.new(CELL)
	var r := CELL * 0.9
	for s in [-1.0, 1.0]:
		var x: float = HALF_W * s
		# Down the face, a little out from it so it doesn't sink into the ground.
		g.rod(Vector3(x, 0.02, FACE_Z), Vector3(x, -length + 0.02, FACE_Z), r, ROPE)
		# Straight back over the edge to the peg.
		g.box(Vector3(x - 0.012, 0.0, -0.32), Vector3(x + 0.012, 0.04, FACE_Z), ROPE)
	# The peg, driven in a hand's width back from the edge, its head showing,
	# with both ropes tied across it.
	g.box(Vector3(-0.04, 0.0, -0.37), Vector3(0.04, 0.14, -0.29), PEG)
	g.box(Vector3(-HALF_W - 0.02, 0.0, -0.35), Vector3(HALF_W + 0.02, 0.05, -0.31), KNOT)
	# Rungs from just under the edge to the foot, each knotted at both ends.
	var y := -0.25
	while y > -length + 0.05:
		g.box(Vector3(-HALF_W - 0.04, y - 0.02, FACE_Z - 0.02), Vector3(HALF_W + 0.04, y + 0.02, FACE_Z + 0.03), RUNG)
		for s in [-1.0, 1.0]:
			var x: float = HALF_W * s
			g.box(Vector3(x - 0.03, y - 0.04, FACE_Z - 0.03), Vector3(x + 0.03, y + 0.04, FACE_Z + 0.04), KNOT)
		y -= rung
	return g.mesh()


## The wooden ladder: two square pole rails down the face, rungs pegged through
## them (a pale peg end at each rail), the rails running back over the edge to
## two pegs driven into the top.
static func _build_wood(length: float, rung: float) -> Mesh:
	var g := VoxelShapes.new(CELL)
	for s in [-1.0, 1.0]:
		var x: float = HALF_W * s
		g.box(Vector3(x - 0.035, -length + 0.02, FACE_Z - 0.01), Vector3(x + 0.035, 0.02, FACE_Z + 0.07), POLE)
		g.box(Vector3(x - 0.035, 0.0, -0.3), Vector3(x + 0.035, 0.07, FACE_Z + 0.07), POLE)
		g.box(Vector3(x - 0.02, 0.0, -0.37), Vector3(x + 0.02, 0.12, -0.31), WOOD_PEG)
	var y := -0.25
	while y > -length + 0.05:
		g.box(Vector3(-HALF_W - 0.04, y - 0.03, FACE_Z + 0.0), Vector3(HALF_W + 0.04, y + 0.03, FACE_Z + 0.06), RUNG)
		for s in [-1.0, 1.0]:
			var x: float = HALF_W * s
			g.box(Vector3(x - 0.012, y - 0.012, FACE_Z + 0.06), Vector3(x + 0.012, y + 0.012, FACE_Z + 0.08), WOOD_PEG)
		y -= rung
	return g.mesh()
