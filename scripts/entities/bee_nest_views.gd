class_name BeeNestViews
extends Node3D
## Draws bee nests near the camera (Kyle's honeycomb plan, Block's answers
## 2026-12-21), in voxel cubes like every placed piece:
## - a wild bee tree's entrance: a narrow dark crack in the bark rimmed with
##   dark propolis, set into the trunk's surface at BeeNests.nest_pos, with
##   bees about it while a colony lives there (question 1040);
## - once cut open (question 1041), the hollow with its fresh-cut rim and one
##   comb slab per comb left, capped honey above and brood below, set in the
##   nest itself (Kyle, 2026-12-23): propolis lining the hollow, old dark wax
##   at the roof where the combs hang, and a lumpy skin of old comb and
##   propolis across the front, broken open wider with each comb taken;
## - a kept hive with its cap lifted: its combs standing in the open top and
##   the bark cap leant against it (question 1044);
## - a felled bee tree's broken hollow on the log, combs spilling out, angry
##   bees about it (question 1045).
## One small node per nest, rebuilt when what it shows changes. Reads only
## the entities, so it works the same on co-op clients. Visual only.

const RANGE_M := 40.0
const NEST_STAGES := 5   # how far the nest's front skin is broken open
const SCAN_EVERY_S := 0.5
const CELL := 0.02
const DARK := Color(0.06, 0.045, 0.035)
const PROPOLIS := [Color8(70, 44, 24), Color8(88, 56, 30), Color8(60, 38, 20)]
const CUT_WOOD := [Color8(198, 164, 112), Color8(182, 148, 98), Color8(210, 178, 128)]
const WAX := [Color8(226, 190, 96), Color8(214, 176, 82), Color8(232, 200, 110)]
const HONEY := [Color8(206, 128, 26), Color8(190, 112, 20)]
const BROOD := [Color8(176, 132, 78), Color8(196, 156, 100), Color8(222, 204, 160)]
const OLD_WAX := [Color8(150, 112, 52), Color8(142, 104, 46), Color8(160, 120, 58)]
const BEE := Color(0.2, 0.15, 0.06)
const BARK_CAP := [Color8(214, 204, 180), Color8(190, 178, 152)]

var authority: GameAuthority
var entities: EntityManager
var focus_node: Node3D
var _nodes := {}     # entity id -> Node3D
var _sigs := {}      # entity id -> signature drawn
var _timer := 0.0


func setup(a: GameAuthority, focus: Node3D) -> void:
	authority = a
	entities = a.entities
	focus_node = focus


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0 or entities == null or focus_node == null:
		return
	_timer = SCAN_EVERY_S
	scan(focus_node.global_position)


## Rebuild the nests around p (also used by the smoke test).
func scan(p: Vector3) -> void:
	var seen := {}
	for e in entities.within_xz(p, RANGE_M, ["tree", "beehive", "log"]):
		var sig := _sig(authority, e)
		if sig == "":
			continue
		var id := int(e["id"])
		seen[id] = true
		if _sigs.get(id, "") == sig:
			continue
		_sigs[id] = sig
		if _nodes.has(id):
			(_nodes[id] as Node).queue_free()
		var n := build(authority, e)
		add_child(n)
		_nodes[id] = n
	for k in _nodes.keys():
		if not seen.has(k):
			(_nodes[k] as Node).queue_free()
			_nodes.erase(k)
			_sigs.erase(k)


## Number of nests drawn (smoke test).
func nest_count() -> int:
	return _nodes.size()


## What a nest shows now, or "" when there is nothing to draw.
static func _sig(a: GameAuthority, e: Dictionary) -> String:
	match str(e.get("type", "")):
		"tree":
			if not Bees.has_hive(e):
				return ""
			return "t%d:%d:%d" % [int(BeeNests.is_open(e)), Bees.combs(a, e), int(Bees.bees_in(a, e))]
		"beehive":
			if not BeeNests.cap_open(a, e):
				return ""
			return "h%d" % Bees.combs(a, e)
		"log":
			var n := BeeNests.log_nest(e)
			if n.is_empty():
				return ""
			return "l%d:%d:%d" % [int(n.get("combs", 0)), int(n.get("brood", false)), int(BeeNests.angry(a, e))]
	return ""


static func build(a: GameAuthority, e: Dictionary) -> Node3D:
	var top := Node3D.new()
	top.name = "BeeNest%d" % int(e["id"])
	match str(e.get("type", "")):
		"tree":
			var root := Node3D.new()
			root.position = BeeNests.nest_pos(e)
			root.rotation.y = BeeNests.nest_angle(e)
			top.add_child(root)
			if BeeNests.is_open(e):
				root.add_child(VoxelShapes.cached_node("bees.hollow", _hollow_mesh))
				var left := Bees.combs(a, e)
				var stage := clampi(Bees.max_combs(e) - left, 0, NEST_STAGES - 1)
				if left == 0:
					stage = NEST_STAGES - 1
				root.add_child(VoxelShapes.cached_node("bees.nest%d" % stage, _nest_mesh.bind(stage)))
				_add_combs(root, left, Vector3(0.0, 0.0, -0.06), false)
			else:
				root.add_child(VoxelShapes.cached_node("bees.crack", _crack_mesh))
			if Bees.bees_in(a, e):
				_add_bees(root, 8, 0.22)
		"beehive":
			var h := VoxelItems.box_bounds(str(e["stack"]["item"]))
			var hgt := 0.45 if h.size == Vector3.ZERO else h.end.y
			var root := Node3D.new()
			root.position = (e["pos"] as Vector3) + Vector3(0.0, hgt - 0.08, 0.0)
			top.add_child(root)
			_add_combs(root, Bees.combs(a, e), Vector3.ZERO, true)
			var cap := VoxelShapes.cached_node("bees.cap", _cap_mesh)
			cap.position = (e["pos"] as Vector3) + Vector3(0.3, 0.16, 0.0)
			cap.rotation.z = -1.1
			top.add_child(cap)
		"log":
			var n := BeeNests.log_nest(e)
			var root := Node3D.new()
			root.position = BeeNests.log_nest_pos(e) + Vector3(0.0, float(e.get("radius", 0.3)) * 0.8, 0.0)
			var dir: Vector3 = e.get("dir", Vector3.FORWARD)
			root.rotation.y = atan2(dir.x, dir.z)
			top.add_child(root)
			root.add_child(VoxelShapes.cached_node("bees.broken", _broken_mesh))
			var c := int(n.get("combs", 0)) + (1 if bool(n.get("brood", false)) else 0)
			for i in c:
				var is_brood: bool = i == c - 1 and bool(n.get("brood", false))
				var slab := VoxelShapes.cached_node("bees.slab_brood" if is_brood else "bees.slab", _slab_mesh.bind(is_brood))
				slab.position = Vector3(-0.12 + 0.07 * i, 0.03, 0.04 * float(i % 2))
				slab.rotation = Vector3(1.2, 0.3 * float(i % 3), 0.0)
				root.add_child(slab)
			if BeeNests.angry(a, e):
				_add_bees(root, 14, 0.45)
	return top


## Comb slabs side by side, ~3.5 cm apart centre to centre (wild combs).
static func _add_combs(root: Node3D, n: int, at: Vector3, upright_in_hive: bool) -> void:
	for i in n:
		var slab := VoxelShapes.cached_node("bees.slab", _slab_mesh.bind(false))
		var x := (float(i) - float(n - 1) * 0.5) * 0.035
		slab.position = at + Vector3(x, 0.0 if upright_in_hive else -0.02, 0.0)
		slab.rotation.y = PI * 0.5   # the comb's face across the opening, its edge toward you
		root.add_child(slab)


static func _add_bees(root: Node3D, n: int, spread: float) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = BEE
	var bm := BoxMesh.new()
	bm.size = Vector3(0.012, 0.009, 0.018)
	for i in n:
		var b := MeshInstance3D.new()
		b.mesh = bm
		b.material_override = mat
		var ang := float(i) * 2.399
		var rr := spread * (0.35 + 0.65 * fmod(float(i) * 0.618, 1.0))
		b.position = Vector3(sin(ang) * rr, 0.08 * sin(float(i) * 1.7) + 0.02 * float(i % 3), 0.06 + absf(cos(ang)) * rr * 0.6)
		b.rotation.y = ang * 2.0
		root.add_child(b)


## The narrow entrance: a dark crack rimmed with propolis, flush with the bark.
static func _crack_mesh() -> Mesh:
	var g := VoxelShapes.new(CELL * 0.5)
	g.box(Vector3(-0.025, -0.09, -0.03), Vector3(0.025, 0.09, 0.012), PROPOLIS)
	g.box(Vector3(-0.012, -0.075, -0.03), Vector3(0.012, 0.075, 0.016), [DARK])
	return g.mesh()


## The opened hollow: a dark oval hole with a pale fresh-cut rim.
static func _hollow_mesh() -> Mesh:
	var g := VoxelShapes.new(CELL)
	g.ball(Vector3(0.0, 0.0, -0.02), 0.13, CUT_WOOD, Vector3(0.95, 1.55, 0.3))
	g.clear_box(Vector3(-0.1, -0.17, -0.2), Vector3(0.1, 0.17, 0.2))
	g.box(Vector3(-0.1, -0.17, -0.14), Vector3(0.1, 0.17, -0.1), [DARK])
	return g.mesh()


## The nest in an opened hollow (Kyle, 2026-12-23): propolis lining the
## hollow's back and sides, old darkened wax at the roof where the combs
## hang, and across the front a lumpy skin of old comb edges and propolis
## with a ragged hole broken through it, wider at each `stage` (combs taken).
static func _nest_mesh(stage: int) -> Mesh:
	var g := VoxelShapes.new(CELL * 0.5)
	g.box(Vector3(-0.095, -0.16, -0.135), Vector3(0.095, 0.16, -0.115), PROPOLIS)
	g.box(Vector3(-0.1, -0.16, -0.135), Vector3(-0.085, 0.16, 0.0), PROPOLIS)
	g.box(Vector3(0.085, -0.16, -0.135), Vector3(0.1, 0.16, 0.0), PROPOLIS)
	g.ball(Vector3(0.0, 0.135, -0.06), 0.05, OLD_WAX, Vector3(1.8, 0.55, 1.4))
	var r := 0.055 + 0.009 * float(stage)
	var k0 := g.at(Vector3(-0.09, -0.155, 0.008))
	var k1 := g.at(Vector3(0.09, 0.155, 0.028))
	for x in range(k0.x, k1.x + 1):
		for y in range(k0.y, k1.y + 1):
			for z in range(k0.z, k1.z + 1):
				var k := Vector3i(x, y, z)
				var c := g.centre(k)
				var h := absi((x * 73856093) ^ (y * 19349663) ^ (stage * 83492791))
				# Patches of two cells, so the skin reads as lumps, not speckle.
				var hp := absi(((x >> 1) * 73856093) ^ ((y >> 1) * 19349663))
				# A ragged hole broken through the middle, wider as combs go.
				var q := pow(c.x / r, 2.0) + pow((c.y + 0.01) / (r * 1.7), 2.0)
				if q < 1.0 + 0.5 * (float(h % 7) / 6.0 - 0.5):
					continue
				if z == k1.z and (hp % 3 == 0 or q < 1.6):
					continue
				g.put(k, OLD_WAX if hp % 5 < 3 else PROPOLIS)
	return g.mesh()


## A broken hollow on a felled log: splintered fresh wood round a dark gap.
static func _broken_mesh() -> Mesh:
	var g := VoxelShapes.new(CELL)
	g.box(Vector3(-0.2, -0.02, -0.12), Vector3(0.2, 0.02, 0.12), [DARK])
	for i in 6:
		var x := -0.2 + 0.08 * float(i)
		g.box(Vector3(x, 0.0, -0.14), Vector3(x + 0.04, 0.06 + 0.02 * float(i % 3), -0.1), CUT_WOOD)
		g.box(Vector3(x + 0.02, 0.0, 0.1), Vector3(x + 0.06, 0.05 + 0.02 * float((i + 1) % 3), 0.14), CUT_WOOD)
	return g.mesh()


## One comb slab: a thin wax plate, capped honey above, brood lower down
## (or all brood when `brood`).
static func _slab_mesh(brood: bool) -> Mesh:
	var g := VoxelShapes.new(0.01)
	var hgt := 0.22
	var split := 0.08 if not brood else hgt
	g.box(Vector3(-0.07, -hgt * 0.5, -0.01), Vector3(0.07, -hgt * 0.5 + split, 0.01), BROOD)
	if not brood:
		g.box(Vector3(-0.07, -hgt * 0.5 + split, -0.01), Vector3(0.07, hgt * 0.5, 0.01), WAX)
		g.box(Vector3(-0.06, hgt * 0.5 - 0.03, -0.011), Vector3(0.06, hgt * 0.5 - 0.02, 0.011), HONEY)
	return g.mesh()


## A kept hive's bark cap set aside.
static func _cap_mesh() -> Mesh:
	var g := VoxelShapes.new(CELL)
	g.tube(Vector3(0.0, -0.02, 0.0), Vector3(0.0, 0.02, 0.0), 0.17, 0.17, BARK_CAP)
	return g.mesh()
