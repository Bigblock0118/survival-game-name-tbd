class_name FishWaters
extends RefCounted

## Which fresh water suits a fish, and when (river and lake fish, asked for
## by Kyle, 2026-12-24: fish that act like their real counterparts;
## docs/design/river-fish.md).
##
## A species' "current" in data/animals.json says what moving water it lives
## in, read from the generator's current (VoxelWorld.flow_at): "fast" (the
## grayling and the running salmon: streams and the river's channel),
## "slow" (roach, bream, burbot: lakes, ponds and the river's slack edges)
## or "still" (the tench: ponds and lakes only). The limits are animals.json
## "currents". Only fresh water is checked; the sea has no such current.
##
## Its "months" {"fresh": [from, to], "sea": [from, to]} (Calendar months, 0
## early spring to 11 late winter, wrapping past 11) say when it is found in
## that water: the salmon comes up the rivers to spawn from late summer to
## late autumn and is at sea the rest of the year; the tench lies up in the
## mud from autumn to early spring. A water with no months entry is any time.
##
## Its "cold_c" (the Arctic char) keeps it to cold water: only where the
## warmest month's mean air, for the place's latitude and height, is at most
## that many degrees (Climate's temperature curve), standing in for a lake
## that stays cold all summer: the far north and high up.
##
## Animals.in_waters asks it, so spawning and trap catches both follow it.


## A species' months by water ({"fresh": [from, to], "sea": [...]}), or {}
## when it has none or keeps "months" as a plain [from, to] for another
## system (seabirds, the basking shark).
static func months_by_water(s: Dictionary) -> Dictionary:
	var m = s.get("months", {})
	return m if m is Dictionary else {}


static func suits(a: GameAuthority, species: String, x: float, z: float, at_sea: bool) -> bool:
	var s := Animals.spec(species)
	var months := months_by_water(s)
	var key := "sea" if at_sea else "fresh"
	if months.has(key) and not in_months(months[key], Calendar.month(a.clock.hours)):
		return false
	if not at_sea and s.has("cold_c"):
		var y := float(maxi(a.world.water_surface(floori(x), floori(z)), a.world.gen_height(floori(x), floori(z))))
		if warmest_c(Climate.latitude_at(a.world, Vector3(x, y, z)), Climate.cool_c(y)) > float(s["cold_c"]):
			return false
	if at_sea or not s.has("current"):
		return true
	return current_fits(str(s["current"]), a.world.flow_at(floori(x), floori(z)).length())


## Is month m in [from, to], wrapping past the year's end (late autumn to
## early spring is [8, 0])?
static func in_months(span: Array, m: int) -> bool:
	var from := int(span[0])
	var to := int(span[1])
	if from <= to:
		return m >= from and m <= to
	return m >= from or m <= to


## Does a current of mps metres a second suit a fish that wants kind?
static func current_fits(kind: String, mps: float) -> bool:
	var c := Animals.cfg("currents")
	match kind:
		"fast":
			return mps >= float(c.get("fast_mps", 0.3))
		"slow":
			return mps <= float(c.get("slow_mps", 0.5))
		"still":
			return mps <= float(c.get("still_mps", 0.05))
	return true


## The warmest day's mean air temperature (no weather) at a latitude, cool
## degrees colder for height: the top of Climate.seasonal_mean_c's curve.
static func warmest_c(lat: float, cool: float) -> float:
	var t := Climate.cfg("temperature")
	return float(t["mean_c"]) - float(t["c_per_lat_deg"]) * lat - cool \
		+ float(t["amplitude_c"]) + float(t["amp_per_lat_deg"]) * lat
