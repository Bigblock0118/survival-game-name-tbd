class_name Wind
extends RefCounted
## Wind (asked for by Block, 2026-12-18: "a wind system to go along with
## future windmills"; first draft). Numbers in data/climate.json "wind".
##
## Like the rest of the weather it is stateless: worked out from the game
## clock and the world seed (Weather's noise), so nothing is saved and co-op
## clients feel the same wind as the host. Its strength follows Weather's
## 0-1 "wind" (stronger in rain and storms); this adds a direction that veers
## slowly about a prevailing wind, short gusts, and how speed grows with
## height above the ground and drops over rough ground (forest), which is
## what a windmill's sails will read.
##
## Directions: `from_deg` is where the wind blows FROM, compass degrees
## (0 north, 90 east; north is -z, east +x). `dir` is the way it blows TO, a
## unit Vector2 in world x and z.

## Noise layers (salts), after Weather's.
const L_DIR := 9105
const L_GUST := 9106
const COMPASS := ["north", "north-northeast", "northeast", "east-northeast", "east", "east-southeast",
	"southeast", "south-southeast", "south", "south-southwest", "southwest", "west-southwest", "west",
	"west-northwest", "northwest", "north-northwest"]


static func cfg() -> Dictionary:
	return GameData.climate("wind")


## The wind at a game time, at the reference height over open ground:
## {"from_deg", "dir": Vector2 (blowing to), "mean_ms" (steady speed),
##  "gust" (0-1 share of a gust now), "speed_ms" (mean plus the gust),
##  "strength" (Weather's 0-1 wind)}, at a place (Weather.place; none: the
## start of the map). A fixed climate (tests) is calm.
static func at(hours: float, where: Dictionary = {}) -> Dictionary:
	var c := cfg()
	if Climate.is_fixed():
		return {"from_deg": float(c["prevailing_from_deg"]), "dir": _to_dir(float(c["prevailing_from_deg"])),
			"mean_ms": 0.0, "gust": 0.0, "speed_ms": 0.0, "strength": 0.0}
	var w := Weather.at(hours, where)
	var strength := float(w["wind"])
	var mean := float(c["calm_ms"]) + (float(c["max_ms"]) - float(c["calm_ms"])) * pow(strength, float(c["curve"]))
	var veer := (Weather.noise(hours, float(c["veer_period_h"]), L_DIR) * 2.0 - 1.0) * float(c["veer_deg"])
	var from := fposmod(float(c["prevailing_from_deg"]) + veer, 360.0)
	# Gusts: short bursts, more of them in unsettled weather.
	var g := Weather.noise(hours, float(c["gust_period_h"]), L_GUST)
	var gust := clampf((g - 0.45) / 0.55, 0.0, 1.0)
	gust = gust * gust * (float(c["gust_share"]) + float(c["storm_gust"]) * float(w["precip"]))
	return {"from_deg": from, "dir": _to_dir(from), "mean_ms": mean, "gust": gust,
		"speed_ms": mean * (1.0 + gust), "strength": strength}


## Unit vector (world x, z) the wind blows toward, for wind from `from_deg`.
static func _to_dir(from_deg: float) -> Vector2:
	var r := deg_to_rad(from_deg)
	# From north (0) blows toward south (+z); from east (90) toward west (-x).
	return Vector2(-sin(r), cos(r))


## The wind as a world-space velocity (m/s, horizontal) at a game time.
static func velocity(hours: float, where: Dictionary = {}) -> Vector3:
	var w := at(hours, where)
	var d: Vector2 = w["dir"]
	return Vector3(d.x, 0.0, d.y) * float(w["speed_ms"])


## Speed (m/s) at `height_m` above the ground over ground of roughness
## `kind` ("open", "forest", "water"): the log wind profile from the
## reference height. A windmill reads this at its sails' hub.
static func speed_at(hours: float, height_m: float, kind := "open") -> float:
	return float(at(hours)["speed_ms"]) * height_mult(height_m, kind)


static func height_mult(height_m: float, kind := "open") -> float:
	var c := cfg()
	var z0 := float((c["roughness_m"] as Dictionary).get(kind, 0.03))
	var ref := float(c["ref_height_m"])
	var h := maxf(height_m, z0 * 2.0)
	return clampf(log(h / z0) / log(ref / z0), 0.0, float(c["height_mult_max"]))


## Power (watts) a windmill's sails take from wind of `speed_ms` over a swept
## area (square metres), with `windmill` numbers: nothing below cut_in_ms,
## held at the rated speed's power above it, and nothing past furl_ms (the
## sails are furled to save them).
static func power_w(speed_ms: float, area_m2: float) -> float:
	var m: Dictionary = cfg()["windmill"]
	if speed_ms < float(m["cut_in_ms"]) or speed_ms >= float(m["furl_ms"]):
		return 0.0
	var v := minf(speed_ms, float(m["rated_ms"]))
	return 0.5 * float(cfg()["air_density"]) * area_m2 * v * v * v * float(m["power_coef"])


## The wind at a place, for anything that sits in it (windmill sails, later
## machines; the same shape as world generation's WaterPower.sample):
## Wind.at's keys plus "kind" (the ground's roughness: "water" over water,
## "forest" in the forest and conifer biomes, else "open"), "height_m"
## (above the generated ground there) and "speed_ms" scaled to that height.
static func sample(world, pos: Vector3, hours: float) -> Dictionary:
	var w := at(hours, Weather.place(world, pos))
	var kind := ground_kind(world, pos)
	var x := floori(pos.x)
	var z := floori(pos.z)
	var gy := -1
	if world != null:
		gy = world.gen_height(x, z)
	var hm := maxf(0.5, pos.y - float(gy + 1)) if gy >= 0 else float(cfg()["ref_height_m"])
	w["kind"] = kind
	w["height_m"] = hm
	w["speed_ms"] = float(w["speed_ms"]) * height_mult(hm, kind)
	w["mean_ms"] = float(w["mean_ms"]) * height_mult(hm, kind)
	return w


## Roughness class of the ground at a place (see sample).
static func ground_kind(world, pos: Vector3) -> String:
	if world == null:
		return "open"
	var x := floori(pos.x)
	var z := floori(pos.z)
	if world.wdist(x, z) <= 0.5:
		return "water"
	var b := WorldGenerator.new(world, world.world_seed).biome_at(pos.x, pos.z)
	return "open" if b == "open_plains" else "forest"


## Power (watts) sails of `area_m2` swept area at `pos` take from the wind at
## a game time (power_w at sample's speed): what mills and machines read.
static func sail_power_w(world, pos: Vector3, area_m2: float, hours: float) -> float:
	return power_w(float(sample(world, pos, hours)["speed_ms"]), area_m2)


## The Beaufort-style name for a speed ("Calm" to "Storm").
static func speed_name(speed_ms: float) -> String:
	var out := "Calm"
	for n in cfg()["names"]:
		if speed_ms >= float(n[0]):
			out = String(n[1])
	return out


## Compass words for where the wind comes from ("west-southwest").
static func compass(from_deg: float) -> String:
	return COMPASS[int(round(fposmod(from_deg, 360.0) / 22.5)) % 16]


## "Fresh breeze from the west" (no number; Surroundings adds the speed
## through Units).
static func describe(w: Dictionary) -> String:
	var s := speed_name(float(w["speed_ms"]))
	if float(w["mean_ms"]) < float(cfg()["names"][1][0]):
		return s
	return "%s from the %s" % [s, compass(float(w["from_deg"]))]


# --- what it does -------------------------------------------------------------------

## A projectile's aim bent downwind: `kind` "shoot" (arrows, darts) or
## "throw" (spears, throwing sticks). Only the sideways part of the wind
## pushes it; a head or tail wind changes little over these ranges.
static func deflect(hours: float, aim: Vector3, kind: String, where: Dictionary = {}) -> Vector3:
	var v := velocity(hours, where)
	if v.length_squared() < 0.0001:
		return aim
	var d := aim.normalized()
	var side := v - d * v.dot(d)
	side.y = 0.0
	var k := float((cfg()["drift_rad_per_ms"] as Dictionary).get(kind, 0.0))
	return (d + side * k).normalized()


## How much faster things dry in the open in this wind (1 when calm), for
## woodpiles, racks, cut grass and a player's wet clothes.
static func dry_mult(hours: float, where: Dictionary = {}) -> float:
	var c := cfg()
	return 1.0 + minf(float(at(hours, where)["mean_ms"]) * float(c["dry_per_ms"]), float(c["dry_max_add"]))


## How much faster an open fire burns its wood in this wind (1 when calm).
static func fire_mult(hours: float, where: Dictionary = {}) -> float:
	var c := cfg()
	return 1.0 + minf(float(at(hours, where)["mean_ms"]) * float(c["fire_per_ms"]), float(c["fire_max_add"]))


## Walking speed multiplier for moving along `move` (world x, z) in the wind
## at a spot that isn't sheltered: slower into a strong wind, a little faster
## with it at the back. 1 below walk.from_ms.
static func walk_mult(hours: float, move: Vector3, where: Dictionary = {}) -> float:
	var m := Vector2(move.x, move.z)
	if m.length_squared() < 0.0001:
		return 1.0
	var w := at(hours, where)
	var c: Dictionary = cfg()["walk"]
	var over := float(w["speed_ms"]) - float(c["from_ms"])
	if over <= 0.0:
		return 1.0
	var along := (w["dir"] as Vector2).dot(m.normalized())   # 1 with the wind, -1 into it
	var k := minf(over * float(c["per_ms"]), float(c["max_change"]))
	return 1.0 + k * (along * 0.35 if along > 0.0 else along)
