class_name BlazeViews
extends Node3D
## Draws the blazes cut into standing trees to mark a trail (TrailMarkers):
## a pale patch of bare wood on the trunk at its height, facing where it was
## cut from, greying with age and gone once grown over. Sits on the trunk as
## drawn (TreeBark.surface_at, as sap taps do). Reads only the entities, so it
## works the same on co-op clients. Visual only.
##
## Few trees carry a blaze, so it keeps their ids as entities are added,
## changed and removed instead of scanning every tree near the camera: each
## scan only measures those few.

const SCAN_EVERY_S := 0.5

var authority: GameAuthority
var entities: EntityManager
var focus_node: Node3D
var _blazed := {}    # tree id -> true, every tree with a blaze
var _nodes := {}     # tree id -> Node3D drawn
var _sigs := {}      # tree id -> signature drawn
var _timer := 0.0


func setup(a: GameAuthority, focus: Node3D) -> void:
	authority = a
	entities = a.entities
	focus_node = focus
	entities.entity_added.connect(_on_added)
	entities.entity_changed.connect(_note)
	entities.entity_removed.connect(_forget)
	entities.entities_reset.connect(_rescan)
	_rescan()


## Every tree with a blaze, from scratch (setup, a load).
func _rescan() -> void:
	_blazed.clear()
	for id in _nodes.keys():
		_forget(id)
	for e in entities.typed_shared("tree"):
		if not TrailMarkers.blazes(e).is_empty():
			_blazed[int(e["id"])] = true


func _on_added(id: int, _animate: bool) -> void:
	_note(id)


func _note(id: int) -> void:
	var e := entities.get_entity(id)
	if e.get("type", "") == "tree" and not TrailMarkers.blazes(e).is_empty():
		_blazed[id] = true
	elif _blazed.has(id):
		_blazed.erase(id)
		_forget(id)


func _forget(id: int) -> void:
	_blazed.erase(id)
	if _nodes.has(id):
		(_nodes[id] as Node).queue_free()
		_nodes.erase(id)
	_sigs.erase(id)


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0 or entities == null or focus_node == null:
		return
	_timer = SCAN_EVERY_S
	scan(WorldOrigin.world_of(focus_node))


## Build, rebuild or drop the blazes around p (also used by the smoke test).
func scan(p: Vector3) -> void:
	var range_m := float(TrailMarkers.cfg("blaze").get("view_m", 64.0))
	var now := authority.clock.hours
	for id in _blazed.keys():
		var e := entities.get_entity(id)
		var ep: Vector3 = e.get("pos", Vector3(INF, 0, INF))
		if e.is_empty() or Vector2(ep.x - p.x, ep.z - p.z).length() > range_m:
			if _nodes.has(id):
				(_nodes[id] as Node).queue_free()
				_nodes.erase(id)
				_sigs.erase(id)
			continue
		var sig := _sig(e, now)
		if _sigs.get(id, "") == sig:
			continue
		_sigs[id] = sig
		if _nodes.has(id):
			(_nodes[id] as Node).queue_free()
		var n := build(e, now)
		add_child(n)
		_nodes[id] = n


## Number of trees whose blazes are drawn (smoke test).
func drawn_count() -> int:
	return _nodes.size()


static func _sig(e: Dictionary, now: float) -> String:
	var parts: Array = []
	for b in TrailMarkers.blazes(e):
		parts.append("%.2f:%d" % [float(b[0]), roundi(TrailMarkers.blaze_age(float(b[1]), now) * 3.0)])
	return ",".join(parts)


## The trunk's drawn axis and radius at height h above the tree's foot: the
## pack tree's measured trunk (TreeBark), else the tree's own radius.
static func trunk_at(e: Dictionary, h: float) -> Dictionary:
	var s := TreeBark.surface_at(e, h)
	if not s.is_empty():
		return s
	var p: Vector3 = e["pos"]
	return {"axis": p + Vector3(0, h, 0), "r": float(e.get("radius", 0.2))}


## The tree's blazes, each on the trunk at the blaze height, turned to face
## the way it was cut from.
static func build(e: Dictionary, now: float) -> Node3D:
	var top := Node3D.new()
	top.name = "Blazes%d" % int(e["id"])
	var h := float(TrailMarkers.cfg("blaze").get("height_m", 1.5))
	var s := trunk_at(e, h)
	var ax: Vector3 = s["axis"]
	for b in TrailMarkers.blazes(e):
		var age := TrailMarkers.blaze_age(float(b[1]), now)
		if age > 1.0:
			continue   # grown over
		var mi := MeshInstance3D.new()
		mi.mesh = MarkerVoxels.blaze(float(s["r"]), age)
		mi.position = Vector3(ax.x, (e["pos"] as Vector3).y + h, ax.z)
		mi.rotation.y = float(b[0])
		top.add_child(mi)
	return top
