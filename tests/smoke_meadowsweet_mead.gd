extends RefCounted
## Question 3436. Exercise both musts through the placement request.


static func run(t) -> void:
	var a: GameAuthority = t.authority
	var pos: Vector3 = a.players[1]["pos"]
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("meadowsweet_tops", 4))
	t._select("meadowsweet_tops")
	for berry in [false, true]:
		var jar := Quality.make_stack("water_jar")
		jar.merge({"sealed": true, "water_l": 0.5}, true)
		if berry:
			jar["liquid"] = "berry_must"
			jar[Juicing.AGE_KEY] = a.clock.hours
		else:
			jar["brew_h"] = a.clock.hours
			jar["brew_kcal"] = 200.0
			jar["brew_combs"] = 1.0
		var id := a.entities.add({"type": "vessel", "pos": pos + Vector3.RIGHT, "stack": jar, "heat": 0.0, "boil_h": 0.0, "food": [], "stones": []}, true)
		var st: Dictionary = a.entities.get_entity(id)["stack"]
		var target := {"kind": "entity", "id": id}
		var before := Inventory.count_item(a.inventory(1), "meadowsweet_tops")
		var result := a.request_place(1, "", target)
		t.check(result.get("action") == "stir_meadowsweet", "stir the tops into the must")
		a.request_place(1, "", target)
		t.check(before - Inventory.count_item(a.inventory(1), "meadowsweet_tops") == int(BerryMead.cfg()["tops_per_vessel"]), "only one dose per brew")
		if berry:
			t.check(Juicing.ferment(st, a.clock.hours + float(Liquids.defs()["berry_must"]["ferment_h"])) and Liquids.kind(st) == "flower_mead", "berry Meadwort finishes on time")
		else:
			var portion := Quality.make_stack("bark_container")
			Liquids.transfer(st, portion, 0.1)
			t.check(Liquids.kind(portion) == "meadwort" and portion.get("brew_h") == a.clock.hours, "pouring keeps the flower and brew age")
			st["brew_h"] = a.clock.hours - float(Bees.mead_cfg()["ferment_hours"]) - 1.0
			t.check(Bees.is_mead(a, st) and Liquids.drinkable(st), "Meadwort matures like mead")
			st.erase("liquid")
			t.check(not BerryMead.brewing(a, st), "finished ordinary mead refuses flowers")
		a.entities.remove(id)
	t._clear_inv()
