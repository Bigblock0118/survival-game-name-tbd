extends RefCounted
## Smoke checks for lifting a jar's lid to drink (Block, question 611) and
## pickling food in vinegar (Block, question 612). Own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test.


static func run_lids(t) -> void:
	print("-- Jar lids: lift the lid off to drink (Block, question 611)")
	var a: GameAuthority = t.authority
	a.survival_frozen = true
	t._clear_inv()
	var jar := Quality.make_stack("water_jar")
	jar["sealed"] = false
	Liquids.add(jar, "birch_wine", 2.0)
	a.give_stack(1, jar)
	a.give_stack(1, Quality.make_stack("pot_lid"))
	var inv := a.inventory(1)
	var jar_addr := ""
	var lid_addr := ""
	for pair in Inventory.stacks(inv):
		if pair[1]["item"] == "water_jar":
			jar_addr = pair[0]
		elif pair[1]["item"] == "pot_lid":
			lid_addr = pair[0]
	var held: Dictionary = Inventory.get_slot(inv, jar_addr)
	var r := Pottery.close_jar(a, 1, lid_addr, {})
	t.check(bool(r.get("ok", false)) and held.has("lid") and Souring.closed(held), "a lid right-clicked onto a carried water jar closes it")
	a.vitals(1)["water"] = 50.0
	var before := Liquids.amount(held)
	r = WaterContainers.drink(a, 1, jar_addr)
	t.check(not bool(r.get("ok", false)) and Liquids.amount(held) == before, "you can't drink from a jar with its lid on")
	t.check(not bool(Liquids.pour_out(a, 1, jar_addr).get("ok", false)) and Liquids.amount(held) == before, "nor pour it out")
	# E aiming at nothing with the jar in hand lifts the lid off.
	var sel_ok: bool = Inventory.held(inv) is Dictionary and Inventory.held(inv)["item"] == "water_jar"
	if not sel_ok:
		# Put the jar in the selected slot so E finds it in hand.
		a.request_move(1, jar_addr, Inventory.selected_addr(inv))
		jar_addr = Inventory.selected_addr(inv)
		held = Inventory.get_slot(inv, jar_addr)
	r = a.request_interact(1, {})
	var lids := 0
	for pair in Inventory.stacks(inv):
		if pair[1]["item"] == "pot_lid":
			lids += int(pair[1]["count"])
	t.check(str(r.get("action", "")) == "lift_lid" and not held.has("lid") and lids == 1, "E with the jar in hand and nothing aimed at lifts the lid off into your pack")
	t.check(not Souring.closed(held) and not bool(held.get("sealed", false)), "with the lid off the jar is open again (and unsealed, as it was before)")
	r = WaterContainers.drink(a, 1, jar_addr)
	t.check(bool(r.get("ok", false)) and Liquids.amount(held) < before, "with the lid off you can drink from it")
	t.check(Souring.tag(held) != "", "wine in a jar with its lid off is open to the air and will sour")
	t.check(a.request_interact(1, {}).get("action", "") != "lift_lid", "E with an open jar in hand lifts nothing")
	t._clear_inv()
	a.survival_frozen = false


static func run(t, site: Vector3i) -> void:
	print("-- Pickling food in vinegar (Block, question 612)")
	var a: GameAuthority = t.authority
	var c := Pickling.cfg()
	t.check(Pickling.picklable("fish_raw") and Pickling.picklable("bird_egg_boiled"), "fish or eggs can be pickled")
	t.check(not Pickling.picklable("honeycomb") and not Pickling.picklable("flint") and not Pickling.picklable("rotten_food"), "honeycomb, stone and rotten food don't pickle")
	var pos := Vector3(site.x + 0.5, site.y + 1.0, site.z + 3.5)
	var jar := Quality.make_stack("storage_jar")
	var slots := []
	slots.resize(int(Storage.cdef("storage_jar").get("slots", 6)))
	jar["contents"] = slots
	var id := a.entities.add({"type": "storage", "pos": pos, "item": jar, "by": 1}, true)
	var e := a.entities.get_entity(id)
	var food := Quality.make_stack("bird_egg_boiled", 4)
	slots[0] = food
	var plain_mult := Storage.spoil_mult(e)

	# Vinegar poured in from a carried container.
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.players[1]["pos"] = pos + Vector3(1.0, 0.0, 0.0)
	t._clear_inv()
	var skin := Quality.make_stack("waterskin")
	Liquids.add(skin, "vinegar", 1.0)
	a.give_stack(1, skin)
	var addr := ""
	for pair in Inventory.stacks(a.inventory(1)):
		if pair[1]["item"] == "waterskin":
			addr = pair[0]
	var water := Quality.make_stack("waterskin")
	Liquids.add(water, "water", 1.0)
	t.check(not Pickling.wants_pour(water, e) and Pickling.wants_pour(skin, e), "vinegar pours into a storage jar for pickling, water doesn't")
	var r := PlaceUses.route(a, 1, addr, Inventory.get_slot(a.inventory(1), addr), {"kind": "entity", "id": id})
	t.check(bool(r.get("ok", false)) and str(r.get("action", "")) == "pour_vinegar" and absf(Pickling.vinegar_l(e) - 1.0) < 0.001,
		"right-clicking vinegar onto the jar pours it in")
	t.check(not Pickling.covered(e) and is_equal_approx(Storage.spoil_mult(e), plain_mult), "without its lid on the jar doesn't pickle")
	e["item"]["lid"] = Quality.make_stack("pot_lid")
	e["item"]["sealed"] = true
	t.check(Pickling.covered(e) and Storage.spoil_mult(e) < Storage.cdef("storage_jar")["sealed_mult"], "lidded with vinegar over the food, it keeps longer than a sealed jar")
	t.check(Pickling.describe(e).find("pickling") >= 0, "the jar says it is pickling")
	# Too many portions for the vinegar: not covered.
	slots[1] = Quality.make_stack("bird_egg_boiled", 16)
	t.check(not Pickling.covered(e), "too little vinegar for the food in it: no pickling")
	slots[1] = null

	# Soaking turns the food pickled, and pickled food keeps longer anywhere.
	t.check(not Pickling.soak(e, float(c["soak_h"]) * 0.5) and not Pickling.is_pickled(food), "half a soak: not pickled yet")
	t.check(Pickling.tag(food) == " (pickling)", "soaking food says so")
	var v0 := Pickling.vinegar_l(e)
	t.check(Pickling.soak(e, float(c["soak_h"]) * 0.6) and Pickling.is_pickled(food), "after its soak the food is pickled")
	t.check(Pickling.vinegar_l(e) < v0, "pickling drinks up some of the vinegar")
	var fresh := Quality.make_stack("bird_egg_boiled", 4)
	var pk := food.duplicate(true)
	pk.erase("spoil")
	Spoilage.advance(fresh, 48.0, 1.0)
	Spoilage.advance(pk, 48.0, 1.0)
	t.check(Spoilage.frac(pk) < Spoilage.frac(fresh) * 0.5, "pickled food out of the jar still keeps far longer than fresh")
	t.check(not Inventory.same_kind(pk, Quality.make_stack("bird_egg_boiled", 1)), "pickled food doesn't stack with fresh")
	t.check(Inventory.label(pk).find("pickled") >= 0, "pickled food says so")
	a.entities.remove(id)
	a.players[1]["pos"] = saved_pos
	t._clear_inv()
