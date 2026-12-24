class_name SeaFog
extends RefCounted
## Sea fog (asked for by Kyle, 2026-12-24, question 4704; numbers in
## data/climate.json "sea_fog"): banks of fog over the cold sea on calm
## spring and early summer mornings, drifting inland from the shore.
##
## strength() is 0-1 at a place and game time, from the clock, the seed and
## the place alone, so every co-op player sees the same fog. It is the
## product of five shares: the season's (`seasons`), the morning's (`hours`:
## rising from the first, thickest at the second, gone by the third), the
## calm's (none from `calm_wind` up, all at two thirds of it), a bank's
## (Weather-style noise over `bank_period_h`, so only some mornings have
## fog: none below `bank_from`, full by `bank_full`) and the place's (all of
## it out at sea and on the shore line, fading to none `inland_m` inland).
## WorldLighting thickens its fog toward `view_m` of sight by it.

const LAYER := 9120


static func cfg() -> Dictionary:
	return GameData.climate("sea_fog")


static func _ramp(x: float, a: float, p: float, b: float) -> float:
	if x <= a or x >= b:
		return 0.0
	return smoothstep(a, p, x) if x < p else 1.0 - smoothstep(p, b, x)


## The shares that don't depend on the place: season, morning, calm, bank.
static func weather_share(hours: float, where: Dictionary = {}) -> float:
	if Climate.is_fixed():
		return 0.0
	var c := cfg()
	var s := float((c["seasons"] as Dictionary).get(Calendar.season(hours), 0.0))
	if s <= 0.0:
		return 0.0
	var h: Array = c["hours"]
	var m := _ramp(fposmod(hours, 24.0), float(h[0]), float(h[1]), float(h[2]))
	if m <= 0.0:
		return 0.0
	var w := Weather.at(hours, where)
	var calm := float(c["calm_wind"])
	var still := 1.0 - smoothstep(calm * 0.66, calm, float(w["wind"]))
	still *= 1.0 - clampf(float(w["precip"]) * 2.0, 0.0, 1.0)   # rain beats fog down
	var bank := smoothstep(float(c["bank_from"]), float(c["bank_full"]), Weather.noise(hours, float(c["bank_period_h"]), LAYER))
	return s * m * still * bank


## The place's share: 1 at sea and on the shore line, none `inland_m` in.
static func place_share(world: VoxelWorld, x: float, z: float) -> float:
	if world == null:
		return 0.0
	var d := Sea.shore_dist(world, x, z)
	if d == INF:
		return 0.0
	return 1.0 - smoothstep(0.0, float(cfg()["inland_m"]), d)


static func strength(world: VoxelWorld, pos: Vector3, hours: float) -> float:
	var p := place_share(world, pos.x, pos.z)
	if p <= 0.0:
		return 0.0
	return p * weather_share(hours, Weather.place(world, pos))


## Fog density (exponential, per metre) that leaves about `view_m` of sight.
static func density(view_m: float) -> float:
	return 3.0 / maxf(1.0, view_m)   # exp(-3) = 5% left at view_m
