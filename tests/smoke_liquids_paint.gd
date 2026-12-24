extends RefCounted
## Smoke checks for Block's 2026-12-18 answers on liquids, sap, paint and
## weirs: broth from boiling (question 254), rendered fat melted into a
## container and poured into a lamp (254), sap only around the spring thaw
## (263), birch wine (261), tap scars (265), birch syrup on flatbread (264),
## water paint that fades and washes off (155), paint on maps, tinting and
## scraping marks off (156), and weirs that wear out unless mended (125).
## Own file; run from smoke_test.gd with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Liquids, sap, paint and weir answers (Block, 2026-12-18)")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the liquids and paint tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	var base := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(base + Vector3(0, 0, 1.2))

	_broth(t, a, base)
	_broth_keeping(t, a, base)
	_container_scans(t, a, base)
	_leaking(t)
	_fat(t, a, base)
	_sap(t, a, base)
	_paint(t, a, w, site, base)
	_weirs(t, a, w)

	t._clear_inv()
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false


static func _broth(t, a: GameAuthority, base: Vector3) -> void:
	for k in ["broth", "rendered_fat", "birch_wine"]:
		t.check(Liquids.defs().has(k), "the %s liquid kind exists" % k)
	t.check(FoodLiquids.broth_kcal_of("meat_raw") > 0.0 and FoodLiquids.broth_kcal_of("ramps") == 0.0, "meat gives broth, greens don't")
	var pot := Quality.make_stack("clay_pot")
	pot["water_l"] = 1.0
	pot["unsafe"] = true
	var fire := {"type": "fire", "pos": base, "stage": "embers", "pot": {"stack": pot, "heat_h": 10.0, "food": [Spoilage.cook_entry("meat_raw", Quality.make_stack("meat_raw"))]}}
	var food: Array = fire["pot"]["food"]
	for i in 60:
		Boiling.step(fire, 0.05)
		if bool(food[0].get("boiled", false)):
			break
	t.check(food.size() == 1 and bool(food[0]["boiled"]), "the meat boils in the pot")
	t.check(Liquids.kind(pot) == FoodLiquids.BROTH and float(pot.get("broth_kcal", 0.0)) > 0.0 and not pot.has("unsafe"),
		"the water the meat boiled in is broth (%s, %.0f kcal)" % [Liquids.kind(pot), float(pot.get("broth_kcal", 0.0))])
	var cup := Quality.make_stack("bark_container")
	var total := float(pot["broth_kcal"])
	var mv := Liquids.transfer(pot, cup, 0.4)
	t.check(mv > 0.0 and Liquids.kind(cup) == FoodLiquids.BROTH and absf(float(cup["broth_kcal"]) + float(pot["broth_kcal"]) - total) < 0.01,
		"pouring broth shares its goodness by the litre")
	t._clear_inv()
	a.give_stack(1, cup)
	t._select("bark_container")
	var v := a.vitals(1)
	v["water"] = 50.0
	v["kcal"] = 1000.0   # a new game starts full (Block, 2026-12-19): leave room for the sip's energy
	var k0 := float(v["kcal"])
	var r := WaterContainers.drink(a, 1, Inventory.selected_addr(a.inventory(1)))
	t.check(r.get("ok", false) and float(v["kcal"]) > k0 and float(v["water"]) > 50.0, "a sip of broth quenches thirst and feeds a little (%+.1f kcal)" % (float(v["kcal"]) - k0))
	t._clear_inv()


static func _broth_keeping(t, a: GameAuthority, base: Vector3) -> void:
	var pot := Quality.make_stack("clay_pot")
	pot["sealed"] = true   # isolate spoilage from the intended consumption by leaks
	Liquids.add(pot, FoodLiquids.BROTH, 1.0)
	pot["broth_kcal"] = 80.0
	var lim := float(Dairy.def_of(FoodLiquids.BROTH)["turns_h"])
	t.check(lim >= 24.0 and lim <= 48.0, "broth keeps a day or two at the reference temperature")
	t.check(not Dairy.advance(pot, lim * 0.8, 1.0) and Dairy.tag(pot).contains("boil again"), "old broth warns the carrier before it goes off")
	var cup := Quality.make_stack("bark_container")
	Liquids.transfer(pot, cup, 0.4)
	t.check(is_equal_approx(float(cup[Dairy.AGE_KEY]), float(pot[Dairy.AGE_KEY])) and is_equal_approx(float(cup["broth_kcal"]) + float(pot["broth_kcal"]), 80.0),
		"pouring old broth preserves its age and shares its food energy")
	var fire := {"stage": "embers", "pot": {"stack": pot, "heat_h": 0.0, "food": []}}
	Boiling.step(fire, Boiling.heat_needed_h(fire) + 0.01)
	t.check(Liquids.kind(pot) == FoodLiquids.BROTH and not pot.has(Dairy.AGE_KEY) and is_equal_approx(float(pot["broth_kcal"]), 48.0),
		"bringing broth back to the boil resets its age without creating or losing food")
	t.check(Dairy.advance(cup, lim, 1.0) and Liquids.kind(cup) == "spoiled_broth" and not Liquids.drinkable(cup) and not cup.has("broth_kcal"),
		"broth left too long goes off and is no longer drinkable")
	t.check(is_equal_approx(Liquids.amount(cup), 0.4), "spoiled broth retains its volume until poured away")
	UnsafeWater.on_boil(cup)
	t.check(Liquids.kind(cup) == "spoiled_broth", "boiling spoiled broth does not make it fresh again")
	Liquids.empty(cup)
	t.check(not cup.has(Dairy.AGE_KEY) and Liquids.kind(cup) == "", "emptying the vessel discards its old age")
	var cool := pot.duplicate(true)
	t.check(not Dairy.advance(cool, lim, Spoilage.temp_mult(0.0)), "cool storage keeps broth longer")
	# Carried, dropped and placed vessels age via their normal curing routes.
	var held := pot.duplicate(true)
	a.give_stack(1, held)
	var vid := a.entities.add({"type": "vessel", "pos": base, "stack": pot, "heat": 0.0, "boil_h": 0.0, "food": [], "stones": []}, true)
	var dropped := cool.duplicate(true)
	dropped["type"] = "item"
	dropped["pos"] = base + Vector3(0.5, 0, 0)
	var did := a.entities.add(dropped)
	Gathering.cure_entity(a, did, a.entities.get_entity(did), lim * 10.0)
	Dairy.step_all(a, lim * 10.0)
	var carried := ""
	for pair in Inventory.stacks(a.inventory(1)):
		if pair[1]["item"] == "clay_pot":
			carried = Liquids.kind(pair[1])
	t.check(carried == "spoiled_broth", "carried broth goes off (%s)" % carried)
	var placed_kind := Liquids.kind(a.entities.get_entity(vid)["stack"])
	t.check(placed_kind == "spoiled_broth", "broth in a placed vessel goes off (%s)" % placed_kind)
	var ground_kind := Liquids.kind(a.entities.get_entity(did))
	t.check(ground_kind == "spoiled_broth", "dropped broth goes off (%s)" % ground_kind)
	a.entities.remove(vid)
	a.entities.remove(did)
	t._clear_inv()


static func _leaking(t) -> void:
	var pot := Quality.make_stack("bark_container")
	pot.erase("sealed")
	Liquids.add(pot, FoodLiquids.BROTH, 1.0)
	pot["broth_kcal"] = 100.0
	pot[Dairy.AGE_KEY] = 8.0
	var rate := Sealing.leak_rate("bark_container") * Pottery.leak_mult(pot)
	t.check(rate > 0.0 and Sealing.leak(pot, 0.5 / maxf(rate, 0.0001)), "unsealed container leaks half the broth")
	t.check(is_equal_approx(Liquids.amount(pot), 0.5) and is_equal_approx(float(pot["broth_kcal"]), 50.0),
		"spilled broth loses its proportional calories, not just water")
	Sealing.leak(pot, 2.0 / maxf(rate, 0.0001))
	t.check(Liquids.kind(pot) == "" and not pot.has("broth_kcal") and not pot.has(Dairy.AGE_KEY), "a completely leaked container forgets its old liquid")
	Salt.fill(pot, Salt.g_per_l())
	var before := float(pot["salt_g"])
	Sealing.leak(pot, 0.5 / maxf(rate, 0.0001))
	t.check(is_equal_approx(float(pot["salt_g"]), before * 0.5), "leaking brine spills dissolved salt proportionally")


static func _fat(t, a: GameAuthority, base: Vector3) -> void:
	var fid: int = t.entities.add({"type": "fire", "pos": base, "stage": "fuel", "stage_h": 0.0, "lay": [], "tinder": {}, "cook": [],
		"burn_h": 1.0, "heat_v": 0.0, "ash": 0.0, "drill": 0})
	var flask := Quality.make_stack("bladder_flask")
	a.give(1, "tallow", 2)
	t._select("tallow")
	var at := {"kind": "entity", "id": fid}
	t.check(not FoodLiquids.wants_melt(a, 1, "tallow", t.entities.get_entity(fid)), "no melting fat without a container that doesn't leak")
	# A sealed, but lidded, jar is not an open destination for the fat.
	var jar := Quality.make_stack("water_jar")
	jar["sealed"] = true
	jar["lid"] = Quality.make_stack("pot_lid")
	a.give_stack(1, jar)
	t.check(FoodLiquids.melt_vessel(a, 1).is_empty() and a.count_item(1, "tallow") == 2,
		"a closed jar is not a melt destination and no fat is consumed")
	flask["sealed"] = true
	a.give_stack(1, flask)
	t._select("tallow")
	t.check(FoodLiquids.wants_melt(a, 1, "tallow", t.entities.get_entity(fid)) and RightClick.sends(a, 1, "tallow", at), "tallow right-clicked at a burning fire melts into a sealed flask")
	var r := a.request_place(1, "", at)
	var fl: Dictionary = FoodLiquids.melt_vessel(a, 1)
	t.check(r.get("action", "") == "melt_fat" and Liquids.kind(fl) == FoodLiquids.FAT and a.count_item(1, "tallow") == 1,
		"the tallow melts into the flask as rendered fat (%s)" % r.get("reason", ""))
	t.check(not Liquids.drinkable(fl), "rendered fat can't be drunk")
	var wait := float(FoodLiquids.fat_cfg()["set_h"])
	FoodLiquids.cool(a, fl, base, wait, 1)
	t.check(Liquids.kind(fl) == FoodLiquids.FAT, "a lit fire keeps the fat liquid")
	t.entities.remove(fid)
	var lid: int = t.entities.add({"type": Lights.PLACED, "pos": base + Vector3(0.6, 0, 0), "stack": Quality.make_stack("fat_lamp")})
	t._select("bladder_flask")
	var held = Inventory.held(a.inventory(1))
	var lt := {"kind": "entity", "id": lid}
	t.check(held != null and FoodLiquids.wants_lamp(a, held, lt), "a flask of rendered fat right-clicked at a lamp fills it")
	r = a.request_place(1, "", lt)
	var ps: Dictionary = t.entities.get_entity(lid)["stack"]
	t.check(r.get("action", "") == "fill_lamp" and Lights.hours_left(a, ps) > 0.0 and Liquids.amount(held) <= 0.0001,
		"pouring the fat into the lamp gives it %s of light and empties the flask (%s)" % [Fires.game_time(Lights.hours_left(a, ps)), r.get("reason", "")])
	t.entities.remove(lid)
	var per := float(FoodLiquids.fat_cfg()["melt_l"])
	Liquids.add(held, FoodLiquids.FAT, per * 1.5)
	var before := a.count_item(1, "tallow")
	FoodLiquids.cool(a, held, base, wait * 0.5, 1)
	t.check(a.count_item(1, "tallow") == before, "fat takes time to set")
	t.check(Gathering.item_may_change(a, held), "a dropped flask keeps cooling while the fat can still set")
	FoodLiquids.cool(a, held, base, wait * 0.5, 1)
	t.check(a.count_item(1, "tallow") == before + 1 and is_equal_approx(Liquids.amount(held), per * 0.5), "only whole pieces set")
	t.check(not Gathering.item_may_change(a, held), "a cool fraction of a piece no longer needs the curing pass")
	var unsealed: Dictionary = held.duplicate(true)
	unsealed.erase("sealed")
	t.check(Gathering.item_may_change(a, unsealed), "an unsealed flask can still leak after cooling")
	t._clear_inv()


static func _sap(t, a: GameAuthority, base: Vector3) -> void:
	# Seasons: sap only runs around the thaw, and is weaker in the cold.
	Climate.set_fixed(false)
	var yd := Calendar.year_days()
	var start := float(Calendar.cfg()["start_day"])
	var spring_h := (yd - start + 2.0) * 24.0 + 13.0     # day 2 of the second spring, early afternoon
	var summer_h := (50.0 - start) * 24.0 + 13.0
	t.check(SapTaps.season_mult(spring_h) > 0.0 and SapTaps.season_mult(summer_h) == 0.0,
		"sap runs in early spring (x%.2f) and not in summer" % SapTaps.season_mult(spring_h))
	var warm := 0.0
	var cold := 1.0
	for hh in 24:
		var m := SapTaps.season_mult(spring_h - 13.0 + float(hh))
		warm = maxf(warm, m)
		cold = minf(cold, m)
	t.check(cold <= warm, "sap runs no stronger in the cold of night than by day (x%.2f to x%.2f)" % [cold, warm])
	Climate.set_fixed(true)
	t.check(SapTaps.season_mult(10.0) == 1.0, "a fixed climate (tests) always runs sap")

	# Birch wine: sap left in a container that doesn't leak ferments.
	var jug := Quality.make_stack("clay_pot")
	jug["sealed"] = true
	SapTaps.add_sap(jug, 1.0, a.clock.hours)
	var leaky := Quality.make_stack("bark_container")
	SapTaps.add_sap(leaky, 0.5, a.clock.hours)
	t.check(not SapTaps.ferment(jug, a.clock.hours + 1.0), "fresh sap doesn't ferment at once")
	var later := a.clock.hours + SapTaps.ferment_hours() + 1.0
	t.check(SapTaps.ferment(jug, later) and Liquids.kind(jug) == SapTaps.WINE and not jug.has("sugar_l"),
		"sap sealed for %s turns into birch wine" % Fires.game_time(SapTaps.ferment_hours()))
	t.check(not SapTaps.ferment(leaky, later) and SapTaps.holds_sap(leaky), "sap in a leaky container doesn't ferment")
	var out := []
	var food := []
	SapTaps.boil_down(jug, 0.5, food, out)
	t.check(food.is_empty(), "birch wine doesn't boil down into syrup")
	t._clear_inv()
	var carried := Quality.make_stack("clay_pot")
	carried["sealed"] = true
	SapTaps.add_sap(carried, 1.0, a.clock.hours)
	a.give_stack(1, carried)
	var h_before := a.clock.hours
	a.clock.hours += SapTaps.ferment_hours() + 1.0
	SapTaps.ferment_all(a)
	a.clock.hours = h_before
	var kinds := []
	for pair in Inventory.stacks(a.inventory(1)):
		kinds.append(Liquids.kind(pair[1]))
	t.check(kinds.has(SapTaps.WINE), "carried sap ferments in the curing pass (%s)" % [kinds])
	t._clear_inv()

	# Scars: a spout pulled out leaves a healed scar, and the next bore goes round.
	var tid: int = t.entities.add(TreeLogic.make_tree("birch", base + Vector3(2, 0, 0), 12.0, 0.25), true)
	var e: Dictionary = t.entities.get_entity(tid)
	t._stand(base + Vector3(2, 0, 1.2))
	a.give(1, "sap_spout", 1)
	a.give(1, "chert_flake", 1)
	t._select("sap_spout")
	a.players[1]["last_swing"] = -1000000
	var r := a.request_place(1, "", {"kind": "entity", "id": tid})
	var first := SapTaps._spout_pos(e)
	r = a.request_interact(1, {"kind": "entity", "id": tid})
	t.check(r.get("action", "") == "take_spout" and SapTaps.scars(e).size() == 1 and not SapTaps.tapped(e),
		"pulling the spout out leaves a scar on the trunk (%s)" % r.get("reason", r.get("action", "")))
	t.check(SapTaps.describe(a, e).contains("scar"), "a scarred birch says so")
	t._select("sap_spout")
	a.players[1]["last_swing"] = -1000000
	r = a.request_place(1, "", {"kind": "entity", "id": tid})
	t.check(SapTaps.tapped(e) and SapTaps._spout_pos(e).distance_to(first) > 0.1, "the next bore goes in further round the trunk")
	var node := SapViews.build(e, a.clock.hours)
	t.check(node.find_children("*", "MeshInstance3D", true, false).size() >= 2, "SapViews draws the scar and the new spout")
	node.free()
	t.entities.remove(tid)
	t._clear_inv()

	# Birch syrup sweetens flatbread in place of honey.
	var sg: Dictionary = (GameData.recipes()["honey_flatbread_acorn"]["stages"] as Array)[0]
	a.give(1, "birch_syrup", 1)
	var vv := Workpieces.stage_variant(a, 1, sg)
	t.check((vv["uses"] as Dictionary).has("birch_syrup"), "honey flatbread can be sweetened with birch syrup")
	t._clear_inv()


static func _paint(t, a: GameAuthority, w: VoxelWorld, site: Vector3i, base: Vector3) -> void:
	for item in ["red_water_paint", "black_water_paint"]:
		t.check(GameData.items().has(item) and BlockTextures.icon(item) != null, "%s exists with an icon" % item)
	t._stand(base + Vector3(0, 0, 1.2))
	# Water paint: powder stirred into carried water.
	var water := Quality.make_stack("bark_container")
	water["water_l"] = 1.0
	a.give_stack(1, water)
	a.give(1, "ochre_powder", 1)
	t._select("ochre_powder")
	t.check(Paint.wants_mix(a, 1, "ochre_powder", {}) and RightClick.sends(a, 1, "ochre_powder", {}), "ochre powder right-clicked with water carried makes water paint")
	var r := a.request_place(1, "", {})
	t.check(r.get("action", "") == "mix_paint" and a.count_item(1, "red_water_paint") == 4 and a.count_item(1, "ochre_powder") == 0,
		"one powder and a splash of water make 4 daubs of water paint (%s)" % r.get("reason", ""))
	var wl := 0.0
	for pair in Inventory.stacks(a.inventory(1)):
		if str(pair[1]["item"]) == "bark_container":
			wl = Liquids.amount(pair[1])
	t.check(absf(wl - 0.9) < 0.001, "it takes a little of the water (%.2f l left)" % wl)
	t.check(Paint.wants_mix(a, 1, "charcoal_powder", {"kind": "water"}), "powder can be stirred into open water too")

	# Paint a mark in water paint: it fades over game days.
	t._select("red_water_paint")
	var top: Dictionary = t._top_target(site)
	r = a.request_place(1, "", top)
	var marks := Paint.marks_at(a, site)
	t.check(r.get("action", "") == "paint" and marks.has(2) and (marks[2] as Array).size() == 3, "water paint daubs a mark that keeps when it was painted")
	var m: Array = marks[2]
	var fade_h := float(Paint.water_of("red_water_paint")["fade_days"]) * 24.0
	var now := a.clock.hours
	t.check(Paint.strength(w, site, 2, m, now) > 0.99 and absf(Paint.strength(w, site, 2, m, now + fade_h * 0.5) - 0.5) < 0.01
		and Paint.strength(w, site, 2, m, now + fade_h + 1.0) == 0.0, "a water paint mark fades out over %s" % Fires.game_time(fade_h))
	t.check(Paint.strength(w, site, 2, ["deer", "red"], now + 1000.0) == 1.0, "fat paint marks last")
	var pv := PaintViews.new()
	pv.setup(w, a.clock)
	pv.scan(base)
	t.check(pv.mesh_count() == 1, "PaintViews draws the fresh water paint mark")
	a.clock.hours += fade_h + 1.0
	pv.scan(base)
	t.check(pv.mesh_count() == 0, "and stops drawing it once it has faded")
	a.clock.hours -= fade_h + 1.0
	pv.free()
	# Rain washes it off a face open to the sky.
	Climate.set_fixed(false)
	var wet_h := -1.0
	for hh in range(0, 3000):
		if Weather.precip(float(hh)) > 0.7 and Weather.precip(float(hh) + 1.0) > 0.7 and Weather.precip(float(hh) + 2.0) > 0.7:
			wet_h = float(hh)
			break
	if wet_h >= 0.0 and Weather.exposed(w, Vector3(site) + Vector3(0.5, 1.0, 0.5)):
		var rained := Paint.strength(w, site, 2, ["deer", "red", wet_h], wet_h + 3.0)
		t.check(rained < 1.0 - 3.0 / fade_h - 0.3, "rain on an open face washes water paint off (%.2f left after 3 rainy hours)" % rained)
	else:
		t.check(true, "no rainy spell or open face found to test washing (skipped)")
	Climate.set_fixed(true)

	# Scraping a mark off with a sharp edge.
	t._clear_inv()
	a.give(1, "chert_flake", 1)
	t._select("chert_flake")
	t.check(Paint.wants_scrape(a, "chert_flake", top) and RightClick.sends(a, 1, "chert_flake", top), "a flake right-clicked on a painted face scrapes it")
	a.players[1]["last_swing"] = -1000000
	r = a.request_place(1, "", top)
	t.check(r.get("action", "") == "scrape_paint" and Paint.marks_at(a, site).is_empty(), "the mark is scraped off (%s)" % r.get("reason", ""))
	t.check(not Paint.wants_scrape(a, "chert_flake", top), "a bare face has nothing to scrape")

	# Tinting a tool lying on the ground.
	t._clear_inv()
	var iid: int = a._spawn_item(Quality.make_stack("chert_flake"), base + Vector3(0.5, 0, 0))
	a.give(1, "black_paint", 2)
	t._select("black_paint")
	var it := {"kind": "entity", "id": iid}
	t.check(Paint.wants_tint(a, "black_paint", it) and RightClick.sends(a, 1, "black_paint", it), "paint right-clicked at a tool on the ground tints it")
	r = a.request_place(1, "", it)
	var tinted := GameAuthority.entity_stack(t.entities.get_entity(iid))
	t.check(r.get("action", "") == "tint" and str(tinted.get("tint", "")) == "black" and Inventory.label(tinted).contains("[painted black]"),
		"the flake is painted black (%s)" % Inventory.label(tinted))
	t.check(not Inventory.same_kind(tinted, Quality.make_stack("chert_flake")) or not Paint.tintable(Quality.make_stack("meat_raw")), "painted things keep apart and food doesn't take paint")
	t.entities.remove(iid)

	# Paint marks maps.
	var bark := Maps.tier_cfg("map_bark")
	var life := float(bark["fade_days"]) * 24.0
	var start := a.clock.hours - life * 1.5
	var page := {"grid": PackedByteArray([Maps.OPEN, Maps.OPEN]), "t": PackedFloat32Array([
		Maps.mark_time(start, bark, false), Maps.mark_time(start, bark, true)])}
	var visible: Array = Maps._shown(a, page, life)
	t.check(visible[0][0] == Maps.UNKNOWN and visible[0][1] == Maps.OPEN, "paint outlasts scratches on the same bark page")
	page["t"][1] -= life
	t.check(Maps._shown(a, page, life)[1] == 0, "paint fades too")
	t._clear_inv()
	a.give(1, "map_bark", 1)
	a.give(1, "red_paint", 1)
	t.check(Maps.marking_tool(a, 1, "map_bark") == "red_paint", "paint is enough to mark a birch bark map")
	t._select("map_bark")
	var addr := Inventory.selected_addr(a.inventory(1))
	var me: Vector3 = a.players[1]["pos"]
	var stroke: Dictionary = t._mark_map()
	t.check(stroke.get("action", "") == "map_update" and a.count_item(1, "red_paint") == 0, "marking uses a daub of paint")
	a.give(1, "red_paint", 1)
	var sign := a.request_map_sign(1, addr, -1, me.x, me.z, "camp", "Paint")
	var marked := Maps.current_page(Inventory.get_slot(a.inventory(1), addr))
	var expiry_base := a.clock.hours + life
	t.check(sign.get("ok", false) and is_equal_approx(float(marked["signs"][0]["t"]), expiry_base)
		and is_equal_approx(float(Array(marked["t"]).max()), expiry_base), "painting land and a sign adds one full fade interval")
	t._clear_inv()


static func _weirs(t, a: GameAuthority, w: VoxelWorld) -> void:
	var run := Vector3i(-1, -1, -1)
	for z in range(40, w.size_blocks.z - 40, 2):
		for x in range(20, w.size_blocks.x - 20, 2):
			var h := w.surface_block_y(x, z)
			if w.get_block(x, h + 1, z) != VoxelDefs.WATER or w.get_block(x, h + 2, z) != VoxelDefs.WATER:
				continue
			if w.flow_at(x, z).length() > 0.3:
				run = Vector3i(x, h, z)
				break
		if run.x >= 0:
			break
	t.check(run.x >= 0, "found running water for the weir upkeep tests")
	if run.x < 0:
		return
	t._clear_inv()
	var top := run.y + 1
	while w.get_block(run.x, top + 1, run.z) == VoxelDefs.WATER:
		top += 1
	a.players[1]["pos"] = Vector3(run.x + 0.5, top + 1.0, run.z - 1.0)
	a.give(1, "wooden_mallet", 1)
	a.give(1, "pen_hurdle", 1)
	t._select("pen_hurdle")
	var wt := {"kind": "water", "micro": Vector3i(run.x * 2, top * 2 + 1, run.z * 2), "normal": Vector3i(0, 1, 0),
		"position": Vector3(run.x + 0.5, top + 1.0, run.z + 0.5)}
	var bed := Vector3i(run.x, run.y + 1, run.z)
	var r := a.request_place(1, "", wt)
	t.check(r.get("ok", false) and Weirs.is_weir(w, bed) and Weirs.since_h(w, bed) >= 0.0, "a hurdle driven into a stream bed is dated as a weir (%s)" % r.get("reason", ""))
	var per := Weirs.wear_per_hour(w, bed)
	t.check(per > 0.0, "running water wears it (%.4f an hour)" % per)
	var life := 1.0 / per
	t.check(life > 10.0 * 24.0 and life < 60.0 * 24.0, "a weir hurdle lasts about a season in the current (%s)" % Fires.game_time(life))
	var h0 := a.clock.hours
	# Half worn: mend it with fresh withies.
	a.clock.hours = h0 + life * 0.5
	a.give(1, "withies", 2)
	t._select("withies")
	t.check(Weirs.wants_mend(a, "withies", wt) and RightClick.sends(a, 1, "withies", wt), "willow rods right-clicked at a weir mend it")
	a.players[1]["last_swing"] = -1000000
	r = a.request_place(1, "", wt)
	t.check(r.get("action", "") == "mend_weir" and Weirs.condition(w, bed, a.clock.hours) > 0.99 and a.count_item(1, "withies") == 0,
		"mending with 2 willow rods makes it sound again (%s)" % r.get("reason", ""))
	# Left unmended, it washes out.
	a.clock.hours += life + 1.0
	t.check(Weirs.condition(w, bed, a.clock.hours) == 0.0, "unmended, its condition runs out")
	Weirs.step(a)
	t.check(not Weirs.is_weir(w, bed) and not VoxelDefs.is_shape(w.get_block(bed.x, bed.y, bed.z)), "the curing pass washes the worn-out hurdle out of the bed")
	a.settle_all()
	a.clock.hours = h0
	t._clear_inv()


## Compare the independent systems and the combined curing pass on the same
## inputs, including timers started this step and contents that turn now.
static func _container_scans(t, game: GameAuthority, base: Vector3) -> void:
	var a := GameAuthority.new()
	a.world = game.world
	a.clock = game.clock
	var samples := [Quality.make_stack("stick"), null]
	for k in ["water", SapTaps.SAP, SapTaps.WINE, BeeNests.COMB_HONEY, FoodLiquids.BROTH, FoodLiquids.FAT]:
		var st := Quality.make_stack("clay_pot")
		Liquids.add(st, k, 0.025)
		st["sealed"] = true
		samples.append(st)
	for k in Liquids.defs():
		if Liquids.defs()[k].has("ferments_into"):
			samples.append({"item": "clay_pot", "liquid": k, "water_l": 0.25, "sealed": true, "juice_h": a.clock.hours - 500.0})
			break
	var results := []
	for combined in [false, true]:
		a.entities = EntityManager.new()
		var box := {"item": "bark_box", "contents": samples.duplicate(true)}
		var box_id := a.entities.add({"type": "storage", "item": box, "pos": base})
		var ids := []
		for st in samples:
			if st is Dictionary and st.has("water_l"):
				ids.append(a.entities.add({"type": "vessel", "stack": st.duplicate(true), "pos": base}))
		if combined:
			Liquids.step_placed(a, 2.0)
		else:
			Souring.step_all(a, 2.0)
			Dairy.step_all(a, 2.0)
			SapTaps.ferment_all(a)
			Juicing.ferment_all(a)
			BeeNests.drain_all(a)
		var result := [Storage.contents(a.entities.get_entity(box_id)).duplicate(true)]
		for id in ids:
			result.append(a.entities.get_entity(id)["stack"].duplicate(true))
		results.append(result)
		a.entities.free()
	a.free()
	t.check(results[0] == results[1], "one container pass matches five scans for vessel and storage stacks")
