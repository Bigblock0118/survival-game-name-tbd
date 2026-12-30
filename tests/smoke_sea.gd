extends RefCounted
## Smoke checks for the sea (asked for by Kyle, 2026-12-23; questions 2450
## and 2452): some drainage basins are sea, placed by the seed, never round
## the start and always one within two basins of it; the sea is a sheet of
## water at one level with a beach along its shore; the lakes beside it
## spill into it through rivers that end in it; its water is salt water.
## Own file so parallel branches don't collide in smoke_test.gd; run from
## there with `t` = the smoke test. Makes its own world.


static func run(t) -> void:
	print("-- the sea: where it lies, its shore, rivers into it, salt water")
	var seed: int = t.world.world_seed
	# Where the sea lies, from the seed alone.
	var near_ok := true
	var start_clear := true
	var total := 0
	var seas := 0
	for sd in [seed, 1, 777, 424242, 9001]:
		var ns := Basins._near_sea(sd)
		if maxi(absi(ns.x), absi(ns.y)) != Basins.SEA_NEAR or not Basins.is_sea(ns, sd):
			near_ok = false
		for bz in range(-8, 9):
			for bx in range(-8, 9):
				var b := Vector2i(bx, bz)
				var sea := Basins.is_sea(b, sd)
				if sea and maxi(absi(bx), absi(bz)) <= Basins.SEA_FREE:
					start_clear = false
				total += 1
				if sea:
					seas += 1
	var share := float(seas) / total
	t.check(near_ok, "every seed has a sea basin two basins from the start")
	t.check(start_clear, "the start basin and the basins beside it are never sea")
	t.check(share > 0.25 and share < 0.5, "more than a third of the basins near the start are sea (%.0f%%)" % (share * 100.0))
	var sb := Basins._near_sea(seed)
	var lk := Basins.lake(sb, seed)
	# The shore is the same whether a chunk column works it out or one place does.
	var worst := 0.0
	for i in 400:
		var ang := i * 0.61
		var rad := lk.z + (float(i % 40) - 20.0) * 12.0
		var x := lk.x + cos(ang) * rad
		var z := lk.y + sin(ang) * rad
		var rect := Rect2(floorf(x / 16.0) * 16.0, floorf(z / 16.0) * 16.0, 16.0, 16.0)
		var by_col := Basins.sea_dist(Basins.seas_for(rect, seed), x, z, seed)
		var by_place := Basins.sea_dist_at(x, z, seed)
		if absf(by_place) < Basins.SEA_COAST:
			worst = maxf(worst, absf(by_col - by_place))
	t.check(worst < 0.01, "a chunk column and a single place agree on where the shore is (off by %.3f m at most)" % worst)
	# A way from out at sea to the land, toward the start.
	var toward := (Vector2(512.0, 512.0) - Vector2(lk.x, lk.y)).normalized()
	var shore := Vector2(lk.x, lk.y)
	for i in 400:
		shore = Vector2(lk.x, lk.y) + toward * (i * 4.0)
		if mainland_dist(shore.x, shore.y, seed) >= 0.0:
			break
	t.check(mainland_dist(lk.x, lk.y, seed) < -300.0 and shore.distance_to(Vector2(lk.x, lk.y)) > 400.0,
		"the sea basin's low point lies well out at sea (shore %.0f m off)" % shore.distance_to(Vector2(lk.x, lk.y)))
	var w := VoxelWorld.new()
	w.set_span(WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS + 2, WorldGenerator.SPAN_REGIONS + 2)
	w.generate(seed, true, [Vector3(shore.x, 0, shore.y)])
	w.ensure_regions_near([Vector3(shore.x, 0, shore.y)], 200.0)
	var gen := w.gen
	# The sea's water and its shore, in a square across the shore.
	var sea_cols := 0
	var sea_wrong := 0
	var deep := 0
	var land_cols := 0
	var land_low := 0
	var beach := 0
	var near_seas := Basins.seas_for(Rect2(shore.x - 200.0, shore.y - 200.0, 400.0, 400.0), seed)
	var sx := floori(shore.x)
	var sz := floori(shore.y)
	for dz in range(-160, 161, 2):
		for dx in range(-160, 161, 2):
			var x := sx + dx
			var z := sz + dz
			var d := Basins.sea_dist_at(x + 0.5, z + 0.5, seed)
			var top := w.water_surface(x, z)
			var h := w.gen_height(x, z)
			if d < -2.0:
				sea_cols += 1
				# A shoal's sandbank and a river's delta (Deltas) lie under half a block of water.
				var flats := 1 if Basins.shoal_lift(near_seas, x + 0.5, z + 0.5) > 0.0 or Deltas.at(w, x + 0.5, z + 0.5) > 0.0 else 0
				if top < Basins.SEA_LEVEL or top > Basins.SEA_LEVEL + 2 or h >= top + flats:
					sea_wrong += 1
			elif d > 2.0:
				land_cols += 1
				# A rock shelf (TidePools) lies level with the sea at high tide.
				if top < 0 and h < Basins.SEA_LEVEL + 1 and not (h == Basins.SEA_LEVEL and TidePools.shelf(x + 0.5, z + 0.5, seed, d)):
					land_low += 1
				if top < 0 and d < 8.0 and w.soil_at(x, z).x == VoxelDefs.SAND:
					beach += 1
	for k in range(160, 400, 10):   # past the shore's shallows, and a delta's flats
		var q := Vector2(shore.x, shore.y) - toward * k
		var qx := floori(q.x)
		var qz := floori(q.y)
		if Sea.at(w, qx, qz) and w.water_surface(qx, qz) - w.gen_height(qx, qz) >= 4:
			deep += 1
	t.check(sea_cols > 2000 and sea_wrong == 0, "out from the shore the sea stands at its level over its bed (%d columns, %d wrong)" % [sea_cols, sea_wrong])
	t.check(deep > 0, "it deepens away from the shore (%d places 4 m deep or more)" % deep)
	t.check(land_cols > 2000 and land_low == 0, "the land beside it stands above the sea (%d columns, %d too low)" % [land_cols, land_low])
	t.check(beach > 40, "a sand beach runs along the shore (%d columns)" % beach)
	# Nothing the generator places stands out at sea.
	var drowned := 0
	for e in w.generated_entities:
		var p: Vector3 = (e as Dictionary).get("pos", Vector3.ZERO)
		if str((e as Dictionary).get("type", "")) == "tree" and Basins.sea_dist_at(p.x, p.z, seed) < -3.0:
			drowned += 1
	t.check(drowned == 0, "no tree grows out at sea (%d)" % drowned)
	# The sea lies below every lake, and the lakes beside it spill into it.
	var bas: Dictionary = gen._basin(sb)
	t.check(bool(bas["sea"]) and int((bas["lake"] as Vector4).w) == Basins.SEA_LEVEL and Basins.SEA_LEVEL < Basins.SINK_LEVEL,
		"a sea basin's water is at sea level, below every lake")
	var spills := 0
	var mouths := 0
	var mouths_ok := 0
	for sd2 in [seed, 1, 777]:
		var g2 := gen
		var w2: VoxelWorld = null
		if sd2 != seed:
			w2 = VoxelWorld.new()
			w2.generate(sd2, true, [Vector3(500, 0, 500)])
			g2 = w2.gen
		var s2 := Basins._near_sea(sd2)
		for d in Basins.SIDES4:
			var nb: Vector2i = s2 + d
			if Basins.is_sea(nb, sd2) or nb == Vector2i.ZERO:
				continue
			t.check(Basins.is_sea(Basins.drains(nb, sd2)[0], sd2), "a lake beside the sea drains toward it")
			if Basins.spills_to(g2, nb) != s2:
				continue
			spills += 1
			t.check(Basins.level_of(g2, nb) == Basins.SEA_LEVEL + 2, "a lake spilling into the sea lies two blocks above it")
			for ch in Basins.layout(g2, nb)["chans"]:
				if not (ch as Dictionary).has("mouth"):
					continue
				mouths += 1
				var pts: PackedVector2Array = ch["pts"]
				var lev: PackedInt32Array = ch["lev"]
				var end := pts[pts.size() - 1]
				var good := lev[lev.size() - 1] == Basins.SEA_LEVEL and Basins.sea_dist_at(end.x, end.y, sd2) <= -Basins.SEA_IN + 0.01 \
					and Basins.sea_dist_at(pts[0].x, pts[0].y, sd2) > 0.0
				for i in lev.size() - 1:
					if lev[i + 1] > lev[i]:
						good = false
				# Down to the sea's level before the shore.
				var si := Basins._shore_index(pts, sd2)
				if lev[si] != Basins.SEA_LEVEL:
					good = false
				if good:
					mouths_ok += 1
		if w2 != null:
			w2.free()
	t.check(spills > 0 and mouths == spills and mouths_ok == mouths,
		"each of those lakes' outflows runs downhill, reaches sea level before the shore and ends out in the sea (%d of %d, %d lakes)" % [mouths_ok, mouths, spills])
	# Salt water (question 2452): too salty to drink, drawn as weak brine.
	var out_x := floori(lk.x + toward.x * 300.0)
	var out_z := floori(lk.y + toward.y * 300.0)
	for k in 40:   # a place at least 6 m deep, for the lowest tide below
		if w.water_surface(out_x, out_z) - w.gen_height(out_x, out_z) >= 6:
			break
		var q := Vector2(lk.x, lk.y) + toward * (300.0 + k * 10.0)
		out_x = floori(q.x)
		out_z = floori(q.y)
	var in_x := floori(shore.x + toward.x * 200.0)
	var in_z := floori(shore.y + toward.y * 200.0)
	t.check(Sea.at(w, out_x, out_z) and not Sea.at(w, in_x, in_z) and not Sea.at(t.world, 500, 500), "Sea.at tells the sea from the land")
	var ns := Sea.nearest_shore(w, Vector2(512.0, 512.0))
	var nd := Basins.sea_dist_at(ns.x, ns.y, seed) if ns.x != INF else -1.0
	t.check(nd > 0.0 and nd < 12.0 and ns.distance_to(Vector2(512.0, 512.0)) < 6000.0,
		"the nearest shore to the start is found, on dry land by the water (%.0f m from the start, %.0f m up the beach)" % [ns.distance_to(Vector2(512.0, 512.0)), nd])
	t.check(Salt.is_brine_water(w, out_x, out_z) and not Salt.is_brine_water(w, in_x, in_z), "sea water is salt water, water inland isn't")
	t.check(Salt.strength_at(w, out_x, out_z) > 0.0 and Salt.strength_at(w, out_x, out_z) < Salt.g_per_l(), "it is weaker than a salt spring's brine")
	var skin := Quality.make_stack("waterskin")
	var litres := Salt.fill(skin, Salt.sea_g_per_l())
	t.check(litres > 0.0 and Salt.holds_brine(skin) and absf(Salt.grams(skin) - litres * Salt.sea_g_per_l()) < 0.01,
		"a skin filled from the sea holds brine with the sea's salt (%.0f g in %.1f L)" % [Salt.grams(skin), litres])
	t.check(Salt.refuse_drink(true).find("sea water") >= 0, "drinking it is refused as sea water")
	# The sea stays open in the cold, but for a strip by the shore in the far north (question 2455).
	var north_z := 512.0 - 44000.0
	t.check(WorldGenerator.latitude_deg(north_z) >= float(Snow.cfg().get("sea_ice_lat_deg", 15.0))
		and WorldGenerator.latitude_deg(512.0 - 39000.0) < float(Snow.cfg().get("sea_ice_lat_deg", 15.0)),
		"44,000 blocks north of the start is far north for sea ice, and 39,000 (the middle band) is not")
	t.check(Sea.ice_free(w, out_x, out_z) and not Sea.ice_free(w, in_x, in_z), "the sea near the start's latitude never freezes over; water inland still can")
	# Salt water freezes at about -1.9, later and thinner than fresh water (Kyle, 2026-12-23).
	var was_fixed := Climate.is_fixed()
	Climate.set_fixed(false)
	var first_fresh := -1
	var first_sea := -1
	var sea_max := 0.0
	var fresh_max := 0.0
	var sea_over := 0
	for day in range(0, int(Calendar.year_days())):
		var hh := day * 24.0 + 6.0
		var fc := Ice.still_cm(hh, 20.0)
		var sc := Ice.sea_cm(hh, 20.0)
		if fc > 0.0 and first_fresh < 0:
			first_fresh = day
		if sc > 0.0 and first_sea < 0:
			first_sea = day
		if sc > fc + 0.01:
			sea_over += 1
		sea_max = maxf(sea_max, sc)
		fresh_max = maxf(fresh_max, fc)
	var out_of_winter := 0
	for day in range(0, int(Calendar.year_days())):
		if Calendar.season(day * 24.0 + 6.0) != "winter" and Ice.sea_cm(day * 24.0 + 6.0, 20.0) > 0.0:
			out_of_winter += 1
	Climate.set_fixed(was_fixed)
	t.check(out_of_winter == 0, "sea ice is there only in winter")
	var frz := 0
	for i in range(0, 400):
		if not Sea.open_at_dist(-10.0, north_z, 3000.0 + i * 5.0):
			frz += 1
	t.check(frz > 100 and frz < 300, "and only along parts of the far north's shore (%d of 400 places)" % frz)
	t.check(first_fresh >= 0 and first_sea >= first_fresh and sea_max > 0.0 and sea_max < fresh_max and sea_over == 0,
		"in the far north sea water freezes later and thinner than fresh water (first ice day %d and %d, thickest %.1f and %.1f cm)" % [first_fresh, first_sea, fresh_max, sea_max])
	# The tide (Kyle, questions 2505 and 2456): 2 m at full and new moon, half that at the half moons, twice a day (1 m until 2026-12-26).
	var cyc := float(SkyLight.cfg()["moon"]["cycle_days"]) * 24.0
	# The F3 screen's tide line: off in a fixed climate (tests), a height and a way otherwise.
	t.check(Sea.debug_line(w, 14.0) == "Tide off", "the F3 tide line says the tide is off in a fixed climate (%s)" % Sea.debug_line(w, 14.0))
	Climate.set_fixed(false)
	var dl := Sea.debug_line(w, 14.0)
	Climate.set_fixed(true)
	t.check(dl.begins_with("Tide ") and (dl.ends_with("rising") or dl.ends_with("falling") or dl.ends_with("turning")),
		"the F3 tide line gives the height below high water and whether it rises or falls (%s)" % dl)
	var hi := -9.0
	var lo := 9.0
	var day_lo := {}
	var day_hi := {}
	var highs := 0
	var prev := Sea.tide_m(0.0)
	var rising := false
	for i in range(1, int(cyc * 4.0) + 1):
		var th := i * 0.25
		var tv := Sea.tide_m(th)
		hi = maxf(hi, tv)
		lo = minf(lo, tv)
		var dk := int(th / 24.0)
		day_lo[dk] = minf(float(day_lo.get(dk, 9.0)), tv)
		day_hi[dk] = maxf(float(day_hi.get(dk, -9.0)), tv)
		if rising and tv < prev:
			highs += 1
		rising = tv > prev
		prev = tv
	var least := 9.0
	for dk in day_lo:
		least = minf(least, float(day_hi[dk]) - float(day_lo[dk]))
	var per_day := highs / (cyc / 24.0)
	t.check(absf(hi) < 0.02 and absf(lo + 2.0) < 0.04 and least > 0.8 and least < 1.3 and per_day > 1.7 and per_day < 2.1,
		"the tide falls up to 2 m below the sea's level, about half that at the half moons, twice a day (high %.2f, low %.2f, least day %.2f m, %.2f highs a day)" % [hi, lo, least, per_day])
	w.tide_m = -1.0
	var sea_pos := Vector3(out_x + 0.5, Basins.SEA_LEVEL - 1.0, out_z + 0.5)
	var full_top := Basins.SEA_LEVEL + 1.0
	t.check(absf(Sea.surface_shift(w, out_x + 0.5, out_z + 0.5) + 1.0) < 0.001 and Sea.surface_shift(w, in_x + 0.5, in_z + 0.5) == 0.0,
		"the tide moves the sea's surface and leaves fresh water alone")
	t.check(absf(Swimming.surface_at(w, sea_pos) - (full_top - 1.0)) < 0.001 and Swimming.surface_at(w, sea_pos + Vector3(0, 1.1, 0)) == -INF,
		"at low water the sea's surface for swimming stands 1 m lower, and its top metre is air")
	# A 2 m tide: cells two blocks down stand empty, deeper ones don't, and
	# eyes under the lowered surface are under water (Kyle, 2026-12-26).
	w.tide_m = -2.0
	var cx2 := floori((out_x + 0.5) * 2.0)
	var cz2 := floori((out_z + 0.5) * 2.0)
	var top2 := int(full_top * 2.0) - 1
	t.check(not Sea.water_left(w, cx2, top2, cz2) and not Sea.water_left(w, cx2, top2 - 3, cz2) and Sea.water_left(w, cx2, top2 - 4, cz2),
		"at the lowest tide the sea's top 2 m of cells are left dry and the next is water")
	var pl: Dictionary = t.authority.players[1]
	var pos_was: Vector3 = pl["pos"]
	var world_was: VoxelWorld = t.authority.world
	t.authority.world = w
	pl["pos"] = Vector3(out_x + 0.5, full_top - 2.0 - Player.EYE - 0.4, out_z + 0.5)
	var under := PlayerSurvival.head_under(t.authority, 1)
	pl["pos"] = Vector3(out_x + 0.5, full_top - 2.0 - Player.EYE + 0.4, out_z + 0.5)
	var over := PlayerSurvival.head_under(t.authority, 1)
	pl["pos"] = pos_was
	t.authority.world = world_was
	t.check(under and not over, "with the tide 2 m out, eyes under its lowered surface are under water and eyes over it aren't")
	w.tide_m = 0.0
	t.check(absf(Swimming.surface_at(w, sea_pos) - full_top) < 0.001, "at high water it stands at the sea's level")
	Sea.refresh(w, 100.0)
	t.check(w.tide_m == 0.0 or not Climate.is_fixed(), "a fixed climate has no tide")
	# A time skip doesn't snap the sea to the next tide (Kyle, 2026-12-25).
	var surf := Sea.tide_m(9.0)
	var goal := Sea.tide_m(15.0)
	var most := 0.0
	var took := 0
	while absf(surf - goal) > 0.0005 and took < 6000:
		var nxt := Sea.eased(surf, goal, 1.0 / 60.0)
		most = maxf(most, absf(nxt - surf))
		surf = nxt
		took += 1
	t.check(absf(goal - Sea.tide_m(9.0)) > 0.3 and most < 0.002 and took > 300 and took < 2700,
		"after a 6 hour skip the sea moves to the new tide bit by bit (%.2f m in %.1f s, at most %.1f mm a frame)" % [absf(goal - Sea.tide_m(9.0)), took / 60.0, most * 1000.0])
	# The clock's own tide is followed without falling behind, asleep too (10 times as fast).
	surf = Sea.tide_m(9.0)
	var behind := 0.0
	for fi in 6000:
		var fh := 9.0 + fi / 60.0 * 10.0 * 24.0 / GameClock.REAL_SECONDS_PER_DAY
		surf = Sea.eased(surf, Sea.tide_m(fh), 1.0 / 60.0)
		behind = maxf(behind, absf(surf - Sea.tide_m(fh)))
	t.check(behind < 0.001, "the sea keeps up with the clock while everyone sleeps (%.1f mm behind at most)" % (behind * 1000.0))
	Climate.set_fixed(false)
	w.tide_eases = true
	w.tide_at_us = -1
	Sea.refresh(w, 9.0)
	var first := w.tide_m
	Sea.refresh(w, 15.0)
	var after := w.tide_m
	w.tide_eases = false
	Climate.set_fixed(true)
	Sea.refresh(w, 9.0)
	t.check(absf(first - Sea.tide_m(9.0)) < 0.0001 and absf(after - first) < 0.0061,
		"a world opens at its hour's tide, and a skip leaves the surface where it stood (%.3f, then %.3f m)" % [first, after])
	# Every river into the sea is down at the sea's level before the shore
	# (Kyle, 2026-12-23: a sea basin's own rivers ran out into the sea two
	# and three blocks above it, a raised sheet of water held by walls; his
	# world's seed is among these).
	var sea_rivers := 0
	var sea_rivers_ok := 0
	var worst_shore := 0
	for sd3 in [seed, 1, 777, 312926062]:
		var g3 := gen
		var w4: VoxelWorld = null
		if sd3 != seed:
			w4 = VoxelWorld.new()
			w4.generate(sd3, true, [Vector3(500, 0, 500)])
			g3 = w4.gen
		var sb3 := Basins._near_sea(sd3)
		var around: Array[Vector2i] = [sb3]
		for i in 25:
			if i != 12:
				@warning_ignore("integer_division")
				around.append(sb3 + Vector2i(i % 5 - 2, i / 5 - 2))
		for b3 in around:
			if b3 == Vector2i.ZERO:
				continue
			for ch in Basins.layout(g3, b3)["chans"]:
				if not (ch as Dictionary).has("mouth"):
					continue
				sea_rivers += 1
				var pts3: PackedVector2Array = ch["pts"]
				var lev3: PackedInt32Array = ch["lev"]
				var good3 := true
				for i in pts3.size():
					var d3 := Basins.sea_dist_at(pts3[i].x, pts3[i].y, sd3)
					if d3 <= 0.0:
						worst_shore = maxi(worst_shore, lev3[i] - Basins.SEA_LEVEL)
					if i >= Basins._sea_flat_index(pts3, sd3) and lev3[i] != Basins.SEA_LEVEL:
						good3 = false
					if i > 0 and (lev3[i] > lev3[i - 1] or (d3 < 100.0 and lev3[i - 1] - lev3[i] > 1 and not _is_fall(ch, i))):
						good3 = false
				if good3:
					sea_rivers_ok += 1
		if w4 != null:
			w4.free()
	t.check(sea_rivers >= 8 and sea_rivers_ok == sea_rivers and worst_shore == 0,
		"every river into the sea is at the sea's level from before the shore line on, a block down at a time (%d of %d, highest out at sea +%d)" % [sea_rivers_ok, sea_rivers, worst_shore])
	# The tide runs up a river's last reach (Kyle, 2026-12-23: at low water
	# the river stood a step above the sea and ended in a wall).
	t.check(Sea.tide_share(-5.0) == 1.0 and Sea.tide_share(0.0) == 1.0 and Sea.tide_share(Sea.TIDE_REACH) == 0.0
		and Sea.tide_share(3.0) > Sea.tide_share(6.0) and Sea.tide_alpha(0.0) == 192 and Sea.tide_alpha(Sea.TIDE_REACH) == 255,
		"the tide's share is whole at the shore line and fades to none up the river")
	var mouth_pts := PackedVector2Array()
	var s2n := Basins._near_sea(seed)
	for d in Basins.SIDES4:
		var nb2: Vector2i = s2n + d
		if Basins.is_sea(nb2, seed) or nb2 == Vector2i.ZERO or Basins.spills_to(gen, nb2) != s2n:
			continue
		for ch in Basins.layout(gen, nb2)["chans"]:
			if (ch as Dictionary).has("mouth"):
				mouth_pts = ch["pts"]
	t.check(not mouth_pts.is_empty(), "a river runs into the sea near the start")
	if not mouth_pts.is_empty():
		var msi := Basins._shore_index(mouth_pts, seed)
		var at_shore := mouth_pts[msi]
		var w3 := VoxelWorld.new()
		w3.set_span(WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS + 2, WorldGenerator.SPAN_REGIONS + 2)
		w3.generate(seed, true, [Vector3(at_shore.x, 0, at_shore.y)])
		w3.ensure_regions_near([Vector3(at_shore.x, 0, at_shore.y)], 200.0)
		# Along the river from the shore line upstream: its water at the
		# sea's level falls with the sea, less the farther up, with no step.
		w3.tide_m = -1.0
		var tidal_cells := 0
		var worst_step := 0.0
		var prev_shift := -1.0
		var past_reach := 0.0
		var step_at := INF
		for i in range(msi, 0, -1):
			for m in int(mouth_pts[i].distance_to(mouth_pts[i - 1])):
				var q := mouth_pts[i].move_toward(mouth_pts[i - 1], float(m))
				var qd := Basins.sea_dist_at(q.x, q.y, seed)
				var qs := w3.water_surface(floori(q.x), floori(q.y))
				if qs > Basins.SEA_LEVEL:
					step_at = minf(step_at, qd)
				if qs != Basins.SEA_LEVEL or step_at != INF:
					continue
				var sh := Sea.surface_shift(w3, q.x, q.y)
				tidal_cells += 1
				worst_step = maxf(worst_step, absf(sh - prev_shift))
				prev_shift = sh
				if qd >= Sea.TIDE_REACH:
					past_reach = minf(past_reach, sh)
			if step_at != INF:
				break
		t.check(tidal_cells >= 12 and worst_step < 0.3 and past_reach == 0.0 and step_at >= Sea.TIDE_REACH,
			"at low water a river's last reach falls with the sea, fading upstream with no step, to nothing before the river's first step up (%d spots, biggest change %.2f m a metre, first step up %.0f m inland)" % [tidal_cells, worst_step, step_at])
		# The flow map marks it for the water shader the same way.
		var cr := ChunkRenderer.new(w3)
		var up := mouth_pts[maxi(msi - 1, 0)]
		var ucx := floori(up.x) >> 4
		var ucz := floori(up.y) >> 4
		var W := ChunkRenderer.FLOW_WIN
		cr._fj_bytes.resize(W * W * 4)
		cr._fj_tops.resize(W * W)
		cr._fj_wet = PackedInt32Array()
		cr._flow_column(ucx * 16, ucz * 16, 0, 0)
		var lx := floori(up.x) & 15
		var lz := floori(up.y) & 15
		var al: int = cr._fj_bytes[(lx + lz * W) * 4 + 3]
		var upd := Basins.sea_dist_at(floori(up.x) + 0.5, floori(up.y) + 0.5, seed)
		t.check(w3.water_surface(floori(up.x), floori(up.y)) != Basins.SEA_LEVEL or upd < 0.0 or al == Sea.tide_alpha(upd),
			"the flow map carries the tide's share for the river just above the shore line (alpha %d at %.0f m)" % [al, upd])
		# Land not made yet when the map is built: the sea is marked from the
		# seed alone, the same as when its columns are there.
		var mcx := floori(mouth_pts[msi].x) >> 4
		var mcz := floori(mouth_pts[msi].y) >> 4
		cr._flow_column(mcx * 16, mcz * 16, 0, 0)
		var with_cols := PackedByteArray()
		for i in 256:
			with_cols.append(cr._fj_bytes[((i & 15) + (i >> 4) * W) * 4 + 3])
		for i in 256:
			cr._fj_bytes[((i & 15) + (i >> 4) * W) * 4 + 3] = 255
		cr._flow_sea_ahead(mcx * 16, mcz * 16, mcx, mcz)
		var sea_cells := 0
		var differ := 0
		var sand_n := 0
		var sand_plain := 0
		for i in 256:
			var a0: int = with_cols[i]
			var a1: int = cr._fj_bytes[((i & 15) + (i >> 4) * W) * 4 + 3]
			if a0 < 192:
				sea_cells += 1
			# (a river's tidal reach, 192 to 254, is known only once its column is made)
			if (a0 < 192 or a1 < 192) and a0 != a1 and not (a0 >= 192 and a0 < 255):
				differ += 1
			var bd := Basins.sea_dist_at(mcx * 16 + (i & 15) + 0.5, mcz * 16 + (i >> 4) + 0.5, seed)
			if bd >= 0.0 and bd < 2.0:
				sand_n += 1
				if a0 == 255:
					sand_plain += 1
		t.check(sea_cells > 0 and differ == 0,
			"the flow map marks the sea in land not made yet as it does once it is made (%d sea cells, %d differ)" % [sea_cells, differ])
		# A stretch of shore: walk a line of columns out from the river mouth
		# until one holds sand beside the sea.
		for step in 12:
			if sand_n > 0:
				break
			var scx := mcx + (step % 4) - 1
			var scz := mcz + (step / 4) - 1
			if w3.column(Vector2i(scx, scz)) == null:
				continue
			cr._flow_column(scx * 16, scz * 16, 0, 0)
			for i in 256:
				var sd2 := Basins.sea_dist_at(scx * 16 + (i & 15) + 0.5, scz * 16 + (i >> 4) + 0.5, seed)
				if sd2 >= 0.0 and sd2 < 2.0:
					sand_n += 1
					if cr._fj_bytes[((i & 15) + (i >> 4) * W) * 4 + 3] == 255:
						sand_plain += 1
		t.check(sand_n > 0 and sand_plain == 0,
			"the flow map marks the sand beside the sea as it marks the sea, so the tide's drop doesn't fade at the water's edge (%d of %d cells left plain)" % [sand_plain, sand_n])
		cr.free()
		w3.tide_m = 0.0
		w3.free()
	# The sea is murkier than fresh water (Kyle, 2026-12-24).
	# (read from the shader's text: without a graphics card its defaults read as nothing)
	var wsrc: String = FileAccess.get_file_as_string("res://scripts/world/water.gdshader")
	var rx := RegEx.new()
	rx.compile("uniform float (sea_)?depth_falloff = ([0-9.]+)")
	var falls := {}
	for m in rx.search_all(wsrc):
		falls[m.get_string(1)] = m.get_string(2).to_float()
	rx.compile("uniform vec3 sea_alpha = vec3\\(([0-9.]+), ([0-9.]+), ([0-9.]+)\\)")
	var am := rx.search(wsrc)
	var sea_a := Vector3.ZERO   # over a film, over wading depth, over deep water
	if am != null:
		sea_a = Vector3(am.get_string(1).to_float(), am.get_string(2).to_float(), am.get_string(3).to_float())
	t.check(float(falls.get("sea_", 0.0)) > float(falls.get("", 9.0)) and sea_a.x > 0.55 and sea_a.y > sea_a.x and sea_a.z > 0.96 and (wsrc.contains("sea_a, salt)") or wsrc.contains("sea_a, f_salt)")),
		"sea water darkens faster with depth and is more solid than fresh water (falloff %s against %s, alpha %s)" % [falls.get("sea_"), falls.get(""), sea_a])
	# Deeps far out from the shore (Kyle, 2026-12-23).
	var far := Vector2(out_x + 0.5, out_z + 0.5)
	var dirv := (far - shore).normalized()
	var deepest := 0
	var bed_low := 999
	var best := far
	for step in range(0, 60):
		var q := shore + dirv * (150.0 + step * 20.0)
		var qd := Basins.sea_dist_at(q.x, q.y, seed)
		if qd < Basins.sea_dist_at(best.x, best.y, seed):
			best = q
	w.ensure_regions_near([Vector3(best.x, 0, best.y)], 200.0)
	for dz in range(-180, 181, 3):
		for dx in range(-180, 181, 3):
			var qx := floori(best.x) + dx
			var qz := floori(best.y) + dz
			if Basins.sea_dist_at(qx + 0.5, qz + 0.5, seed) < -2.0:
				deepest = maxi(deepest, w.water_surface(qx, qz) - w.gen_height(qx, qz))
				bed_low = mini(bed_low, w.gen_height(qx, qz))
	t.check(deepest >= 60 and deepest <= 74 and bed_low >= 2, "far out the open sea is deep (deepest %d m, lowest bed at %d)" % [deepest, bed_low])
	t.check(Sea.open_at_dist(-100.0, north_z) and not Sea.open_at_dist(-10.0, north_z) and Sea.open_at_dist(-10.0, 512.0) and not Sea.open_at_dist(5.0, 512.0),
		"in the far north only a strip by the shore can freeze")
	w.free()


## `Basins.sea_dist_at` leaving out the islands: the distance to the
## mainland's shore (an island may stand on a sea basin's low point).
static func mainland_dist(x: float, z: float, seed: int) -> float:
	return Basins.sea_dist_at(x, z, seed, false)


## Is the drop into point i of a channel one of its waterfalls ("falls")?
static func _is_fall(ch: Dictionary, i: int) -> bool:
	for f in ch.get("falls", []):
		if absi(int(f[0]) - i) <= 1:
			return true
	return false
