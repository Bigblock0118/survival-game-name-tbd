extends RefCounted
## Smoke checks for the easier first day (asked for by Block, 2026-12-19,
## after a playtest: hunger too punishing, the first fire too hard, rain on
## day 1): a dry first day and night (Weather.dry_start_share), a fire drill
## from two dry sticks (recipe fire_drill_sticks), mullein tinder, and the
## realistic digestion set (data/survival.json nutrition). Kept in its own
## file so parallel branches don't collide in smoke_test.gd; run from there
## with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- easier first day: dry day 1, stick fire drill, digestion")
	_dry_start(t)
	_digestion(t)
	_recovery_feedback(t)
	_mullein(t)
	_damp_wood(t)
	_sticks_as_fuel(t)
	_stick_drill(t, site)


static func _dry_start(t) -> void:
	var d: Dictionary = GameData.climate("weather")["dry_start"]
	var until := float(d["dry_until_h"])
	var fade := float(d["fade_h"])
	t.check(until >= 24.0 + 6.0 - 0.001, "the dry start lasts through day 1 and its night (until %.0f h)" % until)
	t.check(Weather.dry_start_share(8.0) == 0.0 and Weather.dry_start_share(until) == 0.0
		and Weather.dry_start_share(until + fade * 0.5) > 0.0 and Weather.dry_start_share(until + fade * 0.5) < 1.0
		and Weather.dry_start_share(until + fade) == 1.0, "no weather held back after the fade, part of it during")
	var was_fixed := Climate.is_fixed()
	Climate.set_fixed(false)
	var wet_before := 0.0
	var max_cloud := 0.0
	var h := 0.0
	var places := [{}, {"x": 900.0, "z": -400.0, "hill": 1.0, "lat": 12.0}, {"x": -700.0, "z": 2500.0, "hill": 0.5, "lat": -10.0}]
	while h <= until:
		for p in places:
			var w := Weather.at(h, p)
			wet_before = maxf(wet_before, float(w["precip"]))
			max_cloud = maxf(max_cloud, float(w["cloud"]))
		h += 0.25
	t.check(wet_before == 0.0, "no rain or snow anywhere on day 1 or its night (Block, 2026-12-19)")
	t.check(max_cloud <= float(d["cloud_cap"]) + 0.0001, "never overcast before the weather comes back (cloud %.2f)" % max_cloud)
	var later := 0.0
	h = until + fade
	while h < until + 24.0 * 30.0 and later <= 0.0:
		later = maxf(later, Weather.precip(h))
		h += 0.5
	t.check(later > 0.0, "the weather comes back after the first day (rain by %.0f h)" % h)
	t.check(Weather.ground_wet(until) == 0.0, "the ground is dry on the morning of day 2")
	Climate.set_fixed(was_fixed)


static func _digestion(t) -> void:
	var n: Dictionary = GameData.survival_cfg("nutrition")
	var v := Survival.new_vitals()
	t.check(float(v["kcal"]) == float(n["max_kcal"]), "a new game starts with a full belly (%.0f kcal)" % float(v["kcal"]))
	# A full stomach empties in about 3-4 game hours, like a real one.
	v["stomach"] = float(n["stomach_size"])
	var ctx := {"air_c": 20.0, "warmth_c": 0.0, "activity": 0.0}
	for i in 60 * 4:
		Survival.step(v, 1.0 / 60.0, ctx)
	t.check(float(v["stomach"]) <= 0.0, "a full stomach is empty again within 4 game hours")
	# Raw cattail roots alone can keep up with a working day now.
	var root := Survival.food_of("cattail_root")
	var per_hour := float(n["digest_per_hour"]) / float(root["bulk"]) * float(root["kcal"])
	var burn := float(n["burn_per_hour"]) + float(n["exertion_burn_per_hour"])
	t.check(per_hour > burn, "eating only raw cattail roots can cover a working hour (%.0f kcal/h in, %.0f out)" % [per_hour, burn])
	# Mild hunger doesn't stop healing; very hungry does.
	var cold := Survival.new_vitals()
	cold["asleep"] = true
	cold["awake"] = 10.0
	cold["core"] = float(Survival.cfg("fatigue")["wake_below_core_c"]) - 0.2
	var wake := Survival.step(cold, 1.0 / 60.0, {"air_c": 0.0})
	t.check(not cold["asleep"] and wake.any(func(e: Dictionary) -> bool:
		return e.get("kind", "") == "wake" and e["text"].contains("fire") and not e["text"].contains("F6")),
		"waking in the cold gives practical fire and shelter advice, not a debug shortcut")
	var hv := Survival.new_vitals()
	hv["health"] = 50.0
	hv["kcal"] = 1000.0
	t.check(Survival.food_stage(hv).get("name", "") == "Hungry", "1000 kcal is Hungry")
	for i in 60:
		Survival.step(hv, 1.0 / 60.0, ctx)
	t.check(float(hv["health"]) > 50.0, "health recovers while just Hungry (%.1f)" % float(hv["health"]))
	var vh := Survival.new_vitals()
	vh["health"] = 50.0
	vh["kcal"] = 300.0
	for i in 60:
		Survival.step(vh, 1.0 / 60.0, ctx)
	t.check(float(vh["health"]) <= 50.0, "health doesn't recover while very hungry")
	t.check(float(n["group_fade_per_hour"]) * 48.0 < float(n["group_start"]) - float(n["group_low"]) + 0.001,
		"nutrient groups stay above low for two game days from the start")


static func _mullein(t) -> void:
	var r := GameData.recipe("tinder_from_mullein")
	var part: Dictionary = r["parts"][0]
	var st := Quality.make_stack("tinder_bundle", 1, [{"material": str(part.get("material", "")), "condition": str(part.get("condition", ""))}])
	var p: Dictionary = st["state"]["parts"][0]
	var dry := Fires.tinder_dryness(p["material"], p["condition"])
	t.check(dry >= 90.0 and dry > Fires.tinder_dryness("birch_bark", "fresh"), "a mullein tinder bundle is very dry tinder (%.0f%%)" % dry)


## Green wood on a lively kindling fire catches after a while (Block,
## 2026-12-19: fires failed on wood moisture), never from tinder alone.
static func _damp_wood(t) -> void:
	var e := Fires.make_fire(Vector3.ZERO)
	e["stage"] = "kindling"
	e["burn_h"] = 2.0
	e["kindle_eff"] = 0.5
	e["kindle_n"] = 2
	e["lay"] = [{"item": "billet", "material": "birch", "condition": "green"}]
	var need := Fires.damp_catch_minutes(e)
	var caught_at := -1.0
	for m in 120:
		Fires.step(e, 1.0 / 60.0)
		if e["stage"] == "fuel":
			caught_at = float(m + 1)
			break
	t.check(caught_at >= need - 0.01 and caught_at <= need + 1.01 and need > Fires.catch_minutes(e),
		"green raw timber catches on burning kindling after %.0f minutes (dry fuel: %.0f)" % [caught_at, Fires.catch_minutes(e)])
	var drill := Quality.make_stack("fire_drill")
	var bark := Fires.strokes_needed({"tinder": {"material": "birch_bark", "condition": "fresh"}}, "fire_drill", 50.0)
	t.check(float(drill.get("dur", 0)) / bark >= 12.0, "a fire drill lights a dozen or more fires with fresh bark (%.0f strokes, %d a fire)" % [float(drill.get("dur", 0)), bark])


static func _stick_fire(stick: Dictionary) -> Dictionary:
	var e := Fires.make_fire(Vector3.ZERO)
	e["stage"] = "kindling"
	e["burn_h"] = 2.0
	e["kindle_eff"] = 0.5
	e["kindle_n"] = 2
	e["lay"] = [stick]
	return e


## Thick dry sticks count as fuel once the fire is going (Block, question 761).
static func _sticks_as_fuel(t) -> void:
	var dry := {"item": "stick", "material": "birch", "condition": "deadwood"}
	t.check(Fires.stick_fuel("stick") and not Fires.stick_fuel("kindling"), "sticks are listed in fire.json fuel_once_going, split kindling is not")
	var e := _stick_fire(dry.duplicate())
	Fires.step(e, 0.5 / 60.0)
	t.check(e["stage"] == "kindling" and (e["lay"] as Array).is_empty() and int(e["kindle_n"]) == 3,
		"a dry stick on new kindling catches at once as kindling")
	e = _stick_fire(dry.duplicate())
	e["lay"] = []
	var need := Fires.catch_minutes(e)
	for m in int(need) - 4:
		Fires.step(e, 1.0 / 60.0)
	e["lay"] = [dry.duplicate()]   # put on a few minutes before the kindling is going
	Fires.step(e, 1.0 / 60.0)
	t.check(e["stage"] == "kindling" and int(e["kindle_n"]) == 3, "a dry stick put on before the kindling is going still burns as kindling")
	e = _stick_fire(dry.duplicate())
	e["lay"] = []
	var caught_at := -1.0
	for m in 60:
		if float(m) >= need and (e["lay"] as Array).is_empty() and caught_at < 0.0 and e["stage"] == "kindling":
			e["lay"] = [dry.duplicate()]
		Fires.step(e, 1.0 / 60.0)
		if e["stage"] == "fuel":
			caught_at = float(m + 1)
			break
	t.check(caught_at >= need - 0.01 and caught_at <= need + 1.01,
		"a dry stick on kindling that is going takes it to the fuel stage (after %.0f minutes, fuel catches at %.0f)" % [caught_at, need])
	e = _stick_fire({"item": "stick", "material": "pine", "condition": "punky"})
	for m in int(ceil(Fires.damp_catch_minutes(e))) + 2:
		Fires.step(e, 1.0 / 60.0)
	t.check(e["stage"] == "kindling" and (e["lay"] as Array).is_empty(), "a rotting stick still burns only as kindling")
	e = _stick_fire(dry.duplicate())
	e["stage"] = "fuel"
	e["stage_h"] = 0.0
	Fires.step(e, 0.5 / 60.0)
	t.check(e["stage"] == "fuel" and (e["lay"] as Array).is_empty(), "a stick added to a fire on fuel keeps it on fuel")


static func _stick_drill(t, site: Vector3i) -> void:
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the stick fire drill")
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	t._clear_inv()
	a.survival_frozen = true
	a.debug_refill(1)
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	var top: Dictionary = t._top_target(site)
	t._give_raw("stick", "birch", "deadwood", 1)
	t._give_raw("stick", "pine", "punky", 1)
	t._select("stick")
	var r := a.request_place(1, "", top)
	var wid: int = r.get("id", -1)
	t.check(a.request_craft_choose(1, wid, "fire_drill_sticks").get("ok", false), "a dry stick can become a fire drill without raw timber")
	t._hold_last("chert_flake")
	for i in 4:
		t.tick(5000)
		r = a.request_swing(1, t._fire_at(wid))
	t.tick(5000)
	r = a.request_swing(1, t._fire_at(wid))
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("dry"), "a rotting stick won't do for the hearth board (%s)" % r.get("reason", ""))
	t._give_raw("stick", "spruce", "deadwood", 1)
	for i in 9:
		t.tick(5000)
		r = a.request_swing(1, t._fire_at(wid))
		if r.get("completed", false):
			break
	var drill: Dictionary = r.get("output", {})
	t.check(r.get("completed", false) and drill.get("item", "") == "fire_drill" and Fires.stack_dry(drill),
		"two dry sticks and a flake make a fire drill, no axe or raw timber (q %.0f)" % float(drill.get("q", 0)))
	var parts: Array = drill.get("state", {}).get("parts", [])
	t.check(parts.size() == 2 and parts[0]["material"] == "spruce" and parts[1]["material"] == "birch",
		"hearth board from the second stick, spindle from the first")
	t.check(a.count_item(1, "stick") == 1 and a.count_item(1, "billet") == 0, "the rotting stick was left")
	t._clear_inv()
	a.survival_frozen = false
	t._stand(saved_pos)


## Actionable text is driven by the actual stages, including what stops
## natural health recovery. The first warning is a host-side feedback event.
static func _recovery_feedback(t) -> void:
	var a: GameAuthority = t.authority
	var pid := 7204
	a.add_player(pid, a.players[1]["pos"])
	var v := a.vitals(pid)
	var before := Survival.status_key(v)
	t.check(PlayerSurvival.next_recovery(v).is_empty(), "well players get no recovery reminder")
	var messages: Array[String] = []
	var hear := func(who: int, msg: String) -> void:
		if who == pid:
			messages.append(msg)
	a.feedback.connect(hear)
	v["water"] = 10.0
	PlayerSurvival.announce_status(a, pid, before, Survival.status_key(v))
	t.check(messages.size() == 1 and messages[0].contains("Hold E at fresh water"), "dehydration's stage change tells the affected player how to drink")
	t.check(HudStatus.badges(v, 20.0, {}).any(func(b): return b[0] == "Drink fresh water"), "dehydration has a persistent action on the HUD")
	v["core"] = 29.0
	t.check(PlayerSurvival.next_recovery(v)[0] == "Warm up", "dangerous cold is prioritised when also thirsty")
	v["water"] = 100.0
	v["core"] = 37.0
	v["health"] = 10.0
	v["water"] = 50.0
	t.check(PlayerSurvival.next_recovery(v)[0] == "Drink fresh water", "low health directs the player to satisfy a healing blocker first")
	v["water"] = 100.0
	v["health"] = 30.0
	v["kcal"] = 1000.0
	t.check(not PlayerSurvival.recovery_tip(v, "Health")[1].contains("blocked"), "mild hunger does not falsely claim to block natural healing")
	v["kcal"] = 300.0
	v["awake"] = 25.0
	var advice := str(PlayerSurvival.recovery_tip(v, "Health")[1])
	t.check(advice.contains("very low food") and advice.contains("exhaustion"), "low health names both active recovery blockers")
	v["stomach"] = float(Survival.cfg("nutrition")["stomach_size"])
	t.check(PlayerSurvival.recovery_tip(v, "Food")[0] == "Wait for digestion", "low energy and full stomach explain why you cannot keep eating")
	t.check(PlayerSurvival.recovery_tip(v, "Exhaustion")[1].contains("press Z"), "exhaustion tells the player how to sleep")
	v["asleep"] = true
	t.check(PlayerSurvival.recovery_tip(v, "Exhaustion").is_empty(), "sleeping players are not told to start sleeping again")
	v["awake"] = 0.0
	v["asleep"] = false
	v["kcal"] = 3000.0
	t.check(a.body_summary(pid).contains("sick"), "the crafting quality explanation names the actual sickness penalty")
	v["eased_h"] = 2.0
	t.check(not a.body_summary(pid).contains("sick"), "the crafting quality explanation omits sickness while willow bark eases it")
	v["health"] = 100.0
	v["wet"] = 65.0
	t.check(PlayerSurvival.next_recovery(v)[0] == "Dry off", "wetness tells the player how to get dry")
	a.feedback.disconnect(hear)
	a.players.erase(pid)
