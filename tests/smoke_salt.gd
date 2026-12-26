extends RefCounted
## Smoke checks for salt springs, boiling brine into salt and salting meat,
## fish and hides (Block chose salt, 2026-12-22; questions 2010-2012). Own
## file so parallel branches don't collide in smoke_test.gd; run from there
## with `t` = the smoke test.


## Where the springs rise, the pool and its salt crust, brine there.
static func run_springs(t) -> void:
	print("-- Salt springs: very rare, on region faults, a brine pool ringed by salt crust (question 2010)")
	var w: VoxelWorld = t.world
	var gen := w.gen
	var seed: int = gen.seed
	var first := 0
	for r in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		if not SaltSprings.of_region(gen, r).is_empty():
			first += 1
	t.check(first == 0, "the first map has no salt spring: finding one takes a journey (%d)" % first)
	# About one region in four or five further out has one, each on its
	# region's fault, over bedded rock, out of volcanic fields and clear of
	# rivers and streams, and the ring just round the first map always has
	# one (a world of its own with room for them: the test world is the first map).
	var wide := VoxelWorld.new()
	wide.set_span(2, 2, 4, 4)
	wide.generate(seed, true, [Vector3(500, 0, 500)])
	var wg := wide.gen
	var n := 0
	var regions := 0
	var placed_ok := 0
	var ring := 0
	var spring := PackedFloat32Array()
	var geo := Geology.noises(seed)
	var nz := wg._net_noises()
	for rz in range(-2, 4):
		for rx in range(-2, 4):
			var r := Vector2i(rx, rz)
			if WorldGenerator.in_first_map(r) or not wg.region_in_map(r):
				continue
			regions += 1
			var s := SaltSprings.of_region(wg, r)
			if s.is_empty():
				continue
			n += 1
			if SaltSprings._in_ring(r):
				ring += 1
				if spring.is_empty():
					spring = s
			var f := Geology.fault_of(rx, rz, seed)
			var rel := Vector2(s[0] - f[0], s[1] - f[1])
			var along := absf(rel.x * f[2] + rel.y * f[3])
			var across := absf(-rel.x * f[3] + rel.y * f[2])
			var col := Geology.column(floori(s[0]), floori(s[1]), seed, geo[0], geo[1])
			var fh := WorldGenerator.natural_height(s[0], s[1], nz["large"], nz["detail"], nz["hills"], nz["ridge"], Basins.tilt_at(s[0], s[1], seed), nz["mount"])
			if along <= SaltSprings.ALONG * Geology.FAULT_REACH + 0.01 and across <= SaltSprings.ACROSS_M + 0.01 \
					and Geology.volcanic(s[0], s[1], seed, geo[0]) <= 0.0 and fh - col.x >= SaltSprings.MIN_BEDS \
					and wg._channel_dist(s[0], s[1], nz["river"], nz["stream"]) >= s[2] + SaltSprings.CHANNEL_CLEAR:
				placed_ok += 1
	t.check(regions > 10 and n >= regions * 0.08 and n <= regions * 0.4, "about one region in four or five further out has a salt spring (%d of %d)" % [n, regions])
	t.check(n > 0 and placed_ok == n, "every salt spring rises on its region's fault over bedded rock, out of volcanic fields and clear of running water (%d of %d)" % [placed_ok, n])
	t.check(ring >= 1, "at least one region just round the first map has a salt spring, so every world has one within reach (%d)" % ring)
	# Laid out from the seed alone: the same again after the cache is cleared.
	var any_r := WorldGenerator.region_of_column(Vector2i(floori(spring[0]) >> 4, floori(spring[1]) >> 4)) if not spring.is_empty() else Vector2i(2, 0)
	var again: PackedFloat32Array = wg._net_salt.get(any_r, PackedFloat32Array())
	wg._net_salt.clear()
	var redo := SaltSprings.of_region(wg, any_r)
	t.check(redo == again, "a region's salt spring comes out the same when laid out again")
	if not spring.is_empty():
		_check_pool(t, wide, spring)
	wide.free()


## The pool and its crust in world `w` (its columns are filled from the generator).
static func _check_pool(t, w: VoxelWorld, spring: PackedFloat32Array) -> void:
	var cx := floori(spring[0])
	var cz := floori(spring[1])
	var crust := BlockRegistry.id("salt_crust")
	var crust_h := BlockRegistry.id("salt_crust_half")
	t.check(crust > 0 and crust < 255 and crust_h > 0 and crust_h < 255, "the salt crust's block states fit the generator's ground bytes (%d, %d)" % [crust, crust_h])
	var water := 0
	var crusted := 0
	var crust_in_pool := 0
	var targets: Array[Dictionary] = []
	var rr := ceili(spring[2] + SaltSprings.CRUST_M + SaltSprings.CRUST_WOBBLE + 1.0)
	for dz in range(-rr, rr + 1):
		for dx in range(-rr, rr + 1):
			var x := cx + dx
			var z := cz + dz
			var top := _top_cell(w, x, z)
			var d := Vector2(x + 0.5 - spring[0], z + 0.5 - spring[1]).length() - spring[2]
			if top == VoxelDefs.WATER and d < 0.0:
				water += 1
			var gb := w.get_block(x, w.surface_block_y(x, z), z)
			if top == crust or top == crust_h or gb == crust or gb == crust_h:
				if d < -0.6:
					crust_in_pool += 1
				else:
					crusted += 1
					if targets.size() < 2 and Salt.is_crust(top):
						for y in range(160 + Basins.LIFT * 2, 0, -1):
							var mc := Vector3i(x * 2, y, z * 2)
							if w.get_micro(mc.x, mc.y, mc.z) == top:
								targets.append({"kind": "voxel", "micro": mc, "material": top, "normal": Vector3i.UP, "position": GameAuthority.micro_center(mc) + Vector3(0, 0.25, 0)})
								break
	t.check(water >= 6, "a salt spring is a small pool of still water (%d columns)" % water)
	t.check(crusted >= 20 and crust_in_pool == 0, "white salt crust rings the pool, none of it under the water (%d crusted)" % crusted)
	t.check(SaltSprings.brine_at(w, cx, cz) and not SaltSprings.brine_at(w, cx + 12, cz + 12), "the pool's water is brine, the ground a little way off isn't")
	t.check(not w.springs.has(Vector3(spring[0], spring[3] + 1.0, spring[1])), "a salt spring isn't counted as a fresh spring for safe drinking water")
	t.check(targets.size() == 2, "found two actual salt crust cells to scrape")
	if targets.size() == 2:
		_check_scraping(t, w, targets)


## Scrape the actual generated crust through the same gateway as a co-op
## swing. Use a local authority and clock so this doesn't disturb later tests.
static func _check_scraping(t, w: VoxelWorld, targets: Array[Dictionary]) -> void:
	print("-- Primitive salt gathering (question 2014)")
	var a := GameAuthority.new()
	var em := EntityManager.new()
	var clock := GameClock.new()
	a.setup(w, em, clock)
	var first := targets[0]
	var second := targets[1]
	var mc: Vector3i = first["micro"]
	var mc2: Vector3i = second["micro"]
	var pos := GameAuthority.micro_center(mc) + Vector3(0, 0.5, 0)
	a.add_player(1, pos)
	a.add_player(2, GameAuthority.micro_center(mc2) + Vector3(0, 0.5, 0))
	var knife := Quality.make_stack("stone_knife")
	var flake := Quality.make_stack("chert_flake")
	var inv := a.inventory(1)
	var inv2 := a.inventory(2)
	inv["hotbar"][0] = flake
	inv2["hotbar"][0] = knife
	var key := Salt.scrape_key(w, mc)
	t.check(key != "" and key == Salt.scrape_key(w, mc2), "crust cells on one spring share a single saved cooldown")
	t.check(not Salt.can_scrape(ToolDefs.HAND) and not Salt.can_scrape("hammerstone") and Salt.can_scrape("stone_knife") and Salt.can_scrape("chert_flake"), "only a sharp flake or knife can scrape salt")
	var durability := int(flake["dur"])
	# A distant request and a full hotbar both leave the spring untouched.
	a.players[1]["pos"] = pos + Vector3(20, 0, 0)
	t.check(not a.request_swing(1, first).get("ok", false) and not a.work.has(key), "out-of-reach scraping cannot use the spring")
	a.players[1]["pos"] = pos
	for i in range(1, Inventory.hotbar_size(inv)):
		inv["hotbar"][i] = Quality.make_stack("chert_flake")
	t.check(not a.request_swing(1, first).get("ok", false) and not a.work.has(key) and int(flake["dur"]) == durability, "a full inventory refuses the scrape without wear or cooldown")
	inv["hotbar"][1] = null
	var c := HintCtx.new()
	c.bind(a, em, w, clock, 1)
	c.look(first, pos, false)
	t.check(TargetHints.text(TargetHints.info(c)).contains("Scrape one portion of salt") and a.swing_seconds(1, first) > 0.0, "the crosshair and swing pacing offer scraping with a flake")
	var res := a.request_swing(1, first)
	t.check(res.get("ok", false) and res.get("action", "") == "scrape" and a.count_item(1, Salt.SALT_ITEM) == 1 and int(flake["dur"]) < durability, "one flake swing yields one portion and wears the tool")
	t.check(w.get_micro(mc.x, mc.y, mc.z) == int(first["material"]), "scraping does not destroy the crust")
	var knife_dur := int(knife["dur"])
	t.check(not a.request_swing(2, second).get("ok", false) and a.count_item(2, Salt.SALT_ITEM) == 0 and int(knife["dur"]) == knife_dur, "another player cannot scrape a different cell during the cooldown")
	t.check(TargetHints.text(TargetHints.info(c)).contains("Crust replenishes"), "the crosshair reports the spring's recovery time")
	var saved := a.to_save()
	a.work.clear()
	a.from_save(saved)
	t.check(Salt.scrape_wait(a, key) > 0.0 and not a.request_swing(2, second).get("ok", false), "saving and restoring preserves the spring's cooldown")
	var before := float(Salt.cfg()["crust_regrow_h"])
	clock.hours += before - 0.01
	t.check(not a.request_swing(2, second).get("ok", false), "the crust is not ready just before the recovery interval")
	clock.hours += 0.01
	t.check(a.request_swing(2, second).get("ok", false) and a.count_item(2, Salt.SALT_ITEM) == 1, "a knife scrapes exactly one more portion after replenishment")
	a.free()
	em.free()
	clock.free()



## The top cell's material at block column (x, z).
static func _top_cell(w: VoxelWorld, x: int, z: int) -> int:
	for y in range(160 + Basins.LIFT * 2, 0, -1):
		var m := w.get_micro(x * 2, y, z * 2)
		if m != VoxelDefs.AIR:
			return m
	return VoxelDefs.AIR


## Brine drawn at the spring, refused as drink, boiled down to salt in a clay pot.
static func run_brine(t) -> void:
	print("-- Brine: drawn at a salt spring, boiled down in a clay pot into salt (question 2011)")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	# The first map has no salt spring, so the test lays one over a fresh
	# spring's pool there for this step (put back at the end).
	t.check(not w.springs.is_empty(), "the test world has a spring pool to stand in for a salt spring")
	if w.springs.is_empty():
		return
	var sp: Vector3 = w.springs[0]
	var spring := PackedFloat32Array([sp.x, sp.z, 1.5, sp.y - 1.0])
	var sr := WorldGenerator.region_of_column(Vector2i(floori(sp.x) >> 4, floori(sp.z) >> 4))
	var had: PackedFloat32Array = w.gen._net_salt.get(sr, PackedFloat32Array())
	w.gen._net_salt[sr] = spring
	var cx := floori(spring[0])
	var cz := floori(spring[1])
	var top_y := -1
	for y in range(160 + Basins.LIFT * 2, 0, -1):
		if w.get_micro(cx * 2, y, cz * 2) == VoxelDefs.WATER:
			top_y = y
			break
	var mc := Vector3i(cx * 2, top_y, cz * 2)
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.players[1]["pos"] = Vector3(cx + 0.5, float(top_y) * 0.5 + 1.0, cz + 2.5)
	a.survival_frozen = true
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("clay_pot"))
	var addr := _addr_of(a, "clay_pot")
	var r := WaterContainers.fill(a, 1, addr, {"kind": "voxel", "micro": mc, "position": GameAuthority.micro_center(mc)})
	var pot: Dictionary = Inventory.get_slot(a.inventory(1), addr)
	t.check(bool(r.get("ok", false)) and str(r.get("action", "")) == "fill_brine" and Salt.holds_brine(pot),
		"a container filled at a salt spring holds brine")
	var want_g := Liquids.capacity(pot) * Salt.g_per_l()
	t.check(absf(Salt.grams(pot) - want_g) < 0.01, "brine carries its salt: %.0f g in %.1f l" % [Salt.grams(pot), Liquids.amount(pot)])
	t.check(not Liquids.drinkable(pot) and not bool(WaterContainers.drink(a, 1, addr).get("ok", false)), "brine can't be drunk from a container")
	a.vitals(1)["water"] = 50.0
	a.players[1]["last_sip"] = -100000
	t.check(not bool(PlayerSurvival.drink(a, 1, mc).get("ok", false)), "nor straight from the salt spring")
	# Poured on, its salt goes along by share.
	var skin := Quality.make_stack("waterskin")
	var moved := Liquids.transfer(pot, skin, 0.5)
	t.check(absf(Salt.grams(skin) - moved * Salt.g_per_l()) < 0.01 and absf(Salt.grams(pot) - (want_g - moved * Salt.g_per_l())) < 0.01,
		"poured into another container, brine's salt splits with it")
	var water := Quality.make_stack("waterskin")
	Liquids.add(water, Liquids.WATER, 1.0)
	t.check(not Liquids.can_mix(skin, water), "brine and fresh water don't mix")
	# Boiled down in a fired clay pot on the embers.
	var e := Fires.make_fire(Vector3(cx + 0.5, float(top_y) * 0.5 + 1.0, cz + 4.5))
	e["stage"] = "embers"
	e["burn_h"] = 50.0
	var pot_st: Dictionary = pot.duplicate(true)
	Liquids.transfer(skin, pot_st)
	e["pot"] = {"stack": pot_st, "food": [], "heat_h": 0.0}
	t.check(not Salt.wants_pour(e, skin) or Liquids.amount(skin) <= 0.0001, "brine pours into a clay pot of brine on the fire")
	var g0 := Salt.grams(pot_st)
	var texts: Array = []
	for i in 60:
		texts.append_array(Boiling.step(e, 0.25))
		if (e["pot"]["food"] as Array).size() > 0:
			break
	var salts := 0
	for f in e["pot"]["food"]:
		if str(f["item"]) == Salt.SALT_ITEM and bool(f.get("boiled", false)):
			salts += 1
	t.check(salts == floori(g0 / Salt.portion_g() + 0.0001) and salts > 0,
		"the brine boils away and leaves its salt as portions in the pot (%d from %.0f g)" % [salts, g0])
	t.check(Liquids.amount(e["pot"]["stack"]) <= 0.0001 and not Salt.holds_brine(e["pot"]["stack"]), "the pot is left empty")
	t.check(texts.size() > 0 and str(texts[texts.size() - 1]).find("salt") >= 0, "it says the salt is ready to take out")
	var bark := Quality.make_stack("bark_container") if GameData.items().has("bark_container") else {}
	if not bark.is_empty():
		var fe2 := Fires.make_fire(Vector3.ZERO)
		fe2["pot"] = {"stack": bark, "food": [], "heat_h": 0.0}
		var bb := Quality.make_stack("waterskin")
		Salt.fill(bb)
		t.check(not Salt.wants_pour(fe2, bb), "brine isn't poured into a bark pot: only fired clay boils it down")
	# E takes the salt out.
	t._clear_inv()
	var fid: int = a.entities.add(e, true)
	var fe := a.entities.get_entity(fid)
	var tr := Boiling.take(a, 1, fid, fe)
	var got := 0
	for pair in Inventory.stacks(a.inventory(1)):
		if pair[1]["item"] == Salt.SALT_ITEM:
			got += int(pair[1]["count"])
	t.check(bool(tr.get("ok", false)) and got == salts, "E on the fire scrapes the salt out of the pot (%d)" % got)
	# More brine poured onto an empty fired pot on the fire keeps boiling.
	var refill := Quality.make_stack("waterskin")
	Salt.fill(refill)
	a.give_stack(1, refill)
	var raddr := _addr_of(a, "waterskin")
	t.check(Salt.wants_pour(fe, Inventory.get_slot(a.inventory(1), raddr)), "brine can be poured into the empty clay pot left on the fire")
	var pr := PlaceUses.route(a, 1, raddr, Inventory.get_slot(a.inventory(1), raddr), {"kind": "entity", "id": fid})
	t.check(bool(pr.get("ok", false)) and str(pr.get("action", "")) == "pour_brine" and Salt.holds_brine(fe["pot"]["stack"]),
		"right-clicking brine onto the fire pours it into the pot to boil down")
	a.entities.remove(fid)
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false
	w.gen._net_salt[sr] = had
	t._clear_inv()


## Rubbing salt into meat, fish and hides.
static func run_salting(t) -> void:
	print("-- Salting meat, fish and hides (question 2012)")
	var a: GameAuthority = t.authority
	var c := Salting.cfg()
	for it in c["food_items"]:
		t.check(GameData.items().has(str(it)), "salting's food item %s exists" % it)
	t.check(Salting.saltable("meat_raw") and Salting.saltable("fish_raw") and Salting.saltable("red_deer_hide") and Salting.saltable("hare_pelt"),
		"raw meat, raw fish and fresh hides take salt")
	t.check(not Salting.saltable("meat_cooked") and not Salting.saltable("flint") and not Salting.saltable("red_deer_rawhide"),
		"cooked food, stone and finished rawhide don't")
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("meat_raw", 4))
	a.give_stack(1, Quality.make_stack(Salt.SALT_ITEM, 1))
	var saddr := _addr_of(a, Salt.SALT_ITEM)
	var inv := a.inventory(1)
	t.check(Salting.wants(a, 1, Inventory.get_slot(inv, saddr), {}) and not Salting.wants(a, 1, Inventory.get_slot(inv, saddr), {"kind": "voxel"}),
		"salt right-clicked at nothing salts, at the ground it doesn't")
	var meat: Dictionary = Inventory.get_slot(inv, _addr_of(a, "meat_raw"))
	var need := Salting.portions_for(meat)
	t.check(need == ceili(4 * Inventory.unit_weight("meat_raw") * float(c["food_g_per_kg"]) / Salt.portion_g() - 0.0001), "a stack takes salt by its weight (%d portions for 4 meat)" % need)
	var r := PlaceUses.route(a, 1, saddr, Inventory.get_slot(inv, saddr), {})
	t.check(not bool(r.get("ok", false)) and not Salting.is_salted(meat), "too little salt carried: nothing is salted")
	a.give_stack(1, Quality.make_stack(Salt.SALT_ITEM, 9))
	saddr = _addr_of(a, Salt.SALT_ITEM)
	a.players[1]["last_swing"] = -100000
	r = PlaceUses.route(a, 1, saddr, Inventory.get_slot(inv, saddr), {})
	t.check(bool(r.get("ok", false)) and str(r.get("action", "")) == "salt" and Salting.is_salted(meat) and int(r.get("used", 0)) == need,
		"rubbing salt in salts the whole stack")
	t.check(Salting.salt_carried(inv) == 10 - need, "it uses up that much salt (%d left)" % Salting.salt_carried(inv))
	t.check(Inventory.label(meat).find("salted") >= 0, "salted meat says so")
	t.check(not Inventory.same_kind(meat, Quality.make_stack("meat_raw", 1)), "salted meat doesn't stack with fresh")
	# It keeps far longer, and keeps its salt when dried.
	var fresh := Quality.make_stack("meat_raw", 1)
	var salted := Quality.make_stack("meat_raw", 1)
	salted[Salting.KEY] = true
	Spoilage.advance(fresh, 60.0, 1.0)
	Spoilage.advance(salted, 60.0, 1.0)
	t.check(Spoilage.frac(salted) < Spoilage.frac(fresh) * 0.3, "salted meat spoils far slower than fresh (%.2f vs %.2f)" % [Spoilage.frac(salted), Spoilage.frac(fresh)])
	ItemDefs.retype(salted, "meat_dried")
	t.check(Salting.is_salted(salted) and Salting.stack_mult(salted) < 1.0, "salted meat dried on a rack stays salted and keeps longer still")
	# A fresh hide salted waits for weeks.
	var hide := Quality.make_stack("red_deer_hide", 1)
	var hide2 := Quality.make_stack("red_deer_hide", 1)
	hide2[Salting.KEY] = true
	Spoilage.advance(hide, 24.0 * 10.0, 1.0)
	Spoilage.advance(hide2, 24.0 * 10.0, 1.0)
	t.check(str(hide["item"]) == "rotten_hide" and str(hide2["item"]) == "red_deer_hide", "in ten days a fresh hide rots and a salted one doesn't")
	a.give_stack(1, Quality.make_stack("red_deer_hide", 1))
	var hneed := Salting.portions_for(Inventory.get_slot(inv, _addr_of(a, "red_deer_hide")))
	t.check(hneed > need, "a big hide takes more salt than a few pieces of meat (%d)" % hneed)
	t._clear_inv()
	_brine_jar(t)


## Salted food is a little more filling (Block, question 2016 (b); the size
## eat_kcal_bonus is question 4020).
static func run_salted_food(t) -> void:
	print("-- Salted food fills more (question 2016)")
	var a: GameAuthority = t.authority
	var bonus := float(Salting.cfg()["eat_kcal_bonus"])
	t.check(bonus > 0.0 and bonus <= 0.5, "salted food's bonus is small (%s)" % Percent.of(bonus))
	var base := float(Survival.food_of("meat_dried")["kcal"])
	var plain := Quality.make_stack("meat_dried", 2)
	var salted := Quality.make_stack("meat_dried", 2)
	salted[Salting.KEY] = true
	t.check(Salting.eat_bonus(plain) == 0.0 and is_equal_approx(Salting.eat_bonus(salted), bonus), "only the salted stack has the bonus")
	t.check(is_equal_approx(Salting.kcal_of(salted), base * (1.0 + bonus)) and is_equal_approx(Salting.kcal_of(plain), base),
		"a salted portion gives %d kcal, a plain one %d" % [roundi(Salting.kcal_of(salted)), roundi(base)])
	t.check(is_equal_approx(float(Survival.food_of("meat_dried")["kcal"]), base), "the item's own food values aren't changed")
	t.check(Salting.describe(salted).find("more filling") >= 0 and Salting.describe(plain) == "", "the details say salted food fills more")
	t.check(GuideBook.purpose("meat_dried", salted).find("%d kcal" % int(base * (1.0 + bonus))) >= 0, "the held line shows the salted kcal")
	var heal := float(Salting.cfg()["eat_heal"])
	t.check(heal > 0.0 and is_equal_approx(Salting.eat_heal(salted), heal) and Salting.eat_heal(plain) == 0.0, "only salted food heals a little (%d health)" % roundi(heal))
	# Roasted or boiled, a salted portion stays salted (question 4022).
	var raw := Quality.make_stack("meat_raw", 1)
	raw[Salting.KEY] = true
	for boiled in [false, true]:
		var en := Spoilage.cook_entry("meat_raw", raw)
		en["item"] = str(GameData.item("meat_raw")["boils_into" if boiled else "cooks_into"])
		Spoilage.on_cooked(en, boiled)
		var out := Spoilage.entry_stack(en)
		t.check(Salting.is_salted(out) and Salting.eat_bonus(out) > 0.0, "salted meat %s stays salted" % ("boiled" if boiled else "roasted"))
	t.check(not Salting.is_salted(Spoilage.entry_stack(Spoilage.cook_entry("meat_raw", Quality.make_stack("meat_raw", 1)))), "fresh meat cooked isn't salted")
	var cheese := Quality.make_stack("hard_cheese", 1)
	cheese[Salting.KEY] = true
	t.check(Salting.eat_bonus(cheese) == 0.0 and Salting.eat_heal(cheese) == 0.0, "salted cheese keeps its own values")
	# Eating one of each through the authority.
	var gains: Array[float] = []
	var healed: Array[float] = []
	var v := a.vitals(1)
	var was_health := float(v.get("health", 100.0))
	for st in [plain, salted]:
		t._clear_inv()
		a.give_stack(1, (st as Dictionary).duplicate(true))
		v["stomach"] = 0.0
		v["kcal"] = 500.0
		v["health"] = 50.0
		var r := a.request_eat(1, _addr_of(a, "meat_dried"))
		t.check(bool(r.get("ok", false)), "eating %s dried meat works" % ("salted" if Salting.is_salted(st) else "plain"))
		gains.append(float(v["kcal"]) - 500.0)
		healed.append(float(v["health"]) - 50.0)
	v["health"] = was_health
	t.check(is_equal_approx(gains[1], gains[0] * (1.0 + bonus)), "eaten, salted dried meat gives %s more kcal (%d vs %d)" % [Percent.of(bonus), roundi(gains[1]), roundi(gains[0])])
	t.check(is_equal_approx(healed[0], 0.0) and is_equal_approx(healed[1], heal), "eaten, salted dried meat gives back %d health and plain none" % roundi(heal))
	t._clear_inv()


## Brine poured into a lidded storage jar salts the meat and fish in it
## (Block, question 2012 (b)).
static func _brine_jar(t) -> void:
	print("-- Brine jars: meat and fish salted in brine under a lid (question 2012)")
	var a: GameAuthority = t.authority
	var c := BrineJars.cfg()
	var pos: Vector3 = a.players[1]["pos"] + Vector3(1.0, 0.0, 0.0)
	var jar := Quality.make_stack("storage_jar")
	var slots := []
	slots.resize(int(Storage.cdef("storage_jar").get("slots", 6)))
	jar["contents"] = slots
	var id := a.entities.add({"type": "storage", "pos": pos, "item": jar, "by": 1}, true)
	var e := a.entities.get_entity(id)
	var meat := Quality.make_stack("meat_raw", 4)
	slots[0] = meat
	var plain_mult := Storage.spoil_mult(e)
	t._clear_inv()
	var skin := Quality.make_stack("waterskin")
	Liquids.add(skin, Salt.BRINE, 2.0)
	skin[Salt.KEY] = 2.0 * Salt.g_per_l()
	a.give_stack(1, skin)
	var addr := _addr_of(a, "waterskin")
	t.check(BrineJars.wants_pour(Inventory.get_slot(a.inventory(1), addr), e) and not Pickling.wants_pour(Inventory.get_slot(a.inventory(1), addr), e),
		"brine pours into a storage jar for salting, not as vinegar")
	var r := PlaceUses.route(a, 1, addr, Inventory.get_slot(a.inventory(1), addr), {"kind": "entity", "id": id})
	t.check(bool(r.get("ok", false)) and str(r.get("action", "")) == "pour_brine_jar" and absf(BrineJars.brine_l(e) - 2.0) < 0.001,
		"right-clicking brine onto the jar pours it in (%s)" % str(r.get("action", r)))
	var vin := Quality.make_stack("waterskin")
	Liquids.add(vin, "vinegar", 1.0)
	a.give_stack(1, vin)
	var vaddr := _addr_of(a, "waterskin")
	r = Pickling.pour(a, 1, id, e, vaddr)
	t.check(not bool(r.get("ok", false)) and Pickling.vinegar_l(e) <= 0.0001, "a jar of brine takes no vinegar")
	t.check(not BrineJars.covered(e) and is_equal_approx(Storage.spoil_mult(e), plain_mult), "without its lid on the jar doesn't salt")
	e["item"]["lid"] = Quality.make_stack("pot_lid")
	t.check(BrineJars.covered(e) and is_equal_approx(Storage.spoil_mult(e), float(c["jar_mult"])), "lidded with brine over the meat, it keeps far longer")
	t.check(BrineJars.describe(e).find("salting") >= 0, "the jar says it is salting")
	slots[1] = Quality.make_stack("fish_raw", 16)
	t.check(not BrineJars.covered(e), "too little brine for the meat and fish in it: no salting")
	slots[1] = null
	t.check(not BrineJars.soak(e, float(c["soak_h"]) * 0.5) and not Salting.is_salted(meat), "half a soak: not salted yet")
	t.check(Inventory.label(meat).find("salting") >= 0, "meat soaking in brine says so")
	var b0 := BrineJars.brine_l(e)
	t.check(BrineJars.soak(e, float(c["soak_h"]) * 0.6) and Salting.is_salted(meat), "after its soak the meat is salted")
	t.check(BrineJars.brine_l(e) < b0 and Inventory.label(meat).find("salting") < 0, "salting drinks up some of the brine, and the meat says salted")
	# The storage step soaks it too.
	slots[1] = Quality.make_stack("fish_raw", 2)
	Storage.step(a, e, float(c["soak_h"]) + 1.0, float(c["soak_h"]) + 1.0)
	t.check(Salting.is_salted(slots[1]), "left in the jar over time, fish salts too")
	a.entities.remove(id)
	t._clear_inv()


static func _addr_of(a: GameAuthority, item: String) -> String:
	for pair in Inventory.stacks(a.inventory(1)):
		if pair[1]["item"] == item:
			return pair[0]
	return ""
