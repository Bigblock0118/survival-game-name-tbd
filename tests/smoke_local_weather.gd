extends RefCounted
## Smoke checks for local weather (Block, question 203): fronts move across
## the map with the prevailing wind, hills get more rain, and the latitude
## changes how wet it is. Run from smoke_test.gd's steps with `t` = the smoke
## test. Turns seasons on and puts the fixed climate back at the end.


## Share of hours with rain or snow, and the mean intensity while it falls,
## over `n` hours from `from_h` at a place.
static func _rain_stats(from_h: float, n: int, where: Dictionary) -> Vector2:
	var wet := 0
	var sum := 0.0
	for i in n:
		var p := Weather.precip(from_h + float(i) + 0.5, where)
		if p > 0.0:
			wet += 1
			sum += p
	return Vector2(float(wet) / float(n), sum / float(maxi(1, wet)))


static func run(t, site: Vector3i) -> void:
	print("-- local weather (question 203)")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = a.world
	Climate.set_fixed(false)
	Climate.set_weather_override("")
	var c := Weather.cfg()
	var dir := Wind._to_dir(float(Wind.cfg()["prevailing_from_deg"]))
	var speed := float(c["front_kmh"]) * 1000.0

	# --- with no place it is the old map-wide weather ----------------------------
	var origin := {"x": 0.0, "z": 0.0, "hill": 0.0, "lat": 0.0}
	var same := true
	for i in 40:
		var h := 30.0 + float(i) * 13.7
		if Weather.at(h) != Weather.at(h, origin):
			same = false
	t.check(same, "weather asked for with no place is the start's, as before (the origin, no hills, latitude 0)")

	# --- fronts move across the map --------------------------------------------------
	# A spot 6 km downwind gets the same systems later, by the distance over
	# the front's speed (no hills, same latitude, so the same wetness).
	var down := {"x": dir.x * 6000.0, "z": dir.y * 6000.0, "hill": 0.0, "lat": 0.0}
	var lag := 6000.0 / speed
	var follows := true
	for i in 30:
		var h := 50.0 + float(i) * 7.3
		var here := Weather.at(h, origin)
		var there := Weather.at(h + lag, down)
		if absf(float(here["wetness"]) - float(there["wetness"])) > 0.0005 or absf(float(here["wind"]) - float(there["wind"])) > 0.0005:
			follows = false
	t.check(follows and lag > 1.0, "a front moves with the prevailing wind: a spot 6 km downwind gets the same weather %.1f game hours later" % lag)
	# Two spots a few km apart don't always have the same weather.
	var east := {"x": 4000.0, "z": 0.0, "hill": 0.0, "lat": 0.0}
	var north := {"x": 0.0, "z": -4000.0, "hill": 0.0, "lat": 0.0}
	var differ_e := 0
	var differ_n := 0
	for i in 2000:
		var h := 30.0 + float(i)
		var p0 := Weather.precip(h, origin) > 0.0
		if p0 != (Weather.precip(h, east) > 0.0):
			differ_e += 1
		if p0 != (Weather.precip(h, north) > 0.0):
			differ_n += 1
	t.check(differ_e > 80 and differ_n > 80, "it can rain in one place and not another 4 km off (%d and %d of 2000 hours differ, east and north)" % [differ_e, differ_n])
	# Showers fall in bands along a front: across it the timing shifts too.
	t.check(not is_equal_approx(Weather.local_hours(100.0, north).y - Weather.local_hours(100.0, north).x, 0.0)
		or not is_equal_approx(Weather.local_hours(100.0, east).y - Weather.local_hours(100.0, east).x, 0.0),
		"showers fall in bands along a front (their timing shifts across it)")

	# --- hills get more rain --------------------------------------------------------
	var hours := 112 * 24 * 2   # two game years
	var flat := _rain_stats(30.0, hours, origin)
	var hill := _rain_stats(30.0, hours, {"x": 0.0, "z": 0.0, "hill": 1.0, "lat": 0.0})
	t.check(hill.x > flat.x + 0.06 and hill.y >= flat.y,
		"hills get rain more often (%d%% of hours, low ground %d%%) and at least as hard" % [roundi(hill.x * 100.0), roundi(flat.x * 100.0)])

	# --- latitude climates ------------------------------------------------------------
	t.check(Weather.lat_wet(-25.0) < Weather.lat_wet(0.0) and Weather.lat_wet(12.0) > Weather.lat_wet(0.0)
		and Weather.lat_wet(25.0) < Weather.lat_wet(12.0) and is_equal_approx(Weather.lat_wet(-100.0), Weather.lat_wet(-25.0)),
		"the warm south is drier, the cool north wetter, the far north drier again (held past the ends)")
	var south := _rain_stats(30.0, hours, {"x": 0.0, "z": 0.0, "hill": 0.0, "lat": -20.0})
	var cool := _rain_stats(30.0, hours, {"x": 0.0, "z": 0.0, "hill": 0.0, "lat": 12.0})
	t.check(south.x < flat.x and cool.x > flat.x,
		"rain by latitude: %d%% of hours in the south, %d%% at the start, %d%% in the cool north" % [roundi(south.x * 100.0), roundi(flat.x * 100.0), roundi(cool.x * 100.0)])
	var pl := Weather.place_lat(10.0)
	t.check(absf(WorldGenerator.latitude_deg(float(pl["z"])) - 10.0) < 0.01 and float(pl["hill"]) == 0.0,
		"a latitude band's weather is taken on its line through the start (lying snow)")

	# --- a real place in the world ------------------------------------------------------
	var pos := Vector3(site) + Vector3(0.5, 1.0, 0.5)
	var here := Weather.place(w, pos)
	t.check(float(here["hill"]) >= 0.0 and float(here["hill"]) <= 1.0 and is_equal_approx(float(here["lat"]), Climate.latitude_at(w, pos))
		and is_equal_approx(float(here["x"]), pos.x),
		"a place reads the generator's hill share (%.2f) and the latitude there" % float(here["hill"]))
	var far := Weather.place(w, Vector3(-60000.0, 40.0, -60000.0))
	t.check(float(far["hill"]) == 0.0, "a place nothing has generated yet counts as low ground")
	var hill_found := false
	for dx in range(-2000, 2001, 64):
		for dz in range(-2000, 2001, 64):
			if hill_found:
				break
			var s := w.soil_at(int(pos.x) + dx, int(pos.z) + dz)
			if s.z > 200:
				var hp := Weather.place(w, Vector3(pos.x + dx, 60.0, pos.z + dz))
				hill_found = float(hp["hill"]) > 0.78 and Weather.wet_shift(hp) > Weather.wet_shift(origin)
	t.check(hill_found, "up in the generated hills a place counts as hill country (wetter)")
	# Wind follows the local weather.
	var h0 := 200.0
	t.check(is_equal_approx(float(Wind.at(h0, here)["strength"]), float(Weather.at(h0, here)["wind"])),
		"the wind's strength is the local weather's")
	var rep := Weather.report(h0, float(here["lat"]), here)
	t.check(rep["precip"] == Weather.at(h0, here)["precip"] and rep.has("name"), "the weather report at a place uses its local weather")

	# --- held weather and the fixed climate are the same everywhere ---------------------
	Climate.set_weather_override("rain")
	t.check(Weather.at(h0, origin) == Weather.at(h0, east) and Weather.at(h0, east) == Weather.at(h0, {"x": 0.0, "z": 0.0, "hill": 1.0, "lat": 20.0}),
		"held weather (F6) is the same everywhere")
	Climate.set_weather_override("")
	Climate.set_fixed(true)
	t.check(float(Weather.at(h0, {"x": 0.0, "z": 0.0, "hill": 1.0, "lat": 12.0})["precip"]) == 0.0
		and Weather.precip(h0, east) == 0.0, "a fixed climate (tests) has no weather anywhere")
