extends RefCounted
## Smoke checks for lying snow and ice (Block, question 200), frozen fish
## traps (question 126) and the sledge on snow (question 150): Snow, Ice,
## Haulers.ground_at. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test. Turns seasons on
## and puts the fixed climate back at the end.


## The first hour from `from_h` (stepping `step`) where pred holds, or -1.
static func _find(from_h: float, pred: Callable, step := 6.0, limit := 112.0 * 24.0 * 2.0) -> float:
	var h := from_h
	while h < from_h + limit:
		if pred.call(h):
			return h
		h += step
	return -1.0


static func run(t, site: Vector3i) -> void:
	print("-- winter: lying snow, ice, frozen traps, sledges on snow")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = a.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the winter tests")
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_h: float = a.clock.hours
	a.survival_frozen = true
	t.check(Snow.depth_cm(5000.0, 20.0) == 0.0 and Ice.still_cm(5000.0, 20.0) == 0.0,
		"in a fixed climate (tests) there is never snow or ice")
	Climate.set_fixed(false)
	Snow.reset()
	var day := 24.0
	var spring_left := (28.0 - Calendar.day_of_year(0.0)) * day
	var mid_summer := spring_left + 14.0 * day + 12.0
	var winter0 := spring_left + 56.0 * day
	var north := 20.0

	# --- the snow series ---------------------------------------------------------
	t.check(Snow.depth_cm(mid_summer, north) == 0.0 and Ice.still_cm(mid_summer, north) == 0.0,
		"no snow or ice at midsummer, even in the north")
	var snowy := _find(winter0, func(h: float) -> bool: return Snow.depth_cm(h, north) >= 8.0)
	t.check(snowy > 0.0, "snow builds up in a northern winter (%s by %s)" % [Units.small(Snow.depth_cm(maxf(snowy, 0.0), north)), Calendar.date_text(maxf(snowy, 0.0))])
	var north_sum := 0.0
	var south_sum := 0.0
	for i in 28:
		var h := winter0 + float(i) * day + 6.0
		north_sum += Snow.depth_cm(h, north)
		south_sum += Snow.depth_cm(h, -20.0)
	t.check(north_sum > south_sum, "more snow lies in the north than the south over a winter (%.0f vs %.0f cm-days)" % [north_sum, south_sum])
	var melted := _find(maxf(snowy, winter0), func(h: float) -> bool: return Snow.depth_cm(h, north) == 0.0 and Calendar.season(h) == "spring")
	t.check(melted > 0.0, "the snow melts in spring (%s)" % Calendar.date_text(maxf(melted, 0.0)))
	t.check(Snow.depth_cm(snowy, north) <= float(Snow.cfg()["max_cm"]), "snow never lies deeper than its cap")

	# --- ice ---------------------------------------------------------------------
	var hard := _find(winter0, func(h: float) -> bool: return Ice.still_cm(h, north) >= float(Snow.cfg()["walk_cm"]))
	t.check(hard > 0.0, "ponds freeze hard enough to walk on in a northern winter (%s)" % Calendar.date_text(maxf(hard, 0.0)))
	var first_frost := _find(winter0 - 28.0 * day, func(h: float) -> bool: return Climate.air_c(h, north) < 0.0, 1.0)
	t.check(first_frost > 0.0 and Ice.still_cm(first_frost + 2.0, north) < float(Snow.cfg()["walk_cm"]),
		"one frosty night doesn't freeze a pond hard: the water must cool first")
	# Ice mostly in winter (Kyle, 2026-12-23): a cold spell, not one frosty
	# night; ponds before lakes; the spring sun takes it.
	var wc := Snow.cfg()
	var one_night := Snow._water_hour(wc, 0.0, 0.0, -4.0, 2.0, 0.0, 0.02, 0.0)
	var spell := Snow._water_hour(wc, 0.0, 0.0, -4.0, float(wc["freeze_spell_c"]) - 1.0, 0.0, 0.02, 0.0)
	t.check(one_night.y == 0.0 and spell.y > 0.0,
		"water at 0 freezes only once the air has stayed below freezing for a spell, not on one frosty night")
	var sunny := Snow._water_hour(wc, 0.0, 3.0, 1.0, 0.0, 1.0, 0.02, 0.0)
	var dull := Snow._water_hour(wc, 0.0, 3.0, 1.0, 0.0, 0.0, 0.02, 0.0)
	t.check(sunny.y < dull.y, "the sun melts ice faster (%.2f vs %.2f cm)" % [sunny.y, dull.y])
	var mid := 8.0
	var pond_first := _find(winter0 - 28.0 * day, func(h: float) -> bool: return Ice.still_cm(h, mid) >= float(wc["walk_cm"]), 3.0)
	var lake_first := _find(winter0 - 28.0 * day, func(h: float) -> bool: return Ice.deep_cm(h, mid) >= float(wc["walk_cm"]), 3.0)
	t.check(pond_first > 0.0 and lake_first > pond_first,
		"shallow ponds freeze hard before deep lakes (%s, then %s)" % [Calendar.date_text(maxf(pond_first, 0.0)), Calendar.date_text(maxf(lake_first, 0.0))])
	t.check(Ice.still_cm(winter0, mid, 0.0, 1.0) == Ice.still_cm(winter0, mid) and Ice.still_cm(winter0, mid, 0.0, 10.0) == Ice.deep_cm(winter0, mid),
		"a column's ice goes from the shallow water's to the deep water's by its depth")
	var start_ice := 0.0
	for i in 48:
		start_ice = maxf(start_ice, Ice.still_cm(float(i), 0.0))
	t.check(start_ice == 0.0, "a new world's ponds near the start are open on its first two days (early spring)")
	var next_spring := winter0 + 28.0 * day
	var late_ice := 0.0
	for i in range(12, 28):
		late_ice = maxf(late_ice, Ice.still_cm(next_spring + float(i) * day + 6.0, mid))
	t.check(late_ice == 0.0, "the spring sun has taken the ice by mid spring, 1.5 km north of the start")

	# --- lying snow at a spot, walking ---------------------------------------------
	var lat := Climate.latitude_at(w, Vector3(site.x, site.y, site.z))
	var deep := _find(winter0, func(h: float) -> bool: return Snow.depth_cm(h, lat) >= 10.0)
	if deep < 0.0:
		deep = snowy
		lat = north
	t.check(deep > 0.0, "found a snowy hour at the test site")
	a.clock.hours = deep
	var feet := Vector3(site.x + 0.5, site.y + 1.0, site.z + 0.5)
	a.players[1]["pos"] = feet
	var d := Snow.lying_cm(w, feet, deep)
	t.check(d > 0.0, "snow lies on open ground (%s)" % Units.small(d))
	if d > 0.0:
		var cushion := FallDamage.soft_landing(w, feet, deep)
		t.check(cushion["kind"] == "snow" and is_equal_approx(float(cushion["m"]), minf(d * float(FallDamage.cfg()["snow_m_per_cm"]), float(FallDamage.cfg()["snow_max_m"]))), "snow on open ground softens a fall according to depth")
		t.check(Snow.walk_mult(w, feet, deep) < 1.0, "snow slows walking (x%.2f)" % Snow.walk_mult(w, feet, deep))
		var roof := Vector3i(site.x, site.y + 4, site.z)
		var old_roof := w.get_block(roof.x, roof.y, roof.z)
		w.set_block(roof.x, roof.y, roof.z, VoxelDefs.GRANITE)
		t.check(float(FallDamage.soft_landing(w, feet, deep)["m"]) == 0.0, "no snow cushion under cover")
		t.check(Snow.lying_cm(w, feet, deep) == 0.0 and Snow.walk_mult(w, feet, deep) == 1.0, "no snow lies under cover")
		t.check(SnowView.cover_height(w, site.x, site.z) >= float(roof.y + 1) - 0.01,
			"the snow view's cover map sees the roof over the column")
		w.set_block(roof.x, roof.y, roof.z, old_roof)
		t.check(SnowView.cover_height(w, site.x, site.z) <= float(site.y + 1) + 0.01, "and open ground once it is gone")
		t.check(Haulers.ground_at(a, feet) == "snow", "a hauler on lying snow reads the ground as snow")
		var sc: Dictionary = Haulers.haul_cfg("plank_sledge")["ground"]
		t.check(float(sc["snow"]) > float(sc["open"]) * 1.5 and float(sc["frozen"]) > float(sc["open"]),
			"a sledge drags much easier on snow and frozen ground (Block, question 150)")
		var sum := Surroundings.ground_text(a, feet, lat)
		t.check(sum.begins_with("Snow lying"), "Surroundings tells you the snow (%s)" % sum)

	# --- frozen water: walking on it, filling, traps -----------------------------
	var pond := _find_pond(w)
	t.check(pond.x >= 0, "found still water for the ice tests")
	if pond.x >= 0:
		# The test world is all in the temperate band (latitude 0; Block,
		# questions 91000 and 91005), where this pond never freezes hard enough
		# to walk on, so the pond is read as lying in the middle band north.
		Climate.hold_latitude(WorldGenerator.LAT_MIDDLE_DEG)
		var plat := Climate.latitude_at(w, Vector3(pond.x, pond.y, pond.z))
		t.check(plat == WorldGenerator.LAT_MIDDLE_DEG, "the pond is read as lying in the middle band north")
		var pdepth := Ice.depth_at(w, pond.x, pond.z)
		var cold := _find(winter0, func(h: float) -> bool: return Ice.still_cm(h, plat, 0.0, pdepth) >= float(Snow.cfg()["walk_cm"]) + 0.5, 6.0, 112.0 * 24.0 * 3.0)
		t.check(cold > 0.0, "the pond freezes hard in winter (lat %.1f, %s)" % [plat, Calendar.date_text(maxf(cold, 0.0))])
		if cold > 0.0:
			a.clock.hours = cold
			var top := pond.y
			while w.get_block(pond.x, top + 1, pond.z) == VoxelDefs.WATER:
				top += 1
			var mc := Vector3i(pond.x * 2, top * 2 + 1, pond.z * 2)
			var body := AABB(Vector3(pond.x + 0.2, top + 0.9, pond.z + 0.2), Vector3(0.6, 1.0, 0.6))
			w.ice_hours = -1.0
			t.check(not w.cell_blocks_box(mc.x, mc.y, mc.z, body), "open water doesn't hold you")
			Ice.refresh(w, cold)
			t.check(Ice.frozen_at(w, pond.x, pond.z, cold) and w.cell_blocks_box(mc.x, mc.y, mc.z, body),
				"frozen pond water holds you like ground")
			t.check(not w.cell_blocks_box(mc.x, mc.y - 1, mc.z, body), "only the top of the water freezes")
			var mover := VoxelMover.new(w, null)
			var r := mover.move(Vector3(pond.x + 0.5, top + 1.3, pond.z + 0.5), Vector3(0, -1.0, 0), false)
			t.check(bool(r["on_floor"]) and absf(float((r["pos"] as Vector3).y) - float(top + 1)) < 0.05,
				"you stand on the ice at the water's surface (%.2f)" % float((r["pos"] as Vector3).y))
			t._clear_inv()
			a.players[1]["pos"] = Vector3(pond.x + 0.5, top + 1.0, pond.z - 0.5)
			t.check(Ice.fill_refuse(a, 1, mc) != "", "you can't fill a container through ice without a tool")
			a.give(1, "hammerstone", 1)
			t.check(Ice.fill_refuse(a, 1, mc) == "",
				"a carried tool breaks a hole in the ice")
			t._clear_inv()
			# A fish trap frozen in: no catch, and it comes out worn.
			var e := {"type": "trap", "kind": "fish_trap", "pos": Vector3(pond.x + 0.5, pond.y + 0.5, pond.z + 0.5),
				"rolled_h": cold, "catch": "", "caught_h": -1.0, "stack": {"item": "fish_trap", "count": 1, "q": 40.0}}
			var caught := 0
			for i in 48:
				a.clock.hours = cold + float(i + 1)
				if Traps.step(a, 9002, e):
					caught += 1
			t.check(caught == 0 and float(e.get("iced_h", 0.0)) >= 40.0,
				"a fish trap frozen in catches nothing (%d iced hours)" % int(e.get("iced_h", 0.0)))
			t.check(Traps.describe(e).contains("worn by ice"), "its label says the ice is wearing it")
			var loss := Ice.trap_wear(e)
			t.check(loss > 0.0 and float(e["stack"]["q"]) < 40.0 and float(e["stack"]["q"]) >= 1.0,
				"taken up, it has lost quality to the ice, not been lost (Block, question 126)")
			Ice.refresh(w, -1.0)
			w.ice_hours = -1.0
		# Running water stays open where it runs fast.
		var fast := _find_running(w)
		if fast.x >= 0 and cold > 0.0:
			t.check(Ice.thick_cm(w, fast.x, fast.z, cold) < Ice.still_cm(cold, Climate.latitude_at(w, Vector3(fast)), Climate.cool_c(float(w.gen_height(fast.x, fast.z))), Ice.depth_at(w, fast.x, fast.z)),
				"running water freezes thinner than a pond")

	Climate.hold_latitude(NAN)
	t.check(Climate.latitude_at(w, Vector3(site.x, site.y, site.z)) == 0.0, "the test site reads its own latitude again")
	Climate.set_fixed(true)
	w.ice_hours = -1.0
	a.clock.hours = saved_h
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false


## A column of still water at least 2 blocks deep: its bed's top block.
static func _find_pond(w: VoxelWorld) -> Vector3i:
	for z in range(40, w.size_blocks.z - 40, 3):
		for x in range(20, w.size_blocks.x - 20, 3):
			var h := w.surface_block_y(x, z)
			if w.get_block(x, h + 1, z) == VoxelDefs.WATER and w.get_block(x, h + 2, z) == VoxelDefs.WATER \
					and w.flow_at(x, z).length() < 0.01:
				return Vector3i(x, h + 1, z)
	return Vector3i(-1, -1, -1)


static func _find_running(w: VoxelWorld) -> Vector3i:
	for z in range(40, w.size_blocks.z - 40, 3):
		for x in range(20, w.size_blocks.x - 20, 3):
			if w.flow_at(x, z).length() > 0.4:
				var h := w.surface_block_y(x, z)
				return Vector3i(x, h, z)
	return Vector3i(-1, -1, -1)
