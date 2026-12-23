extends RefCounted
## Smoke checks for fireclay and the fireclay crucible (Block, questions 282
## and 244, 2026-12-18): fireclay kneaded from a fixed 2 clay to 1 grog, a
## crucible coil-built from it that needs no other temper, dries, slumps back
## into fireclay when soaked, and pit-fires into a crucible drawn as a box
## model. Own file so parallel branches don't collide in smoke_test.gd; run
## from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Fireclay and the crucible (Q282, Q244)")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the crucible")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	_data(t)
	_fireclay(t, a, site)
	_crucible(t, a, site)
	_slump(t, a, site)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


## The recipes, items and art.
static func _data(t) -> void:
	var r := GameData.recipe("fireclay")
	t.check(str(r.get("input", "")) == "clay" and str(r.get("output", "")) == "fireclay" and str(r.get("name", "")).contains("2 clay : 1 crushed pottery"),
		"the fireclay recipe starts from clay and names its ratio, 2 clay : 1 crushed pottery (Q282)")
	var grog := 0
	var clay := 1   # the input lump
	for sg in r.get("stages", []):
		grog += int((sg.get("uses", {}) as Dictionary).get("grog", 0))
		clay += int((sg.get("uses", {}) as Dictionary).get("clay", 0))
	t.check(clay == 2 and grog == 1, "fireclay takes exactly 2 clay and 1 grog (%d, %d)" % [clay, grog])
	var cr := GameData.recipe("unfired_crucible")
	t.check(Coiling.is_coil(cr) and Coiling.validate("unfired_crucible", cr).is_empty() and Skills.kind_of(cr) == "pottery"
		and str(cr.get("input", "")) == "fireclay", "the crucible is a coil recipe of fireclay in the pottery skill")
	var g := Pottery.gdef("unfired_crucible")
	t.check(str(g.get("fires_into", "")) == "crucible" and not GameData.item("crucible").get("crucible", {}).is_empty(),
		"unfired crucibles fire into crucibles")
	t.check(PotModels.has_shape("crucible") and EntityViews.SCATTER_SHAPES.has("crucible")
		and EntityViews.shape_of("crucible") == "crucible" and EntityViews.shape_of("unfired_crucible") == "crucible"
		and absf(PotModels.mesh("crucible").get_aabb().size.y - 0.08) < 0.001,
		"the crucible is a box model 8 cm tall, on the ground and in the firing pit")
	t.check(Pottery.body_of("unfired_crucible") == "fireclay" and Pottery.body_of("unfired_pot") == "clay"
		and Pottery.clay_of("unfired_crucible") == 1, "a crucible is made of 1 fireclay; pots stay clay")


## Knead fireclay: lay clay, choose the recipe, work both steps by hand.
static func _fireclay(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	a.give(1, "clay", 2)
	a.give(1, "grog", 1)
	t._select("clay")
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true   # Shift+right-click: lay the clay to craft, not as a cell
	var wid := int(a.request_place(1, "", tgt).get("id", -1))
	a.request_craft_choose(1, wid, "fireclay")
	t.check(wid >= 0 and a.entities.get_entity(wid).get("recipe", "") == "fireclay", "clay laid down takes the fireclay recipe")
	var r: Dictionary = t._work_with(wid, {"": ToolDefs.HAND})
	t.check(r.get("completed", false), "kneading the grog and second clay in finishes it (%s)" % r.get("reason", ""))
	t.tick(100)
	var got := a.count_item(1, "fireclay")
	if got == 0:   # finished pieces may drop at the workpiece
		for e in a.entities.near(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 2.0, "item"):
			if e.get("item", "") == "fireclay":
				got += int(e.get("count", 1))
				a.entities.remove(int(e["id"]))
	t.check(got == 2 and a.count_item(1, "clay") == 0 and a.count_item(1, "grog") == 0,
		"2 clay and 1 grog make 2 fireclay (%d)" % got)


## Coil a crucible from fireclay: no temper carried, yet it is grog-tempered.
static func _crucible(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	a.give(1, "fireclay", 1)
	a.give(1, "sand", 1)   # would be kneaded into plain clay; fireclay needs none
	t._select("fireclay")
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	var wid := int(a.request_place(1, "", tgt).get("id", -1))
	t.check(wid >= 0 and a.request_craft_choose(1, wid, "unfired_crucible").get("ok", false), "fireclay laid down takes the crucible recipe")
	var e: Dictionary = a.entities.get_entity(wid)
	var r := GameData.recipe("unfired_crucible")
	var res := {}
	for k in Coiling.total(r):
		t.tick(5000)
		res = a.request_craft_weave(1, wid, _cell(e, k, Coiling.target_half(r, k)), true)
		if k > 0 and not res.get("completed", false):
			t.tick(5000)
			res = a.request_craft_weave(1, wid, _cell(e, k, 1), false)
	var out: Dictionary = res.get("output", {})
	t.check(str(out.get("item", "")) == "unfired_crucible", "coiling it gives an unfired crucible")
	t.check(bool(out.get("temper_grog", false)) and a.count_item(1, "sand") == 1,
		"the crucible is grog-filled by its fireclay; the sand carried is left alone")
	# Pit-fire it: dry, grog-tempered, hard-fired.
	var st := out.duplicate(true) if not out.is_empty() else Quality.make_stack("unfired_crucible")
	st["dry"] = 1.0
	st["temper_grog"] = true
	var fired: Dictionary = Pottery.fired_stacks(st, false, 1.0)[0]
	t.check(str(fired["item"]) == "crucible" and bool(fired.get("fire_hard", false)) and bool(fired.get("temper_grog", false)),
		"fired hot, it comes out a hard-fired crucible")
	var plain := Quality.make_stack("unfired_pot")
	plain["dry"] = 1.0
	t.check(Pottery.crack_chance({"stack": st, "packed": false}) < Pottery.crack_chance({"stack": plain, "packed": false}),
		"a dry fireclay crucible cracks less often than an untempered pot")
	t.check(Pottery.fired_stacks(st, true)[0]["item"] == "potsherd", "a cracked crucible gives potsherds, ground back into grog")
	# Clean up whatever the coiling dropped.
	for x in a.entities.near(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 2.0, "item"):
		if x.get("item", "") == "unfired_crucible":
			a.entities.remove(int(x["id"]))


## Soaked, an unfired crucible slumps back into fireclay, not plain clay.
static func _slump(t, a: GameAuthority, site: Vector3i) -> void:
	var at := Vector3(site.x + 1.5, site.y + 1, site.z + 1.5)
	var id := a._spawn_item(Quality.make_stack("unfired_crucible"), at)
	var e := a.entities.get_entity(id)
	e["soak"] = float(Pottery.cfg()["slump_rain_h"]) + 0.1
	t.check(Pottery.slumps(a, id, e), "a rain-soaked unfired crucible slumps")
	var back := a.entities.near(at, 0.6, "item").filter(func(x): return x.get("item", "") == "fireclay")
	t.check(back.size() == 1 and int(back[0].get("count", 0)) == 1, "and gives back its fireclay")
	for x in back:
		a.entities.remove(int(x["id"]))
	# Carried into deep water: the same.
	t._clear_inv()
	a.give(1, "unfired_crucible", 1)
	var inv := a.inventory(1)
	var before := Inventory.count_item(inv, "fireclay")
	var saved := float(Pottery.cfg()["carried_soak_m"])
	Pottery.cfg()["carried_soak_m"] = -1.0   # any depth soaks it, for the check
	var slumped := Pottery.slump_carried(a, 1)
	Pottery.cfg()["carried_soak_m"] = saved
	t.check(slumped and Inventory.count_item(inv, "unfired_crucible") == 0 and Inventory.count_item(inv, "fireclay") == before + 1,
		"carried into deep water it slumps back into fireclay too")


## Grid index of coil k (0 = base), half-width `half` on the right side.
static func _cell(e: Dictionary, k: int, half: int) -> int:
	var w := int(e["w"])
	return Coiling.row_of(e, k) * w + w / 2 + half - 1


## Block, question 630: a measure of grog is two potsherds ground together,
## so 2 clay : 1 grog by count is about a third grog by weight.
static func run_grog(t, site: Vector3i) -> void:
	print("-- Grog: two potsherds to a measure (Block, question 630)")
	var a: GameAuthority = t.authority
	t.check(Mortars.takes("potsherd") == 2, "two potsherds grind together into one grog")
	var grog_kg := float(GameData.item("grog")["weight"])
	var clay_kg := float(GameData.item("clay")["weight"])
	var share := grog_kg / (2.0 * clay_kg + grog_kg)
	t.check(share > 0.25 and share < 0.4, "2 clay : 1 grog is about a third grog by weight (%.0f%%)" % (share * 100.0))
	t.check(absf(grog_kg - 2.0 * float(GameData.item("potsherd")["weight"])) < 0.001, "a measure of grog weighs as much as the two sherds it came from")
	var pos := Vector3(site.x + 0.5, site.y + 1.0, site.z + 0.5)
	var id := a.entities.add({"type": "mortar", "pos": pos, "stack": Quality.make_stack("mortar_stone"), "load": Quality.make_stack("potsherd", 1), "work": 0.0, "done": []}, true)
	var e := a.entities.get_entity(id)
	a.players[1]["last_swing"] = -100000
	var r := Mortars.grind(a, 1, id, e, "hammerstone", 50.0)
	t.check(not bool(r.get("ok", false)) and float(e["work"]) == 0.0, "one potsherd alone won't grind: it needs a second")
	e["load"]["count"] = 3
	e["work"] = Mortars.work_needed("potsherd") - 0.01
	a.players[1]["last_swing"] = -100000
	r = Mortars.grind(a, 1, id, e, "hammerstone", 50.0)
	var done: Array = e["done"]
	t.check(bool(r.get("completed", false)) and done.size() == 1 and done[0]["item"] == "grog" and int(done[0]["count"]) == 1 and Mortars.loaded(e) == 1,
		"grinding takes two potsherds for one grog")
	a.entities.remove(id)
