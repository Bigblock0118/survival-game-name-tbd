class_name MiningModels
extends RefCounted
## Chunky box ("voxel") models for the mining tools (Mining, 2026-12-18), in
## the look of Block's voxel item reference: the antler pick, the grooved
## stone maul and the plank sluice. `BOXES` are in centimetres (x0, y0, z0,
## x1, y1, z1, colour key); a tool stands with its grip at y = 0 and its head
## up +Y. Lying on the ground they are one-colour meshes (EntityViews scatter
## shapes, `mesh`); in the hand each colour is its own part (`build`). The
## icon generator (textures/generator/icons_mining_voxel.py) draws the same
## boxes, so keep the two in step.

const COLORS := {
	"antler": Color(0.78, 0.7, 0.56), "antler_d": Color(0.62, 0.54, 0.42), "tip": Color(0.88, 0.84, 0.74),
	"stone": Color(0.55, 0.53, 0.5), "stone_d": Color(0.44, 0.42, 0.4), "withy": Color(0.5, 0.52, 0.3), "withy_d": Color(0.4, 0.42, 0.24),
	"plank": Color(0.62, 0.5, 0.34), "plank_d": Color(0.5, 0.4, 0.27), "stick": Color(0.45, 0.36, 0.26), "cord": Color(0.6, 0.48, 0.32),
}

const BOXES := {
	# A red deer antler beam, its burr at the grip, the upper tines cut off
	# (a stub left), and the brow tine standing forward near the top as the pick.
	"antler_pick": [[-3, -3, -3, 3, 0, 3, "antler_d"], [-2, 0, -2, 2, 20, 2, "antler"], [-1.8, 20, -1.4, 2.2, 38, 2.6, "antler"],
		[-1.6, 38, -0.6, 2, 54, 3.4, "antler"], [-1.3, 54, 0, 1.7, 57, 3, "antler_d"], [-1, 34, 2.6, 1.2, 37, 6, "antler_d"],
		[-1.3, 46, 3.4, 1.5, 49.5, 12, "antler"], [-1, 46.5, 12, 1.2, 49, 17, "antler"], [-0.7, 47, 17, 0.9, 48.6, 20, "tip"]],
	# A heavy cobble pecked with a groove round its waist, a bent withy
	# twisted round the groove and down into a handle.
	"stone_maul": [[-1.6, 0, -1.2, 1.6, 30, 1.2, "withy"], [-2.2, 8, -1.8, 2.2, 10, 1.8, "withy_d"], [-2.2, 18, -1.8, 2.2, 20, 1.8, "withy_d"],
		[-7, 30, -5, 7, 34, 5, "stone"], [-6, 34, -4.2, 6, 36.5, 4.2, "stone_d"], [-6.6, 34, -4.8, 6.6, 36.5, -4.2, "withy"],
		[-6.6, 34, 4.2, 6.6, 36.5, 4.8, "withy"], [-7, 36.5, -5, 7, 42, 5, "stone"], [-5.5, 42, -4, 5.5, 44, 4, "stone_d"]],
	# A trough of planks: bottom, two sides, a splash board at the head and
	# stick riffles across the bottom.
	"plank_sluice": [[-18, 0, -60, 18, 3, 60, "plank"], [-20, 0, -60, -17, 16, 60, "plank_d"], [17, 0, -60, 20, 16, 60, "plank_d"],
		[-17, 3, -60, 17, 18, -57, "plank"], [-17, 3, -30, 17, 5, -27, "stick"], [-17, 3, -8, 17, 5, -5, "stick"],
		[-17, 3, 14, 17, 5, 17, "stick"], [-17, 3, 36, 17, 5, 39, "stick"], [-21, 6, -50, 21, 9, -47, "cord"], [-21, 6, 47, 21, 9, 50, "cord"]],
}

## Where the hand holds each tool (metres up from y = 0).
const GRIP := {"antler_pick": 0.08, "stone_maul": 0.06}

static func has_model(id: String) -> bool:
	return BOXES.has(id)


## One-colour mesh of the whole model (lying on the ground). Not cached
## here: EntityViews keeps one per scatter shape.
static func mesh(id: String) -> ArrayMesh:
	var boxes := []
	for b in BOXES[id]:
		boxes.append((b as Array).slice(0, 6))
	return PotModels.build_boxes(boxes)


## The model as parts of its own colours (in the hand), grip at the origin.
static func build(id: String) -> Node3D:
	var root := Node3D.new()
	var by := {}
	for b in BOXES[id]:
		var k := str(b[6])
		if not by.has(k):
			by[k] = []
		(by[k] as Array).append((b as Array).slice(0, 6))
	for k in by:
		var mi := MeshInstance3D.new()
		mi.mesh = PotModels.build_boxes(by[k])
		var m := StandardMaterial3D.new()
		m.albedo_color = COLORS.get(k, Color.GRAY)
		m.roughness = 1.0
		mi.material_override = m
		root.add_child(mi)
	root.position.y = -float(GRIP.get(id, 0.0))
	return root
