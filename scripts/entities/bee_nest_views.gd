class_name BeeNestViews
extends Node3D
## Draws bee nests near the camera (Kyle's honeycomb plan, Block's answers
## 2026-12-21), in voxel cubes like every placed piece:
## - a wild bee tree's entrance: a narrow dark crack in the bark rimmed with
##   dark propolis, set into the trunk's surface at BeeNests.nest_pos, with
##   bees about it while a colony lives there (question 1040); made easier to
##   see from outside (Kyle, 2026-12-23): a longer crack with a lumpy
##   propolis lip standing out of the bark, a glimpse of comb inside, a
##   stain running down the bark, and bees flying in and out of it;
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
const WARM_BUDGET_US := 1500   # BeeForecast.warm_some's most a frame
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
	_fly_bees()
	if authority != null and focus_node != null:
		# The winters the nests foretell, worked out ahead a little each frame (BeeForecast).
		var t0 := Time.get_ticks_usec()
		BeeForecast.warm_some(authority.clock.hours, Climate.latitude_at(authority.world, WorldOrigin.world_of(focus_node)), FrameBudget.take(WARM_BUDGET_US))
		FrameBudget.spend(t0)
	_timer -= delta
	if _timer > 0.0 or entities == null or focus_node == null:
		return
	_timer = SCAN_EVERY_S
	scan(WorldOrigin.world_of(focus_node))


## Moves the drawn bees along their flights (looks only; a few dozen nodes).
func _fly_bees() -> void:
	var t := float(Time.get_ticks_msec()) * 0.001
	for id in _nodes:
		var n: Node3D = _nodes[id]
		var swarm := n.find_child("Bees", true, false) as Node3D
		if swarm == null:
			continue
		var spread := float(swarm.get_meta("spread"))
		for b: Node3D in swarm.get_children():
			var i := int(b.get_meta("i"))
			var p := _bee_at(i, spread, t)
			var ahead := _bee_at(i, spread, t + 0.05) - p
			b.position = p
			if ahead.length_squared() > 1e-8:
				b.rotation.y = atan2(ahead.x, ahead.z)   # head the way it flies


## Where bee i is at time t: most fly out from the entrance and back on a
## loop of their own, a few hover and wander just outside it.
static func _bee_at(i: int, spread: float, t: float) -> Vector3:
	var f := fmod(float(i) * 0.618, 1.0)
	var ang := float(i) * 2.399
	var ph := t * (0.35 + 0.25 * f) + f * 7.0
	if i % 4 == 0:
		# hovering at the entrance
		return Vector3(sin(ph * 2.3 + ang) * 0.06, 0.05 * sin(ph * 3.1), 0.05 + 0.03 * absf(cos(ph * 1.7)))
	var out := absf(sin(ph))   # 0 at the entrance, 1 at the far end of the loop
	var rr := spread * (0.35 + 0.65 * f) * out
	return Vector3(sin(ang + ph * 0.4) * rr, 0.12 * sin(ph * 1.9 + ang) * out + 0.02 * sin(ph * 9.0), 0.03 + absf(cos(ang)) * rr * 0.8 + 0.25 * spread * out)


## Rebuild the nests around p (also used by the smoke test).
func scan(p: Vector3) -> void:
	var seen := {}
	var warm := BeeForecast.warm(authority.clock.hours, Climate.latitude_at(authority.world, p))
	for e in entities.within_xz(p, RANGE_M, ["tree", "beehive", "log"]):
		if not warm and e.get("type", "") != "log" and _nodes.has(int(e["id"])):
			seen[int(e["id"])] = true   # keep what is drawn until this year's winter is worked out
			continue
		if not warm and e.get("type", "") != "log":
			continue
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


## Where a wild nest sits on the trunk as it is drawn: a pack oak's trunk
## is the model's, widened or slimmed toward its radius (TreeGirth) and set
## off its foot by the model's own axis, so the bare `radius` left the nest
## hanging in the air beside big oaks (Kyle, 2026-12-24). Measured as sap
## taps and blazes are (TreeBark.surface_at); BeeNests.nest_pos for a tree
## built by TreeModels.
static func drawn_nest_pos(e: Dictionary) -> Vector3:
	var h := BeeNests.nest_height(e)
	var s := TreeBark.surface_at(e, h)
	if s.is_empty():
		return BeeNests.nest_pos(e)
	var ang := BeeNests.nest_angle(e)
	var ax: Vector3 = s["axis"]
	var r: float = s["r"]
	return Vector3(ax.x + sin(ang) * r, (e["pos"] as Vector3).y + h, ax.z + cos(ang) * r)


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
			var sealed := seal_stage(a, e)
			if not BeeNests.cap_open(a, e):
				return "" if sealed == 0 else "s%d" % sealed
			return "h%d:%d" % [Bees.combs(a, e), sealed]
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
			root.position = drawn_nest_pos(e)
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
				_add_bees(root, 28 if not BeeNests.is_open(e) else 12, 0.5 if not BeeNests.is_open(e) else 0.3)
		"beehive":
			var sealed := seal_stage(a, e)
			if sealed > 0:
				top.add_child(_seal_node(str(e["stack"]["item"]), e["pos"], sealed))
			if not BeeNests.cap_open(a, e):
				return top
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


## How far a kept colony has walled its entrance down with propolis before
## the winter (BeeForecast.seal, Kyle's question 3013): 0 none, 1 a little,
## 2 partly, 3 to a narrow slit.
static func seal_stage(a: GameAuthority, e: Dictionary) -> int:
	if not Bees.bees_in(a, e):
		return 0
	var s := BeeForecast.seal(a.clock.hours, e, Bees.latitude(a, e))
	if s <= 0.0:
		return 0
	return clampi(1 + int(s * 3.0), 1, 3)


## Where a kept hive's entrance is: the dark cells of its voxel model, or
## (the clay tube, open at its front end) low in the middle of that end.
## {pos, yaw (the way the entrance faces), w, h}.
static func entrance(item: String) -> Dictionary:
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for b in VoxelItems.boxes(item):
		var bx: Array = b
		if bx.size() < 9 or float(bx[6]) + float(bx[7]) + float(bx[8]) >= 130.0:
			continue
		lo = lo.min(Vector3(float(bx[0]), float(bx[1]), float(bx[2])))
		hi = hi.max(Vector3(float(bx[3]), float(bx[4]), float(bx[5])))
	var bb := VoxelItems.box_bounds(item)
	if lo.x == INF or bb.size == Vector3.ZERO:
		var front := 0.25 if bb.size == Vector3.ZERO else bb.end.z
		var y0 := 0.0 if bb.size == Vector3.ZERO else bb.position.y
		return {"pos": Vector3(0.0, y0 + 0.05, front), "yaw": 0.0, "w": 0.06, "h": 0.05}
	var back := absf(lo.z - bb.position.z) < absf(hi.z - bb.end.z)
	var c := (lo + hi) * 0.5
	return {"pos": Vector3(c.x, c.y, lo.z if back else hi.z), "yaw": PI if back else 0.0,
		"w": hi.x - lo.x, "h": hi.y - lo.y}


static func _seal_node(item: String, at: Vector3, stage: int) -> Node3D:
	var en := entrance(item)
	var w := snappedf(float(en["w"]), 0.01)
	var h := snappedf(float(en["h"]), 0.01)
	var n := VoxelShapes.cached_node("bees.seal%d_%d_%d" % [stage, roundi(w * 100.0), roundi(h * 100.0)], _seal_mesh.bind(stage, w, h))
	n.position = at + (en["pos"] as Vector3)
	n.rotation.y = float(en["yaw"])
	return n


## Propolis walled across a kept hive's entrance, w by h, facing +z: lumps
## from either side and a lip round it, leaving a gap that narrows with
## `stage` to a slit.
static func _seal_mesh(stage: int, w: float, h: float) -> Mesh:
	var g := VoxelShapes.new(CELL * 0.5, true)
	var hw := w * 0.5 + 0.012
	var hh := h * 0.5 + 0.01
	var gap := w * 0.5 * (1.0 - 0.3 * float(stage))
	g.box(Vector3(-hw, -hh, -0.004), Vector3(-gap, hh, 0.012), PROPOLIS)
	g.box(Vector3(gap, -hh, -0.004), Vector3(hw, hh, 0.012), PROPOLIS)
	g.box(Vector3(-hw, hh - 0.012, -0.004), Vector3(hw, hh, 0.014), PROPOLIS)
	if stage >= 2:
		g.ball(Vector3(-gap - 0.006, 0.0, 0.012), 0.014, PROPOLIS, Vector3(0.8, 1.6, 0.6))
		g.ball(Vector3(gap + 0.006, 0.0, 0.012), 0.014, PROPOLIS, Vector3(0.8, 1.6, 0.6))
	return g.mesh()


## Comb slabs side by side, ~3.5 cm apart centre to centre (wild combs).
static func _add_combs(root: Node3D, n: int, at: Vector3, upright_in_hive: bool) -> void:
	for i in n:
		var slab := VoxelShapes.cached_node("bees.slab", _slab_mesh.bind(false))
		var x := (float(i) - float(n - 1) * 0.5) * 0.035
		slab.position = at + Vector3(x, 0.0 if upright_in_hive else -0.02, 0.0)
		slab.rotation.y = PI * 0.5   # the comb's face across the opening, its edge toward you
		root.add_child(slab)


static func _add_bees(root: Node3D, n: int, spread: float) -> void:
	var swarm := Node3D.new()
	swarm.name = "Bees"
	swarm.set_meta("spread", spread)
	root.add_child(swarm)
	for i in n:
		var b := VoxelShapes.cached_node("bees.bee", _bee_mesh)
		b.set_meta("i", i)
		b.position = _bee_at(i, spread, 0.0)
		b.rotation.y = float(i) * 4.8
		swarm.add_child(b)


## One bee in voxels, a little over life size so it reads at a few metres:
## a striped amber body and pale wings. Shared by every bee.
static func _bee_mesh() -> Mesh:
	var g := VoxelShapes.new(0.005, true)
	# body 2 cm long
	g.box(Vector3(-0.0075, 0.0, -0.01), Vector3(0.0075, 0.01, 0.01), Color8(196, 140, 40))
	g.box(Vector3(-0.0075, 0.0, -0.0025), Vector3(0.0075, 0.01, 0.0025), BEE)
	g.box(Vector3(-0.0075, 0.0, 0.0075), Vector3(0.0075, 0.01, 0.0125), BEE)
	g.box(Vector3(-0.015, 0.01, -0.005), Vector3(-0.0025, 0.015, 0.005), Color8(214, 218, 222))
	g.box(Vector3(0.0025, 0.01, -0.005), Vector3(0.015, 0.015, 0.005), Color8(214, 218, 222))
	return g.mesh()


## The entrance: a long dark crack with a lumpy propolis lip standing out of
## the bark, a glimpse of comb inside near its top, and a darker stain of
## propolis and wax running down the bark below it.
static func _crack_mesh() -> Mesh:
	var g := VoxelShapes.new(CELL * 0.5, true)
	g.box(Vector3(-0.045, -0.4, -0.03), Vector3(0.045, -0.14, 0.012), PROPOLIS)
	g.ball(Vector3(0.0, 0.0, 0.0), 0.075, PROPOLIS, Vector3(1.0, 2.8, 0.6))
	g.clear_box(Vector3(-0.025, -0.17, -0.005), Vector3(0.025, 0.17, 0.08))
	g.box(Vector3(-0.025, -0.17, -0.06), Vector3(0.025, 0.17, -0.01), [DARK])
	g.box(Vector3(-0.022, 0.05, -0.03), Vector3(0.022, 0.16, -0.005), WAX)
	g.box(Vector3(-0.03, -0.18, 0.0), Vector3(0.03, -0.16, 0.05), WAX)
	return g.mesh()


## The opened hollow: a dark oval hole with a pale fresh-cut rim.
static func _hollow_mesh() -> Mesh:
	var g := VoxelShapes.new(CELL, true)
	g.ball(Vector3(0.0, 0.0, -0.02), 0.13, CUT_WOOD, Vector3(0.95, 1.55, 0.3))
	g.clear_box(Vector3(-0.1, -0.17, -0.2), Vector3(0.1, 0.17, 0.2))
	g.box(Vector3(-0.1, -0.17, -0.14), Vector3(0.1, 0.17, -0.1), [DARK])
	return g.mesh()


## The nest in an opened hollow (Kyle, 2026-12-23): propolis lining the
## hollow's back and sides, old darkened wax at the roof where the combs
## hang, and across the front a lumpy skin of old comb edges and propolis
## with a ragged hole broken through it, wider at each `stage` (combs taken).
static func _nest_mesh(stage: int) -> Mesh:
	var g := VoxelShapes.new(CELL * 0.5, true)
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
	var g := VoxelShapes.new(CELL, true)
	g.box(Vector3(-0.2, -0.02, -0.12), Vector3(0.2, 0.02, 0.12), [DARK])
	for i in 6:
		var x := -0.2 + 0.08 * float(i)
		g.box(Vector3(x, 0.0, -0.14), Vector3(x + 0.04, 0.06 + 0.02 * float(i % 3), -0.1), CUT_WOOD)
		g.box(Vector3(x + 0.02, 0.0, 0.1), Vector3(x + 0.06, 0.05 + 0.02 * float((i + 1) % 3), 0.14), CUT_WOOD)
	return g.mesh()


## One comb slab: a thin wax plate, capped honey above, brood lower down
## (or all brood when `brood`).
static func _slab_mesh(brood: bool) -> Mesh:
	var g := VoxelShapes.new(0.01, true)
	var hgt := 0.22
	var split := 0.08 if not brood else hgt
	g.box(Vector3(-0.07, -hgt * 0.5, -0.01), Vector3(0.07, -hgt * 0.5 + split, 0.01), BROOD)
	if not brood:
		g.box(Vector3(-0.07, -hgt * 0.5 + split, -0.01), Vector3(0.07, hgt * 0.5, 0.01), WAX)
		g.box(Vector3(-0.06, hgt * 0.5 - 0.03, -0.011), Vector3(0.06, hgt * 0.5 - 0.02, 0.011), HONEY)
	return g.mesh()


## A kept hive's bark cap set aside.
static func _cap_mesh() -> Mesh:
	var g := VoxelShapes.new(CELL, true)
	g.tube(Vector3(0.0, -0.02, 0.0), Vector3(0.0, 0.02, 0.0), 0.17, 0.17, BARK_CAP)
	return g.mesh()
