extends RefCounted
## Smoke checks for colder air up high and the snow on the mountain tops
## (Block, question 3225: colder for everything): Climate.cool_c, the snow
## and ice series by height level (Snow.levels), lying snow, a climber's air,
## the weather turning to snow up high, ice by height and the shaders' snow
## levels (SnowView). Own file so parallel branches don't collide in
## smoke_test.gd. Turns seasons on and puts the fixed climate back at the end.


static func run(t) -> void:
	print("-- mountain snow: colder up high, snow on the tops")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = a.world
	var tc := Climate.cfg("temperature")
	var from := float(tc["cool_from_m"])
	var per := float(tc["c_per_m_up"])
	var top := float(tc["cool_max_c"])
	t.check(Climate.cool_c(400.0) == 0.0, "a fixed climate (tests) has no cooling with height")
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_h: float = a.clock.hours
	a.survival_frozen = true
	Climate.set_fixed(false)
	Snow.reset()

	# --- cooling with height ------------------------------------------------------
	t.check(Climate.cool_c(from - 20.0) == 0.0 and Climate.cool_c(from) == 0.0, "no cooling in the lowland")
	var peak := Climate.cool_c(210.0 + Basins.LIFT)
	t.check(peak > 10.5 and peak < 13.5, "about 12 degrees colder at a 210 m peak (%.1f)" % peak)
	t.check(absf(Climate.cool_c(from + 40.0) - 40.0 * per) < 0.001 and Climate.cool_c(1000.0) == top,
		"cooling grows with height and stops at its cap")
	var day := 24.0
	var spring_left := (28.0 - Calendar.day_of_year(0.0)) * day
	var mid_summer := spring_left + 14.0 * day + 12.0
	var h0 := mid_summer + 3.0
	t.check(absf(Climate.air_c(h0, 0.0, 12.0) - (Climate.air_c(h0, 0.0) - 12.0)) < 0.001
			and absf(Climate.day_mean_c(h0, 0.0, 12.0) - (Climate.day_mean_c(h0, 0.0) - 12.0)) < 0.001
			and absf(Climate.ground_c(h0, 0.0, 12.0) - (Climate.ground_c(h0, 0.0) - 12.0)) < 0.001,
		"the air, the day's mean and the deep ground are all colder up high")

	# --- snow by height level -------------------------------------------------------
	var lat := 0.0
	var year_h := Calendar.year_days() * day
	var start := mid_summer + 1.0
	var low_days := 0
	var high_days := 0
	var mid_days := 0
	var n := 0
	var h := start
	while h < start + year_h:
		var lv := Snow.levels(h, lat, "snow")
		var show := float(Snow.cfg()["show_cm"])
		if Snow.depth_cm(h, lat, 0.0) >= show:
			low_days += 1
		if Snow.depth_cm(h, lat, peak) >= show:
			high_days += 1
		if Snow.depth_cm(h, lat, 6.0) >= show:
			mid_days += 1
		if n % 20 == 0:
			var ok := true
			for k in Snow.LEVELS:
				ok = ok and is_equal_approx(lv[k], Snow.depth_cm(h, lat, Snow.LEVEL_C * k))
			t.check(ok, "the snow handed to the shaders matches each height level (%s)" % Calendar.date_text(h))
		n += 1
		h += day
	print("   snow-covered days in a year at the start's latitude: lowland %d, %d m %d, peak %d (of %d)"
		% [low_days, roundi(from + 6.0 / per), mid_days, high_days, n])
	t.check(high_days > mid_days and mid_days >= low_days, "the higher, the longer the snow lies (%d, %d, %d days)" % [low_days, mid_days, high_days])
	t.check(high_days * 2 > n, "snow lies on the peaks most of the year (%d of %d days)" % [high_days, n])
	t.check(high_days >= low_days + 28, "the peaks keep snow at least a season longer than the lowland")
	var a2 := Snow.depth_cm(start + 200.0 * day, lat, 3.0)
	var lo2 := Snow.depth_cm(start + 200.0 * day, lat, 2.0)
	var hi2 := Snow.depth_cm(start + 200.0 * day, lat, 4.0)
	t.check(a2 >= minf(lo2, hi2) - 0.001 and a2 <= maxf(lo2, hi2) + 0.001, "between two levels the depth is blended")

	# --- a spot up high -----------------------------------------------------------
	var snowy := -1.0
	h = start
	while h < start + year_h:
		if Snow.depth_cm(h, lat, peak) >= 5.0 and Snow.depth_cm(h, lat, 0.0) < 0.5:
			snowy = h
			break
		h += 6.0
	t.check(snowy > 0.0, "there are days with snow on the tops and none in the valleys (%s)" % Calendar.date_text(maxf(snowy, 0.0)))
	if snowy > 0.0:
		var x := 300.0
		var z := 250.0
		var gh := float(w.gen_height(floori(x), floori(z)))
		var low := Snow.lying_cm(w, Vector3(x, gh + 1.0, z), snowy)
		var high := Snow.lying_cm(w, Vector3(x, 210.0 + Basins.LIFT, z), snowy)
		t.check(high >= 5.0 and low < 0.5, "snow lies at 210 m but not on the valley floor (%.1f vs %.1f cm)" % [high, low])

	# --- a climber feels it ---------------------------------------------------------
	a.clock.hours = h0
	a.players[1]["pos"] = Vector3(300.0, 40.0 + Basins.LIFT, 250.0)
	var air_low := a.air_c(1)
	a.players[1]["pos"] = Vector3(300.0, 210.0 + Basins.LIFT, 250.0)
	var air_high := a.air_c(1)
	t.check(absf((air_low - air_high) - (Climate.cool_c(210.0 + Basins.LIFT) - Climate.cool_c(40.0 + Basins.LIFT))) < 0.01,
		"a climber at 210 m feels the colder air (%s against %s)" % [Units.temp(air_high, 1), Units.temp(air_low, 1)])
	var where_low := Weather.place(w, Vector3(300.0, 40.0 + Basins.LIFT, 250.0))
	var where_high := Weather.place(w, Vector3(300.0, 210.0 + Basins.LIFT, 250.0))
	t.check(float(where_high["cool"]) > 10.0 and float(where_low["cool"]) == 0.0, "the weather's place carries the cooling")
	# Rain in the valley falls as snow on the tops.
	var below := float(Weather.cfg()["snow_below_c"])
	var turned := false
	h = start
	while h < start + year_h and not turned:
		var r_low := Weather.report(h, 0.0, where_low)
		if str(r_low["kind"]) == "rain" and float(r_low["air_c"]) < below + Climate.cool_c(210.0 + Basins.LIFT) - 1.0:
			var r_high := Weather.report(h, 0.0, where_high)
			turned = str(r_high["kind"]) == "snow"
		h += 1.0
	t.check(turned, "rain in the valley falls as snow up high")

	# --- ice by height ------------------------------------------------------------
	var iced := -1.0
	h = start
	while h < start + year_h:
		if Ice.still_cm(h, lat, peak) > 2.0 * maxf(Ice.still_cm(h, lat, 0.0), 0.5):
			iced = h
			break
		h += 12.0
	t.check(iced > 0.0, "ponds up high freeze thicker than in the valleys (%s)" % Calendar.date_text(maxf(iced, 0.0)))
	if iced > 0.0:
		var px := 300
		var pz := 250
		t.check(Ice.thick_cm(null, px, pz, iced, 210.0 + Basins.LIFT) > Ice.thick_cm(null, px, pz, iced, 30.0 + Basins.LIFT),
			"a column's ice follows the water's height")

	# --- the shaders get the levels --------------------------------------------------
	var bm := ShaderMaterial.new()
	bm.shader = load("res://scripts/world/blocks.gdshader")
	var wm := ShaderMaterial.new()
	wm.shader = load("res://scripts/world/water.gdshader")
	var sv := SnowView.new(w, bm, wm)
	var at := snowy if snowy > 0.0 else start
	sv.update(at, Vector3(300.0, 40.0 + Basins.LIFT, 250.0))
	var got = bm.get_shader_parameter("snow_levels")
	var want := Snow.levels(at, Climate.latitude_at(w, Vector3(300.0, 40.0 + Basins.LIFT, 250.0)), "snow")
	t.check(got is PackedFloat32Array and str(got) == str(want) and float(bm.get_shader_parameter("snow_any")) == sv.snow_any,
		"the block shader gets the snow at every height level")
	t.check(float(bm.get_shader_parameter("cool_per_m")) == per and float(wm.get_shader_parameter("cool_from_m")) == from,
		"and the cooling with height, to find a face's level")
	var most_ice := 0.0
	for key in ["ice_levels", "deep_ice_levels"]:
		for v in wm.get_shader_parameter(key):
			most_ice = maxf(most_ice, v)
	t.check(float(wm.get_shader_parameter("ice_any")) == most_ice,
		"the water shader is told the most ice at any height, so it can skip the sums with none")
	sv.free()

	a.players[1]["pos"] = saved_pos
	a.clock.hours = saved_h
	a.survival_frozen = false
	Snow.reset()
	Climate.set_fixed(true)
