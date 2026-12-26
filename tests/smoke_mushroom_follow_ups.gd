extends RefCounted
## Smoke checks for the mushroom follow-ups (Block's answers to questions
## 2025-2029): ceps, chanterelles and morels dry on a drying rack and keep for
## months; a player who knows a kind shows it to nearby players when either
## studies one; fly agaric sways and blurs the view while its sickness lasts;
## tall grass grows over a mushroom stand while nothing shows; puffballs and
## parasols grow on the meadow. Own file; run from smoke_test.gd with `t` =
## the smoke test.

const NEW_KINDS := ["puffball", "parasol"]
const DRIED := ["cep", "chanterelle", "morel"]


static func run(t) -> void:
	print("-- mushroom follow-ups")
	var a: GameAuthority = t.authority
	Mushrooms.clear_viewer()
	_meadow(t)
	_drying(t, a)
	_teaching(t, a)
	_sway(t)
	_grass(t)
	Mushrooms.clear_viewer()
	a.players[1].erase("fungi")
	t._clear_inv()


static func _hold(t, a: GameAuthority, pid: int, item: String) -> String:
	a.give(pid, item, 1)
	for k in 9:
		var st = Inventory.get_slot(a.inventory(pid), "hotbar:%d" % k)
		if st != null and str(st["item"]) == item:
			a.inventory(pid)["sel"] = k
			return "hotbar:%d" % k
	return ""


static func _meadow(t) -> void:
	# Question 2029 (b): puffballs and parasols on the meadow, look names until known.
	for k in NEW_KINDS:
		var pd := GameData.plant(k)
		t.check(bool(pd.get("fungus", false)) and str(pd.get("where", "")) == "meadow" and str(pd.get("hidden_stage", "")) == "hidden",
			"%s is a meadow mushroom stand shown only in season" % k)
		t.check(BlockTextures.entity_layer("plant.%s_fruiting" % k) >= 0 and not BlockTextures.model("plant.%s_fruiting" % k).is_empty(),
			"%s has a fruiting look near and far" % k)
		for it in [k, k + "_cooked"]:
			t.check(BlockTextures.icon(it) != null and VoxelItems.mesh(it) != null, "%s has an icon and a ground model" % it)
		t.check(str((GameData.item(k)["mushroom"] as Dictionary).get("look", "")) != "" and str(pd.get("look_name", "")) != "",
			"%s goes by its look until known" % k)
	t.check(not GameData.item("puffball").has("poison"), "a puffball is safe raw")
	t.check(GameData.item("parasol").has("poison") and not GameData.item("parasol_cooked").has("poison"), "a parasol is safe only cooked")
	var n := {"puffball": 0, "parasol": 0}
	for p in t.entities.of_type("plant"):
		var sp := str(p.get("species", ""))
		if n.has(sp):
			n[sp] += 1
	print("   meadow mushroom stands in the test world: %s" % [n])


static func _rack(a: GameAuthority) -> int:
	var pos: Vector3 = a.players[1]["pos"] + Vector3(1.0, 0.0, 0.0)
	return a.entities.add({"type": "rack", "pos": pos, "rack": {"item": "drying_rack", "count": 1}, "stacks": []}, true)


static func _drying(t, a: GameAuthority) -> void:
	# Question 2025 (a): ceps, chanterelles and morels dry and keep for months.
	for k in DRIED:
		var d: String = str(k) + "_dried"
		t.check(str(GameData.item(k).get("dries_into", "")) == d and float(GameData.item(k).get("dry_h", 0.0)) > 0.0, "%s dries on the rack" % k)
		t.check(BlockTextures.icon(d) != null and VoxelItems.mesh(d) != null, "%s has an icon and a ground model" % d)
		t.check(float(GameData.item(d)["spoil"]["keeps_h"]) >= 24.0 * 60.0, "%s keeps for months" % d)
		t.check(str(GameData.item(d).get("boils_into", "")) == k + "_cooked", "boiling %s plumps it back into a cooked one" % d)
	t.check(GameData.item("morel_dried").has("poison"), "a dried morel still needs cooking")
	for k in ["field_mushroom", "death_cap", "false_chanterelle", "fly_agaric", "false_morel", "puffball", "parasol"]:
		t.check(not GameData.item(k).has("dries_into"), "%s doesn't dry" % k)
	t._clear_inv()
	a.players[1].erase("fungi")
	var id := _rack(a)
	var e: Dictionary = a.entities.get_entity(id)
	# An unknown mushroom must be studied first: the rack never tells a look-alike apart.
	var addr := _hold(t, a, 1, "cep")
	var r := DryingRacks.add(a, 1, id, e, addr)
	t.check(not r.get("ok", false) and (e["stacks"] as Array).is_empty(), "an unknown mushroom isn't hung until it is studied")
	var df := _hold(t, a, 1, "death_cap")
	var r2 := DryingRacks.add(a, 1, id, e, df)
	t.check(not r2.get("ok", false), "an unknown look-alike is refused the same way")
	Mushrooms.learn(a, 1, "death_cap")
	r2 = DryingRacks.add(a, 1, id, e, df)
	t.check(not r2.get("ok", false) and (e["stacks"] as Array).is_empty(), "a known kind that doesn't dry is refused")
	# A known poisonous kind is refused without any advice to eat it (Codex review of pull request 674).
	for pk in ["death_cap", "fly_agaric"]:
		Mushrooms.learn(a, 1, pk)
		var why := Mushrooms.rack_refusal(a, 1, pk)
		t.check(why != "" and not (" " + why.to_lower()).contains(" eat") and why.contains(Mushrooms.RACK_ONLY_THREE), "a known %s is refused on a rack with no word about eating it (%s)" % [pk, why])
	t.check(not (" " + Mushrooms.RACK_ONLY_THREE.to_lower()).contains(" eat"), "the rack's hint for a kind that doesn't dry says nothing about eating it")
	Mushrooms.learn(a, 1, "cep")
	r = DryingRacks.add(a, 1, id, e, addr)
	t.check(r.get("ok", false) and DryingRacks.piece_count(e) == 1, "a known cep hangs on the rack (%s)" % str(r))
	var now := a.clock.hours
	for i in 20:
		now += 6.0
		DryingRacks.dry_food(a, e, 6.0, now)
		if str(e["stacks"][0]["item"]) != "cep":
			break
	t.check(str(e["stacks"][0]["item"]) == "cep_dried", "the cep dries into a dried cep (%s)" % str(e["stacks"][0]["item"]))
	a.entities.remove(id)
	t._clear_inv()
	# A dried one can't be studied: the marks are gone.
	a.players[1].erase("fungi")
	_hold(t, a, 1, "chanterelle_dried")
	var rs := a.request_study_mushroom(1)
	t.check(not rs.get("ok", false) and not Mushrooms.knows(a, 1, "chanterelle"), "a dried mushroom can't be studied")
	t._clear_inv()
	a.players[1].erase("fungi")


static func _teaching(t, a: GameAuthority) -> void:
	# Question 2026 (a): studying with others beside you teaches them.
	var pos: Vector3 = a.players[1]["pos"]
	a.add_player(2, pos + Vector3(2.0, 0.0, 0.0))
	a.players[2]["name"] = "Kyle"
	a.add_player(3, pos + Vector3(40.0, 0.0, 0.0))
	for p in [1, 2, 3]:
		a.players[p].erase("fungi")
	Mushrooms.learn(a, 1, "cep")
	_hold(t, a, 1, "cep")
	var r := a.request_study_mushroom(1)
	t.check(r.get("ok", false) and Mushrooms.knows(a, 2, "cep") and not Mushrooms.knows(a, 3, "cep"),
		"studying a cep you know shows it to the player beside you, not to one far off (%s)" % str(r))
	t._clear_inv()
	# The one who didn't know studies it: they learn it and tell the others near.
	a.players[3]["pos"] = pos + Vector3(0.0, 0.0, 2.0)
	_hold(t, a, 1, "fly_agaric")
	r = a.request_study_mushroom(1)
	t.check(r.get("ok", false) and Mushrooms.knows(a, 1, "fly_agaric") and Mushrooms.knows(a, 2, "fly_agaric") and Mushrooms.knows(a, 3, "fly_agaric"),
		"a new kind studied is shown to everyone beside you")
	t._clear_inv()
	a.players.erase(2)
	a.players.erase(3)
	a.players[1].erase("fungi")


static func _sway(t) -> void:
	# Question 2027 (a): fly agaric sways and blurs the view while it lasts.
	var v := Survival.new_vitals()
	FoodPoisoning.start(v, "muscimol", 1.0, "fly_agaric")
	t.check(FoodPoisoning.sway(v) == 0.0, "no sway before the sickness starts")
	for i in int(2.0 / Survival.STEP_HOURS):
		v["water"] = 90.0
		v["kcal"] = 2000.0
		Survival.step(v, Survival.STEP_HOURS, {"air_c": 18.0, "activity": 0.0})
	var s := FoodPoisoning.sway(v)
	t.check(s > 0.5, "an hour into the sickness the view sways (%.2f)" % s)
	t.check(DizzyView.sway_at(s, 3.0) != Vector2.ZERO and DizzyView.sway_at(0.0, 3.0) == Vector2.ZERO, "the camera sways only while dizzy")
	for i in int(9.0 / Survival.STEP_HOURS):
		v["water"] = 90.0
		v["kcal"] = 2000.0
		Survival.step(v, Survival.STEP_HOURS, {"air_c": 18.0, "activity": 0.0})
	t.check(FoodPoisoning.sway(v) == 0.0, "the sway wears off with the sickness")
	var d := Survival.new_vitals()
	FoodPoisoning.start(d, "amatoxin", 1.0, "death_cap")
	FoodPoisoning.start(d, "gut", 1.0, "morel")
	d["ill"][0]["t"] = 12.0
	d["ill"][1]["t"] = 3.0
	t.check(FoodPoisoning.sway(d) == 0.0, "other poisonings don't sway the view")


static func _grass(t) -> void:
	# Question 2028 (a): tall grass grows over a mushroom stand while nothing shows.
	var e := Gathering.make_plant("field_mushroom", Vector3(0.5, 30.0, 0.5))
	var was_fixed := Climate.is_fixed()
	Climate.set_fixed(false)
	var off := -1.0
	var on := -1.0
	for m in 12:
		var day := (float(m) + 0.5) * Calendar.month_days()
		var h := (day - float(Calendar.cfg()["start_day"]) + Calendar.year_days() * 3.0) * 24.0
		if Mushrooms.hidden(e, h) and off < 0.0:
			off = h
		elif not Mushrooms.hidden(e, h) and on < 0.0:
			on = h
	t.check(off >= 0.0 and not TallGrass.clears(e, off) and not TallGrass.gives_way_to(e, off), "out of season, tall grass grows over a mushroom stand")
	t.check(on >= 0.0 and TallGrass.clears(e, on), "in season, the mushrooms stand clear of the grass")
	Climate.set_fixed(was_fixed)
	var plant := Gathering.make_plant("nettle", Vector3(0.5, 30.0, 0.5))
	t.check(TallGrass.clears(plant, off), "other plants keep their block clear all year")
