extends RefCounted
## Smoke checks for a band's small signs of life (Block, 2026-12-28;
## PeopleLife): their own breath, blinking, looking at whoever is near, camp
## work with props and the shadow under their feet. Found and run by itself
## (smoke_NAME.gd).


static func run(t) -> void:
	print("-- Camp people: breath, blink, looks, work and shadows")
	_phases(t)
	_activities(t)
	_body(t)


static func _phases(t) -> void:
	var breath := float(PlayerRig.cfg()["idle"]["breath_s"])
	var seen := []
	for id in range(100, 106):
		seen.append(PeopleLife.idle_phase(id))
	var apart := INF
	for i in seen.size():
		for j in i:
			var d: float = absf(seen[i] - seen[j])
			apart = minf(apart, minf(d, breath - d))
	t.check(apart > 0.15, "six people made together breathe apart (closest %.2f s)" % apart)


static func _person(role: String, id: int, t0: float) -> Dictionary:
	return {"id": id, "role": role, "t0": t0, "pos": Vector3.ZERO, "to": Vector3.ZERO,
		"fire": Vector3(0, 0, 1.4), "face": 0.0}


static func _activities(t) -> void:
	var by_fire := {}
	for role in ["hunter", "fisher", "gatherer", "elder", "toolmaker"]:
		var got := {}
		for i in 60:
			var a := PeopleLife.activity(_person(role, 7, float(i)), false, 1.4)
			got[a] = true
			by_fire[a] = true
		t.check(got.keys().all(func(k): return k in PeopleLife.ACTS), "%s does known things by the fire: %s" % [role, got.keys()])
	t.check(by_fire.has("stir") and by_fire.has("tend") and by_fire.has("sit_spear") and by_fire.has("sit_basket"),
		"by the fire they stir, tend and sit with their things by them: %s" % [by_fire.keys()])
	t.check(PeopleLife.activity(_person("hunter", 1, 0.0), true, 4.0) == "spear", "a hunter walks with a spear")
	t.check(PeopleLife.activity(_person("gatherer", 1, 0.0), false, 4.2) == "basket", "a gatherer away from the fire holds a basket")
	t.check(PeopleLife.activity(_person("smith", 1, 0.0), false, INF) == "", "the smith is left to the smithy")
	var turned := _person("elder", 1, 0.0)
	turned["face"] = PI
	t.check(PeopleLife.activity(turned, false, 1.4) == "", "someone turned from the fire isn't working at it")
	var same := _person("gatherer", 3, 12.5)
	t.check(PeopleLife.activity(same, false, 1.4) == PeopleLife.activity(same.duplicate(), false, 1.4), "the same visit picks the same work on every screen")


## The built body: props in the hands, the head toward a player, the shadow.
static func _body(t) -> void:
	var model := PlayerModel.build({}, Callable(), "male", {})
	var e := _person("hunter", 5, 0.0)
	var s := PeopleLife.new_state(5)
	for i in 40:
		PeopleLife.advance(s, "spear", 0.05)
	var p := PeopleLife.pose(s, {})
	ActionMotions.pose(model, "", 0.0, p["pose"])
	PeopleLife.hold(s, model, e)
	var spear := s["prop"] as Node3D
	var hand := PeopleLife._hand(s, model, "r")
	t.check(spear != null and spear.get_parent() == model, "the spear is held by the body")
	t.check(spear != null and Vector2(spear.position.x - hand.x, spear.position.z - hand.z).length() < 0.01
		and hand.y > 0.7 and hand.y < 1.3 and hand.z > 0.15, "its shaft runs through the hand in front of the hip (%s)" % [hand])
	for i in 40:
		PeopleLife.advance(s, "stir", 0.05)
	p = PeopleLife.pose(s, {})
	ActionMotions.pose(model, "", 0.0, p["pose"])
	PeopleLife.hold(s, model, e)
	var work := s["prop"] as Node3D
	t.check(work != null and work.get_node_or_null("pot") != null and work.get_node_or_null("stick") != null
		and model.get_children().filter(func(c): return c == work).size() == 1, "stirring has a pot and a stick, and the spear is put down")
	# A player 3 m ahead and to their left: the head turns that way.
	for i in 40:
		PeopleLife.advance(s, "", 0.05)
	for i in 60:
		p = PeopleLife.pose(s, {})
		ActionMotions.pose(model, "", 0.0, p["pose"])
		PeopleLife.turn_head(s, model, e, Vector3.ZERO, 0.05, [Vector3(2.0, 1.6, 2.0)], [], false)
	var neck := model.get_node("hips/torso/neck") as Node3D
	t.check(absf(rad_to_deg(neck.rotation.y) - 45.0) < 4.0, "their head turns to a player at 45 degrees (%.0f)" % rad_to_deg(neck.rotation.y))
	for i in 80:
		ActionMotions.pose(model, "", 0.0, {})
		PeopleLife.turn_head(s, model, e, Vector3.ZERO, 0.05, [Vector3(0.0, 1.6, -3.0)], [], true)
	t.check(absf(rad_to_deg(neck.rotation.y)) < 2.0, "a player right behind them turns no head")
	var blinks := 0
	var was := 0.0
	for i in 2400:
		PeopleLife.blink(s, model, 1.0 / 60.0)
		if float(s["shut"]) > 0.0 and was == 0.0:
			blinks += 1
		was = float(s["shut"])
	t.check(blinks >= 6 and blinks <= 14, "they blink every few seconds (%d in 40 s)" % blinks)
	var a := PeopleLife.shadow()
	var b := PeopleLife.shadow()
	t.check(a.mesh == b.mesh and a.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"everyone's foot shadow is one shared disc")
	a.free()
	b.free()
	model.free()
