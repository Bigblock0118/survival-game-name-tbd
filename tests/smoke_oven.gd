extends RefCounted
## Smoke checks for the clay oven and sourdough bread (Block, question 2213,
## 2026-12-22; Oven): flour and water sour into a starter that is fed with
## flour, a starter kneaded with flour rises into dough; an oven of cob goes
## up over a cold fire pit, dries, heats with a fire inside, and bakes risen
## dough on its floor once the flames are down; bread keeps longer than
## flatbread, chars in flames, and the oven comes down again. Own file; run
## from smoke_test.gd with `t` = the smoke test.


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


## The starter and the dough: Paint.mix with water, Spoilage ripening.
static func _dough(t) -> void:
	var a: GameAuthority = t.authority
	t._clear_inv()
	a.give(1, "grain_flour", 2)
	a.give_stack(1, _water())
	t._select("grain_flour")
	t.check(Paint.wants_mix(a, 1, "grain_flour", {}), "flour right-clicked with water carried stirs into a paste")
	var r := a.request_place(1, "", {})
	t.check(r.get("ok", false) and a.count_item(1, "starter_mix") == 1 and a.count_item(1, "grain_flour") == 1,
		"flour and water make flour and water souring (%s)" % str(r.get("reason", "")))
	var mix := Quality.make_stack("starter_mix")
	t.check(Spoilage.tag(mix).contains("ready in") and Spoilage.describe_line(mix).contains("sourdough starter"),
		"the paste says when it becomes a starter, not when it spoils")
	Spoilage.advance(mix, 40.0, 1.0)
	t.check(str(mix["item"]) == "starter_mix", "after 40 hours at the reference warmth it is still souring")
	Spoilage.advance(mix, 40.0, 1.0)
	t.check(str(mix["item"]) == "sourdough_starter" and Spoilage.frac(mix) == 0.0, "after about three days it has soured into a fresh starter")
	var warm := Quality.make_stack("starter_mix")
	Spoilage.advance(warm, 40.0, Spoilage.temp_mult(20.0))
	t.check(str(warm["item"]) == "sourdough_starter", "kept warm it sours faster")
	var unfed := Quality.make_stack("sourdough_starter")
	Spoilage.advance(unfed, 400.0, 1.0)
	t.check(str(unfed["item"]) == str(Spoilage.cfg()["rotten_item"]), "a starter left unfed goes off")
	# Feeding: one starter, a flour and a splash of water make two fresh starters.
	t._clear_inv()
	var old := Quality.make_stack("sourdough_starter")
	old["spoil"] = 0.8
	a.give_stack(1, old)
	a.give_stack(1, _water())
	t._select("sourdough_starter")
	r = a.request_place(1, "", {})
	t.check(not r.get("ok", false) and a.count_item(1, "sourdough_starter") == 1, "no flour carried: the starter can't be fed")
	a.give(1, "grain_flour", 1)
	t._select("sourdough_starter")
	r = a.request_place(1, "", {})
	t.check(r.get("ok", false) and a.count_item(1, "sourdough_starter") == 2 and a.count_item(1, "grain_flour") == 0,
		"fed flour and water, the starter doubles (%s)" % str(r.get("reason", "")))
	# The dough recipe, and rising.
	var rc: Dictionary = GameData.recipes().get("sourdough_dough", {})
	t.check(str(rc.get("input", "")) == "sourdough_starter" and str(rc.get("output", "")) == "bread_dough"
		and int((rc["stages"][0]["uses"] as Dictionary).get("grain_flour", 0)) == 2, "a starter kneaded with 2 grain flour makes sourdough")
	var dough := Quality.make_stack("bread_dough")
	Spoilage.advance(dough, 3.0, Spoilage.temp_mult(20.0))
	t.check(str(dough["item"]) == "bread_dough", "the dough has not risen after a few hours")
	Spoilage.advance(dough, 3.0, Spoilage.temp_mult(20.0))
	t.check(str(dough["item"]) == "risen_dough", "in a warm room it has risen in about six hours")
	t.check(Oven.bakes_into("risen_dough") == "sourdough_loaf" and Oven.still_rising("bread_dough"), "risen dough bakes into a loaf; fresh dough must rise first")
	var loaf: Dictionary = Spoilage.def_of("sourdough_loaf")
	var flat: Dictionary = Spoilage.def_of("grain_flatbread")
	t.check(float(loaf["keeps_h"]) > 2.0 * float(flat["keeps_h"]), "a sourdough loaf keeps far longer than flatbread (Block, question 2213)")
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


static func _take_down(t, a: GameAuthority, fid: int) -> void:
	var e := a.entities.get_entity(fid)
	t.check(TakeUp.label(e).contains("oven"), "hold E on the oven offers to knock it down")
	var r := TakeUp.route(a, 1, {"kind": "entity", "id": fid})
	t.check(r.get("action", "") == "take_down_oven" and not Oven.built(e), "a cold, empty oven comes down (%s)" % str(r.get("reason", "")))


static func _look(t) -> void:
	for st in range(1, 4):
		var e := {"type": "fire", "pos": Vector3.ZERO, "stage": "out", "oven": {"cob": [4, 8, 12][st - 1], "dry": 1.0, "heat": 0.0, "loaves": [], "fired_n": 1, "sooted": true}}
		var mi := OvenModels.node(e)
		t.check(mi != null and mi.mesh != null and mi.mesh.get_surface_count() > 0, "the oven's look builds at stage %d" % st)
		if mi != null:
			mi.free()
	for look in ["dough", "baked", "burnt"]:
		t.check(OvenModels.loaf(look) != null, "a %s loaf has a look" % look)
