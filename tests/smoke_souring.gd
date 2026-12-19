extends RefCounted
## Smoke checks for mead and birch wine souring (Block, question 445: a lid
## seals a jar like pitch and keeps mead from souring). Own file; run from
## smoke_test.gd with `t` = the smoke test.


static func run(t) -> void:
	print("-- Mead and birch wine souring (Block, question 445)")
	var a: GameAuthority = t.authority
	t.check(Liquids.defs().has("vinegar"), "the vinegar liquid kind exists")
	t.check(float(Liquids.defs()["mead"].get("sour_h", 0.0)) > 0.0 and float(Liquids.defs()["birch_wine"].get("sour_h", 0.0)) > 0.0, "mead and birch wine sour after a while open")
	var now := a.clock.hours
	var ferment := float(Bees.mead_cfg()["ferment_hours"])
	var mead_sour := float(Liquids.defs()["mead"]["sour_h"])

	# Mead in a jar with no lid: honey water doesn't count while fermenting.
	var jar := Quality.make_stack("water_jar")
	jar["water_l"] = WaterContainers.capacity("water_jar")
	jar["brew_h"] = now
	jar["brew_kcal"] = 400.0
	jar["brew_combs"] = 1
	t.check(not Souring.step(jar, ferment * 0.9, now + ferment * 0.9), "honey water still fermenting doesn't sour")
	t.check(float(jar.get(Souring.AIR_KEY, 0.0)) == 0.0, "no air hours counted before it is mead")
	t.check(Souring.tag(jar) != "", "an open container of mead says it will sour")
	var t1 := now + ferment + mead_sour * 0.5
	t.check(not Souring.step(jar, t1 - (now + ferment * 0.9), t1) and Liquids.kind(jar) == Liquids.MEAD, "half the souring time open: still mead")
	t.check(absf(float(jar[Souring.AIR_KEY]) - mead_sour * 0.5) < 0.01, "only the hours since it finished fermenting count")
	var t2 := t1 + mead_sour * 0.5 + 1.0
	t.check(Souring.step(jar, t2 - t1, t2), "mead left open sours")
	t.check(Liquids.kind(jar) == "vinegar" and not jar.has("brew_h") and absf(Liquids.amount(jar) - WaterContainers.capacity("water_jar")) < 0.001, "it turns into the same amount of vinegar")
	t.check(Souring.tag(jar) == "" and not Souring.step(jar, 1000.0, t2 + 1000.0), "vinegar doesn't change further")

	# The same mead in a lidded (sealed) jar keeps.
	var lidded := Quality.make_stack("water_jar")
	lidded["water_l"] = WaterContainers.capacity("water_jar")
	lidded["brew_h"] = now
	lidded["brew_kcal"] = 400.0
	lidded["sealed"] = true
	lidded["lid"] = Quality.make_stack("pot_lid")
	t.check(not Souring.step(lidded, ferment + mead_sour * 3.0, now + ferment + mead_sour * 3.0) and Liquids.kind(lidded) == Liquids.MEAD, "mead in a lidded jar never sours")
	t.check(Souring.tag(lidded) == "", "a sealed container doesn't warn about souring")

	# Pitch on the seams doesn't close the mouth: mead in a pitch-sealed
	# bark container still sours.
	var bark := Quality.make_stack("bark_container")
	bark["sealed"] = true
	bark["water_l"] = WaterContainers.capacity("bark_container")
	bark["brew_h"] = now
	bark["brew_kcal"] = 100.0
	t.check(not Souring.closed(bark), "a pitch-sealed bark container is still open-mouthed")
	t.check(Souring.step(bark, ferment + mead_sour + 1.0, now + ferment + mead_sour + 1.0), "mead in a pitch-sealed bark container sours")
	t.check(Souring.closed(Quality.make_stack("waterskin")) and Souring.closed(Quality.make_stack("bladder_flask")), "waterskins and bladder flasks are tied shut")

	# Birch wine in a pitch-sealed tub (open mouth) sours sooner than mead.
	var wine_sour := float(Liquids.defs()["birch_wine"]["sour_h"])
	t.check(wine_sour < mead_sour, "birch wine sours sooner than mead")
	var skin := Quality.make_stack("bark_tub")
	skin["sealed"] = true
	Liquids.add(skin, "birch_wine", 3.0)
	t.check(not Souring.step(skin, wine_sour * 0.6, now + wine_sour * 0.6), "birch wine keeps a while open")
	# Pouring some into a waterskin carries its air hours.
	var sealed := Quality.make_stack("waterskin")
	var moved := Liquids.transfer(skin, sealed, 1.0)
	t.check(moved > 0.0 and absf(float(sealed.get(Souring.AIR_KEY, 0.0)) - wine_sour * 0.6) < 0.01, "poured wine keeps its hours open to the air")
	t.check(Souring.step(skin, wine_sour * 0.5, now + wine_sour * 1.1) and Liquids.kind(skin) == "vinegar", "birch wine left open sours into vinegar")
	t.check(not Souring.step(sealed, wine_sour, now + wine_sour * 2.0) and Liquids.kind(sealed) == "birch_wine", "the part poured into a tied skin keeps")
	Liquids.empty(skin)
	t.check(not skin.has(Souring.AIR_KEY), "emptying a container forgets its air hours")

	# Through the authority's curing pass: a carried open jar sours, a
	# lidded one keeps (the lid put on with Pottery.close_jar).
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	var carried := Quality.make_stack("bark_container")
	carried["sealed"] = true
	Liquids.add(carried, "birch_wine", 1.0)
	a.give_stack(1, carried)
	var shut := Quality.make_stack("water_jar")
	Liquids.add(shut, "birch_wine", 2.0)
	a.give_stack(1, shut)
	a.give(1, "pot_lid", 1)
	t._select("pot_lid")
	var rl: Dictionary = a.request_place(1, "", {})
	var lidded_jar := false
	for pair in Inventory.stacks(a.inventory(1)):
		if pair[1]["item"] == "water_jar" and pair[1].has("lid"):
			lidded_jar = true
	t.check(rl.get("action", "") == "lid" and lidded_jar, "a lid closes the carried water jar")
	a.cure_now()
	a.clock.hours += wine_sour + 1.0
	a.cure_now()
	var kinds := {}
	for pair in Inventory.stacks(a.inventory(1)):
		kinds[pair[1]["item"]] = Liquids.kind(pair[1])
	t.check(kinds.get("bark_container", "") == "vinegar", "the curing pass sours wine carried in an open container")
	t.check(kinds.get("water_jar", "") == "birch_wine", "the curing pass leaves wine in a lidded jar alone")
	var v := a.vitals(1)
	v["water"] = 50.0
	v["kcal"] = 1000.0   # a new game starts full (Block, 2026-12-19): leave room for the sip's energy
	var k0 := float(v["kcal"])
	t._select("bark_container")
	var r: Dictionary = a.request_place(1, "", {})
	t.check(r.get("action", "") == "drink" and float(v["kcal"]) > k0, "vinegar can still be sipped")
	t._clear_inv()
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false
