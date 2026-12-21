class_name HoistVoxels
extends RefCounted
## A hoist as voxel cubes (Hoists; Block's voxel rule): the pulley block on
## its strop at the top (under a pole tripod's lashing, its three legs
## spread to the ground, when it stands on one), the rope's fall down to the hook and its free end
## down to the ground, the hook (with the lower pulley of a block and
## tackle) and what hangs on it: a sack of goods or a slung log. The pulley,
## hook, load and a 1 m length of rope are shared meshes; the rope lengths
## and the hook's height are node transforms, so hauling only moves nodes
## (restyle) and a new load redraws it.

const CELL := 0.025
const SHELL := [Color8(168, 128, 84), Color8(154, 116, 76), Color8(178, 138, 92)]
const SHEAVE := [Color8(132, 98, 62), Color8(120, 88, 56)]
const ROPE := [Color8(196, 168, 112), Color8(176, 148, 96), Color8(158, 130, 84)]
const HOOK := [Color8(120, 88, 56), Color8(104, 76, 48)]
const SACK := [Color8(150, 132, 98), Color8(138, 120, 88), Color8(160, 142, 106)]
const BARK := [Color8(92, 70, 50), Color8(80, 60, 42), Color8(104, 80, 56)]
const FREE_X := 0.1   # the free end runs down beside the hook's fall
const FALL_GAP := 0.08   # a block and tackle's two falls, either side of the middle


## How tall the load on the hook stands.
static func load_h(e: Dictionary) -> float:
	if e.has("log"):
		return float((e["log"] as Dictionary).get("radius", 0.2)) * 2.0
	return 0.35 if not (e.get("goods", []) as Array).is_empty() else 0.0


## The sling between the hook and the load's top.
static func load_gap(e: Dictionary) -> float:
	return 0.3 if e.has("log") else 0.12 if not (e.get("goods", []) as Array).is_empty() else 0.0


static func _load_key(e: Dictionary) -> String:
	if e.has("log"):
		var lg: Dictionary = e["log"]
		return "log.%d.%d" % [roundi(float(lg.get("length", 1.0)) * 10.0), roundi(float(lg.get("radius", 0.2)) * 40.0)]
	return "%d.%s" % [Hoists.pulleys(e), "goods" if not (e.get("goods", []) as Array).is_empty() else "empty"]


static func pulley_mesh() -> Mesh:
	return VoxelShapes.cached("hoist.pulley", _pulley)


static func _pulley() -> Mesh:
	var g := VoxelShapes.new(CELL)
	g.box(Vector3(-0.025, -0.02, -0.025), Vector3(0.025, 0.0, 0.025), ROPE)   # the strop up to what it hangs from
	g.box(Vector3(-0.08, -0.22, -0.05), Vector3(0.08, -0.02, 0.05), SHELL)
	g.box(Vector3(-0.06, -0.24, -0.06), Vector3(0.06, -0.04, 0.06), SHEAVE)
	g.box(Vector3(-0.02, -0.15, -0.075), Vector3(0.02, -0.11, 0.075), HOOK)   # the axle pin
	return g.mesh()


static func _rope() -> Mesh:
	var g := VoxelShapes.new(CELL)
	g.box(Vector3(-0.0125, -1.0, -0.0125), Vector3(0.0125, 0.0, 0.0125), ROPE)
	return g.mesh()


## The hook, its top at the origin, hanging down; with the lower pulley
## of a block and tackle above it.
## A tripod leg: a pole 1 m long, its top at the origin, down along -Y
## (scaled to the leg's length).
static func _leg() -> Mesh:
	var g := VoxelShapes.new(CELL)
	g.box(Vector3(-0.04, -1.0, -0.04), Vector3(0.04, 0.0, 0.04), BARK)
	return g.mesh()


## The lashing round the tripod's crossed poles, the pulley's strop under it.
static func _lashing() -> Mesh:
	var g := VoxelShapes.new(CELL)
	g.box(Vector3(-0.09, -0.05, -0.09), Vector3(0.09, 0.1, 0.09), ROPE)
	g.box(Vector3(-0.025, -0.05, -0.025), Vector3(0.025, 0.0, 0.025), ROPE)
	return g.mesh()


## The tripod's legs and lashing under `root` (at the apex): each leg runs
## from a little above the lashing, where the poles cross, to its foot.
static func _tripod(root: Node3D, e: Dictionary) -> void:
	var p: Vector3 = e["pos"]
	var leg := VoxelShapes.cached("hoist.leg", _leg)
	var top := Vector3(0.0, 0.18, 0.0)
	var i := 0
	for f in ((e.get("tripod", {}) as Dictionary).get("feet", []) as Array):
		var v: Vector3 = (f as Vector3) - p - top
		var length := v.length()
		if length < 0.1:
			continue
		var yv := -v / length
		var xv := yv.cross(Vector3(0, 0, 1))
		if xv.length() < 0.01:
			xv = yv.cross(Vector3(1, 0, 0))
		xv = xv.normalized()
		var zv := xv.cross(yv).normalized()
		var n := _mi(root, "leg_%d" % i, leg)
		n.transform = Transform3D(Basis(xv, yv * length, zv), top)
		i += 1
	_mi(root, "lashing", VoxelShapes.cached("hoist.lashing", _lashing))


static func _hook(tackle: bool) -> Mesh:
	var g := VoxelShapes.new(CELL)
	var y := 0.0
	if tackle:
		g.box(Vector3(-0.07, -0.18, -0.045), Vector3(0.07, 0.0, 0.045), SHELL)
		g.box(Vector3(-0.05, -0.2, -0.05), Vector3(0.05, -0.02, 0.05), SHEAVE)
		y = -0.18
	g.box(Vector3(-0.02, y - 0.12, -0.02), Vector3(0.02, y, 0.02), HOOK)
	g.box(Vector3(-0.02, y - 0.16, -0.02), Vector3(0.08, y - 0.12, 0.02), HOOK)
	g.box(Vector3(0.06, y - 0.16, -0.02), Vector3(0.1, y - 0.08, 0.02), HOOK)
	return g.mesh()


static func hook_h(tackle: bool) -> float:
	return 0.34 if tackle else 0.16


static func _sack() -> Mesh:
	var g := VoxelShapes.new(CELL)
	g.box(Vector3(-0.2, 0.0, -0.18), Vector3(0.2, 0.3, 0.18), SACK)
	g.box(Vector3(-0.12, 0.3, -0.1), Vector3(0.12, 0.35, 0.1), SACK)
	g.box(Vector3(-0.0125, 0.35, -0.0125), Vector3(0.0125, 0.47, 0.0125), ROPE)   # tied up to the hook
	return g.mesh()


static func _log(length: float, r: float) -> Mesh:
	var g := VoxelShapes.new(CELL)
	g.box(Vector3(-length * 0.5, 0.0, -r), Vector3(length * 0.5, r * 2.0, r), BARK)
	for x in [-length * 0.25, length * 0.25]:   # the sling round it, up to the hook
		g.box(Vector3(x - 0.03, r * 2.0, -0.03), Vector3(x + 0.03, r * 2.0 + 0.04, 0.03), ROPE)
		g.rod(Vector3(x, r * 2.0 + 0.03, 0.0), Vector3(0.0, r * 2.0 + 0.3, 0.0), CELL * 0.5, ROPE)
	return g.mesh()


static func _load_mesh(e: Dictionary) -> Mesh:
	if e.has("log"):
		var lg: Dictionary = e["log"]
		var length := snappedf(float(lg.get("length", 1.0)), 0.1)
		var r := snappedf(float(lg.get("radius", 0.2)), 0.025)
		return VoxelShapes.cached("hoist.log.%d.%d" % [roundi(length * 10.0), roundi(r * 40.0)], _log.bind(length, r))
	if not (e.get("goods", []) as Array).is_empty():
		return VoxelShapes.cached("hoist.sack", _sack)
	return null


static func _mi(root: Node3D, name: String, mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	if mesh != null:
		mi.material_override = mesh.surface_get_material(0)
	root.add_child(mi)
	return mi


static func mesh_hook(_ev: EntityViews, e: Dictionary, root: Node3D, mi: MeshInstance3D, _mat: StandardMaterial3D) -> Material:
	mi.mesh = pulley_mesh()
	var tackle := Hoists.pulleys(e) >= 2
	var rope := VoxelShapes.cached("hoist.rope", _rope)
	_mi(root, "free_end", rope)
	_mi(root, "fall_a", rope)
	if tackle:
		_mi(root, "fall_b", rope)
	if e.has("tripod"):
		_tripod(root, e)
	var hook := Node3D.new()
	hook.name = "hook"
	root.add_child(hook)
	_mi(hook, "hook_mesh", VoxelShapes.cached("hoist.hook.%d" % int(tackle), _hook.bind(tackle)))
	var lm := _load_mesh(e)
	if lm != null:
		_mi(hook, "load", lm)
	root.set_meta("load_key", _load_key(e))
	_place(root, e)
	return mi.mesh.surface_get_material(0)


## Move the hook and stretch the ropes to the hoist's state.
static func _place(root: Node3D, e: Dictionary) -> void:
	var p: Vector3 = e["pos"]
	var tackle := Hoists.pulleys(e) >= 2
	var lh := load_h(e)
	var gap := load_gap(e)
	var hook_top := float(e.get("hook", 0.0)) - p.y + lh + gap + hook_h(tackle)   # the hook's top, below the pulley
	var hook := root.get_node_or_null("hook") as Node3D
	if hook != null:
		hook.position = Vector3(0.0, hook_top, 0.0)
		var hm := hook.get_node_or_null("hook_mesh") as Node3D
		if hm != null:
			hm.position = Vector3.ZERO
		var ld := hook.get_node_or_null("load") as Node3D
		if ld != null:
			ld.position = Vector3(0.0, -hook_h(tackle) - gap - lh, 0.0)
	var fall := maxf(-0.24 - hook_top, 0.02)
	for n in ["fall_a", "fall_b"]:
		var f := root.get_node_or_null(n) as Node3D
		if f == null:
			continue
		var x := 0.0 if not tackle else (-FALL_GAP if n == "fall_a" else FALL_GAP)
		f.position = Vector3(x, -0.24, 0.0)
		f.scale = Vector3(1.0, fall, 1.0)
	var free := root.get_node_or_null("free_end") as Node3D
	if free != null:
		free.position = Vector3(FREE_X, -0.12, 0.0)
		free.scale = Vector3(1.0, maxf(p.y - 0.12 - float(e.get("bottom", p.y - 1.0)), 0.02), 1.0)


## Hauling only moves the hook: keep the node unless the load changed.
static func restyle(ev: EntityViews, e: Dictionary) -> bool:
	var root := ev._nodes.get(int(e.get("id", -1))) as Node3D
	if root == null or str(root.get_meta("load_key", "")) != _load_key(e):
		return false
	_place(root, e)
	return true
