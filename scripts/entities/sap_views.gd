class_name SapViews
extends Node3D
## Draws sap taps (SapTaps) on standing birches near the camera: the carved
## spout on the trunk and, when one hangs there, the container under it with
## the sap in it at its level. One small node per tapped tree, rebuilt when
## its tap changes. Reads only the entities, so it works the same on co-op
## clients. Visual only.

const RANGE_M := 40.0
const SCAN_EVERY_S := 0.5
const SAP_COLOUR := Color(0.86, 0.84, 0.72, 0.85)
const WOOD := Color(0.69, 0.55, 0.38)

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
	scan(focus_node.global_position)


## Rebuild the taps around p (also used by the smoke test).
func scan(p: Vector3) -> void:
	var seen := {}
	for e in entities.within_xz(p, RANGE_M, ["tree"]):
		if not SapTaps.tapped(e):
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
	var v = SapTaps.vessel(e)
	if v == null:
		return "spout"
	return "%s:%.2f" % [v["item"], WaterContainers.water_l(v) + SapTaps.gain_l(e, now)]


## The spout and anything hanging from it, placed on the tree's trunk.
static func build(e: Dictionary, now: float) -> Node3D:
	var root := Node3D.new()
	root.name = "SapTap%d" % int(e["id"])
	var at := SapTaps._spout_pos(e)
	root.position = at
	var wood := StandardMaterial3D.new()
	wood.albedo_color = WOOD
	# The spout: a split stick driven in, sloping down and out from the bark.
	var spout := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.025, 0.012, 0.13)
	spout.mesh = sm
	spout.material_override = wood
	spout.rotation = Vector3(deg_to_rad(12.0), 0.0, 0.0)
	spout.position = Vector3(0.0, -0.005, 0.045)
	root.add_child(spout)
	var v = SapTaps.vessel(e)
	if v == null:
		return root
	# The container hung on a cord just below the spout's lip, as a bark
	# cylinder sized by what it holds, its look colour from the data.
	var cap := WaterContainers.capacity(v["item"])
	var r := clampf(0.05 * pow(cap, 0.33), 0.05, 0.14)
	var hgt := clampf(0.09 * pow(cap, 0.33), 0.08, 0.3)
	var look: Array = GameData.item(v["item"]).get("look", {}).get("color", [0.84, 0.8, 0.7])
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(float(look[0]), float(look[1]), float(look[2]))
	var cup := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r * 0.85
	cm.height = hgt
	cup.mesh = cm
	cup.material_override = bark
	var centre := Vector3(0.0, -0.06 - hgt * 0.5, 0.1 + r * 0.6)
	cup.position = centre
	root.add_child(cup)
	var cord := MeshInstance3D.new()
	var cdm := BoxMesh.new()
	cdm.size = Vector3(0.006, 0.07, 0.006)
	cord.mesh = cdm
	cord.material_override = wood
	cord.position = Vector3(0.0, -0.035, 0.06)
	root.add_child(cord)
	var fill := (WaterContainers.water_l(v) + SapTaps.gain_l(e, now)) / maxf(0.001, cap)
	if fill > 0.01:
		var sap := MeshInstance3D.new()
		var sp := CylinderMesh.new()
		sp.top_radius = r * 0.92
		sp.bottom_radius = r * 0.92
		sp.height = 0.004
		sap.mesh = sp
		var sm2 := StandardMaterial3D.new()
		sm2.albedo_color = SAP_COLOUR
		sap.material_override = sm2
		sap.position = centre + Vector3(0.0, -hgt * 0.5 + hgt * minf(fill, 0.97), 0.0)
		root.add_child(sap)
	return root
