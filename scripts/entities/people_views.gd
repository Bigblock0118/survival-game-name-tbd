class_name PeopleViews
extends RefCounted
## The bands' people drawn near the camera (settlements, first test
## version; Settlements). Each is the player body (PlayerModel) in hides,
## with furs in the cold, its look from the band's record. Where a person
## is comes from the clock: a walk is one entity change (from, to, start and
## end hour), so every machine eases them along it without updates each
## frame; PlayerRig gives the walk and the sitting by the fire.
## Registered as a system view (Systems), one per EntityViews.

var clock: GameClock
var _shown := {}   # id -> {"node": Node3D, "model": Node3D, "rig": Dictionary, "e": Dictionary}


## The person's look, for EntityViews through the registry: the body is
## built here and eased along by `process`.
static func mesh_for(ev: EntityViews, e: Dictionary, root: Node3D, _mi: MeshInstance3D, _mat: StandardMaterial3D) -> Material:
	var v := ev.system_view(PeopleViews) as PeopleViews
	if v.clock == null:
		v.clock = ev.clock
	v.build(e, root)
	return null


static func prewarm() -> void:
	pass


func build(e: Dictionary, root: Node3D) -> void:
	var worn: Dictionary = (e.get("worn", {}) as Dictionary).duplicate(true)
	var model := PlayerModel.build(worn, Callable(), str(e.get("body", "male")), e.get("look", {}))
	model.rotation.y = float(e.get("yaw", 0.0))
	root.add_child(model)
	var h := clock.hours if clock != null else float(e.get("t1", 0.0))
	root.position = Settlements.pos_at(e, h)
	_shown[int(e["id"])] = {"node": root, "model": model, "rig": PlayerRig.new_state(), "e": e}


func forget(id: int) -> void:
	_shown.erase(id)


func clear() -> void:
	_shown.clear()


func is_empty() -> bool:
	return _shown.is_empty()


## Ease each person along their walk, turn them the way they go (or to the
## fire once there), and pose the body: walking, standing, or sitting by
## the fire after a while at it.
func process(delta: float, _ents: EntityManager, _cam_pos: Vector3, _has_cam: bool) -> void:
	if clock == null:
		return
	var h := clock.hours
	for id in _shown.keys():
		var s: Dictionary = _shown[id]
		var n = s["node"]
		if not is_instance_valid(n):
			_shown.erase(id)
			continue
		var root := n as Node3D
		var e: Dictionary = s["e"]
		var at := Settlements.pos_at(e, h)
		root.position = at
		var model := s["model"] as Node3D
		var walk := Settlements.walking(e, h)
		var yaw := float(e.get("yaw", 0.0)) if walk else float(e.get("face", e.get("yaw", 0.0)))
		model.rotation.y = lerp_angle(model.rotation.y, yaw, clampf(delta * 6.0, 0.0, 1.0))
		var fire: Vector3 = e.get("fire", Vector3.INF)
		var by_fire := not walk and fire != Vector3.INF and Vector2(at.x - fire.x, at.z - fire.z).length() < 2.2
		var r := PlayerRig.step(s["rig"], at, delta, by_fire, false)
		ActionMotions.pose(model, "", 0.0, r["pose"])
