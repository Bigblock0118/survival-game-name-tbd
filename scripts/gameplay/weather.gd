class_name Weather
extends RefCounted
## Weather (world generation phase 2, question 52: weather comes with the
## seasons; first draft). Numbers in data/climate.json "weather" and
## "effects".
##
## Weather is smooth noise over game time seeded by the world seed: big
## systems (fronts) that change over a couple of days, shorter spells on top,
## and a slow temperature anomaly. It is stateless, so saves keep nothing and
## co-op clients compute the same sky as the host. How often it rains or snows
## follows the season.
##
## Local weather (Block, question 203; first draft): asked for at a place
## (`place(world, pos)`), the weather systems move across the map with the
## prevailing wind (`front_kmh`: a spot downwind gets the same front later),
## showers fall in bands along a front (`band_m`, `band_shift_h`), the hills
## get rain more often (`hill_wet`, by the generator's hill share) and the
## latitude changes how wet it is (`lat_wet`). Asked for with no place it is
## the weather at the start of the map, as before. The temperature anomaly
## stays map-wide.
##
## What it does (the rules are here, the callers are in PlayerSurvival, Fires,
## Gathering and Shelters):
## - rain and snow wet a player out in them, slowly (Kyle); rain-shedding
##   clothing slows it;
## - wind chills a player in the open (a warmth source, "wind");
## - rain puts out fires and lights in the open (Block; question 15);
## - drying in woodpiles, on racks and cut grass on the ground stops while
##   rain falls on it (Block; question 24).
## "In the open" means nothing that covers (VoxelDefs.covers) anywhere above.

## Noise layers (salts for the hash).
const L_FRONT := 9101
const L_SPELL := 9102
const L_WIND := 9103
const L_ANOM := 9104
const L_BAND := 9108
## Spread of the combined wetness noise, used to turn it into an even 0-1
## share (measured over many simulated years; see the smoke test).
const WET_SD := 0.184


static func cfg(section := "weather") -> Dictionary:
	return GameData.climate(section)


## 0-1 hash of one noise knot.
static func _knot(i: int, layer: int) -> float:
	return WorldGenerator.hash3(i, layer, 7, Climate.weather_seed())


## Smooth 0-1 value noise over game time.
static func noise(hours: float, period_h: float, layer: int) -> float:
	var x := hours / maxf(period_h, 0.01)
	var i := floori(x)
	var f := x - float(i)
	f = f * f * (3.0 - 2.0 * f)
	return lerpf(_knot(i, layer), _knot(i + 1, layer), f)


## Where the weather is asked for (Block, question 203): {"x", "z" (metres),
## "hill" 0-1 (the generator's hill share there), "lat" (degrees), "cool"
## (degrees colder for the height, Climate.cool_at; question 3225)}. Cheap:
## one column lookup, nothing filled.
static func place(world, pos: Vector3) -> Dictionary:
	var hill := 0.0
	if world != null:
		var s: Vector3i = world.soil_at(floori(pos.x), floori(pos.z))
		if s.z > 0:
			hill = float(s.z) / 255.0
	var out := {"x": pos.x, "z": pos.z, "hill": hill, "lat": Climate.latitude_at(world, pos), "cool": Climate.cool_at(world, pos)}
	out.merge(Wind.terrain(world, pos))   # the ground that turns the wind here (question 354)
	return out


## A place on the latitude's line through the start (x 0, no hills): the
## weather a whole latitude band gets on average (lying snow, Snow).
static func place_lat(lat: float) -> Dictionary:
	var z := WorldGenerator.z_of_latitude(lat)
	return {"x": 0.0, "z": z, "hill": 0.0, "lat": lat, "cool": 0.0}


## The game hours of the front (big systems and wind) and of the showers at a
## place: a spot further along the way the fronts travel gets them later,
## and shower bands are shifted along the front.
static func local_hours(hours: float, where: Dictionary) -> Vector2:
	if where.is_empty():
		return Vector2(hours, hours)
	var c := cfg()
	var d := Wind._to_dir(float(Wind.cfg()["prevailing_from_deg"]))
	var x := float(where["x"])
	var z := float(where["z"])
	var along := x * d.x + z * d.y
	var across := -x * d.y + z * d.x
	var tf := hours - along / maxf(1.0, float(c["front_kmh"]) * 1000.0)
	# Measured from the band through the start, so the start keeps its weather.
	var band := noise(across, float(c["band_m"]), L_BAND) - noise(0.0, float(c["band_m"]), L_BAND)
	var ts := tf + band * 2.0 * float(c["band_shift_h"])
	return Vector2(tf, ts)


## How much wetter (+) or drier (-) a place's climate is: hills, latitude.
static func wet_shift(where: Dictionary) -> float:
	if where.is_empty():
		return 0.0
	var c := cfg()
	return float(c["hill_wet"]) * float(where.get("hill", 0.0)) + lat_wet(float(where.get("lat", 0.0)))


## The latitude's share of extra wetness, from the `lat_wet` table ([deg, add]
## pairs, rising), held at its ends.
static func lat_wet(lat: float) -> float:
	var t: Array = cfg()["lat_wet"]
	if lat <= float(t[0][0]):
		return float(t[0][1])
	for i in range(1, t.size()):
		if lat <= float(t[i][0]):
			var a := float(t[i - 1][0])
			var b := float(t[i][0])
			return lerpf(float(t[i - 1][1]), float(t[i][1]), (lat - a) / maxf(0.001, b - a))
	return float(t[t.size() - 1][1])


## The weather at a game time, without the temperature words:
## {"cloud" 0-1, "precip" 0-1 (intensity), "wind" 0-1, "anomaly_c",
##  "wetness" 0-1 (how unsettled, evened out)}, at a place (`place`) or, with
## none, at the start of the map. A fixed climate (tests) is clear, still and
## on the seasonal mean; held weather (F6) is the same everywhere.
static func at(hours: float, where: Dictionary = {}) -> Dictionary:
	if Climate.is_fixed():
		return {"cloud": 0.0, "precip": 0.0, "wind": 0.0, "anomaly_c": 0.0, "wetness": 0.0}
	var o := Climate.weather_override()
	if o != "":
		return _preset(hours, o)
	var c := cfg()
	var lh := local_hours(hours, where)
	var raw := float(c["front_share"]) * noise(lh.x, float(c["front_period_h"]), L_FRONT) \
		+ (1.0 - float(c["front_share"])) * noise(lh.y, float(c["spell_period_h"]), L_SPELL)
	# An even 0-1 share: wetness above 1 - wet happens about `wet` of the time.
	var u := 1.0 / (1.0 + exp(-1.702 * (raw - 0.5) / WET_SD))
	var wet := float((c["wet"] as Dictionary).get(Calendar.season(hours), 0.3))
	var start := clampf(1.0 - wet - wet_shift(where), 0.05, 0.98)
	var cloud := clampf((u - (start - float(c["cloud_lead"]))) / float(c["cloud_lead"]), 0.0, 1.0)
	cloud = maxf(cloud, 0.15 * u)
	var precip := clampf((u - start) / float(c["intensity_span"]), 0.0, 1.0) if u > start else 0.0
	var held := dry_start_share(hours)   # a dry first day (Block, 2026-12-19)
	if held < 1.0:
		precip *= held
		cloud = minf(cloud, lerpf(float(c["dry_start"]["cloud_cap"]), 1.0, held))
	var wind := clampf(noise(lh.x, float(c["wind_period_h"]), L_WIND) * 0.8 + float(c["wind_from_precip"]) * precip, 0.0, 1.0)
	var t := Climate.cfg("temperature")
	var anom := (noise(hours, float(t["anomaly_period_h"]), L_ANOM) * 2.0 - 1.0) * float(t["anomaly_c"])
	return {"cloud": cloud, "precip": precip, "wind": wind, "anomaly_c": anom, "wetness": u}


## How much of the natural rain and snow falls at this game time, 0-1: none
## before climate.json weather.dry_start.dry_until_h (day 1 and the first
## night stay dry; asked for by Block, 2026-12-19), rising smoothly to all of
## it over fade_h after. Pure in game time, so co-op clients agree.
static func dry_start_share(hours: float) -> float:
	var d: Dictionary = cfg()["dry_start"]
	var t := (hours - float(d["dry_until_h"])) / maxf(0.01, float(d["fade_h"]))
	if t <= 0.0:
		return 0.0
	if t >= 1.0:
		return 1.0
	return t * t * (3.0 - 2.0 * t)


## A debug preset (F6) in the shape of at(): its cloud, rain and wind, and an
## anomaly that moves the day's mean to the preset's mean_c when it has one.
static func _preset(hours: float, kind: String) -> Dictionary:
	var p: Dictionary = Climate.cfg("debug_weather")["presets"][kind]
	var t := Climate.cfg("temperature")
	var anom := (noise(hours, float(t["anomaly_period_h"]), L_ANOM) * 2.0 - 1.0) * float(t["anomaly_c"])
	if p.has("mean_c"):
		anom = float(p["mean_c"]) - Climate.seasonal_mean_c(hours)
	var precip := float(p["precip"])
	return {"cloud": float(p["cloud"]), "precip": precip, "wind": float(p["wind"]), "anomaly_c": anom,
		"wetness": 1.0 if precip > 0.0 else 0.5 * float(p["cloud"])}


## The weather with its kind and words: at() plus "kind" ("none", "rain" or
## "snow"), "air_c" and "name" ("Light rain, windy").
static func report(hours: float, lat := 0.0, where: Dictionary = {}) -> Dictionary:
	var w := at(hours, where).duplicate()
	var air := Climate.air_c(hours, lat, float(where.get("cool", 0.0)))   # snow, not rain, up high
	w["air_c"] = air
	w["kind"] = "none"
	if float(w["precip"]) > 0.0:
		w["kind"] = "snow" if air < float(cfg()["snow_below_c"]) else "rain"
	w["storm"] = storminess(w) > 0.0
	w["name"] = describe(w)
	return w


# --- storms and the look of the weather (client views read these) ---------------

## 0-1 how strong a thunderstorm is in a report (0: none): warm, heavy rain.
static func storminess(w: Dictionary) -> float:
	var c := cfg("storms")
	if str(w.get("kind", "none")) != "rain" or float(w.get("air_c", 0.0)) < float(c["min_air_c"]):
		return 0.0
	return clampf((float(w["precip"]) - float(c["min_precip"])) / maxf(0.01, 1.0 - float(c["min_precip"])) + 0.25, 0.0, 1.0) \
		if float(w["precip"]) >= float(c["min_precip"]) else 0.0


## The lightning strike in the game minute holding `hours`, if any:
## {"t" (game hours of the flash), "dist_m", "bearing_deg", "power" 0-1}, or
## empty. Worked out from the clock and seed alone, so every co-op player
## sees the same flash. Look and sound only.
static func lightning(hours: float, where: Dictionary = {}) -> Dictionary:
	if Climate.is_fixed():
		return {}
	var slot := floori(hours * 60.0)
	var t0 := float(slot) / 60.0
	var w := report(t0, float(where.get("lat", 0.0)), where)
	var s := storminess(w)
	if s <= 0.0:
		return {}
	var c := cfg("storms")
	if WorldGenerator.hash3(slot, 9107, 1, Climate.weather_seed()) >= float(c["strike_chance"]) * s:
		return {}
	var near := float(c["near_m"])
	var far := float(c["far_m"])
	var u := WorldGenerator.hash3(slot, 9107, 2, Climate.weather_seed())
	return {"t": t0 + WorldGenerator.hash3(slot, 9107, 3, Climate.weather_seed()) / 60.0,
		"dist_m": near + (far - near) * u * u,
		"bearing_deg": WorldGenerator.hash3(slot, 9107, 4, Climate.weather_seed()) * 360.0,
		"power": 0.5 + 0.5 * WorldGenerator.hash3(slot, 9107, 5, Climate.weather_seed())}


## 0-1 how wet the open ground looks: rain over the last hours, drying off
## (faster in wind and warmth). Look only (WeatherView's wet ground).
static func ground_wet(hours: float, where: Dictionary = {}) -> float:
	if Climate.is_fixed():
		return 0.0
	var wet := 0.0
	var t := hours - 6.0
	while t <= hours + 0.001:
		var w := at(t, where)
		var rain := float(w["precip"]) if Climate.air_c(t) > float(cfg()["snow_below_c"]) else 0.0
		wet = clampf(wet + rain * 0.5 * 2.5 - 0.5 * (0.18 + 0.25 * float(w["wind"])), 0.0, 1.0)
		t += 0.5
	return wet


## Words for a weather report.
static func describe(w: Dictionary) -> String:
	var n: Dictionary = cfg()["names"]
	var p := float(w["precip"])
	var cl := float(w["cloud"])
	var s: String
	if Blizzards.strength(w) > 0.0:
		return "Blizzard"
	if bool(w.get("storm", false)):
		s = "Thunderstorm"
	elif p > 0.0:
		var what := "snow" if w.get("kind", "rain") == "snow" else "rain"
		if p < float(n["light"]):
			s = "Light " + what
		elif p >= float(n["heavy"]):
			s = "Heavy " + what
		else:
			s = what.capitalize()
	elif cl >= float(n["overcast_cloud"]):
		s = "Overcast"
	elif cl >= float(n["cloudy_cloud"]):
		s = "Cloudy"
	elif cl >= float(n["fair_cloud"]):
		s = "Fair"
	else:
		s = "Clear"
	if float(w["wind"]) >= float(n["windy"]):
		s += ", windy"
	return s


## Rain or snow intensity (0-1) falling now.
static func precip(hours: float, where: Dictionary = {}) -> float:
	return float(at(hours, where)["precip"])


# --- cover ------------------------------------------------------------------------

## Is the spot open to the sky (nothing that covers anywhere above it)?
static func exposed(world: VoxelWorld, pos: Vector3) -> bool:
	if world == null:
		return true
	var b := Vector3i(floori(pos.x), floori(pos.y + 0.05), floori(pos.z))
	# Up to the column's top chunk: nothing covers above it (`VoxelWorld.levels`).
	return not Shelters.roofed(world, b, mini(world.size_blocks.y, world.top_block_y(b.x, b.z)) - b.y)


# --- effects ------------------------------------------------------------------------

static func fx() -> Dictionary:
	return cfg("effects")


## How much of the rain clothing keeps off (0-1): the best rain_shed of the
## worn clothing (the grass and birch bark rain capes; Block, question 204),
## or a fat or wax treatment's (treated fur; leather rubbed with fat is oiled
## leather, its item's `oiled_rain_shed`).
static func rain_shed(worn: Variant) -> float:
	if worn == null:
		return 0.0
	var best := 0.0
	for st in worn:
		if st == null:
			continue
		var cl: Dictionary = Clothing.numbers(st)   # wool cloth sheds more (question 332)
		best = maxf(best, float(cl.get("rain_shed", 0.0)))
		if bool(st.get("treated", false)):
			# Oiled leather (Block, question 204) sheds more than treated fur.
			best = maxf(best, float(cl.get("oiled_rain_shed", fx()["treated_rain_shed"])))
	return clampf(best, 0.0, 0.95)


## Wetness per game hour that rain or snow adds to a player out in it.
static func wet_per_hour(w: Dictionary, shed: float) -> float:
	var p := float(w["precip"])
	if p <= 0.0:
		return 0.0
	var r := float(fx()["rain_wet_per_hour"]) * p * (1.0 - shed)
	if w.get("kind", "rain") == "snow":
		r *= float(fx()["snow_wet_mult"])
	return r


## Warmth source: degrees C the wind takes off (negative) for player pid,
## less inside a structure.
static func wind_chill_for(a: GameAuthority, pid: int) -> float:
	if a.clock == null or Climate.is_fixed():
		return 0.0
	var where := place(a.world, a.players[pid]["pos"])
	var wind := float(at(a.clock.hours, where)["wind"])
	wind *= float(Wind.at(a.clock.hours, where).get("local_mult", 1.0))   # hills, hollows, woods (question 354)
	if wind <= 0.0:
		return 0.0
	var st := Shelters.evaluate(a.world, a.players[pid]["pos"])
	var keep := float((fx()["shelter_wind"] as Dictionary).get(str(st["class"]), 0.0))
	# Deep in a cave the wind doesn't reach (question 664).
	var cave := Caves.pull_for(a, pid) / maxf(0.01, float(Caves.cfg().get("air_share", 0.85)))
	keep = maxf(keep, clampf(cave, 0.0, 1.0))
	return -(float(fx()["wind_chill_c"]) * wind + Blizzards.chill_c(a, pid)) * (1.0 - keep)


## Rain on a burning fire in the open: it soaks and goes out (Block). Called
## for each fire from Fires.step_all. Returns a message when it goes out.
## The dome of a complete clay oven keeps the rain off its fire inside, so
## an oven can be fired in the rain (Block, question 2253); so does a sealed
## updraft kiln's dome over its firebox (question 4310: a kiln fire lit in
## the rain went out before its wood caught).
static func rain_on_fire(a: GameAuthority, e: Dictionary, dt: float) -> String:
	if a.clock == null or Climate.is_fixed():
		return ""
	if covers_fire(e):
		e.erase("rain_h")
		return ""
	var stage := str(e.get("stage", ""))
	if not stage in ["tinder", "kindling", "fuel", "embers"]:
		e.erase("rain_h")
		return ""
	var w := report(a.clock.hours, 0.0, place(a.world, e["pos"]))
	var soak := float(e.get("rain_h", 0.0))
	if float(w["precip"]) > 0.0 and exposed(a.world, e["pos"]):
		soak += float(w["precip"]) * dt
	else:
		soak = maxf(0.0, soak - float(fx()["fire_dry_per_hour"]) * dt)
	e["rain_h"] = soak
	var limit := float(fx()["fire_out_h"] if stage == "fuel" else fx()["small_fire_out_h"])
	if soak < limit:
		return ""
	e.erase("rain_h")
	e["stage"] = "out"
	e["stage_h"] = 0.0
	e["burn_h"] = 0.0
	e["heat_v"] = 0.0
	for k in ["burn_kg", "banked", "low_told"]:   # Fires: wood weight, banked embers, the low warning
		e.erase(k)
	e.erase("kindle_eff")
	e.erase("kindle_n")
	var wet := "snow" if w["kind"] == "snow" else "rain"
	return "The %s puts the fire out. Light it again with new tinder; a roof over the fire keeps the %s off." % [wet, wet]


## Whether a dome keeps the rain off this fire: a complete clay oven or a
## sealed kiln (questions 2253, 4310).
static func covers_fire(e: Dictionary) -> bool:
	return Oven.complete(e) or Kiln.complete(e)


## Whether rain or snow is falling on this fire now, so a fire lit there
## soaks and goes out (for the target box's warning).
static func falls_on_fire(a: GameAuthority, e: Dictionary) -> bool:
	if a.clock == null or Climate.is_fixed() or covers_fire(e):
		return false
	return precip(a.clock.hours, place(a.world, e["pos"])) > 0.0 and exposed(a.world, e["pos"])


## Does rain or snow falling now put out a light at pos?
static func puts_out_light(a: GameAuthority, pos: Vector3) -> bool:
	if a.clock == null or Climate.is_fixed():
		return false
	return precip(a.clock.hours, place(a.world, pos)) >= float(fx()["light_out_intensity"]) and exposed(a.world, pos)


## Puts out the lights a player carries when rain or snow falls on them.
static func rain_on_lights(a: GameAuthority, pid: int) -> void:
	if a.clock == null or Climate.is_fixed():
		return
	var pos: Vector3 = a.players[pid]["pos"]
	var where := place(a.world, pos)
	var w := report(a.clock.hours, float(where["lat"]), where)
	if float(w["precip"]) < float(fx()["light_out_intensity"]):
		return
	if not exposed(a.world, pos + Vector3(0, 1.0, 0)):
		return
	Lights.douse(a, pid, "The %s puts your light out." % ("snow" if w["kind"] == "snow" else "rain"))


## Share of the hours from `from_h` to `to_h` that things set out at `pos`
## keep drying: under cover only warm air changes it (1 in cool air), out in
## the open more in dry weather with wind (Wind.dry_mult) and less while it
## rains on them; warm air (and the sun, out in it) speeds it too (summer
## heat, SummerHeat.dry_mult; Block, question 3533).
static func dry_share(world: VoxelWorld, pos: Vector3, from_h: float, to_h: float) -> float:
	if to_h <= from_h or Climate.is_fixed():
		return 1.0
	if not exposed(world, pos):
		return SummerHeat.dry_over_at(SummerHeat.place(world, pos), false, from_h, to_h)   # warm air dries under a roof too
	var stop := maxf(0.01, float(fx()["rain_dry_stop"]))
	var where := place(world, pos)
	var span := to_h - from_h
	var n := clampi(int(ceil(span)), 1, 96)
	var sum := 0.0
	for i in n:
		var t := from_h + (float(i) + 0.5) * span / float(n)
		var w := at(t, where)
		var p := float(w["precip"])
		# Rain stops it; in dry weather the wind speeds it, and warm air speeds whatever drying light rain leaves
		# (the sun's cloud from the same weather).
		sum += (1.0 - clampf(p / stop, 0.0, 1.0)) * (Wind.dry_mult(t, where) if p <= 0.0 else 1.0) * SummerHeat.dry_mult(t, where, true, float(w["cloud"]))
	return sum / float(n)


## Share of the hours from `from_h` to `to_h` that rain or snow falls on a
## thing set out at `pos` (0 under cover and in a fixed climate), as a share
## of the rain that stops drying (effects.rain_dry_stop).
static func wet_share(world: VoxelWorld, pos: Vector3, from_h: float, to_h: float) -> float:
	if to_h <= from_h or Climate.is_fixed() or not exposed(world, pos):
		return 0.0
	var stop := maxf(0.01, float(fx()["rain_dry_stop"]))
	var where := place(world, pos)
	var span := to_h - from_h
	var n := clampi(int(ceil(span)), 1, 96)
	var sum := 0.0
	for i in n:
		sum += clampf(precip(from_h + (float(i) + 0.5) * span / float(n), where) / stop, 0.0, 1.0)
	return sum / float(n)
