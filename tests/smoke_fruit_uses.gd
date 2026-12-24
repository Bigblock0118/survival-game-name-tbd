extends RefCounted
## Smoke checks for what crab apples and wild cherries become (Block,
## question 3441 (b), 2026-12-24: drying on the rack, the press, juice then
## wine, and stewing): the data that sends them to the rack, the pot, the
## stew and the mortar, mash strained into juice with its pomace or skins
## and stones, the juices fermenting into their wines, and the press.


static func run(t, site: Vector3i) -> void:
	print("-- Fruit uses: crab apples and wild cherries")
	var a: GameAuthority = t.authority
	a.survival_frozen = true
	t._clear_inv()
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(at + Vector3(0, 0, -1.0))
	_data(t)
	_strain(t, a, at, "crab_apple_mash", "crab_apple_juice", "apple_pomace")
	_strain(t, a, at, "cherry_mash", "cherry_juice", "cherry_pulp")
	_ferment(t, a)
	t._clear_inv()


static func _data(t) -> void:
	for pair in [["crab_apples", "crab_apples_dried", "crab_apples_stewed", "crab_apple_mash"],
			["wild_cherries", "cherries_dried", "cherries_stewed", "cherry_mash"]]:
		var raw := str(pair[0])
		var d := GameData.item(raw)
		t.check(DryingRacks.dries(raw) and str(d["dries_into"]) == str(pair[1]) and DryingRacks.dry_hours(raw) > 0.0, "%s dry on a rack into %s" % [raw, pair[1]])
		t.check(float(GameData.item(str(pair[1]))["spoil"]["keeps_h"]) > float(d["spoil"]["keeps_h"]), "dried, %s keep longer than fresh" % raw)
		t.check(Boiling.boils(raw) and str(d["boils_into"]) == str(pair[2]) and Survival.is_food(str(pair[2])), "%s stew in a pot into %s" % [raw, pair[2]])
		t.check(Boiling.boils(str(pair[1])) and str(GameData.item(str(pair[1]))["boils_into"]) == str(pair[2]), "dried %s stew soft again" % raw)
		t.check(Stews.goes_in(raw) and Stews.goes_in(str(pair[1])), "%s, fresh or dried, go in a one-pot stew" % raw)
		t.check(str(d["grinds_into"]) == str(pair[3]) and Mortars.takes(raw) == 4, "%s grind four to a %s" % [raw, pair[3]])
		t.check(Juicing.is_mash(str(pair[3])) and WorldUses.sentence(str(pair[3])).contains("juice"), "%s strains into a juice, named on its Leads-to line" % pair[3])
		t.check(WorldUses.sentence(raw).contains("mash"), "%s's Leads-to line names its mash" % raw)
	t.check(Dyes.of_liquid("cherry_juice") == "red" and Dyes.of_liquid("crab_apple_juice") == "", "cherry juice dyes red; crab apple juice doesn't dye")
	t.check(GameData.item("cherry_pulp").has("paint") and not Survival.is_food("cherry_pulp") and Survival.is_food("apple_pomace"),
		"cherry skins and stones paint and aren't food; apple pomace is a little food")
	t.check(JuicePress.litres_of("crab_apple_mash") > float(Juicing.how("crab_apple_mash")["litres"]) and JuicePress.litres_of("cherry_mash") > float(Juicing.how("cherry_mash")["litres"]),
		"the press wrings more from crab apple and cherry mash than a cloth")


static func _strain(t, a: GameAuthority, at: Vector3, mash: String, juice: String, pulp: String) -> void:
	t._clear_inv()
	var st := Quality.make_stack("water_jar")
	st["sealed"] = true
	var vid := a.entities.add({"type": "vessel", "pos": at + Vector3(0.8, 0.0, 0.0), "stack": st, "heat": 0.0, "boil_h": 0.0, "food": [], "stones": []}, true)
	var ve := a.entities.get_entity(vid)
	a.give_stack(1, Quality.make_stack("cloth"))
	a.give(1, mash, 1)
	t._select(mash)
	var r: Dictionary = a.request_place(1, "", {"kind": "entity", "id": vid})
	t.check(r.get("action", "") == "strain" and Liquids.kind(ve["stack"]) == juice and absf(Liquids.amount(ve["stack"]) - float(Juicing.how(mash)["litres"])) < 0.001,
		"%s squeezed through a cloth gives %s (%s)" % [mash, juice, r.get("reason", "ok")])
	t.check(Liquids.drinkable(ve["stack"]) and not bool(ve["stack"].get("unsafe", false)) and ve["stack"].has(Juicing.AGE_KEY), "%s is safe to drink and dated" % juice)
	t.check(a.count_item(1, pulp) == 1, "%s stays in your hands" % pulp)
	a.entities.remove(vid)
	t._clear_inv()


static func _ferment(t, a: GameAuthority) -> void:
	var now := a.clock.hours
	for pair in [["crab_apple_juice", "crab_apple_wine"], ["cherry_juice", "cherry_wine"]]:
		var jar := Quality.make_stack("water_jar")
		jar["sealed"] = true
		Liquids.add(jar, str(pair[0]), 0.5)
		jar[Juicing.AGE_KEY] = now
		var h := float(Liquids.defs()[str(pair[0])]["ferment_h"])
		t.check(not Juicing.ferment(jar, now + h - 1.0), "%s hasn't turned before its time" % pair[0])
		t.check(Juicing.ferment(jar, now + h + 0.1) and Liquids.kind(jar) == str(pair[1]), "in a sealed jar %s ferments into %s" % pair)
		t.check(Souring.step(jar, float(Liquids.defs()[str(pair[1])]["sour_h"]) + 1.0, now + 500.0) and Liquids.kind(jar) == "vinegar", "%s left open sours into vinegar" % pair[1])
	t.check(float(Liquids.defs()["crab_apple_juice"]["ferment_h"]) > float(Liquids.defs()["cherry_juice"]["ferment_h"]), "crab apple juice takes longer to ferment than cherry juice")
	# Carried juice ferments in the curing pass, and the message names the wine.
	t._clear_inv()
	var skin := Quality.make_stack("waterskin")
	skin["sealed"] = true
	Liquids.add(skin, "crab_apple_juice", 0.4)
	skin[Juicing.AGE_KEY] = a.clock.hours - float(Liquids.defs()["crab_apple_juice"]["ferment_h"]) - 1.0
	a.give_stack(1, skin)
	var said: Array[String] = []
	var hear := func(p: int, text: String) -> void:
		if p == 1:
			said.append(text)
	a.feedback.connect(hear)
	Juicing.ferment_all(a)
	a.feedback.disconnect(hear)
	var heard := " ".join(said)
	t.check(heard.contains("crab apple wine") and not heard.contains("berry"), "the fermenting message names crab apple wine: %s" % heard)
	t._clear_inv()
