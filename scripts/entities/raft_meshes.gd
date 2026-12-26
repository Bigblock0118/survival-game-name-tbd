class_name RaftMeshes
extends RefCounted
## How EntityViews draws a log raft (Boats; Kyle, 2026-12-24): its logs laid
## side by side in the blocky voxel style (VoxelShapes, 5 cm cells), bark on
## the outside and pale cut ends, two cross poles near the ends lashed down
## with rope wrapped round each log. Built facing +Z (the front), its bottom
## at y = 0, one shared mesh per log count, length, thickness and colour.

const CELL := 0.05


## A node drawing raft `e` (its logs, length and radius, and its wood).
static func node(e: Dictionary) -> MeshInstance3D:
	var logs := clampi(int(e.get("logs", 5)), 2, 8)
	var length := snappedf(float(e.get("length", 2.5)), 0.25)
	var r := snappedf(float(e.get("radius", 0.15)), 0.05)
	var wood := EntityViews.item_color(e["item"]) if e.has("item") else Color(0.55, 0.42, 0.27)
	var key := "raft.%d.%s.%s.%s" % [logs, length, r, wood.to_html(false)]
	return VoxelShapes.cached_node(key, func() -> Mesh: return build(logs, length, r, wood))


static func build(logs: int, length: float, r: float, wood: Color) -> Mesh:
	return shape(logs, length, r, wood).mesh()


## Its cells (also dumped into the ground model by tools/items/boat_cells.gd).
static func shape(logs: int, length: float, r: float, wood: Color) -> VoxelShapes:
	var g := VoxelShapes.new(CELL)
	var bark: Array = [wood.darkened(0.12), wood.darkened(0.22), wood.darkened(0.05), wood.darkened(0.3)]
	var cut: Array = [wood.lightened(0.25), wood.lightened(0.18)]
	var pole: Array = [wood.darkened(0.2), wood.darkened(0.28)]
	var rope: Array = [Color(0.62, 0.52, 0.34), Color(0.55, 0.45, 0.29)]
	var span := logs * r * 2.0
	var x0 := -span * 0.5 + r
	var half := length * 0.5
	for i in logs:
		var x := x0 + i * r * 2.0
		# Each log a little longer or shorter than its neighbours, as cut.
		var l := half - (0.05 * float((i * 7) % 3))
		g.rod(Vector3(x, r, -l), Vector3(x, r, l), r * 0.97, bark)
		g.rod(Vector3(x, r, l - CELL), Vector3(x, r, l), r * 0.8, cut)
		g.rod(Vector3(x, r, -l), Vector3(x, r, -l + CELL), r * 0.8, cut)
	var top := r * 2.0 + 0.04
	for zz in [-half + 0.3, half - 0.3]:
		var z: float = zz
		g.rod(Vector3(-span * 0.5 - 0.05, top, z), Vector3(span * 0.5 + 0.05, top, z), 0.045, pole)
		for i in logs:
			var x := x0 + i * r * 2.0
			# A wrap of rope over the pole and round the log, both sides of it.
			for s in [-0.08, 0.08]:
				g.box(Vector3(x - r * 0.7, top - 0.05, z + s - 0.02), Vector3(x + r * 0.7, top + 0.06, z + s + 0.02), rope)
	return g
