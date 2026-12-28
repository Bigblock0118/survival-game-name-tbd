class_name PeopleViews
extends RefCounted
## The bands' people drawn near the camera (settlements, first test
## version; Settlements). Each is the player body (PlayerModel) in hides,
## with furs in the cold, its look from the band's record. Where a person
## is comes from the clock: a walk is one entity change (from, to, start and
## end hour), so every machine eases them along it without updates each
## frame; PlayerRig gives the walk and the sitting by the fire, and
## PeopleLife the rest: their own breath and blink, where they look, what
## they hold and the shadow under them.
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
	var id := int(e["id"])
	var rig := PlayerRig.new_state()
	rig["t"] = PeopleLife.idle_phase(id)
	var shadow := PeopleLife.shadow()
	root.add_child(shadow)
	_shown[id] = {"node": root, "model": model, "rig": rig, "e": e, "life": PeopleLife.new_state(id), "shadow": shadow}


func forget(id: int) -> void:
	_shown.erase(id)


func clear() -> void:
	_shown.clear()


func is_empty() -> bool:
	return _shown.is_empty()


## Ease each person along their walk, turn them the way they go (or to the
## fire once there), and pose the body: walking, standing, sitting by the
## fire after a while at it, or at their work.
func process(delta: float, _ents: EntityManager, cam_pos: Vector3, has_cam: bool) -> void:
	if clock == null:
		return
	var h := clock.hours
	var eyes := _eyes(cam_pos, has_cam)
	var heads := []
	for s: Dictionary in _shown.values():
		if is_instance_valid(s["node"]):
			heads.append((s["node"] as Node3D).position + Vector3(0, float((s["life"] as Dictionary)["head_y"]), 0))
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
		var fire_d := Vector2(at.x - fire.x, at.z - fire.z).length() if fire != Vector3.INF else INF
		var life: Dictionary = s["life"]
		PeopleLife.advance(life, PeopleLife.activity(e, walk, fire_d), delta)
		var by_fire := not walk and fire_d < 2.2 and PeopleLife.may_sit(life)
		var r := PlayerRig.step(s["rig"], at, delta, by_fire, false)
		var p := PeopleLife.pose(life, r["pose"])
		ActionMotions.pose(model, str(p["motion"]), float(p["t"]), p["pose"], {}, 1.0, p["leave"])
		PeopleLife.turn_head(life, model, e, at, delta, eyes, heads, walk)
		PeopleLife.blink(life, model, delta)
		PeopleLife.hold(life, model, e)
		PeopleLife.spread_shadow(life, model, s["shadow"])


## The eyes a person might meet: this screen's camera and the other players'.
func _eyes(cam_pos: Vector3, has_cam: bool) -> Array:
	var out := []
	if has_cam:
		out.append(cam_pos)
	for s: Dictionary in _shown.values():
		var n: Variant = s["node"]
		if is_instance_valid(n) and (n as Node3D).is_inside_tree():
			for body: Node3D in (n as Node3D).get_tree().get_nodes_in_group(PeopleLife.PLAYER_BODIES):
				out.append(WorldOrigin.world_of(body) + Vector3(0, 1.6, 0))
			break
	return out
