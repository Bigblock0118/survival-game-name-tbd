extends RefCounted
## Smoke checks for burns (asked for by Kyle, 2026-12-20; FireBurns): a lit
## campfire burns a player standing in it, hotter on fuel than on embers; an
## unlit or dead fire, standing beside it and stepping over it don't; no
## healing while you burn; staying in it kills you as "burns"; a wild fire
## burns too. Own file so parallel branches don't collide in smoke_test.gd;
## run from there with `t` = the smoke test.

const MINUTE := 1.0 / 60.0


static func run(t, site: Vector3i) -> void:
	print("-- Fire burns: standing in a fire hurts")
	var a: GameAuthority = t.authority
	var p: Dictionary = a.players[1]
	var saved_pos: Vector3 = p["pos"]
	var saved_frozen := a.survival_frozen
	a.survival_frozen = false
	var v: Dictionary = p["vitals"]
	var base := Vector3(site.x + 0.25, a.world.ground_height_at(site.x + 0.25, site.z + 0.25, site.y + 4.0), site.z + 0.25)
	var f := Fires.make_fire(base)
	f["stage"] = "fuel"
	f["burn_h"] = 5.0
	f["heat_v"] = float(Fires.cfg()["ref_heat_value"])
	var id := a.entities.add(f, true)
	var e := a.entities.get_entity(id)

	var in_fire := FireBurns.rate_for(a.entities, base)
	t.check(in_fire > 0.0, "a fire on fuel burns feet standing in it (%.0f health an hour)" % in_fire)
	t.check(FireBurns.rate_for(a.entities, base + Vector3(1.2, 0, 0)) == 0.0, "standing beside the fire doesn't burn")
	t.check(FireBurns.rate_for(a.entities, base + Vector3(0, 1.6, 0)) == 0.0, "jumping over the fire doesn't burn")
	e["stage"] = "embers"
	var embers := FireBurns.rate_for(a.entities, base)
	t.check(embers > 0.0 and embers < in_fire, "embers still burn, less than flames (%.0f vs %.0f)" % [embers, in_fire])
	e["stage"] = "laid"
	t.check(FireBurns.rate_for(a.entities, base) == 0.0, "an unlit laid fire doesn't burn")
	e["stage"] = "out"
	t.check(FireBurns.rate_for(a.entities, base) == 0.0, "a dead fire pit doesn't burn")
	e["stage"] = "fuel"

	# Through the real minute step: health goes down, a warning, no healing.
	p["pos"] = base
	v["health"] = 100.0
	var msgs: Array = []
	var on_msg := func(pid: int, text: String) -> void:
		if pid == 1:
			msgs.append(text)
	a.feedback.connect(on_msg)
	Fires.step_all(a, MINUTE)
	t.check(Survival.health(v) < 100.0 and bool(v.get(FireBurns.MARK, false)), "a minute in the fire costs health (%.1f left)" % Survival.health(v))
	t.check(msgs.any(func(m): return str(m).contains("burns you")), "the player is told the fire burns them")
	var hp := Survival.health(v)
	Survival.step(v, MINUTE, {"air_c": 15.0})
	t.check(Survival.health(v) <= hp and not v.has(FireBurns.MARK), "no healing in the minute you burn")

	# Staying in it kills you, as burns, within a short while.
	var died := [""]
	v["health"] = 100.0
	var minutes := 0
	while died[0] == "" and minutes < 60:
		p["pos"] = base
		e["burn_h"] = 5.0
		Fires.step_all(a, MINUTE)
		for ev in Survival.step(v, MINUTE, {"air_c": 15.0}):
			if ev["kind"] == "death":
				died[0] = str(ev["cause"])
		minutes += 1
	t.check(died[0] == "burns", "staying in the fire kills you, of burns (%s, after %d game minutes)" % [died[0], minutes])
	t.check(minutes >= 5 and minutes <= 20, "it takes a few game minutes, not one (%d)" % minutes)
	a.feedback.disconnect(on_msg)

	# Knockback (Kyle, 2026-12-20): a burn throws you out of the fire.
	var pushes: Array = []
	var on_push := func(pid: int, push: Vector3) -> void:
		if pid == 1:
			pushes.append(push)
	a.player_pushed.connect(on_push)
	v["health"] = 100.0
	e["burn_h"] = 5.0
	p["pos"] = base + Vector3(0.3, 0, 0)
	Fires.step_all(a, MINUTE)
	a.player_pushed.disconnect(on_push)
	t.check(pushes.size() == 1 and (pushes[0] as Vector3).x > 0.5 and absf((pushes[0] as Vector3).z) < 0.01 and (pushes[0] as Vector3).y > 0.0,
		"a burn throws you away from the fire, with a little hop (%s)" % str(pushes))
	a.entities.remove(id)

	# A wild fire (burning grass) burns too, less than a campfire on fuel.
	var w := Fires.make_fire(base)
	w["wild"] = "grass"
	w["key"] = "g:test"
	w["stage"] = "fuel"
	w["burn_h"] = 0.1
	w["heat_v"] = 0.5 * float(Fires.cfg()["ref_heat_value"])
	var wid := a.entities.add(w, true)
	var wild := FireBurns.rate_for(a.entities, base)
	t.check(wild > 0.0 and wild < in_fire, "a grass fire burns you too, less than a campfire (%.0f)" % wild)
	a.entities.remove(wid)

	p["pos"] = saved_pos
	p["vitals"] = Survival.respawn_vitals()
	p.erase("in_fire")
	a.survival_frozen = saved_frozen
