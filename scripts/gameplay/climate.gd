class_name Climate
extends RefCounted
## Air and ground temperature through the seasons (world generation phase 2;
## first draft). Numbers in data/climate.json "temperature" and "ground";
## the hours of the coldest and warmest point of the day stay in
## data/survival.json "climate". Survival.air_c forwards here, so survival
## warmth, spoilage, racks and storage all follow the season and the weather.
##
## Stateless: worked out from the game time, the world seed (weather) and the
## latitude, so nothing is saved and co-op clients agree with the host.
##
## Latitude hook: `latitude_at(world, pos)` gives degrees north of the start
## band, from world generation; temperature, the year's swing and day length
## scale with it.
##
## Height hook (Block, question 3225: colder for everything): `cool_at(world,
## pos)` gives how many degrees colder the air is at that height, and the
## temperature functions take it as `cool`, so the snow on the mountain tops,
## a climber's warmth, food keeping and frost all follow it.
##
## Fixed climate: tests can pin the calendar to the first day of the game
## with no weather (`set_fixed(true)`): the early-spring day from before
## seasons (data/survival.json "climate", night_min_c to day_max_c), the way
## `wildlife = false` keeps animals out of unrelated tests.

const META := "survival_climate_state"


static func cfg(section: String) -> Dictionary:
	return GameData.climate(section)


static func _state() -> Dictionary:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {"seed": 1, "fixed": false, "lat": NAN})
	return Engine.get_meta(META)


## The weather's seed: the world seed (set by VoxelWorld.generate).
static func set_seed(s: int) -> void:
	_state()["seed"] = s


static func weather_seed() -> int:
	return int(_state()["seed"])


## Pin the climate to the game's first day of the year, with no weather.
static func set_fixed(on: bool) -> void:
	_state()["fixed"] = on


static func is_fixed() -> bool:
	return bool(_state()["fixed"])


## Debug (F6, asked for by Block): hold the weather at a preset from
## data/climate.json "debug_weather" ("" goes back to the natural weather).
## Set on the host by GameAuthority.debug_set_weather and copied to co-op
## clients through NetSync's shared state; never saved. A fixed climate
## (tests) ignores it.
static func set_weather_override(kind: String) -> void:
	if kind != "" and not (cfg("debug_weather")["presets"] as Dictionary).has(kind):
		kind = ""
	_state()["override"] = kind


static func weather_override() -> String:
	return str(_state().get("override", ""))


## The time the calendar reads: in a fixed climate, the time of day on the
## game's first day, so the season never moves.
static func season_hours(hours: float) -> float:
	return fposmod(hours, 24.0) if is_fixed() else hours


## Degrees north of the start band at a position (positive is colder): from
## world generation (`WorldGenerator.latitude_deg`: 0 for 10,000 blocks each
## way from the middle of the first map, then a middle and a far band; Block,
## questions 91000 and 91005). A fixed climate (tests) keeps it at 0.
static func latitude_at(_world: VoxelWorld, pos: Vector3) -> float:
	var s := _state()
	if s["fixed"]:
		return 0.0
	var held: float = s["lat"]
	return WorldGenerator.latitude_deg(pos.z) if is_nan(held) else held


## Tests: read every place as lying at `lat` degrees north, whatever its z
## (NAN: each place's own latitude again). The test world is its first map
## only, all of it in the temperate band (latitude 0), so a test of a hard
## northern winter on real water or ground holds the latitude instead.
static func hold_latitude(lat: float) -> void:
	_state()["lat"] = lat


## Degrees colder at height `y` (m) than in the lowland: c_per_m_up for each
## metre above cool_from_m, up to cool_max_c (data/climate.json
## "temperature"; Block, question 3225). 0 in a fixed climate (tests).
static func cool_c(y: float) -> float:
	if is_fixed():
		return 0.0
	var t := cfg("temperature")
	return clampf((y - float(t["cool_from_m"])) * float(t["c_per_m_up"]), 0.0, float(t["cool_max_c"]))


## Degrees colder at a position for its height (`cool_c` of its y).
static func cool_at(_world: VoxelWorld, pos: Vector3) -> float:
	return cool_c(pos.y)


## The day's mean air temperature (no weather) at a game time.
static func seasonal_mean_c(hours: float, lat := 0.0, cool := 0.0) -> float:
	var t := cfg("temperature")
	var h := season_hours(hours)
	var yd := Calendar.year_days()
	var amp := float(t["amplitude_c"]) + float(t["amp_per_lat_deg"]) * lat
	var d := Calendar.day_of_year(h)
	var mean := float(t["mean_c"]) - float(t["c_per_lat_deg"]) * lat - cool
	return mean + amp * sin(TAU * (d - (float(t["warmest_day"]) - yd * 0.25)) / yd)


## Coldest-hour to warmest-hour swing on this day, with this much cloud.
static func day_range_c(hours: float, cloud: float, lat := 0.0) -> float:
	var t := cfg("temperature")
	var h := season_hours(hours)
	var r := float(t["range_c"]) + float(t["range_season_c"]) * Calendar.light_phase(h)
	return maxf(0.5, r * (1.0 - float(t["cloud_range_cut"]) * clampf(cloud, 0.0, 1.0)))


## 0 at the day's coldest hour, 1 at its warmest: a half-cosine up from the
## coldest hour and another back down (the shape from before seasons).
static func day_curve(hours: float) -> float:
	var c := GameData.survival_cfg("climate")
	var cold := float(c["coldest_hour"])
	var warm := float(c["warmest_hour"])
	var rise := fposmod(warm - cold, 24.0)
	var since_cold := fposmod(fmod(hours, 24.0) - cold, 24.0)
	if since_cold <= rise:
		return (1.0 - cos(PI * since_cold / rise)) * 0.5
	return (1.0 + cos(PI * (since_cold - rise) / (24.0 - rise))) * 0.5


## Air temperature (degrees C) at a game time and latitude, weather included;
## `cool`: degrees colder for the height (`cool_at`).
static func air_c(hours: float, lat := 0.0, cool := 0.0) -> float:
	if is_fixed():
		var f := GameData.survival_cfg("climate")
		return lerpf(float(f["night_min_c"]), float(f["day_max_c"]), day_curve(hours)) - float(cfg("temperature")["c_per_lat_deg"]) * lat - cool
	var w := Weather.at(hours)
	var mean := seasonal_mean_c(hours, lat, cool) + float(w["anomaly_c"])
	var r := day_range_c(hours, float(w["cloud"]), lat)
	return mean + (day_curve(hours) - 0.5) * r


## The day's mean air temperature, weather included (shelters even out
## toward it).
static func day_mean_c(hours: float, lat := 0.0, cool := 0.0) -> float:
	if is_fixed():
		var f := GameData.survival_cfg("climate")
		return (float(f["night_min_c"]) + float(f["day_max_c"])) * 0.5 - float(cfg("temperature")["c_per_lat_deg"]) * lat - cool
	return seasonal_mean_c(hours, lat, cool) + float(Weather.at(hours)["anomaly_c"])


## The deep ground's temperature (cellars): the year's mean air temperature,
## a smaller swing, lagging behind the air; colder up high like the air.
static func ground_c(hours: float, lat := 0.0, cool := 0.0) -> float:
	var g := cfg("ground")
	var t := cfg("temperature")
	var yd := Calendar.year_days()
	var d := Calendar.day_of_year(season_hours(hours))
	var peak := float(t["warmest_day"]) + float(g["lag_days"])
	return float(g["mean_c"]) - float(t["c_per_lat_deg"]) * lat - cool + float(g["amplitude_c"]) * sin(TAU * (d - (peak - yd * 0.25)) / yd)


## How fast wild plants and crops grow in this season (0 in winter).
static func growth_mult(hours: float) -> float:
	if is_fixed():
		return 1.0
	return float((cfg("plants")["growth"] as Dictionary).get(Calendar.season(hours), 1.0))


## Growing hours between two game times (plant growth by season).
static func growing_hours(from_h: float, to_h: float) -> float:
	if is_fixed():
		return to_h - from_h
	return Calendar.season_weighted_hours(from_h, to_h, cfg("plants")["growth"])
