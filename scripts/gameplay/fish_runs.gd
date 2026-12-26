class_name FishRuns
extends RefCounted
## Runs of fish through the rivers (asked for by Kyle, 2026-12-24: "eels
## move between the rivers and the sea, and are a classic food for
## trapping").
##
## A species' "fish_run" (data/animals.json) is a time of year when far more of it
## is on the move in fresh water: the eel's silver eels heading down to the
## sea in autumn, most of all on dark, moonless nights, when Stone Age and
## later people set their eel traps and weirs across the rivers. In its run
## more of the species is found near a player in fresh water (max_near_mult)
## and fish traps there catch it more often (trap_mult), each at full only on
## nights darker than dark_moon (SkyLight.moon_lit) and at bright_share of it
## under a bright moon. Called from Animals.max_near_now and Traps.step.


## The run's settings for `species` ({} for one with no run).
static func run_of(species: String) -> Dictionary:
	return Animals.spec(species).get("fish_run", {})


## Is `species` running at game hour `h` (its months, any moon)?
static func running(species: String, h: float) -> bool:
	var r := run_of(species)
	return not r.is_empty() and FishWaters.in_months(r.get("months", [0, 0]), Calendar.month(h))


## How strongly it runs at hour h, 0 (not running) to 1 (a dark night in its
## months).
static func strength(species: String, h: float) -> float:
	if not running(species, h):
		return 0.0
	var r := run_of(species)
	var lit := SkyLight.moon_lit(SkyLight.moon_phase(h))
	return 1.0 if lit <= float(r.get("dark_moon", 0.35)) else float(r.get("bright_share", 0.4))


## The multiplier on `key` ("max_near_mult" or "trap_mult") for `species` at
## hour h in fresh water: 1 outside its run.
static func mult(species: String, h: float, key: String) -> float:
	var s := strength(species, h)
	if s <= 0.0:
		return 1.0
	return lerpf(1.0, float(run_of(species).get(key, 1.0)), s)


## Checks for a species' "fish_run" (GameData's validation).
static func validate(sp: String, r: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if (r.get("months", []) as Array).size() != 2:
		errors.append("animals.json %s: fish_run needs months [from, to]" % sp)
	for k in ["max_near_mult", "trap_mult"]:
		if float(r.get(k, 0.0)) < 1.0:
			errors.append("animals.json %s: fish_run %s must be 1 or more" % [sp, k])
	var b := float(r.get("bright_share", 0.4))
	if b < 0.0 or b > 1.0:
		errors.append("animals.json %s: fish_run bright_share must be in [0, 1]" % sp)
	return errors
