extends RefCounted
## Smoke checks for the clay oven and sourdough bread (Block, question 2213,
## 2026-12-22; Oven): flour kneaded with water in a bowl rises by itself
## (question 2251), from every flour (question 2252); an oven of cob goes
## up over a cold fire pit, dries, heats with a fire inside, and bakes risen
## dough on its floor once the flames are down; bread keeps longer than
## flatbread, chars in flames, and the oven comes down again. Meat and fish
## roast on its floor and flour makes flatbread there (Block, question 2255);
## its dome keeps rain off its fire (question 2253) and its hot walls warm
## the air while they cool (question 2256). Own file; run from smoke_test.gd
## with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Clay oven and sourdough (Block, question 2213)")
	_dough(t)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the oven")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 1.5, site.y + 1, site.z + 2.6))
	var fid: int = t.entities.add(Fires.make_fire(Vector3(site.x + 1.5, site.y + 1, site.z + 0.5)))
	_build(t, a, fid)
	_heat_and_bake(t, a, fid)
	_roast_flatbread(t, a, fid)
	_rain(t, a, fid)
	_take_down(t, a, fid)
	_look(t)
	if not a.entities.get_entity(fid).is_empty():
		a.entities.remove(fid)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _water() -> Dictionary:
	var water := Quality.make_stack("bark_container")
	water["water_l"] = 1.0
	return water


## The dough: flour kneaded with water in a bowl (Paint.mix), rising by
## itself (Spoilage ripening; Block, question 2251), from every flour (2252).
static func _dough(t) -> void:
	var a: GameAuthority = t.authority
	t._clear_inv()
	a.give(1, "grain_flour", 2)
	a.give_stack(1, _water())
	t._select("grain_flour")
	t.check(Paint.wants_mix(a, 1, "grain_flour", {}), "flour right-clicked with water carried is kneaded into dough")
	var r := a.request_place(1, "", {})
	t.check(not r.get("ok", false) and a.count_item(1, "grain_flour") == 2, "no bowl carried: no dough")
	a.give(1, "wooden_bowl", 1)
	t._select("grain_flour")
	r = a.request_place(1, "", {})
	t.check(r.get("ok", false) and a.count_item(1, "bread_dough") == 1 and a.count_item(1, "grain_flour") == 0,
		"two flour and water in a bowl make a bread dough (%s)" % str(r.get("reason", "")))
	t.check(a.count_item(1, "sourdough_starter") == 0 and not GameData.items().has("sourdough_starter"), "no starter is needed (Block, question 2251)")
	a.give(1, "grain_flour", 1)
	t._select("grain_flour")
	r = a.request_place(1, "", {})
	t.check(not r.get("ok", false) and a.count_item(1, "grain_flour") == 1, "one flour alone is not enough for a dough")
	var dough := Quality.make_stack("bread_dough")
	t.check(Spoilage.tag(dough).contains("ready in") and Spoilage.describe_line(dough).contains("risen dough"),
		"the dough says when it will have risen, not when it spoils")
	Spoilage.advance(dough, 18.0, Spoilage.temp_mult(20.0))
	t.check(str(dough["item"]) == "bread_dough", "the dough has not risen after most of a day")
	Spoilage.advance(dough, 8.0, Spoilage.temp_mult(20.0))
	t.check(str(dough["item"]) == "risen_dough" and Spoilage.frac(dough) == 0.0, "somewhere warm it has risen by itself in about a day")
	var cold := Quality.make_stack("bread_dough")
	Spoilage.advance(cold, 26.0, 1.0)
	t.check(str(cold["item"]) == "bread_dough", "kept cool it rises slower")
	t.check(Oven.bakes_into("risen_dough") == "sourdough_loaf" and Oven.still_rising("bread_dough"), "risen dough bakes into a loaf; fresh dough must rise first")
	var loaf: Dictionary = Spoilage.def_of("sourdough_loaf")
	var flat: Dictionary = Spoilage.def_of("grain_flatbread")
	t.check(float(loaf["keeps_h"]) > 2.0 * float(flat["keeps_h"]), "a sourdough loaf keeps far longer than flatbread (Block, question 2213)")
	# Every flour rises (Block, question 2252): acorn and cattail loaves are denser and keep less long.
	for pair in [["acorn_meal", "acorn_bread_dough", "acorn_risen_dough", "acorn_loaf"], ["cattail_flour", "cattail_bread_dough", "cattail_risen_dough", "cattail_loaf"]]:
		t._clear_inv()
		a.give(1, "wooden_bowl", 1)
		a.give(1, str(pair[0]), 2)
		a.give_stack(1, _water())
		t._select(str(pair[0]))
		r = a.request_place(1, "", {})
		t.check(r.get("ok", false) and a.count_item(1, str(pair[1])) == 1, "%s kneads into a dough too (%s)" % [pair[0], str(r.get("reason", ""))])
		var d := Quality.make_stack(str(pair[1]))
		Spoilage.advance(d, 30.0, Spoilage.temp_mult(20.0))
		t.check(str(d["item"]) == str(pair[2]) and Oven.bakes_into(str(pair[2])) == str(pair[3]), "%s rises and bakes into a %s" % [pair[1], pair[3]])
		var other: Dictionary = Spoilage.def_of(str(pair[3]))
		t.check(float(other["keeps_h"]) < float(loaf["keeps_h"]) and float(other["keeps_h"]) > float(flat["keeps_h"]),
			"a %s keeps less long than grain bread, longer than flatbread" % pair[3])
	t._clear_inv()


static func _click(t, a: GameAuthority, item: String, fid: int) -> Dictionary:
	t._select(item)
	return a.request_place(1, "", {"kind": "entity", "id": fid})


static func _build(t, a: GameAuthority, fid: int) -> void:
	var c := Oven.cfg()
	var e := a.entities.get_entity(fid)
	t.check(Oven.wants("cob", e) and not Oven.wants("risen_dough", e), "a cold pit takes cob for an oven, no bread yet")
	e["stage"] = "embers"
	a.give(1, "cob", int(c["cob"]))
	var r := _click(t, a, "cob", fid)
	t.check(not r.get("ok", false) and not Oven.built(e), "no oven goes up over a hot pit")
	e["stage"] = "out"
	var n := 0
	for i in int(c["cob"]):
		r = _click(t, a, "cob", fid)
		if r.get("action", "") == "lay_oven_cob":
			n += 1
	t.check(n == int(c["cob"]) and Oven.complete(e) and Oven.stage(e) == 3 and a.count_item(1, "cob") == 0,
		"%d cob raise the rim, walls and dome (%d laid, stage %d)" % [int(c["cob"]), n, Oven.stage(e)])
	t.check(EntityManager.aabb_of(e).size.y > 0.7, "the oven's box stands near a metre tall")
	t.check(not Kiln.wants("fireclay_brick", e) or Kiln.refusal(a, fid, e) != "", "no kiln goes up round an oven")
	t.check(not Oven.is_dry(e) and Oven.describe(e).contains("damp"), "fresh cob walls are damp")
	e["stage"] = "fuel"
	e["heat_v"] = float(Fires.cfg()["ref_heat_value"])
	Oven.step(e, 1.0)
	t.check(Oven.heat(e) == 0.0, "damp walls hold no heat")
	e["stage"] = "out"
	Oven.step(e, float(c["dry_hours"]))
	t.check(Oven.is_dry(e), "after a day the walls have dried")


static func _heat_and_bake(t, a: GameAuthority, fid: int) -> void:
	var c := Oven.cfg()
	var e := a.entities.get_entity(fid)
	e["stage"] = "fuel"
	e["heat_v"] = float(Fires.cfg()["ref_heat_value"])
	t.check(Oven.burn_mult(e) < 1.0, "the oven's small door burns fuel slower than an open pit")
	Oven.step(e, float(c["heat_hours"]) * 0.5)
	t.check(Oven.heat(e) > 0.3 and not Oven.hot_enough(e), "half an hour's fire warms it, not yet to baking heat")
	Oven.step(e, float(c["heat_hours"]))
	t.check(Oven.hot_enough(e) and Oven.temp_c(e) > 250.0, "after its heating time the oven is baking hot (%s)" % Units.temp(Oven.temp_c(e), 0))
	t._clear_inv()
	a.give(1, "risen_dough", 3)
	a.give(1, "bread_dough", 1)
	var r := _click(t, a, "risen_dough", fid)
	t.check(not r.get("ok", false) and Oven.loaves(e).is_empty(), "no bread goes in while the flames burn")
	r = _click(t, a, "bread_dough", fid)
	t.check(not r.get("ok", false) and a.count_item(1, "bread_dough") == 1, "dough that has not risen is refused")
	e["stage"] = "out"
	for i in 2:
		_click(t, a, "risen_dough", fid)
	t.check(Oven.loaves(e).size() == 2 and a.count_item(1, "risen_dough") == 1, "two risen loaves go on the hot floor")
	Oven.step(e, float(c["bake_hours"]) + 0.1)
	t.check(Oven.hot_enough(e), "the oven's walls still hold baking heat after the bake")
	var baked := 0
	for l in Oven.loaves(e):
		if bool(l.get("baked", false)):
			baked += 1
	t.check(baked == 2, "in under an hour both loaves have baked")
	for i in 2:
		r = a.request_interact(1, {"kind": "entity", "id": fid})
	t.check(a.count_item(1, "sourdough_loaf") == 2 and Oven.loaves(e).is_empty(), "E takes the loaves out")
	# A loaf left in while the fire is lit again chars.
	_click(t, a, "risen_dough", fid)
	e["stage"] = "fuel"
	Oven.step(e, 0.5)
	var l0: Dictionary = Oven.loaves(e)[0]
	t.check(bool(l0.get("charred", false)) and float(l0["stack"].get("q", 100.0)) < 50.0, "bread left in the flames chars")
	e["stage"] = "out"
	a.request_interact(1, {"kind": "entity", "id": fid})
	t.check(Oven.loaves(e).is_empty(), "the burned loaf comes out too")
	Oven.step(e, float(c["cool_hours"]) + 1.0)
	t.check(Oven.heat(e) == 0.0 and not Oven.hot_enough(e), "with no fire it cools right down in some hours")
	a.give(1, "risen_dough", 1)
	r = _click(t, a, "risen_dough", fid)
	Oven.step(e, 2.0)
	t.check(r.get("ok", false) and not bool(Oven.loaves(e)[0].get("baked", false)), "a cold oven doesn't bake")
	a.request_interact(1, {"kind": "entity", "id": fid})


## Meat and fish roast on the hot floor and flour makes flatbread there
## (Block, question 2255); a hot oven's walls warm the air while they cool
## with no fire burning (Block, question 2256).
static func _roast_flatbread(t, a: GameAuthority, fid: int) -> void:
	var c := Oven.cfg()
	var e := a.entities.get_entity(fid)
	t.check(Oven.wants("meat_raw", e) and Oven.wants("fish_raw", e) and Oven.wants("grain_flour", e)
		and not Oven.wants("cattail_root", e) and not Oven.wants("meat_cooked", e),
		"the oven takes meat, fish and flatbread flour, not every fire food (Block, question 2255)")
	t.check(Oven.kind_of("meat_raw") == "roast" and Oven.kind_of("grain_flour") == "flatbread"
		and Oven.oven_into("fish_raw") == "fish_cooked" and Oven.oven_into("acorn_meal") == "acorn_flatbread",
		"roasts and flatbreads are oven kinds with their own done items")
	t._clear_inv()
	a.give(1, "grain_flour", 1)
	var r := _click(t, a, "grain_flour", fid)
	t.check(not r.get("ok", false) and a.count_item(1, "grain_flour") == 1, "flatbread flour needs a bowl in the oven as on a fire")
	e["stage"] = "fuel"
	e["heat_v"] = float(Fires.cfg()["ref_heat_value"])
	Oven.step(e, float(c["heat_hours"]))
	t.check(Oven.hot_enough(e), "the oven is hot again for roasting")
	e["stage"] = "out"
	t._clear_inv()
	a.give(1, "wooden_bowl", 1)
	a.give(1, "meat_raw", 1)
	a.give(1, "fish_raw", 1)
	a.give(1, "grain_flour", 1)
	_click(t, a, "meat_raw", fid)
	_click(t, a, "fish_raw", fid)
	_click(t, a, "grain_flour", fid)
	var list := Oven.loaves(e)
	t.check(list.size() == 3 and str(list[0].get("kind", "")) == "roast" and str(list[1].get("kind", "")) == "roast"
		and str(list[2].get("kind", "")) == "flatbread", "a roast, a fish and a flatbread go on the oven's floor (%s)" % str(list))
	Oven.step(e, float(c["flatbread_hours"]) + 0.05)
	t.check(bool(list[2].get("baked", false)) and str((list[2]["stack"] as Dictionary)["item"]) == "grain_flatbread"
		and not bool(list[0].get("baked", false)), "the flatbread is done long before the roasts")
	Oven.step(e, float(c["roast_hours"]))
	t.check(bool(list[0].get("baked", false)) and bool(list[1].get("baked", false))
		and str((list[0]["stack"] as Dictionary)["item"]) == "meat_cooked"
		and str((list[1]["stack"] as Dictionary)["item"]) == "fish_cooked", "the meat and fish have roasted through")
	# The fire is out but the walls are hot: they warm the air beside the oven.
	var p: Vector3 = e["pos"]
	var beside := Fires.warmth_at(e, p + Vector3(1.0, 0.0, 0.0))
	t.check(beside > 3.0 and Oven.warmth_at(e, p + Vector3(10.0, 0.0, 0.0)) == 0.0,
		"a hot oven's walls warm the air while they cool (Block, question 2256; %s beside it)" % Units.temp_diff(beside, 0))
	t._clear_inv()
	for i in 3:
		a.request_interact(1, {"kind": "entity", "id": fid})
	t.check(a.count_item(1, "meat_cooked") == 1 and a.count_item(1, "fish_cooked") == 1 and a.count_item(1, "grain_flatbread") == 1
		and Oven.loaves(e).is_empty(), "E takes the roasts and the flatbread out")
	Oven.step(e, float(c["cool_hours"]) + 1.0)
	t.check(Oven.heat(e) == 0.0 and Fires.warmth_at(e, p + Vector3(1.0, 0.0, 0.0)) == 0.0, "a cold oven gives no warmth")


## The dome keeps rain off a complete oven's fire, so it can be fired in the
## rain; the same rain puts out an open fire (Block, question 2253).
static func _rain(t, a: GameAuthority, fid: int) -> void:
	var e := a.entities.get_entity(fid)
	var saved_h: float = a.clock.hours
	Climate.set_fixed(false)
	Climate.set_weather_override("rain")
	e["stage"] = "fuel"
	e["burn_h"] = 6.0
	e["heat_v"] = float(Fires.cfg()["ref_heat_value"])
	for i in 4:
		t.check(Weather.rain_on_fire(a, e, 1.0) == "", "rain does not soak a domed oven's fire (step %d)" % i)
	t.check(str(e["stage"]) == "fuel" and not e.has("rain_h"), "the dome keeps the rain off (Block, question 2253)")
	var open_f := Fires.make_fire((e["pos"] as Vector3) + Vector3(3.0, 0.0, 0.0))
	open_f["stage"] = "fuel"
	open_f["burn_h"] = 6.0
	open_f["heat_v"] = float(Fires.cfg()["ref_heat_value"])
	for i in 4:
		Weather.rain_on_fire(a, open_f, 1.0)
	t.check(str(open_f["stage"]) == "out", "the same rain puts out an open fire beside it")
	Climate.set_weather_override("")
	Climate.set_fixed(true)
	a.clock.hours = saved_h
	e["stage"] = "out"
	e["burn_h"] = 0.0


static func _take_down(t, a: GameAuthority, fid: int) -> void:
	var e := a.entities.get_entity(fid)
	t.check(TakeUp.label(e).contains("oven"), "hold E on the oven offers to knock it down")
	var recovery = load("res://tests/smoke_no_free_items.gd")
	var prior: Dictionary = recovery.snapshot(a)
	var r := TakeUp.route(a, 1, {"kind": "entity", "id": fid})
	recovery.returned(t, a, prior, {}, "oven")
	t.check(r.get("action", "") == "take_down_oven" and not Oven.built(e), "a cold, empty oven comes down (%s)" % str(r.get("reason", "")))


static func _look(t) -> void:
	for st in range(1, 4):
		var e := {"type": "fire", "pos": Vector3.ZERO, "stage": "out", "oven": {"cob": [4, 8, 12][st - 1], "dry": 1.0, "heat": 0.0, "loaves": [], "fired_n": 1, "sooted": true}}
		var mi := OvenModels.node(e)
		t.check(mi != null and mi.mesh != null and mi.mesh.get_surface_count() > 0, "the oven's look builds at stage %d" % st)
		if mi != null:
			mi.free()
	for look in ["dough", "baked", "burnt", "raw_meat", "roasted", "flat_raw", "flat_done"]:
		t.check(OvenModels.loaf(look) != null, "a %s portion has a look" % look)
