class_name SapViews
extends Node3D
## Draws sap taps (SapTaps) on standing birches near the camera: the carved
## spout on the trunk and, when one hangs there, the container under it with
## the sap in it at its level. One small node per tapped tree, rebuilt when
## its tap changes, and the healed scars of old bores (Block, question 265:
## a dark, puckered oval on the white bark). Spout and scars sit on the
## trunk as drawn (TreeBark; Block, question 1030). Reads only the entities,
## so it works the same on co-op clients. Visual only.

const RANGE_M := 40.0
const SCAN_EVERY_S := 0.5
const SCAR := Color(0.2, 0.17, 0.15)
## Size of the voxel cubes taps are drawn in.
const CELL := 0.015
const WOOD_TONES := [Color8(176, 136, 92), Color8(204, 172, 128), Color8(160, 122, 82)]
const CORD_TONES := [Color8(196, 164, 112), Color8(164, 132, 86)]

var authority: GameAuthority
var entities: EntityManager
var focus_node: Node3D
var _nodes := {}     # tree id -> Node3D
var _sigs := {}      # tree id -> signature drawn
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
	scan(WorldOrigin.world_of(focus_node))


## Rebuild the taps around p (also used by the smoke test).
func scan(p: Vector3) -> void:
	var seen := {}
	for e in entities.within_xz(p, RANGE_M, ["tree"]):
		if not SapTaps.tapped(e) and SapTaps.scars(e).is_empty():
			continue
		var id := int(e["id"])
		seen[id] = true
		var now := authority.clock.hours
		var sig := _sig(e, now)
		if _sigs.get(id, "") == sig:
			continue
		_sigs[id] = sig
		if _nodes.has(id):
			(_nodes[id] as Node).queue_free()
		var n := build(e, now)
		add_child(n)
		_nodes[id] = n
	for k in _nodes.keys():
		if not seen.has(k):
			(_nodes[k] as Node).queue_free()
			_nodes.erase(k)
			_sigs.erase(k)


## Number of taps drawn (smoke test).
func tap_count() -> int:
	return _nodes.size()


static func _sig(e: Dictionary, now: float) -> String:
	var scars := str(SapTaps.scars(e))
	if not SapTaps.tapped(e):
		return "scars" + scars
	var v = SapTaps.vessel(e)
	if v == null:
		return "spout" + scars
	return "%s:%.2f%s" % [v["item"], WaterContainers.water_l(v) + SapTaps.gain_l(e, now), scars]


## The spout and anything hanging from it, placed on the tree's trunk.
static func build(e: Dictionary, now: float) -> Node3D:
	var top := Node3D.new()
	top.name = "SapTap%d" % int(e["id"])
	_add_scars(top, e)
	if not SapTaps.tapped(e):
		return top
	var root := Node3D.new()
	top.add_child(root)
	var at := TreeBark.bore_pos(e, float(e["tap"].get("ang", 0.0)))   # on the drawn trunk (question 1030)
	root.position = at
	root.rotation.y = float(e["tap"].get("ang", 0.0))
	# The spout: a split stick driven in, sloping down and out from the bark,
	# in voxel cubes like every placed piece (Block, question 961).
	root.add_child(VoxelShapes.cached_node("sap.spout", _spout_mesh))
	var v = SapTaps.vessel(e)
	if v == null:
		return top
	# The container hung on a cord just below the spout's lip, a bark cup
	# sized by what it holds in its look colour from the data, the sap in it
	# filled up to its level a cell at a time.
	var item := str(v["item"])
	var cap := WaterContainers.capacity(item)
	var r := clampf(0.05 * pow(cap, 0.33), 0.05, 0.14)
	var hgt := clampf(0.09 * pow(cap, 0.33), 0.08, 0.3)
	var centre := Vector3(0.0, -0.06 - hgt * 0.5, 0.1 + r * 0.6)
	var cup := VoxelShapes.cached_node("sap.cup." + item, _cup_mesh.bind(item, r, hgt))
	cup.position = centre
	root.add_child(cup)
	root.add_child(VoxelShapes.cached_node("sap.cord", _cord_mesh))
	var fill := (WaterContainers.water_l(v) + SapTaps.gain_l(e, now)) / maxf(0.001, cap)
	var rows := floori(minf(fill, 0.97) * hgt / CELL)
	if fill > 0.01:
		rows = maxi(rows, 1)
		var sap := VoxelShapes.cached_node("sap.level.%s.%d" % [item, rows], _sap_mesh.bind(r, hgt, rows))
		sap.position = centre
		root.add_child(sap)
	return top


static func _spout_mesh() -> Mesh:
	var g := VoxelShapes.new(0.01)
	g.rod(Vector3(0.0, 0.004, -0.015), Vector3(0.0, -0.024, 0.11), 0.008, WOOD_TONES)
	return g.mesh()


## The cord a container hangs from, off the spout.
static func _cord_mesh() -> Mesh:
	var g := VoxelShapes.new(0.01)
	g.rod(Vector3(0.0, -0.006, 0.06), Vector3(0.0, -0.07, 0.06), 0.003, CORD_TONES)
	return g.mesh()


## A bark cup standing round the origin, hgt tall, radius r at its rim.
static func _cup_mesh(item: String, r: float, hgt: float) -> Mesh:
	var look: Array = GameData.item(item).get("look", {}).get("color", [0.84, 0.8, 0.7])
	var c := Color(float(look[0]), float(look[1]), float(look[2]))
	var tones := [c, c.darkened(0.08), c.lightened(0.06), c]
	var rim := c.darkened(0.35)
	var g := VoxelShapes.new(CELL)
	var lo := Vector3(0.0, -hgt * 0.5, 0.0)
	var hi := Vector3(0.0, hgt * 0.5, 0.0)
	g.tube(lo, hi, r * 0.85, r, tones, CELL, false, true)
	# A laced rim band round the top.
	g.ring(hi - Vector3(0.0, CELL, 0.0), Vector3.UP, r - CELL * 0.5, CELL * 0.5, rim)
	return g.mesh()


## The sap in a cup of radius r and height hgt, rows cells deep.
static func _sap_mesh(r: float, hgt: float, rows: int) -> Mesh:
	var g := VoxelShapes.new(CELL)
	var lo := Vector3(0.0, -hgt * 0.5 + CELL, 0.0)
	var top := minf(-hgt * 0.5 + CELL * (rows + 1), hgt * 0.5 - CELL)
	if top <= lo.y:
		top = lo.y + CELL
	g.tube(lo, Vector3(0.0, top, 0.0), r * 0.85 - CELL, r * 0.92 - CELL, [Color8(219, 214, 184), Color8(208, 202, 170)])
	return g.mesh()


## Healed bores: a flat dark oval pressed onto the bark at each scar's angle.
static func _add_scars(top: Node3D, e: Dictionary) -> void:
	var list := SapTaps.scars(e)
	if list.is_empty():
		return
	for ang in list:
		var m := VoxelShapes.cached_node("sap.scar", _scar_mesh)
		m.position = TreeBark.bore_pos(e, float(ang))
		m.rotation.y = float(ang)
		top.add_child(m)


static func _scar_mesh() -> Mesh:
	var g := VoxelShapes.new(0.01)
	g.ball(Vector3.ZERO, 0.035, [SCAR, SCAR.lightened(0.1)], Vector3(1.0, 1.43, 0.3))
	return g.mesh()
