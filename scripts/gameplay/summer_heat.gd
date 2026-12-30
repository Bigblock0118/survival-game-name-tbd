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

## Engine meta with the kept averages (`_memo`).
const DRY_META := "summer_dry_memo"


## A cheap place for these lookups (no ground lookups): where the fronts are
## (cloud), the latitude (day length, air) and how high up it is (cooler air).
static func place(world: VoxelWorld, pos: Vector3) -> Dictionary:
	return {"x": pos.x, "z": pos.z, "lat": Climate.latitude_at(world, pos), "cool": Climate.cool_at(world, pos)}


## Degrees the sun adds to a thing lying out in it at `hours` (0 at night,
## under thick cloud and in a fixed climate). `where` needs "lat", and "x"
## and "z" for the cloud (`place`, `Weather.place` or `Spoilage.sky_place`).
## A caller that already has the weather at that hour passes its cloud.
static func sun_c(hours: float, where: Dictionary = {}, cloud_known: float = -1.0) -> float:
	if Climate.is_fixed():
		return 0.0
	var day := Calendar.daylight(hours, float(where.get("lat", 0.0)))
	if day <= 0.0:
		return 0.0
	var c := cfg()
	var summer := 0.5 + 0.5 * Calendar.light_phase(hours)   # 0 at midwinter, 1 at midsummer
	var peak := lerpf(float(c["sun_winter_c"]), float(c["sun_summer_c"]), summer)
	var cloud := clampf(cloud_known if cloud_known >= 0.0 else float(Weather.at(hours, where)["cloud"]), 0.0, 1.0)
	return peak * day * (1.0 - cloud)


## The heat a thing feels: the air, plus the sun when it lies out in it.
static func heat_c(hours: float, where: Dictionary, in_sun: bool, cloud_known: float = -1.0) -> float:
	var air := Climate.air_c(hours, float(where.get("lat", 0.0)), float(where.get("cool", 0.0)))
	return air + (sun_c(hours, where, cloud_known) if in_sun else 0.0)


## Drying speed at a heat (degrees C): 1 up to dry_from_c, then faster.
static func dry_mult_c(c: float) -> float:
	var s := cfg()
	return 1.0 + clampf((c - float(s["dry_from_c"])) * float(s["dry_per_c"]), 0.0, float(s["dry_max_add"]))


## Drying speed at one moment: 1 in a fixed climate or in cool air.
static func dry_mult(hours: float, where: Dictionary, in_sun: bool, cloud_known: float = -1.0) -> float:
	if Climate.is_fixed():
		return 1.0
	return dry_mult_c(heat_c(hours, where, in_sun, cloud_known))


## Average drying speed over the hours from `from_h` to `to_h` for a thing
## at `pos`: in the sun when nothing roofs it over (Weather.exposed).
static func dry_over(world: VoxelWorld, pos: Vector3, from_h: float, to_h: float) -> float:
	if to_h <= from_h or Climate.is_fixed():
		return 1.0
	return dry_over_at(place(world, pos), Weather.exposed(world, pos), from_h, to_h)


## `dry_over` for a place already looked up. One sample an hour, up to 96,
## each about 25 to 45 microseconds, so a cell catching up on days away would
## pay it for every woodpile, rack and pot in it: the average is kept for the
## same span at nearly the same place (64 m, a hundredth of a degree of
## latitude, half a degree of height cooling) and the same world's weather
## (its seed and the F6 preset), which every thing in one
## active-area cell shares when it catches up (Grok's review of PR 652).
static func dry_over_at(where: Dictionary, in_sun: bool, from_h: float, to_h: float) -> float:
	if to_h <= from_h or Climate.is_fixed():
		return 1.0
	var key := "%d|%d|%d|%d|%d|%s|%s|%s|%d" % [roundi(float(where.get("x", 0.0)) / 64.0), roundi(float(where.get("z", 0.0)) / 64.0),
			roundi(float(where.get("lat", 0.0)) * 100.0), roundi(float(where.get("cool", 0.0)) * 2.0), int(in_sun), from_h, to_h,
			Climate.weather_override(), Climate.weather_seed()]
	var memo := _memo()
	if memo.has(key):
		return float(memo[key])
	var span := to_h - from_h
	var n := clampi(int(ceil(span)), 1, 96)
	var sum := 0.0
	for i in n:
		sum += dry_mult(from_h + (float(i) + 0.5) * span / float(n), where, in_sun)
	var avg := sum / float(n)
	if memo.size() >= 512:
		memo.clear()
	memo[key] = avg
	return avg


## The kept averages (Engine metadata, as GameData keeps shared tables).
static func _memo() -> Dictionary:
	if not Engine.has_meta(DRY_META):
		Engine.set_meta(DRY_META, {})
	return Engine.get_meta(DRY_META)


# --- body heat running hot ---------------------------------------------------------
# Block, 2026-12-23: question 2503 (a), body heat runs hot too, and question
# 3630 (c), in any hot summer weather. No new meter: the Body meter goes above
# normal. Numbers in data/survival.json body "hot".

static func hot_cfg() -> Dictionary:
	return Survival.cfg("body")["hot"]


## The heat load on a player's body (°C): the air, plus whatever cools the
## air you feel (wind, a shelter keeping a hot day out; a fire's warmth
## doesn't count), plus the sun out in it, plus a share of the worn clothes'
## warmth, plus work, less wet skin. ctx is Survival.step's.
static func heat_load_c(v: Dictionary, ctx: Dictionary) -> float:
	var h := hot_cfg()
	var wet := float(v.get("wet", 0.0))
	var act := 0.0 if bool(v.get("asleep", false)) else clampf(float(ctx.get("activity", 0.0)), 0.0, 1.0)
	var worn: Array = Inventory.starting_clothes() if ctx.get("worn") == null else ctx["worn"]
	var clothes := -Clothing.comfort_shift(worn, wet)
	return float(ctx.get("air_c", 10.0)) + minf(0.0, float(ctx.get("warmth_c", 0.0))) + float(ctx.get("sun_c", 0.0)) \
		+ clothes * float(h["clothes_share"]) + act * float(h["work_c"]) - float(h["wet_cool_c"]) * wet / 100.0


## Warm the core above normal under a heat load over from_c, or let a hot
## core cool back toward normal (faster in water: `chill`, °C an hour).
## Stores the load as v["heat_c"] for the HUD.
static func step_body(v: Dictionary, dt: float, load_c: float, chill: float) -> void:
	var h := hot_cfg()
	var normal := float(Survival.cfg("body")["normal_c"])
	var core := float(v["core"])
	var over := load_c - float(h["from_c"])
	v["heat_c"] = load_c
	if over > 0.0 and core >= normal - 0.001:
		core = minf(float(h["max_c"]), maxf(core, normal) + float(h["heat_per_c_hour"]) * over * dt)
	elif core > normal:
		core = maxf(normal, core - (float(h["cool_per_hour"]) + float(h["cool_per_c_hour"]) * maxf(0.0, -over) + chill) * dt)
	v["core"] = core


## The hot stage the body is in, or {} at or below normal.
static func hot_stage(v: Dictionary) -> Dictionary:
	var found := {}
	for st in hot_cfg()["stages"]:
		if float(v["core"]) > float(st["above"]):
			found = st
	return found


## Is the body heating up now (the load is over from_c)?
static func heating(v: Dictionary) -> bool:
	return float(v.get("heat_c", 0.0)) > float(hot_cfg()["from_c"])
