extends RefCounted
## Smoke checks for mushrooms and food poisoning (Block, 2026-12-22,
## questions 2020-2024): eight kinds grow in the world and show only in their
## season; look-alikes go by their look until studied (I) or eaten; poisonous
## ones make you ill hours later through FoodPoisoning, which also carries
## spoiled food, raw shellfish and pond water now; one death cap kills unless
## charcoal powder is swallowed before the sickness starts; cooking makes
## only some milder. Own file; run from smoke_test.gd with `t` = the smoke test.

const KINDS := ["field_mushroom", "death_cap", "chanterelle", "false_chanterelle", "cep", "fly_agaric", "morel", "false_morel"]


static func _month_hours(m: int) -> float:
	var day := (float(m) + 0.5) * Calendar.month_days()
	return (day - float(Calendar.cfg()["start_day"]) + Calendar.year_days() * 3.0) * 24.0


## Run a vitals dict on through `hours` of survival steps (fed and watered
## so only the illness moves health), returning the events.
static func _live(v: Dictionary, hours: float, keep_fed := true) -> Array:
	var out := []
	var n := int(hours / Survival.STEP_HOURS)
	for k in n:
		if keep_fed:
			v["water"] = 90.0
			v["kcal"] = 2000.0
		out.append_array(Survival.step(v, Survival.STEP_HOURS, {"air_c": 18.0, "activity": 0.0}))
		if Survival.health(v) <= 0.0:
			break
	return out


static func run(t) -> void:
	print("-- mushrooms and food poisoning")
	var a: GameAuthority = t.authority
	_data(t)
	_world(t)
	var was_fixed := Climate.is_fixed()
	var was_hours := a.clock.hours
	Climate.set_fixed(false)
	_seasons(t, a)
	a.clock.hours = was_hours
	Climate.set_fixed(was_fixed)
	_names(t, a)
	_poisoning(t)
	_eating(t, a)
	Mushrooms.clear_viewer()
	t._clear_inv()


static func _data(t) -> void:
	for k in KINDS:
		var pd := GameData.plant(k)
		t.check(bool(pd.get("fungus", false)) and str(pd.get("gives_stage", "")) == "fruiting" and str(pd.get("hidden_stage", "")) == "hidden",
			"%s is a mushroom stand that gives only while fruiting" % k)
		t.check(BlockTextures.entity_layer("plant.%s_fruiting" % k) >= 0 and not BlockTextures.model("plant.%s_fruiting" % k).is_empty(),
			"%s has a fruiting look near and far" % k)
		for it in [k, k + "_cooked"]:
			t.check(BlockTextures.icon(it) != null and VoxelItems.mesh(it) != null, "%s has an icon and a ground model" % it)
		t.check(str(GameData.item(k)["cooks_into"]) == k + "_cooked" and str(GameData.item(k)["boils_into"]) == k + "_cooked",
			"%s roasts or boils into its cooked form" % k)
	# Cooking (question 2023): the death cap stays as deadly, fly agaric and
	# false morel get milder, raw morels upset the stomach and cooked ones don't.
	var dc := float(GameData.item("death_cap")["poison"]["dose"])
	t.check(float(GameData.item("death_cap_cooked")["poison"]["dose"]) == dc, "a cooked death cap is as deadly as a raw one")
	t.check(float(GameData.item("fly_agaric_cooked")["poison"]["dose"]) < float(GameData.item("fly_agaric")["poison"]["dose"])
		and float(GameData.item("false_morel_cooked")["poison"]["dose"]) < float(GameData.item("false_morel")["poison"]["dose"]),
		"cooking makes fly agaric and false morel milder, not safe")
	t.check(GameData.item("morel").has("poison") and not GameData.item("morel_cooked").has("poison"), "morels are safe only cooked")
	for k in ["field_mushroom", "chanterelle", "cep"]:
		t.check(not GameData.item(k).has("poison"), "%s is safe raw" % k)


static func _world(t) -> void:
	var n := {}
	for k in KINDS:
		n[k] = 0
	for p in t.entities.of_type("plant"):
		var sp := str(p.get("species", ""))
		if n.has(sp):
			n[sp] += 1
	print("   mushroom stands in the test world: %s" % [n])
	var total := 0
	for k in n:
		total += int(n[k])
	t.check(total > 0, "the world has mushroom stands (%d)" % total)


static func _seasons(t, a: GameAuthority) -> void:
	var spot := Vector3(0.5, 30.0, 0.5)
	var want := {"morel": {0: false, 1: false, 5: true}, "death_cap": {6: false, 0: true, 10: true}, "chanterelle": {4: false, 9: true}}
	for sp in want:
		for m in want[sp]:
			var e := Gathering.make_plant(sp, spot)
			var hid := Mushrooms.hidden(e, _month_hours(int(m)))
			t.check(hid == bool(want[sp][m]), "%s in %s %s" % [sp, Calendar.month_label(int(m)), "shows nothing" if want[sp][m] else "is up"])
	# In season it can be picked; picked, it hides until it comes up again.
	t._clear_inv()
	var id := a.entities.add(Gathering.make_plant("chanterelle", spot))
	var e2: Dictionary = a.entities.get_entity(id)
	a.clock.hours = _month_hours(9)
	var r := Gathering.gather_plant(a, 1, id, e2)
	t.check(not r.get("ok", false) and t._have("chanterelle") == 0, "no chanterelles in winter")
	a.clock.hours = _month_hours(4)
	r = Gathering.gather_plant(a, 1, id, e2)
	t.check(r.get("ok", false) and t._have("chanterelle") == 6, "picking chanterelles in mid summer gives 6 (%s)" % str(r))
	t.check(Mushrooms.hidden(e2, a.clock.hours), "a picked patch shows nothing until it comes up again")
	a.clock.hours += float(GameData.plant("chanterelle")["regrow_days"]) * 24.0 + 1.0
	Gathering.regrow(a, id, e2)
	t.check(not Mushrooms.hidden(e2, a.clock.hours), "a few days later it is up again")
	a.entities.remove(id)
	t._clear_inv()


static func _names(t, a: GameAuthority) -> void:
	# Question 2022: look names until known, per player.
	a.players[1].erase("fungi")
	Mushrooms.set_viewer(a.players[1].get("fungi", {}))
	t.check(ItemDefs.item_name("death_cap") == "Pale gilled mushroom" and ItemDefs.item_name("field_mushroom") == "Pale gilled mushroom",
		"an unknown death cap and field mushroom both read as a pale gilled mushroom")
	t.check(ItemDefs.item_name("death_cap_cooked") == "Cooked pale gilled mushroom", "cooked, it still goes by its look")
	t.check(Mushrooms.stand_name("death_cap") == "Pale gilled mushrooms", "the stand goes by its look too")
	t._clear_inv()
	a.give(1, "death_cap", 1)
	var addr := ""
	for k in 9:
		var st = Inventory.get_slot(a.inventory(1), "hotbar:%d" % k)
		if st != null and str(st["item"]) == "death_cap":
			addr = "hotbar:%d" % k
			a.inventory(1)["sel"] = k
	t.check(addr != "" and Mushrooms.wants_study(a, 1, {}), "I on a held unknown mushroom studies it")
	var r := a.request_study_mushroom(1)
	Mushrooms.set_viewer(a.players[1].get("fungi", {}))
	t.check(r.get("ok", false) and bool(r.get("new", false)) and Mushrooms.knows(a, 1, "death_cap"), "studying a death cap teaches it")
	t.check(ItemDefs.item_name("death_cap") == "Death cap" and ItemDefs.item_name("field_mushroom") == "Pale gilled mushroom",
		"now it shows as a death cap; the field mushroom is still unknown")
	t._clear_inv()
	a.give(1, "field_mushroom_cooked", 1)
	for k in 9:
		var st2 = Inventory.get_slot(a.inventory(1), "hotbar:%d" % k)
		if st2 != null and str(st2["item"]) == "field_mushroom_cooked":
			a.inventory(1)["sel"] = k
	var rc := a.request_study_mushroom(1)
	t.check(not rc.get("ok", false) and not Mushrooms.knows(a, 1, "field_mushroom"), "a cooked one can't be studied")
	t._clear_inv()
	a.players[1].erase("fungi")
	Mushrooms.clear_viewer()
	t.check(ItemDefs.item_name("death_cap") == "Death cap", "with no viewer set (tests, tools) names are true")


static func _poisoning(t) -> void:
	# One death cap kills a healthy, fed player (question 2021) over days, after
	# a quiet start and a false recovery.
	var v := Survival.new_vitals()
	FoodPoisoning.start(v, "amatoxin", 1.0, "death_cap")
	var evs := _live(v, 4.0)
	t.check(evs.is_empty() and Survival.health(v) >= 99.9 and not FoodPoisoning.is_ill(v), "a death cap does nothing for hours")
	evs = _live(v, 12.0)
	var learned := false
	for ev in evs:
		learned = learned or (ev.get("kind", "") == "learn" and str(ev.get("fungus", "")) == "death_cap")
	t.check(FoodPoisoning.is_ill(v) and learned, "then the sickness comes, and tells you what it was")
	_live(v, 20.0)
	var mid := Survival.health(v)
	t.check(not FoodPoisoning.is_ill(v) and FoodPoisoning.has(v, "amatoxin"), "then a false recovery (health %d)" % roundi(mid))
	var died := false
	for ev in _live(v, 80.0):
		died = died or ev.get("kind", "") == "death"
	t.check(died, "and then it kills: one death cap is enough")
	# Charcoal swallowed before the sickness starts halves it: you live.
	var c := Survival.new_vitals()
	FoodPoisoning.start(c, "amatoxin", 1.0, "death_cap")
	_live(c, 2.0)
	c["stomach"] = 10.0
	t.check(Remedies.refusal(c, "charcoal_powder") == "", "charcoal powder can be swallowed after a meal")
	Remedies.use(c, "charcoal_powder")
	var lived := true
	for ev in _live(c, 120.0):
		lived = lived and ev.get("kind", "") != "death"
	t.check(lived and Survival.health(c) > 0.0 and not FoodPoisoning.has(c, "amatoxin"), "charcoal before the sickness: the player lives (health %d)" % roundi(Survival.health(c)))
	# Charcoal after the sickness has started does nothing to the dose.
	var late := Survival.new_vitals()
	FoodPoisoning.start(late, "amatoxin", 1.0, "death_cap")
	_live(late, 10.0)
	var d0 := float(late["ill"][0]["d"])
	FoodPoisoning.charcoal(late)
	t.check(float(late["ill"][0]["d"]) == d0, "once the sickness has started, charcoal can't take the poison back")
	# Spoiled food (question 2024): nothing at once, ill hours later, same cost as before.
	var s := Survival.new_vitals()
	FoodPoisoning.start(s, "spoiled", 0.5, "fish_raw")
	_live(s, 1.0)
	t.check(Survival.health(s) >= 99.9, "spoiled food doesn't hurt at once")
	_live(s, 12.2, false)
	var want := float(Spoilage.cfg()["health_loss"]) * 0.5
	t.check(absf((100.0 - Survival.health(s)) - want) < 3.0 and not FoodPoisoning.has(s, "spoiled"),
		"then food poisoning costs about %d health and passes (lost %d)" % [roundi(want), roundi(100.0 - Survival.health(s))])
	# Raw shellfish: its raw_risk health is the course's whole cost.
	var sh := Survival.new_vitals()
	FoodPoisoning.start_raw_risk(sh, "crayfish_raw")
	_live(sh, 12.0)
	t.check(Survival.health(sh) < 99.0 and not FoodPoisoning.has(sh, "gut"), "raw shellfish upsets the stomach hours later, then it passes")
	# Pond water runs once at a time, and charcoal settles it.
	var pw := Survival.new_vitals()
	t.check(FoodPoisoning.start(pw, "pond_water", 1.0) and not FoodPoisoning.start(pw, "pond_water", 1.0), "one pond water upset at a time")
	_live(pw, 5.0)
	t.check(FoodPoisoning.is_ill(pw) and UnsafeWater.is_ill(pw), "pond water upsets the stomach hours later")
	Remedies.use(pw, "charcoal_powder")
	_live(pw, 1.5)
	t.check(not FoodPoisoning.has(pw, "pond_water"), "charcoal powder settles it within the hour")
	t.check(not HudStatus.badges(Survival.new_vitals(), 20.0, {}).any(func(b): return str(b[0]) == "Upset stomach"), "no badge while well")
	# An old save's upset stomach goes on as a pond water course.
	var old := Survival.new_vitals()
	old["gut_h"] = 3.0
	_live(old, 0.1)
	t.check(not old.has("gut_h") and FoodPoisoning.is_ill(old), "an old save's upset stomach carries on")


static func _eating(t, a: GameAuthority) -> void:
	t._clear_inv()
	a.players[1].erase("fungi")
	var v := a.vitals(1)
	v["stomach"] = 0.0
	v["kcal"] = 1000.0
	v["health"] = 100.0
	v.erase("ill")
	a.give(1, "cep", 1)
	var addr := ""
	for k in 9:
		var st = Inventory.get_slot(a.inventory(1), "hotbar:%d" % k)
		if st != null and str(st["item"]) == "cep":
			addr = "hotbar:%d" % k
	var r := a.request_eat(1, addr)
	t.check(r.get("ok", false) and Mushrooms.knows(a, 1, "cep") and not FoodPoisoning.has(v, "gut"), "eating a cep is safe and teaches it")
	v["stomach"] = 0.0
	a.give(1, "false_morel", 1)
	for k in 9:
		var st2 = Inventory.get_slot(a.inventory(1), "hotbar:%d" % k)
		if st2 != null and str(st2["item"]) == "false_morel":
			addr = "hotbar:%d" % k
	r = a.request_eat(1, addr)
	t.check(r.get("ok", false) and FoodPoisoning.has(v, "gyromitrin") and not Mushrooms.knows(a, 1, "false_morel"),
		"eating a raw false morel starts its poisoning, unknown until it shows")
	v.erase("ill")
	v["health"] = 100.0
	a.players[1].erase("fungi")
	t._clear_inv()
