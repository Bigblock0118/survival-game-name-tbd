extends RefCounted
## Smoke checks for salt springs, boiling brine into salt and salting meat,
## fish and hides (Block chose salt, 2026-12-22; questions 2010-2012). Own
## file so parallel branches don't collide in smoke_test.gd; run from there
## with `t` = the smoke test.


## Where the springs rise, the pool and its salt crust, brine there.
static func run_springs(t) -> void:
	print("-- Salt springs: on region faults, a brine pool ringed by salt crust (question 2010)")
	var w: VoxelWorld = t.world
	var gen := w.gen
	var seed: int = gen.seed
	t.check(SaltSprings.of_region(gen, Vector2i.ZERO).is_empty(), "the start's own region has no salt spring")
	var first := 0
	var spring := PackedFloat32Array()
	for r in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var s := SaltSprings.of_region(gen, r)
		if not s.is_empty():
			first += 1
			spring = s
	t.check(first == 1, "exactly one region of the first map round the start has a salt spring (%d)" % first)
	# About half the regions further out have one, each on its region's fault,
	# over bedded rock, out of volcanic fields and clear of rivers and streams.
	# (a world of its own with room for them: the test world is the first map)
	var wide := VoxelWorld.new()
	wide.set_span(2, 2, 4, 4)
	wide.generate(seed, true, [Vector3(500, 0, 500)])
	var wg := wide.gen
	var n := 0
	var regions := 0
	var placed_ok := 0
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
			var f := Geology.fault_of(rx, rz, seed)
			var rel := Vector2(s[0] - f[0], s[1] - f[1])
			var along := absf(rel.x * f[2] + rel.y * f[3])
			var across := absf(-rel.x * f[3] + rel.y * f[2])
			var col := Geology.column(floori(s[0]), floori(s[1]), seed, geo[0], geo[1])
			var fh := WorldGenerator.natural_height(s[0], s[1], nz["large"], nz["detail"], nz["hills"], nz["ridge"], Basins.tilt_at(s[0], s[1], seed))
			if along <= SaltSprings.ALONG * Geology.FAULT_REACH + 0.01 and across <= SaltSprings.ACROSS_M + 0.01 \
					and Geology.volcanic(s[0], s[1], seed, geo[0]) <= 0.0 and fh - col.x >= SaltSprings.MIN_BEDS \
					and wg._channel_dist(s[0], s[1], nz["river"], nz["stream"]) >= s[2] + SaltSprings.CHANNEL_CLEAR:
				placed_ok += 1
	t.check(regions > 10 and n >= regions * 0.2 and n <= regions * 0.75, "about half the regions further out have a salt spring (%d of %d)" % [n, regions])
	t.check(n > 0 and placed_ok == n, "every salt spring rises on its region's fault over bedded rock, out of volcanic fields and clear of running water (%d of %d)" % [placed_ok, n])
	wide.free()
	# Laid out from the seed alone: the same again after the cache is cleared.
	var again: PackedFloat32Array = gen._net_salt.get(Vector2i(0, 1), PackedFloat32Array())
	gen._net_salt.clear()
	var redo := SaltSprings.of_region(gen, Vector2i(0, 1))
	t.check(redo == again, "a region's salt spring comes out the same when laid out again")
	SaltSprings.of_region(gen, Vector2i(1, 0))
	SaltSprings.of_region(gen, Vector2i(1, 1))
	if spring.is_empty():
		return
	# The pool and its crust (the columns are filled from the generator).
	var cx := floori(spring[0])
	var cz := floori(spring[1])
	var crust := BlockRegistry.id("salt_crust")
	var crust_h := BlockRegistry.id("salt_crust_half")
	t.check(crust > 0 and crust < 255 and crust_h > 0 and crust_h < 255, "the salt crust's block states fit the generator's ground bytes (%d, %d)" % [crust, crust_h])
	var water := 0
	var crusted := 0
	var crust_in_pool := 0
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
	t.check(water >= 6, "a salt spring is a small pool of still water (%d columns)" % water)
	t.check(crusted >= 20 and crust_in_pool == 0, "white salt crust rings the pool, none of it under the water (%d crusted)" % crusted)
	t.check(SaltSprings.brine_at(w, cx, cz) and not SaltSprings.brine_at(w, cx + 12, cz + 12), "the pool's water is brine, the ground a little way off isn't")
	t.check(not w.springs.has(Vector3(spring[0], spring[3] + 1.0, spring[1])), "a salt spring isn't counted as a fresh spring for safe drinking water")


## The top cell's material at block column (x, z).
static func _top_cell(w: VoxelWorld, x: int, z: int) -> int:
	for y in range(160, 0, -1):
		var m := w.get_micro(x * 2, y, z * 2)
		if m != VoxelDefs.AIR:
			return m
	return VoxelDefs.AIR


## Brine drawn at the spring, refused as drink, boiled down to salt in a clay pot.
static func run_brine(t) -> void:
	print("-- Brine: drawn at a salt spring, boiled down in a clay pot into salt (question 2011)")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var spring := PackedFloat32Array()
	for r in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var s := SaltSprings.of_region(w.gen, r)
		if not s.is_empty():
			spring = s
	t.check(not spring.is_empty(), "the first map has a salt spring to draw brine from")
	if spring.is_empty():
		return
	var cx := floori(spring[0])
	var cz := floori(spring[1])
	var top_y := -1
	for y in range(160, 0, -1):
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


static func _addr_of(a: GameAuthority, item: String) -> String:
	for pair in Inventory.stacks(a.inventory(1)):
		if pair[1]["item"] == item:
			return pair[0]
	return ""
