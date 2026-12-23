class_name SummerHeat
extends RefCounted
## Summer heat (Block, question 3533 (b), 2026-12-23): summer only spoils
## food faster and dries wet things, using systems already built. There is
## no heat meter and the body is untouched.
##
## Two numbers come from here, both worked out from the game clock and the
## weather, so nothing is saved and co-op clients agree:
## - `sun_c`: degrees the sun adds to a thing lying out in it, highest at
##   midsummer noon under a clear sky. Spoilage adds it to the air for food
##   lying in the open (in place of the old flat sun_mult).
## - `dry_mult`: how much faster wet things dry in warm air (plus the sun, out
##   in it). Air cooler than dry_from_c changes nothing, so only warm weather
##   (summer) speeds drying. Weather.dry_share, DryingRacks, Pottery, the
##   clothes rack and the clay oven multiply their drying by it.
## Numbers live in data/climate.json "summer_heat". Off in a fixed climate
## (tests), where everything dries and spoils as before.


static func cfg() -> Dictionary:
	return GameData.climate("summer_heat")


## A cheap place for these lookups (no ground lookups): where the fronts are
## (cloud), the latitude (day length, air) and how high up it is (cooler air).
static func place(world: VoxelWorld, pos: Vector3) -> Dictionary:
	return {"x": pos.x, "z": pos.z, "lat": Climate.latitude_at(world, pos), "cool": Climate.cool_at(world, pos)}


## Degrees the sun adds to a thing lying out in it at `hours` (0 at night,
## under thick cloud and in a fixed climate). `where` needs "lat", and "x"
## and "z" for the cloud (`place`, `Weather.place` or `Spoilage.sky_place`).
static func sun_c(hours: float, where: Dictionary = {}) -> float:
	if Climate.is_fixed():
		return 0.0
	var day := Calendar.daylight(hours, float(where.get("lat", 0.0)))
	if day <= 0.0:
		return 0.0
	var c := cfg()
	var summer := 0.5 + 0.5 * Calendar.light_phase(hours)   # 0 at midwinter, 1 at midsummer
	var peak := lerpf(float(c["sun_winter_c"]), float(c["sun_summer_c"]), summer)
	var cloud := clampf(float(Weather.at(hours, where)["cloud"]), 0.0, 1.0)
	return peak * day * (1.0 - cloud)


## The heat a thing feels: the air, plus the sun when it lies out in it.
static func heat_c(hours: float, where: Dictionary, in_sun: bool) -> float:
	var air := Climate.air_c(hours, float(where.get("lat", 0.0)), float(where.get("cool", 0.0)))
	return air + (sun_c(hours, where) if in_sun else 0.0)


## Drying speed at a heat (degrees C): 1 up to dry_from_c, then faster.
static func dry_mult_c(c: float) -> float:
	var s := cfg()
	return 1.0 + clampf((c - float(s["dry_from_c"])) * float(s["dry_per_c"]), 0.0, float(s["dry_max_add"]))


## Drying speed at one moment: 1 in a fixed climate or in cool air.
static func dry_mult(hours: float, where: Dictionary, in_sun: bool) -> float:
	if Climate.is_fixed():
		return 1.0
	return dry_mult_c(heat_c(hours, where, in_sun))


## Average drying speed over the hours from `from_h` to `to_h` for a thing
## at `pos`: in the sun when nothing roofs it over (Weather.exposed).
static func dry_over(world: VoxelWorld, pos: Vector3, from_h: float, to_h: float) -> float:
	if to_h <= from_h or Climate.is_fixed():
		return 1.0
	return dry_over_at(place(world, pos), Weather.exposed(world, pos), from_h, to_h)


## `dry_over` for a place already looked up.
static func dry_over_at(where: Dictionary, in_sun: bool, from_h: float, to_h: float) -> float:
	if to_h <= from_h or Climate.is_fixed():
		return 1.0
	var span := to_h - from_h
	var n := clampi(int(ceil(span)), 1, 96)
	var sum := 0.0
	for i in n:
		sum += dry_mult(from_h + (float(i) + 0.5) * span / float(n), where, in_sun)
	return sum / float(n)
