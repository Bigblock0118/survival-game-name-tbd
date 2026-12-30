class_name BeeForecast
extends RefCounted
## Bee nests that foretell the winter's snow (asked for by Kyle, 2026-12-23;
## his answers to questions 3010 to 3014, all option a).
##
## Weather lore, not a proven effect, made a deliberate rule so a careful
## player can read the coming winter from the bees:
## - The bees move when a colony swarms in late spring (3010): from
##   `swarm_day` of a year to the same day of the next is one "bee year",
##   and in each the colonies sit in a fresh pick of the hollow oaks. The
##   hollows stay where they are (Bees.has_hive); which hollows hold bees
##   changes each bee year (Bees.bees_in).
## - Each hollow's entrance has its own height, `h_min` to `h_max` up the
##   trunk (3011: always within reach, so Block's answer to 1040 stands).
##   Swarms favour hollows near the height that matches the winter ahead:
##   high for a deep winter, low for a light one.
## - The sign is usually right (3012): a hollow's chance of holding bees
##   falls off with how far its height is from that mark (`sigma_m`), so one
##   nest can mislead but several agree.
## - Kept hives show it too (3013): from `seal_from_day` until spring a
##   kept colony walls its entrance narrower with propolis before a deep
##   winter (`seal`), shown on the hive and in its inspect text, until spring.
## - The game never names the forecast (3014): the field guide's bee page
##   tells the lore and the player judges the height.
##
## The winter ahead is known because the weather is noise from the world
## seed (Weather.at): the snow that falls from `from_day` to the end of a
## year at a latitude band is summed at `step_h`, and ranked against the
## `years` either side to give 0 (light) to 1 (deep). Sums are kept in
## Engine metadata (the shared-table rule); one costs a few hundred weather
## samples (about 4 ms), worked out a little each frame ahead of the
## player (warm_some), or at once if a nest elsewhere is asked about first.
## Stateless and from the seed alone, so co-op clients agree with the host.
## Numbers in data/items.json, honeycomb "bee_nest" "forecast".

const META := "survival_bee_forecast"
const HEIGHT_SALT := 9301
const OCCUPY_SALT := 9302
const SEAL_SALT := 9303


static func cfg() -> Dictionary:
	return BeeNests.cfg().get("forecast", {})


static func _state() -> Dictionary:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {"seed": "", "sums": {}})
	var s: Dictionary = Engine.get_meta(META)
	var key := "%d:%s" % [Climate.weather_seed(), Climate.weather_override()]
	if str(s["seed"]) != key:
		s["seed"] = key
		s["sums"] = {}
	return s


## Forget the sums (tests that change the climate numbers).
static func reset() -> void:
	if Engine.has_meta(META):
		Engine.remove_meta(META)


## The day of the year the late-spring swarms fly.
static func swarm_day() -> float:
	return Calendar.year_day(float(cfg().get("swarm_day", 22.0)))


## Game hours of day `day` (0 = the first day of spring) of year `y`.
static func hours_of(y: int, day: float) -> float:
	return (float(y - 1) * Calendar.year_days() + day - float(Calendar.cfg()["start_day"])) * 24.0


## The bee year at a game time: the year whose late-spring swarm has been
## most recently (before the first swarm of the game, the year before).
static func bee_year(hours: float) -> int:
	var y := Calendar.year(hours)
	if Calendar.day_of_year(hours) < swarm_day():
		y -= 1
	return y


## How much snow falls in the late autumn and winter of year y at latitude
## band lat_b (a sum of precipitation in hours below the snow line). Worked
## out at once when it isn't known yet (warm_some works them out ahead).
static func snow_sum(y: int, lat_b: int) -> float:
	var sums: Dictionary = _state()["sums"]
	var key := Vector2i(y, lat_b)
	if not sums.has(key):
		var job := _job(key)
		_work(job, -1)
		sums[key] = float(job["total"])
	return float(sums[key])


static func _job(key: Vector2i) -> Dictionary:
	return {"key": key, "t": hours_of(key.x, Calendar.year_day(float(cfg().get("from_day", 70.0)))), "end": hours_of(key.x, Calendar.year_days()),
		"where": Weather.place_lat(float(key.y)), "total": 0.0}


## Sum a job's samples until it ends, or until `until_us` (Time.get_ticks_usec;
## below 0: no limit). True once it has ended.
static func _work(job: Dictionary, until_us: int) -> bool:
	var step := float(cfg().get("step_h", 12.0))
	var below := float(Weather.cfg()["snow_below_c"])
	var lat := float((job["key"] as Vector2i).y)
	var where: Dictionary = job["where"]
	var t := float(job["t"])
	var end := float(job["end"])
	var total := float(job["total"])
	while t < end:
		var w := Weather.at(t, where)
		var p := float(w["precip"])
		if p > 0.0:
			# The air as Climate.air_c has it, from this band's own weather.
			var air := Climate.seasonal_mean_c(t, lat) + float(w["anomaly_c"]) + (Climate.day_curve(t) - 0.5) * Climate.day_range_c(t, float(w["cloud"]), lat)
			if air < below:
				total += p * step
		t += step
		if until_us >= 0 and Time.get_ticks_usec() >= until_us:
			break
	job["t"] = t
	job["total"] = total
	return t >= end


## Work out, a little at a time, the sums a nest near latitude `lat` will
## ask for this bee year and the next (the band and those either side), so
## reading a nest never costs a frame. Takes up to budget_us; called each
## frame by BeeNestViews with the shared frame budget.
static func warm_some(hours: float, lat: float, budget_us: int) -> void:
	if Climate.is_fixed():
		return
	var st := _state()
	var sums: Dictionary = st["sums"]
	var until := Time.get_ticks_usec() + budget_us
	var job: Dictionary = st.get("job", {})
	if not job.is_empty() and sums.has(job["key"]):
		job = {}
	if job.is_empty():
		var y := bee_year(hours)
		var n := int(cfg().get("years", 3))
		var b := roundi(lat)
		for lb in [b, b - 1, b + 1]:
			for k in range(y - n, y + n + 2):
				if not sums.has(Vector2i(k, lb)):
					job = _job(Vector2i(k, lb))
					break
			if not job.is_empty():
				break
		if job.is_empty():
			return
	st["job"] = job
	if _work(job, until):
		sums[job["key"]] = float(job["total"])
		st["job"] = {}


## Are all the sums this bee year's nests near latitude `lat` need known
## (its band and those either side)?
static func warm(hours: float, lat: float) -> bool:
	if Climate.is_fixed():
		return true
	var sums: Dictionary = _state()["sums"]
	var y := bee_year(hours)
	var n := int(cfg().get("years", 3))
	var b := roundi(lat)
	for lb in [b - 1, b, b + 1]:
		for k in range(y - n, y + n + 1):
			if not sums.has(Vector2i(k, lb)):
				return false
	return true


## 0 (light) to 1 (deep): the winter of year y at latitude lat ranked
## against the `years` winters either side of it. 0.5 under a fixed climate.
static func depth(y: int, lat: float) -> float:
	if Climate.is_fixed():
		return 0.5
	var lat_b := roundi(lat)
	var n := int(cfg().get("years", 3))
	var mine := snow_sum(y, lat_b)
	var below := 0.0
	for k in range(y - n, y + n + 1):
		if k == y:
			continue
		var other := snow_sum(k, lat_b)
		if other < mine:
			below += 1.0
		elif is_equal_approx(other, mine):
			below += 0.5
	return below / float(2 * n)


## The entrance height that matches the winter ahead.
static func mark_m(y: int, lat: float) -> float:
	var c := cfg()
	return lerpf(float(c.get("h_min", 0.8)), float(c.get("h_max", 2.0)), depth(y, lat))


## A hollow's own entrance height up the trunk, stable per entity id.
static func hollow_height(e: Dictionary) -> float:
	var c := cfg()
	var k := WorldGenerator.hash3(int(e.get("id", 0)), HEIGHT_SALT, 0, 0)
	return lerpf(float(c.get("h_min", 0.8)), float(c.get("h_max", 2.0)), k)


## The chance that this bee year's swarms pick a hollow at height h.
static func occupy_chance(h: float, y: int, lat: float) -> float:
	var c := cfg()
	var d := (h - mark_m(y, lat)) / maxf(0.01, float(c.get("sigma_m", 0.3)))
	return float(c.get("occupy_max", 0.95)) * exp(-d * d)


## Does a colony live in this hollow in bee year y? A seeded roll per hollow
## and year. A hollow opened (cut wider) before that year's swarm is passed
## over: bees seek a sound cavity.
static func occupied(e: Dictionary, y: int, lat: float) -> bool:
	if BeeNests.is_open(e) and e.has("nest_open_h") and float(e["nest_open_h"]) < hours_of(y, swarm_day()):
		return false
	return WorldGenerator.hash3(int(e.get("id", 0)), OCCUPY_SALT, y, 0) < occupy_chance(hollow_height(e), y, lat)


## How far a kept colony has walled its entrance down with propolis, 0 to 1:
## none until seal_from_day (late summer), then the winter ahead's depth
## with a little scatter per hive (usually right), until spring opens it.
static func seal(hours: float, e: Dictionary, lat: float) -> float:
	var c := cfg()
	var y := Calendar.year(hours)
	if Calendar.day_of_year(hours) < Calendar.year_day(float(c.get("seal_from_day", 56.0))):
		return 0.0
	var k := WorldGenerator.hash3(int(e.get("id", 0)), SEAL_SALT, y, 0) * 2.0 - 1.0
	return clampf(depth(y, lat) + k * float(c.get("seal_scatter", 0.15)), 0.0, 1.0)


## The inspect line for a kept hive's entrance, or "" when it isn't sealed.
static func seal_text(s: float) -> String:
	if s <= 0.0:
		return ""
	if s >= 0.66:
		return "its entrance walled down to a narrow slit with propolis"
	if s <= 0.33:
		return "its entrance left wide"
	return "its entrance partly narrowed with propolis"
