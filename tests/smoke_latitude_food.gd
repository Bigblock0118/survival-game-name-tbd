extends RefCounted
## Smoke checks for latitude in food keeping and the sky (seasons and
## weather follow-up, asked for by Block 2026-12-18): spoilage, storage,
## cellars, drying racks, carcasses and the sun's path use the latitude
## where they are (Climate.latitude_at) instead of the start band's. Kept in
## its own file; run from smoke_test.gd with `t` = the smoke test. Turns
## seasons on and puts the fixed climate back at the end.


static func run(t) -> void:
	print("-- latitude: food keeping and the sky")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = a.world
	Climate.set_fixed(false)
	var day := 24.0
	var spring_left := (28.0 - Calendar.day_of_year(0.0)) * day
	var mid_summer := spring_left + 14.0 * day + 12.0
	var mid_winter := spring_left + 70.0 * day + 12.0
	# The same x, three latitudes: the start band, 4 km north, 2 km south.
	var start := Vector3(40.5, 200.0, 512.0)
	var north := Vector3(40.5, 200.0, 512.0 - 4000.0)
	var south := Vector3(40.5, 200.0, 512.0 + 2000.0)
	var lat_n := Climate.latitude_at(w, north)
	var lat_s := Climate.latitude_at(w, south)
	t.check(absf(Climate.latitude_at(w, start)) < 0.01 and lat_n > 15.0 and lat_s < -5.0,
		"test places: the start band, %.0f degrees north and %.0f degrees south" % [lat_n, -lat_s])

	# --- food left waiting (on a fire, in a pot or vessel) --------------------------
	var fresh := func(pos: Vector3) -> float:
		var en := [{"item": "meat_raw", "done_h": 0.0}]
		Spoilage.step_entries(a, en, pos, 24.0, mid_summer + 12.0)
		return float(en[0].get("spoil", 0.0))
	var f0: float = fresh.call(start)
	var fn: float = fresh.call(north)
	var fs: float = fresh.call(south)
	t.check(fn < f0 and f0 < fs, "a summer day's meat spoils slower in the cool north, faster in the warm south (%.2f / %.2f / %.2f)" % [fn, f0, fs])

	# --- placed storage, and the cellar's ground --------------------------------------
	var in_store := func(pos: Vector3) -> float:
		var meat := Quality.make_stack("meat_raw")
		var e := {"type": "storage", "pos": pos, "item": {"item": "grass_basket", "contents": [meat, null, null, null, null, null]}}
		Storage.step(a, e, 24.0, mid_summer + 12.0)
		return float(meat.get("spoil", 0.0))
	var s0: float = in_store.call(start)
	var sn: float = in_store.call(north)
	t.check(sn < s0 * 0.8, "food in a basket set down far north keeps longer than at the start (%.2f against %.2f)" % [sn, s0])
	t.check(Cellars.earth_c(mid_summer, lat_n) < Cellars.earth_c(mid_summer) - 5.0
		and Cellars.earth_c(mid_summer, lat_s) > Cellars.earth_c(mid_summer),
		"a cellar's deep ground is colder north (%s) and warmer south (%s) than at the start (%s)" % [
			Units.temp(Cellars.earth_c(mid_summer, lat_n), 0), Units.temp(Cellars.earth_c(mid_summer, lat_s), 0), Units.temp(Cellars.earth_c(mid_summer), 0)])

	# --- the sun on racks and food in the open -------------------------------------------
	# A winter hour that is light at the start but still dark 20 degrees north.
	var dark_n := -1.0
	var h := mid_winter - 12.0
	while h < mid_winter + 12.0:
		if Calendar.is_day(h, 0.0) and not Calendar.is_day(h, 20.0):
			dark_n = h
			break
		h += 0.25
	t.check(dark_n > 0.0 and not Spoilage.daylight(dark_n, Spoilage.sky_place(north, 20.0)),
		"in winter the sun is up later far north, so a rack there gets no sun yet when it already shines at the start")
	t.check(Calendar.day_length_h(mid_summer, lat_n) > Calendar.day_length_h(mid_summer) + 1.5,
		"Surroundings' sunrise and sunset follow the latitude (longer summer days north)")

	# --- the sky's latitude matches the calendar's days -----------------------------------
	var sl0 := Calendar.sky_latitude_deg(0.0)
	var sln := Calendar.sky_latitude_deg(lat_n)
	t.check(sl0 > 45.0 and sl0 < 56.0 and sln > sl0 + 5.0 and sln < 70.0 and Calendar.sky_latitude_deg(-25.0) > 10.0,
		"the sky's latitude moves north with the player (%.0f at the start, %.0f at %.0f degrees north)" % [sl0, sln, lat_n])
	var worst := 0.0
	for lat in [0.0, lat_n, lat_s]:
		var sky_lat := Calendar.sky_latitude_deg(lat)
		var decl := Calendar.SUN_DECL_MAX_DEG * Calendar.light_phase(Climate.season_hours(mid_summer))
		var rise := fposmod(Calendar.sunrise_h(mid_summer, lat), 24.0)
		worst = maxf(worst, absf(SkyLight.elevation_deg(SkyLight.sun_dir(rise, decl, sky_lat))))
	t.check(worst < 2.0, "the sun seen in the sky rises when the calendar says it does, at every latitude (worst %.1f degrees off)" % worst)
	var noon_s := SkyLight.elevation_deg(SkyLight.state(12.5, 1.0, 0.0, 0.0, sl0)["sun_dir"])
	var noon_n := SkyLight.elevation_deg(SkyLight.state(12.5, 1.0, 0.0, 0.0, sln)["sun_dir"])
	t.check(noon_n < noon_s - 5.0, "the noon sun stands lower far north")

	Climate.set_fixed(true)
