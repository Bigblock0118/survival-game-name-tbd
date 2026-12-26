extends RefCounted
## Smoke checks for seasons and weather (world generation phase 2, question
## 52; Calendar, Climate, Weather). Kept in their own file so parallel
## branches don't collide at the end of smoke_test.gd; run from there with
## `t` = the smoke test. The rest of the smoke test runs in a fixed climate
## (Climate.set_fixed(true)); this file turns seasons and weather on and
## puts the fixed climate back at the end.


## The first game hour from `from_h` (stepping by `step`) where `pred` holds.
static func _find_hour(from_h: float, pred: Callable, step := 1.0, limit := 112.0 * 24.0 * 3.0) -> float:
	var h := from_h
	while h < from_h + limit:
		if pred.call(h):
			return h
		h += step
	return -1.0


static func run(t, site: Vector3i) -> void:
	print("-- seasons and weather (world generation phase 2)")
	var a: GameAuthority = t.authority
	var ents: EntityManager = t.entities
	var w: VoxelWorld = a.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the weather tests")
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_h: float = a.clock.hours
	var was_frozen: bool = a.survival_frozen
	a.survival_frozen = true

	# --- the calendar --------------------------------------------------------------
	Climate.set_fixed(false)
	var day := 24.0
	t.check(Calendar.season_days() == 28.0 and absf(Calendar.month_days() - 28.0 / 3.0) < 0.001,
		"a season is 28 game days of three months (Block, question 52; a month is about 9 days)")
	t.check(Calendar.season(GameClock.START_HOUR) == "spring" and Calendar.month(GameClock.START_HOUR) == 0
		and Calendar.month_name(GameClock.START_HOUR) == "Early spring", "the game starts in early spring")
	var spring_left := (28.0 - Calendar.day_of_year(0.0)) * day
	t.check(Calendar.season(spring_left + 1.0) == "summer" and Calendar.season(spring_left + 28.0 * day + 1.0) == "autumn"
		and Calendar.season(spring_left + 56.0 * day + 1.0) == "winter" and Calendar.season(spring_left + 84.0 * day + 1.0) == "spring",
		"seasons run spring, summer, autumn, winter and round again")
	t.check(Calendar.year(spring_left + 84.0 * day + 1.0) == 2 and Calendar.year(GameClock.START_HOUR) == 1, "a new year starts with spring")
	var mid_summer := spring_left + 14.0 * day + 12.0
	var mid_winter := spring_left + 70.0 * day + 12.0
	t.check(Calendar.day_length_h(mid_summer) > 15.0 and Calendar.day_length_h(mid_winter) < 9.0
		and absf(Calendar.day_length_h(GameClock.START_HOUR) - 12.4) < 0.5,
		"days are long in summer (%.1f h), short in winter (%.1f h), about 12 h at the start" % [Calendar.day_length_h(mid_summer), Calendar.day_length_h(mid_winter)])
	t.check(Calendar.sunrise_h(mid_summer) < Calendar.sunrise_h(mid_winter) and Calendar.daylight(mid_winter - 12.0 + 7.0) == 0.0
		and Calendar.daylight(mid_summer - 12.0 + 7.0) > 0.0, "the sun rises earlier in summer: 07:00 is light in summer, dark in winter")
	t.check(Calendar.day_length_h(mid_summer, 10.0) > Calendar.day_length_h(mid_summer) and Calendar.day_length_h(mid_winter, 10.0) < Calendar.day_length_h(mid_winter),
		"further north (the latitude hook), summer days are longer and winter days shorter")
	t.check(absf(Calendar.season_weighted_hours(0.0, spring_left + 112.0 * day, {"spring": 1.0, "summer": 1.0, "autumn": 1.0, "winter": 0.0})
		- (spring_left + 84.0 * day)) < 0.01, "season-weighted hours skip a whole winter exactly")

	# --- temperature -------------------------------------------------------------
	t.check(Climate.seasonal_mean_c(mid_summer) > Climate.seasonal_mean_c(GameClock.START_HOUR) + 8.0
		and Climate.seasonal_mean_c(mid_winter) < Climate.seasonal_mean_c(GameClock.START_HOUR) - 4.0,
		"summers are warm (%s) and winters cold (%s) around the start's %s" % [Units.temp(Climate.seasonal_mean_c(mid_summer), 0),
			Units.temp(Climate.seasonal_mean_c(mid_winter), 0), Units.temp(Climate.seasonal_mean_c(GameClock.START_HOUR), 0)])
	var first_lo := Climate.seasonal_mean_c(5.5) - 0.5 * Climate.day_range_c(5.5, 0.0)
	var first_hi := Climate.seasonal_mean_c(14.5) + 0.5 * Climate.day_range_c(14.5, 0.0)
	var sv := GameData.survival_cfg("climate")
	t.check(absf(first_lo - float(sv["night_min_c"])) < 1.0 and absf(first_hi - float(sv["day_max_c"])) < 1.0,
		"the first day's clear-sky range (%s to %s) matches early spring from before seasons" % [Units.temp(first_lo), Units.temp(first_hi)])
	t.check(Climate.air_c(mid_winter, 10.0) < Climate.air_c(mid_winter) - 5.0 and Climate.air_c(mid_summer, 10.0) < Climate.air_c(mid_summer), "the latitude hook: further north is colder, most of all in winter")
	var lat_n := Climate.latitude_at(w, Vector3(10, 60, 512.0 - 20000.0))
	var lat_band := Climate.latitude_at(w, Vector3(10, 60, 512.0 - 9000.0))
	t.check(absf(Climate.latitude_at(w, Vector3(10, 60, 512))) < 0.01 and lat_band > 5.0 and lat_band < WorldGenerator.LAT_EDGE_DEG
		and lat_n > 9.0 and lat_n < 11.0
		and absf(Climate.latitude_at(w, Vector3(10, 60, 512.0 - 60000.0)) - 25.0) < 0.01 and Climate.latitude_at(w, Vector3(10, 60, 512.0 + 20000.0)) < -5.0,
		"latitude comes from world generation: 0 at the start, drifting to 6 at the temperate band's edge, about 10 degrees in the middle band, 25 in the far one (%.1f at 9,000 blocks, %.1f at 20,000)" % [lat_band, lat_n])
	t.check(Surroundings.region_name(0.0) == "Temperate lowlands" and Surroundings.region_name(24.0) == "Far north" and Surroundings.region_name(-20.0) == "Warm south",
		"the region name follows the latitude")
	Climate.set_fixed(true)
	var lat_fixed := Climate.latitude_at(w, Vector3(10, 60, 512.0 - 20000.0))
	Climate.set_fixed(false)
	t.check(lat_fixed == 0.0, "a fixed climate (other tests) keeps latitude at 0")
	t.check(absf(Climate.ground_c(GameClock.START_HOUR) - 6.0) < 0.5 and Climate.ground_c(spring_left + 42.0 * day) > Climate.ground_c(mid_summer)
		and Climate.ground_c(mid_summer) > Climate.ground_c(GameClock.START_HOUR),
		"the deep ground is coldest in early spring (%s) and warmest after midsummer: it lags the air" % Units.temp(Climate.ground_c(GameClock.START_HOUR), 0))
	t.check(absf(Cellars.earth_c(mid_summer) - Climate.ground_c(mid_summer)) < 0.001, "cellars keep food at the season's ground temperature")

	# --- weather -------------------------------------------------------------------
	var seed0 := Climate.weather_seed()
	var r1 := Weather.at(123.25)
	Climate.set_seed(seed0 + 1)
	var differs := false
	var other := []
	for i in 40:
		other.append(Weather.at(float(i) * 7.0)["wetness"])
	Climate.set_seed(seed0)
	for i in 40:
		if absf(float(Weather.at(float(i) * 7.0)["wetness"]) - float(other[i])) > 0.01:
			differs = true
	t.check(Weather.at(123.25) == r1 and differs, "weather follows the world seed: the same seed gives the same sky, another seed another")
	var wet := {"spring": 0, "summer": 0, "autumn": 0, "winter": 0}
	var cnt := {"spring": 0, "summer": 0, "autumn": 0, "winter": 0}
	var snow_ok := true
	var any_snow := false
	var lo := 99.0
	var hi := -99.0
	for i in 112 * 24 * 6:
		var h := float(i) + 0.5
		var rp := Weather.report(h)
		var s := Calendar.season(h)
		cnt[s] += 1
		if float(rp["precip"]) > 0.0:
			wet[s] += 1
		if rp["kind"] == "snow":
			any_snow = true
			if float(rp["air_c"]) >= float(Weather.cfg()["snow_below_c"]):
				snow_ok = false
		lo = minf(lo, float(rp["air_c"]))
		hi = maxf(hi, float(rp["air_c"]))
	var shares := PackedStringArray()
	var near := true
	for s in wet:
		var share := float(wet[s]) / float(cnt[s])
		shares.append("%s %d%%" % [s, roundi(share * 100.0)])
		if absf(share - float(Weather.cfg()["wet"][s])) > 0.15:
			near = false
	t.check(near, "it rains or snows about as often as each season's wet share says (%s)" % ", ".join(shares))
	t.check(any_snow and snow_ok, "it snows only below freezing, and it does snow in six years")
	t.check(lo < -3.0 and hi > 24.0, "six years range from cold snaps (%s) to hot days (%s)" % [Units.temp(lo, 0), Units.temp(hi, 0)])
	var wet_h := _find_hour(GameClock.START_HOUR, func(h: float) -> bool: return Weather.precip(h) > 0.6 and Climate.air_c(h) > 2.0)
	var dry_h := _find_hour(GameClock.START_HOUR, func(h: float) -> bool: return float(Weather.at(h)["cloud"]) < 0.1)
	var windy_h := _find_hour(GameClock.START_HOUR, func(h: float) -> bool: return float(Weather.at(h)["wind"]) > 0.6)
	t.check(wet_h > 0.0 and dry_h > 0.0 and windy_h > 0.0, "the weather has rainy, clear and windy spells")
	var wet_name := str(Weather.report(wet_h)["name"]).to_lower()
	t.check((wet_name.contains("rain") or wet_name.contains("thunder")) and not Weather.report(dry_h)["name"].to_lower().contains("rain"),
		"weather words: '%s' when it rains, '%s' when it's clear" % [Weather.report(wet_h)["name"], Weather.report(dry_h)["name"]])
	var r_cloud := Climate.day_range_c(wet_h, 1.0)
	t.check(r_cloud < Climate.day_range_c(wet_h, 0.0), "cloud cover narrows the day's temperature swing")

	# --- rain on the player ------------------------------------------------------
	var v := Survival.new_vitals()
	var wp := Weather.wet_per_hour(Weather.report(wet_h), 0.0)
	Survival.step(v, 0.25, {"air_c": 8.0, "rain_wet_per_hour": wp})
	var after_q := float(v["wet"])
	for i in 40:
		Survival.step(v, 0.25, {"air_c": 8.0, "rain_wet_per_hour": wp})
	t.check(after_q > 0.0 and after_q < 15.0 and float(v["wet"]) <= float(Weather.fx()["rain_wet_cap"]) + 0.01 and float(v["wet"]) > 40.0,
		"rain wets you slowly (%.0f after 15 minutes, %.0f after 10 hours; Kyle)" % [after_q, float(v["wet"])])
	var shed := Weather.wet_per_hour(Weather.report(wet_h), 0.6)
	t.check(shed < wp * 0.5, "clothing that sheds rain slows the soaking")
	var sw := Weather.report(wet_h).duplicate()
	sw["kind"] = "snow"
	t.check(Weather.wet_per_hour(sw, 0.0) < wp, "snow wets you less than rain")
	t.check(Weather.rain_shed([{"item": "fur_cloak", "treated": true}]) > 0.0 and Weather.rain_shed(null) == 0.0, "a fur treatment sheds some rain")

	# Exposure: open sky, or a covering overhead.
	t._clear_inv()
	var p := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(p)
	t.check(Weather.exposed(w, p + Vector3(0, 1, 0)), "out in the open, the rain reaches you")
	var roof := Vector3i(site.x, site.y + 4, site.z)
	w.set_block(roof.x, roof.y, roof.z, VoxelDefs.GRANITE)
	t.check(not Weather.exposed(w, p + Vector3(0, 1, 0)), "under a covering block it doesn't")

	# The player's survival step soaks them only in the open.
	a.clock.hours = wet_h
	a.survival_frozen = false
	a.players[1]["vitals"]["wet"] = 0.0
	a.survived_until = wet_h
	a.clock.hours = wet_h + 0.5
	PlayerSurvival.step_all(a)
	var wet_under := float(a.players[1]["vitals"]["wet"])
	w.set_block(roof.x, roof.y, roof.z, VoxelDefs.AIR)
	a.players[1]["vitals"]["wet"] = 0.0
	a.survived_until = wet_h
	a.clock.hours = wet_h + 0.5
	PlayerSurvival.step_all(a)
	var wet_open := float(a.players[1]["vitals"]["wet"])
	a.survival_frozen = true
	t.check(wet_under == 0.0 and wet_open > 1.0, "half an hour of rain wets a player in the open (%.1f) and not one under cover" % wet_open)

	# Wind chill, a warmth source.
	a.clock.hours = windy_h
	var chill := Weather.wind_chill_for(a, 1)
	t.check(chill < -1.0 and a.warmth_breakdown(1).has("wind"), "wind chills a player in the open (%s)" % Units.temp_diff(chill, 1, true))
	var badges := HudStatus.badges(a.players[1]["vitals"], 5.0, {"wind": chill})
	var has_wind := false
	for b in badges:
		if str(b[0]).begins_with("Wind"):
			has_wind = true
	t.check(has_wind, "the HUD shows a Wind badge when the wind takes heat off")

	# --- rain on fires and lights --------------------------------------------------
	var fire := Fires.make_fire(Vector3(site.x + 3.5, site.y + 1, site.z + 0.5))
	fire["stage"] = "fuel"
	fire["burn_h"] = 6.0
	fire["heat_v"] = float(Fires.cfg()["ref_heat_value"])
	var fid := ents.add(fire, true)
	var covered := Fires.make_fire(Vector3(site.x + 5.5, site.y + 1, site.z + 1.5))
	covered["stage"] = "fuel"
	covered["burn_h"] = 6.0
	covered["heat_v"] = float(Fires.cfg()["ref_heat_value"])
	var cid := ents.add(covered, true)
	w.set_block(site.x + 5, site.y + 3, site.z + 1, VoxelDefs.GRANITE)
	a.clock.hours = wet_h
	for i in 90:
		Fires.step_all(a, 1.0 / 60.0)
	t.check(ents.get_entity(fid)["stage"] == "out", "rain puts out a fire in the open (Block)")
	t.check(ents.get_entity(cid)["stage"] == "fuel", "a fire under cover keeps burning in the rain")
	a.clock.hours = dry_h
	var f2 := Fires.make_fire(Vector3(site.x + 3.5, site.y + 1, site.z + 1.5))
	f2["stage"] = "fuel"
	f2["burn_h"] = 6.0
	f2["heat_v"] = 1.0
	Weather.rain_on_fire(a, f2, 1.0)
	t.check(f2["stage"] == "fuel", "dry weather leaves a fire alone")
	ents.remove(fid)
	ents.remove(cid)
	w.set_block(site.x + 5, site.y + 3, site.z + 1, VoxelDefs.AIR)

	# A lit torch carried out in the rain goes out (Block, question 15).
	a.clock.hours = wet_h
	a.give(1, "bark_torch", 1)
	var addr: String = t._addr_of("bark_torch")
	var st = Inventory.get_slot(a.inventory(1), addr)
	Lights._light_on(a, st)
	Weather.rain_on_lights(a, 1)
	st = Inventory.get_slot(a.inventory(1), addr)
	t.check(not Lights.is_lit(a, st), "rain puts out a torch carried in the open (question 15)")
	t._clear_inv()

	# --- drying --------------------------------------------------------------------
	var pile_pos := Vector3(site.x + 1.5, site.y + 1, site.z + 1.5)
	t.check(Weather.dry_share(w, pile_pos, wet_h, wet_h + 1.0) < 0.2 and Weather.dry_share(w, pile_pos, dry_h, dry_h + 1.0) > 0.99,
		"rain stops a woodpile, rack or cut grass in the open drying; dry weather doesn't")
	w.set_block(site.x + 1, site.y + 3, site.z + 1, VoxelDefs.GRANITE)
	t.check(Weather.dry_share(w, pile_pos, wet_h, wet_h + 1.0) == 1.0, "under cover, it keeps drying in the rain")
	w.set_block(site.x + 1, site.y + 3, site.z + 1, VoxelDefs.AIR)
	t.check(bool(GameData.item("cut_grass").get("rain_delays", false)), "cut grass is marked to dry slower in rain (Block, question 24)")

	# --- plants and crops ------------------------------------------------------------
	var winter_start := spring_left + 56.0 * day
	t.check(Climate.growing_hours(winter_start, winter_start + 28.0 * day) == 0.0 and Climate.growing_hours(0.0, 24.0) > 0.0,
		"nothing grows in winter")
	a.clock.hours = winter_start + 2.0 * day
	t.check(Farming.season_mult(a, "nettle") == 0.0, "crops don't grow in winter")
	a.clock.hours = mid_summer
	t.check(Farming.season_mult(a, "nettle") > 0.9, "crops grow in summer")
	var patch := {"type": "plant", "species": "nettle", "pos": Vector3(site.x + 2.5, site.y + 1, site.z + 0.5), "picked_h": winter_start}
	t.check(PlantGrowth.growth(patch, winter_start + 20.0 * day) == 0.0, "a patch picked in winter doesn't grow back until spring")
	var dand := {"type": "plant", "species": "dandelion", "pos": Vector3(site.x + 2.5, site.y + 1, site.z + 0.5)}
	var m0 := _find_hour(0.0, func(h: float) -> bool: return Calendar.month(h) == 1)
	var m2 := _find_hour(0.0, func(h: float) -> bool: return Calendar.month(h) == 2, 12.0)
	var m6 := _find_hour(0.0, func(h: float) -> bool: return Calendar.month(h) == 6, 12.0)
	t.check(PlantGrowth.stage(dand, m0) == "flowering" and PlantGrowth.stage(dand, m2) == "seeding" and PlantGrowth.stage(dand, m6) == "mature",
		"dandelions flower in early spring, seed after and are plain leaf by summer (question 66: seasons replace the cycle)")
	var nettle := {"type": "plant", "species": "nettle", "pos": Vector3(site.x + 2.5, site.y + 1, site.z + 0.5)}
	t.check(PlantGrowth.stage(nettle, m6) == "flowering" and PlantGrowth.stage(nettle, m0) == "mature", "nettles flower in summer")
	Climate.set_fixed(true)
	var cyc := {}
	for i in 40:
		cyc[PlantGrowth.stage(dand, float(i) * 12.0)] = true
	Climate.set_fixed(false)
	t.check(cyc.has("flowering") and cyc.has("mature"), "a fixed climate (tests) keeps the old flowering cycle")

	# --- shelters even out the inside air (Block, question 89) --------------------
	var hot_h := _find_hour(spring_left + 10.0 * day, func(h: float) -> bool: return Climate.air_c(h) > 24.0 and fposmod(h, 24.0) > 13.0, 1.0)
	t.check(hot_h > 0.0, "summer has hot afternoons")
	if hot_h > 0.0:
		a.clock.hours = hot_h
		t.check(Shelters.even_c(a, 1, 0.8) < -1.0 and Shelters.bonus_share(a, 1) < 0.01,
			"on a hot afternoon a shelter is cooler than outside (%s) and adds no warmth" % Units.temp_diff(Shelters.even_c(a, 1, 0.8), 1, true))
	var cold_night := _find_hour(winter_start, func(h: float) -> bool: return fposmod(h, 24.0) > 4.0 and fposmod(h, 24.0) < 6.0, 1.0)
	a.clock.hours = cold_night
	t.check(Shelters.even_c(a, 1, 0.8) > 0.5 and Shelters.bonus_share(a, 1) > 0.99, "on a cold night it is warmer inside, and keeps its full bonus")

	# --- the Surroundings panel ----------------------------------------------------
	a.clock.hours = mid_summer
	var rep := Surroundings.report(a, 1)
	var txt := Surroundings.text(rep)
	t.check(str(rep["season"]).ends_with("summer") and txt.contains("Weather: ") and txt.contains("Sunrise") and not txt.contains("come later"),
		"the Surroundings panel shows the season, weather, date and sunrise")

	# --- the sky follows the seasons (WorldLighting's hooks, set by main) -------
	var decl_s := 23.44 * Calendar.light_phase(Climate.season_hours(mid_summer))
	var decl_w := 23.44 * Calendar.light_phase(Climate.season_hours(mid_winter))
	var noon_s := SkyLight.elevation_deg(SkyLight.state(12.5, 1.0, 0.0, decl_s)["sun_dir"])
	var noon_w := SkyLight.elevation_deg(SkyLight.state(12.5, 1.0, 0.0, decl_w)["sun_dir"])
	t.check(decl_s > 20.0 and decl_w < -20.0 and noon_s > noon_w + 30.0,
		"the noon sun stands high in summer and low in winter (declination from the calendar)")

	# Back to the fixed climate for the rest of the smoke test.
	Climate.set_fixed(true)
	a.clock.hours = saved_h
	a.survived_until = saved_h
	a.survival_frozen = was_frozen
	a.players[1]["vitals"]["wet"] = 0.0
	t._stand(saved_pos)
