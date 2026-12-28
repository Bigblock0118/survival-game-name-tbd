class_name PeopleViews
extends RefCounted
## The bands' people drawn near the camera (settlements, first test
## version; Settlements). Each is the player body (PlayerModel) in hides,
## with furs in the cold, its look from the band's record. Where a person
## is comes from the clock: a walk is one entity change (from, to, start and
## end hour), so every machine eases them along it without updates each
## frame; PlayerRig gives the walk and the sitting by the fire.
## Registered as a system view (Systems), one per EntityViews.

const SWING_S := 0.6   # how long a person's blow is drawn, real seconds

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
	_shown[int(e["id"])] = {"node": root, "model": model, "rig": PlayerRig.new_state(), "e": e, "held": ""}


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
		var r := PlayerRig.step(s["rig"], at, delta, by_fire and not Fighters.in_fight(e), false)
		_show_weapon(s, model, e)
		var motion := ""
		var mt := 0.0
		if e.has("swing_h"):
			var mo := ActionMotions.pick(Fighters.weapon_of(e), "swing", str(e.get("swing", "blow")))
			var dur := Fighters.game_h(ActionMotions.duration(mo, SWING_S))
			var into := h - float(e["swing_h"])
			if into >= 0.0 and into < dur:
				motion = mo
				mt = into / dur
		ActionMotions.pose(model, motion, mt, r["pose"])


## A fighting person, and every bandit, holds their weapon in the right hand
## (HeldModels, as other players' tools are drawn).
func _show_weapon(s: Dictionary, model: Node3D, e: Dictionary) -> void:
	var want := Fighters.weapon_of(e) if Fighters.in_fight(e) or str(e.get("type", "")) == Bandits.TYPE else ""
	if want == str(s.get("held", "")):
		return
	s["held"] = want
	var hand := model.get_node_or_null("hips/torso/shoulder_r/elbow_r/held") as Node3D
	if hand == null:
		var el := model.get_node_or_null("hips/torso/shoulder_r/elbow_r") as Node3D
		if el == null:
			return
		hand = Node3D.new()   # placed as other players' held tools are (RemotePlayers)
		hand.name = "held"
		hand.position = RemotePlayers.HELD_POS
		hand.rotation_degrees = RemotePlayers.HELD_ROT
		el.add_child(hand)
	for c in hand.get_children():
		hand.remove_child(c)
		c.queue_free()
	if want == "":
		return
	var w := HeldModels.build(want, PlayerModel.material)
	if w != null:
		hand.add_child(w)
