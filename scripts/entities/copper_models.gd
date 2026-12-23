class_name CopperModels
extends RefCounted
## Chunky box ("voxel") models for copper working (cold-hammered native
## copper, moulds, castings, the first copper tools and the bellows), in the
## blocky voxel look Block asked for (2026-12-18). `BOXES` are in
## centimetres (x0, y0, z0, x1, y1, z1, colour key); a tool stands with its
## grip at y = 0 and its head up +Y, flat pieces lie in the x-z plane.
## Lying on the ground they are one-colour meshes (EntityViews scatter
## shapes, `mesh`); in the hand each colour is its own part (`build`). The
## icon generator (textures/generator/icons_copper_voxel.py in the project files) reads the BOXES block
## between the markers below, so the icons and the models stay the same.

const COLORS := {
	"cu": Color(0.76, 0.46, 0.27), "cu_d": Color(0.6, 0.34, 0.2), "cu_l": Color(0.88, 0.62, 0.4),
	"sn": Color(0.74, 0.75, 0.76), "sn_d": Color(0.58, 0.59, 0.61), "sn_l": Color(0.86, 0.87, 0.88),
	"wood": Color(0.62, 0.48, 0.32), "wood_d": Color(0.5, 0.38, 0.25), "cord": Color(0.64, 0.54, 0.38),
	"leather": Color(0.55, 0.4, 0.27), "leather_d": Color(0.44, 0.31, 0.2),
	"fclay": Color(0.84, 0.7, 0.54), "fclay_d": Color(0.6, 0.46, 0.34), "soot": Color(0.25, 0.22, 0.2),
	"sand": Color(0.74, 0.62, 0.45), "sand_d": Color(0.42, 0.33, 0.23), "sand_w": Color(0.8, 0.7, 0.54), "clay": Color(0.66, 0.42, 0.3), "clay_d": Color(0.4, 0.24, 0.17),
}

# BOXES-BEGIN
const BOXES := {
	"copper_awl": [[-0.5, 0, -0.5, 0.5, 8, 0.5, "cu_d"], [-0.4, 8, -0.4, 0.4, 12, 0.4, "cu"], [-0.25, 12, -0.25, 0.25, 15, 0.25, "cu_l"]],
	"copper_blade": [[-0.7, 0, -0.3, 0.7, 4, 0.3, "cu_d"], [-2.2, 4, -0.3, 2.2, 10, 0.3, "cu"], [-1.6, 10, -0.25, 1.6, 12.5, 0.25, "cu"], [-0.8, 12.5, -0.2, 0.8, 14, 0.2, "cu_l"], [1.6, 4, -0.35, 2.4, 12, 0.35, "cu_l"]],
	"copper_bead": [[-2.6, 0, -0.7, -1.2, 1.4, 0.7, "cu"], [-0.7, 0, -0.7, 0.7, 1.4, 0.7, "cu_l"], [1.2, 0, -0.7, 2.6, 1.4, 0.7, "cu_d"]],
	"copper_fishhook": [[-0.3, 0, -0.3, 0.3, 5, 0.3, "cu"], [-0.3, -0.6, -0.3, 2.2, 0, 0.3, "cu_d"], [1.6, 0, -0.3, 2.2, 2.4, 0.3, "cu"], [-0.7, 5, -0.3, 0.7, 5.6, 0.3, "cu_l"]],
	"copper_hook_line": [[-4, 0, -4, 4, 1, -3, "cord"], [-4, 0, 3, 4, 1, 4, "cord"], [-4, 0, -3, -3, 1, 3, "cord"], [3, 0, -3, 4, 1, 3, "cord"], [3.5, 0.2, 0, 7, 0.8, 0.6, "cord"], [7, 0, -0.3, 7.6, 0.6, 3, "cu"], [7.6, 0, 2.4, 9, 0.6, 3, "cu_d"]],
	"leather_bellows": [[-8, 0, -12, 8, 1, 12, "wood"], [-8, 7, -12, 8, 8, 12, "wood"], [-7, 1, -11, 7, 7, 10, "leather"], [-7.5, 3, -11.5, 7.5, 5, 10.5, "leather_d"], [-1, 3, 10, 1, 5, 22, "wood_d"], [-1.2, 8, -17, 1.2, 9, -12, "wood_d"], [-1.2, -1, -17, 1.2, 0, -12, "wood_d"]],
	"axe_mould": [[-8, 0, -12, 8, 5, 12, "sand"], [-1.5, 4.6, -8, 1.5, 5.1, -3, "sand_d"], [-2.5, 4.6, -3, 2.5, 5.1, 1, "sand_d"], [-3.5, 4.6, 1, 3.5, 5.1, 4, "sand_d"], [-4.5, 4.6, 4, 4.5, 5.1, 7, "sand_d"]],
	"chisel_mould": [[-8, 0, -12, 8, 5, 12, "sand"], [-1, 4.6, -9, 1, 5.1, 9, "sand_d"], [-1.5, 4.6, 7, 1.5, 5.1, 9, "sand_d"]],
	"knife_mould": [[-8, 0, -12, 8, 5, 12, "sand"], [-0.6, 4.6, -10, 0.6, 5.1, -5, "sand_d"], [-1.5, 4.6, -5, 1.5, 5.1, 6, "sand_d"], [-0.8, 4.6, 6, 0.8, 5.1, 9, "sand_d"]],
	"hoe_mould": [[-8, 0, -12, 8, 5, 12, "sand"], [-2, 4.6, -8, 2, 5.1, -3, "sand_d"], [-5, 4.6, -3, 5, 5.1, 6, "sand_d"]],
	"clay_mould": [[-6, 0, -9, 6, 4, 9, "clay"], [-1.5, 3.6, -6, 1.5, 4.1, 5, "clay_d"]],
	"cast_axe_head": [[-1.5, 0, -6, 1.5, 1.3, -2, "cu_d"], [-2.5, 0, -2, 2.5, 1.3, 2, "cu_d"], [-3.5, 0, 2, 3.5, 1.2, 5, "cu"], [-4.5, 0, 5, 4.5, 1, 7, "cu"], [-4, 0, 7, 4, 0.8, 8, "cu_l"]],
	"cast_chisel": [[-0.8, 0, -9, 0.8, 1, 7, "cu_d"], [-1.2, 0, 7, 1.2, 0.8, 9, "cu"]],
	"cast_knife_blade": [[-0.5, 0, -9, 0.5, 0.6, -5, "cu_d"], [-1.4, 0, -5, 1.4, 0.7, 5, "cu"], [-0.8, 0, 5, 0.8, 0.6, 8, "cu_l"]],
	"cast_hoe_blade": [[-2, 0, -7, 2, 1, -3, "cu_d"], [-5, 0, -3, 5, 0.9, 5, "cu"], [-5, 0, 5, 5, 0.7, 6, "cu_l"]],
	"copper_axe": [[-1.5, 0, -1.5, 1.5, 55, 1.5, "wood"], [-2, 40, -2, 2, 43, 2, "cord"], [-2, 50, -2, 2, 53, 2, "cord"], [-3, 43, -1, 1.5, 50, 1, "cu_d"], [1.5, 43, -1, 6, 50, 1, "cu"], [6, 41, -1, 10, 52, 1, "cu"], [10, 39, -1.1, 11.5, 54, 1.1, "cu_l"]],
	"copper_chisel": [[-0.7, 0, -0.5, 0.7, 13, 0.5, "cu_d"], [-1, 13, -0.4, 1, 16, 0.4, "cu"], [-1.1, 16, -0.2, 1.1, 17, 0.2, "cu_l"]],
	"copper_knife": [[-1, 0, -1, 1, 10, 1, "wood"], [-1.3, 8, -1.3, 1.3, 11, 1.3, "cord"], [-1.2, 11, -0.3, 1.2, 20, 0.3, "cu"], [-0.7, 20, -0.25, 0.7, 23, 0.25, "cu_l"]],
	"copper_hoe": [[-1.5, 0, -1.5, 1.5, 60, 1.5, "wood"], [-2, 52, -2, 2, 56, 2, "cord"], [-2, 56, -2, 2, 60, 4, "cu_d"], [1.5, 47, -5, 3, 60, 5, "cu"], [1.5, 44, -5, 3.2, 47, 5, "cu_l"]],
	"pick_mould": [[-8, 0, -12, 8, 5, 12, "sand"], [-1.5, 4.6, -10, 1.5, 5.1, 10, "sand_d"], [-2.5, 4.6, -2, 2.5, 5.1, 2, "sand_d"]],
	"adze_mould": [[-8, 0, -12, 8, 5, 12, "sand"], [-1.5, 4.6, -10, 1.5, 5.1, 3, "sand_d"], [-2, 4.6, 3, 2, 5.1, 8, "sand_d"], [-1.4, 4.6, 8, 1.4, 5.1, 8.8, "sand_d"], [-0.7, 4.6, 8.8, 0.7, 5.1, 9.4, "sand_d"]],
	"tong_jaws_mould": [[-8, 0, -12, 8, 5, 12, "sand"], [-4, 4.6, -9, -2, 5.1, 7, "sand_d"], [2, 4.6, -9, 4, 5.1, 7, "sand_d"], [-4, 4.6, 7, -1, 5.1, 9, "sand_d"], [1, 4.6, 7, 4, 5.1, 9, "sand_d"]],
	"cast_pick_head": [[-1, 0, -10, 1, 1.4, 10, "cu"], [-2, 0, -2, 2, 2, 2, "cu_d"], [-0.6, 0, -12, 0.6, 1, -10, "cu_l"], [-0.6, 0, 10, 0.6, 1, 12, "cu_l"]],
	"cast_adze_head": [[-1.5, 0, -10, 1.5, 1, 3, "cu_d"], [-2, 0, 3, 2, 1, 6, "cu"], [-2, 0.6, 6, 2, 1.8, 7.5, "cu"], [-2.6, 1.2, 7.5, 2.6, 2.6, 8.2, "cu_l"], [-1.8, 1.2, 8.2, 1.8, 2.6, 8.9, "cu_l"], [-0.9, 1.2, 8.9, 0.9, 2.6, 9.5, "cu_l"]],
	"cast_tong_jaws": [[-4, 0, -7, -2, 1.2, 5, "cu_d"], [2, 0, -7, 4, 1.2, 5, "cu_d"], [-4, 0, 5, -1, 1, 7, "cu"], [1, 0, 5, 4, 1, 7, "cu"]],
	"copper_pick": [[-1.5, 0, -1.5, 1.5, 60, 1.5, "wood"], [-2, 51, -2, 2, 55, 2, "cord"], [-2.5, 55, -3, 2.5, 61, 3, "cu_d"], [-1.8, 55.5, 3, 1.8, 60.5, 12, "cu"], [-1.2, 56.5, 12, 1.2, 59.5, 16, "cu_l"], [-1.8, 55.5, -12, 1.8, 60.5, -3, "cu"], [-1.2, 56.5, -16, 1.2, 59.5, -12, "cu_l"]],
	"copper_adze": [[-1.5, 0, -1.5, 1.5, 47, 1.5, "wood"], [-1.5, 44, 1.5, 1.5, 48, 5, "wood_d"], [-1.5, 46, 5, 1.5, 50, 9, "wood_d"], [-1.5, 47, 9, 1.5, 51, 12.5, "wood_d"], [-2, 38, -2, 2, 42, 2, "cord"], [-2.5, 36, 10, 2.5, 47, 12, "cu"], [-2.5, 29, 10.5, 2.5, 36, 12.5, "cu"], [-3.5, 27, 11, 3.5, 29, 13, "cu_l"], [-2.5, 25.5, 11, 2.5, 27, 13, "cu_l"], [-1.3, 24.3, 11, 1.3, 25.5, 13, "cu_l"], [-3, 45, 9.5, 3, 50, 13, "cord"]],
	"copper_tongs": [[-2.6, 0, -1, -0.8, 34, 1, "wood"], [0.8, 0, -1, 2.6, 34, 1, "wood"], [-3, 29, -1.3, 3, 33, 1.3, "cord"], [-3, 34, -1.2, -0.6, 44, 1.2, "cu_d"], [0.6, 34, -1.2, 3, 44, 1.2, "cu_d"], [-1.2, 44, -1.4, -0.1, 48, 1.4, "cu"], [0.1, 44, -1.4, 1.2, 48, 1.4, "cu"]],
	"furnace_lining": [[-16, 0, -16, 16, 3, 16, "fclay"], [-16, 3, -16, 16, 18, -12, "fclay"], [-16, 3, 12, 16, 18, 16, "fclay"], [-16, 3, -12, -12, 18, 12, "fclay"], [12, 3, -12, 16, 6, 12, "fclay"], [12, 10, -12, 16, 18, 12, "fclay"], [12, 6, -12, 16, 10, -3, "fclay"], [12, 6, 3, 16, 10, 12, "fclay"], [-16, 17, -16, 16, 18, 16, "fclay_d"], [-12, 3, -12, 12, 3.5, 12, "soot"]],
	"furnace_shaft": [[-14, 0, -14, 14, 40, -10, "fclay"], [-14, 0, 10, 14, 40, 14, "fclay"], [-14, 0, -10, -10, 40, 10, "fclay"], [10, 8, -10, 14, 40, 10, "fclay"], [10, 0, -10, 14, 8, -4, "fclay"], [10, 0, 4, 14, 8, 10, "fclay"], [-15, 38, -15, 15, 40, 15, "fclay_d"], [-10, 36, -10, 10, 37, 10, "soot"], [-15, 18, -15, 15, 20, 15, "fclay_d"]],
	"copper_cake": [[-5, 0, -5, 5, 1.5, 5, "cu_d"], [-4, 1.5, -4, 4, 2.8, 4, "cu"], [-2.5, 2.8, -2.5, 2.5, 3.5, 2.5, "cu_l"]],
	"tin_cake": [[-5, 0, -5, 5, 1.5, 5, "sn_d"], [-4, 1.5, -4, 4, 2.8, 4, "sn"], [-2.5, 2.8, -2.5, 2.5, 3.5, 2.5, "sn_l"]],
	"tin_piece": [[-1.2, 0, -2.4, 1.2, 1.2, 2.4, "sn_d"], [-1, 1.2, -2.2, 1, 2, 1.6, "sn"], [-1, 1.2, 1.6, 1, 1.6, 2.4, "sn_l"]],
	"tuyere": [[-2.5, 0, -9, 2.5, 5, 9, "fclay"], [-1, 1.5, -9.2, 1, 3.5, 9.2, "soot"], [-3, 0, 7, 3, 5.6, 9, "fclay_d"]],
	"hammer_mould": [[-8, 0, -12, 8, 5, 12, "sand"], [-1.5, 4.6, -8, 1.5, 5.1, -4, "sand_d"], [-2.5, 4.6, -4, 2.5, 5.1, 4, "sand_d"], [-3, 4.6, 4, 3, 5.1, 8, "sand_d"]],
	"cast_hammer_head": [[-1.5, 0, -8, 1.5, 3, -4, "cu_d"], [-2.5, 0, -4, 2.5, 4, 4, "cu"], [-3, 0, 4, 3, 4.5, 8, "cu_l"]],
	"copper_hammer": [[-1.2, 0, -1.2, 1.2, 34, 1.2, "wood"], [-1.7, 25, -1.7, 1.7, 29, 1.7, "cord"], [-2, 29, -4, 2, 34, 4, "cu"], [-2.4, 28.6, 4, 2.4, 34.4, 7.5, "cu_l"], [-1.4, 30, -7.5, 1.4, 33, -4, "cu_d"]],
	"whetstone": [[-1.6, 0, -7, 1.6, 2.2, 7, "sand"], [-1.2, 2.2, -5.5, 1.2, 2.4, 5.5, "sand_w"]]
}
# BOXES-END

## Where the hand holds each tool (metres up from y = 0).
const GRIP := {"copper_hammer": 0.06, "copper_pick": 0.12, "copper_adze": 0.1, "copper_tongs": 0.08, "copper_axe": 0.1, "copper_hoe": 0.12, "copper_knife": 0.04, "copper_awl": 0.03, "copper_chisel": 0.04, "copper_blade": 0.02, "leather_bellows": 0.0}
## Tools drawn in the hand.
const HELD := ["copper_hammer", "copper_pick", "copper_adze", "copper_tongs", "copper_awl", "copper_blade", "copper_axe", "copper_chisel", "copper_knife", "copper_hoe", "leather_bellows"]


static func has_model(id: String) -> bool:
	return BOXES.has(id)


static func has_held(id: String) -> bool:
	return HELD.has(id)


## One-colour mesh of the whole model (lying on the ground). Not cached
## here: EntityViews keeps one per scatter shape.
static func mesh(id: String) -> ArrayMesh:
	var boxes := []
	for b in BOXES[id]:
		boxes.append((b as Array).slice(0, 6))
	return PotModels.build_boxes(boxes)


## The model as parts of its own colours (in the hand), grip at the origin.
## metal: drawn cast in that metal instead of copper ("bronze": its copper
## parts recoloured, StoneLooks).
static func build(id: String, metal := "") -> Node3D:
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
		if metal != "" and str(k).begins_with("cu"):
			m.albedo_color = StoneLooks.recolour(m.albedo_color, metal)
		m.roughness = 0.6 if str(k).begins_with("cu") else 1.0
		m.metallic = 0.5 if str(k).begins_with("cu") else 0.0
		mi.material_override = m
		root.add_child(mi)
	root.position.y = -float(GRIP.get(id, 0.0))
	return root
