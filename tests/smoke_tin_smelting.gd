extends RefCounted
## Smoke checks for tin smelting (Block, questions 2515 (b) and 2516 (a);
## docs/roadmap/biomes.md, "Tin smelting"): washed tin stone smelts only in
## the shaft furnace, into tin ingots kept for bronze; the crucible refuses
## it and the ingots; a shaft holds one metal at a time. Own file so parallel
## branches don't collide in smoke_test.gd.

const CT := preload("res://tests/smoke_copper_tools.gd")


static func run(t, site: Vector3i) -> void:
	print("-- Tin smelting in the shaft furnace")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for tin smelting")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	_data(t)
	_crucible(t, a, site)
	_shaft(t, a, site)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _data(t) -> void:
	t.check(GameData.item("tin_cake").get("name", "") != "" and GameData.materials().has("tin"), "the tin ingot item and the tin material exist")
	t.check(ShaftFurnace.metal_of("tin_stone") == "tin" and ShaftFurnace.metal_of("picked_ore") == "copper" and ShaftFurnace.metal_of("tin_cake") == "",
		"tin stone smelts to tin, copper ore to copper, and a tin ingot to nothing")
	t.check(ShaftFurnace.cake_item("tin") == "tin_cake" and ShaftFurnace.cake_item("copper") == "copper_cake", "each metal has its own ingot")
	var per := Smelting.lot_kg() / float(ShaftFurnace.tin_charge()["tin_stone"])
	t.check(absf(per - roundf(per)) < 0.001 and per >= 2.0, "a whole number of tin stones makes a tin ingot (%.2f)" % per)


## The crucible on a plain fire refuses tin stone and black sand. Tin
## ingots go in since bronze (Block, question 3460: whole ingots or cut
## pieces, 1 tin to 9 copper; tests/smoke_bronze.gd).
static func _crucible(t, a: GameAuthority, site: Vector3i) -> void:
	var fid := CT._fire(t, site, "fuel")
	a.give(1, "crucible", 1)
	var r := CT._click(t, a, "crucible", fid)
	t.check(r.get("action", "") == "set_crucible", "a crucible sets into the fire")
	for it in ["tin_stone", "tin_sand"]:
		a.give(1, it, 1)
		r = CT._click(t, a, it, fid)
		t.check(not r.get("ok", false) and a.count_item(1, it) == 1, "the crucible refuses %s" % it)
	t.entities.remove(fid)
	t._clear_inv()


static func _shaft(t, a: GameAuthority, site: Vector3i) -> void:
	var fid := CT._fire(t, site, "out")
	var e := a.entities.get_entity(fid)
	var ls := Quality.make_stack("furnace_lining")
	Durability.init(ls)
	a.give_stack(1, ls)
	a.give(1, "tuyere", 1)
	var sst := Quality.make_stack("furnace_shaft")
	Durability.init(sst)
	a.give_stack(1, sst)
	CT._click(t, a, "furnace_lining", fid)
	CT._click(t, a, "tuyere", fid)
	CT._click(t, a, "furnace_shaft", fid)
	var sh := ShaftFurnace.shaft_of(e)
	t.check(not sh.is_empty() and ShaftFurnace.metal_in(sh) == "", "an empty shaft holds no metal yet")
	a.give(1, "tin_sand", 1)
	var r := CT._click(t, a, "tin_sand", fid)
	t.check(not r.get("ok", false) and a.count_item(1, "tin_sand") == 1, "black tin sand is refused: wash it first")
	a.give(1, "tin_stone", 10)
	for i in 10:
		CT._click(t, a, "tin_stone", fid)
	t.check((sh["charge"] as Array).size() == 10 and ShaftFurnace.metal_in(sh) == "tin", "10 tin stones go into the shaft and it now holds tin")
	a.give(1, "picked_ore", 1)
	r = CT._click(t, a, "picked_ore", fid)
	t.check(not r.get("ok", false) and a.count_item(1, "picked_ore") == 1, "copper ore is refused while the shaft holds tin")
	a.give(1, "tin_cake", 1)
	r = CT._click(t, a, "tin_cake", fid)
	t.check(not r.get("ok", false) and a.count_item(1, "tin_cake") == 1, "a tin ingot is refused by the shaft: it goes into a crucible with copper")
	t._clear_inv()
	e["stage"] = "fuel"
	for i in 120:
		ShaftFurnace.step(a, e, 0.05)
	t.check(int(sh.get("cakes", 0)) == 0, "without the bellows the tin stone doesn't smelt (%.0f C)" % float(sh["t"]))
	for i in 60:
		e["blast_until"] = a.clock.hours + 1.0
		ShaftFurnace.step(a, e, 0.05)
	var want := floori(10.0 * float(ShaftFurnace.tin_charge()["tin_stone"]) / Smelting.lot_kg() + 0.0001)
	t.check(int(sh.get("cakes", 0)) == want and (sh["charge"] as Array).is_empty(), "with the bellows the tin stone smelts down into %d tin ingots (%d)" % [want, int(sh.get("cakes", 0))])
	e["stage"] = "out"
	e["blast_until"] = 0.0
	for i in 200:
		ShaftFurnace.step(a, e, 0.05)
	r = a.request_interact(1, {"kind": "entity", "id": fid})
	t.check(r.get("action", "") == "take_cakes" and a.count_item(1, "tin_cake") == want and a.count_item(1, "copper_cake") == 0, "once cool, E breaks out tin ingots, not copper")
	t.check(Journal.has(a, 1, "tin_smelted"), "breaking out the first tin ingots is written in the journal")
	t.check(ShaftFurnace.metal_in(sh) == "", "the emptied shaft holds no metal again")
	a.give(1, "picked_ore", 1)
	r = CT._click(t, a, "picked_ore", fid)
	t.check(r.get("action", "") == "charge_shaft" and ShaftFurnace.metal_in(sh) == "copper", "then it takes copper ore again")
	t.entities.remove(fid)
	for it in a.entities.near(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 3.0, "item"):
		a.entities.remove(int(it["id"]))
