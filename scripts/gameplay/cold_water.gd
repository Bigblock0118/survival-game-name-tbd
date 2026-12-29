class_name ColdWater
extends RefCounted
## Cold water by season, cold shock and swim failure (asked for by Kyle,
## 2026-12-24; first draft built to the recommended answers of questions
## 93721 to 93724, docs/design/cold-water.md). Numbers: data/survival.json
## water "cold". Only reads the clock, the seed and the player's vitals, so
## the host and clients agree; the vitals change only in Survival.step.
##
## The real "1-10-1" of cold water: about a minute of gasping, ten of useful
## swimming, an hour before you black out. Here a game minute is two real
## seconds, so the steps are counted in game minutes that feel right played.


static func cfg() -> Dictionary:
	return GameData.survival_cfg("water")["cold"]


## The water's temperature (degrees C) at `pos` at game time `hours`: the
## sea lags the seasons most and swings least, rivers and ponds follow the
## air more closely. The fixed climate (tests) keeps water.water_c.
static func water_c(world: VoxelWorld, pos: Vector3, hours: float) -> float:
	var hot := HotSprings.water_c_at(world, floori(pos.x), floori(pos.z))   # a hot spring's pool is warm all year
	if hot > 0.0:
		return hot
	if Climate.is_fixed():
		return float(GameData.survival_cfg("water")["water_c"])
	var lat := Climate.latitude_at(world, pos)
	if SeaPlaces.in_lagoon(world, pos.x, pos.z):
		return season_in("lagoon", hours, lat)   # shallow, still and shut off from the sea: warm in summer
	return season_c(hours, lat, world != null and Sea.at(world, floori(pos.x), floori(pos.z)))


## The water's temperature from the season alone (no weather).
static func season_c(hours: float, lat: float, sea: bool) -> float:
	return season_in("sea" if sea else "fresh", hours, lat)


## The same for one of the waters in the data: "sea", "fresh" or "lagoon".
static func season_in(water: String, hours: float, lat: float) -> float:
	var c: Dictionary = cfg()[water]
	var t := Climate.cfg("temperature")
	var year_mean := float(t["mean_c"]) - float(t["c_per_lat_deg"]) * lat
	var lag_h := float(c["lag_share"]) * Calendar.year_days() * 24.0
	var air := Climate.seasonal_mean_c(hours - lag_h, lat)
	return clampf(year_mean + (air - year_mean) * float(c["swing"]), float(c["min_c"]), float(c["max_c"]))


## 0-1: how cold water at this temperature is for `part` ("shock" or "tire").
static func coldness(part: String, wc: float) -> float:
	var c: Dictionary = cfg()[part]
	var hi := float(c["below_c"])
	var lo := float(c["full_c"])
	if wc >= hi:
		return 0.0
	return clampf((hi - wc) / maxf(0.01, hi - lo), 0.0, 1.0)


## The share breath_minutes is cut to now (1 = no shock): fresh in cold water
## your breath goes in a gasp.
static func breath_mult(v: Dictionary, wc: float) -> float:
	var c: Dictionary = cfg()["shock"]
	var in_min := float(v.get("cold_in_h", 0.0)) * 60.0
	if in_min <= 0.0 or in_min > float(c["minutes"]):
		return 1.0
	return 1.0 - float(c["breath_cut"]) * coldness("shock", wc)


## Share (0 to keep_max) of the water's chill that wet worn clothes keep off.
static func clothes_keep(worn: Variant) -> float:
	if worn == null:
		return 0.0
	var c: Dictionary = cfg()["clothes"]
	var warm := -Clothing.comfort_shift(worn, 100.0)
	return clampf(warm * float(c["keep_per_c"]), 0.0, float(c["keep_max"]))


## Swimming speed multiplier: numb arms and heavy clothes.
static func swim_mult(v: Dictionary, worn: Array) -> float:
	var t: Dictionary = cfg()["tire"]
	var arms := float(v.get("cold_arms", 0.0))
	var m := 1.0
	var from := float(t["slow_from"])
	if arms > from:
		m = lerpf(1.0, float(t["slow_mult"]), clampf((arms - from) / maxf(1.0, 100.0 - from), 0.0, 1.0))
	return m * (1.0 - clothes_drag(worn))


## Share (0 to slow_max) of swimming speed lost to the weight of worn clothes.
static func clothes_drag(worn: Array) -> float:
	var c: Dictionary = cfg()["clothes"]
	var kg := 0.0
	var used := {}
	for st in worn:
		if st == null or not (st is Dictionary):
			continue
		var slot := Clothing.slot_of(str(st.get("item", "")))
		if slot == "" or used.has(slot):
			continue
		used[slot] = true
		kg += float(GameData.item(str(st.get("item", ""))).get("weight", 0.0))
	return clampf((kg - float(c["free_kg"])) * float(c["slow_per_kg"]), 0.0, float(c["slow_max"]))


## Can the arms still pull you out up a bank?
static func can_climb(v: Dictionary) -> bool:
	return float(v.get("cold_arms", 0.0)) < float(cfg()["tire"]["no_climb"])


## Advance the time in cold water and the arms' numbness by `dt` game hours.
## depth: the water's depth where the player stands (m); wc: its temperature.
## Returns feedback events.
static func step(v: Dictionary, dt: float, depth: float, wc: float) -> Array:
	var events := []
	var c := cfg()
	var t: Dictionary = c["tire"]
	var in_h := float(v.get("cold_in_h", 0.0))
	if depth >= float(c["in_m"]):
		if in_h <= 0.0 and coldness("shock", wc) >= 0.3:
			events.append({"kind": "cold_shock", "text": "The cold water takes your breath away! Don't put your head under."})
		v["cold_in_h"] = in_h + dt
	elif in_h > 0.0:
		v.erase("cold_in_h")
	var arms0 := float(v.get("cold_arms", 0.0))
	var arms := arms0
	var swimming := depth > float(GameData.survival_cfg("water")["chest_m"])
	var k := coldness("tire", wc)
	if swimming and k > 0.0:
		var minutes := lerpf(float(t["minutes_warm"]), float(t["minutes_cold"]), k)
		arms = minf(100.0, arms + 100.0 * dt * 60.0 / maxf(1.0, minutes))
	elif depth < float(c["in_m"]):
		arms = maxf(0.0, arms - 100.0 * dt * 60.0 / maxf(1.0, float(t["recover_minutes"])))
	if arms <= 0.0:
		v.erase("cold_arms")
	else:
		v["cold_arms"] = arms
	var slow := float(t["slow_from"])
	var stop := float(t["no_climb"])
	if arms0 < slow and arms >= slow:
		events.append({"kind": "cold_arms", "text": "Your arms are going numb with cold. Get out of the water soon."})
	if arms0 < stop and arms >= stop:
		events.append({"kind": "cold_arms", "text": "Your arms are too numb to pull you up a bank. Find a shallow shore."})
	return events
