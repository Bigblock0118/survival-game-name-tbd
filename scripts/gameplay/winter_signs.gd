class_name WinterSigns
extends RefCounted
## The signs that winter is coming (docs/design/first-winter.md; Block,
## 2026-12-28, approved as a short spec 2026-12-29): frost on the ground when
## the air is near freezing, geese flying south in late autumn (a sign only:
## grey geese stay on the shores, Block 2026-12-29), a thought when looking at
## the sky and a word from camp people. No day count (question 116503).
## Worked out from the clock, so nothing is saved and co-op players see the
## same. Numbers and lines in data/climate.json "winter_signs".
## A fixed climate (tests) shows none of it.

const AUTUMN := 2   # Calendar.season_index


static func cfg(part: String) -> Variant:
	return GameData.climate("winter_signs")[part]


## How white the ground is, 0 to 1: none above `at_c`, full at `full_c`, and
## none while it rains (falling snow leaves it: the ground is white anyway).
## It comes on in the night and goes as the morning warms.
static func frost(hours: float, lat := 0.0, cool := 0.0) -> float:
	if Climate.is_fixed():
		return 0.0
	var c: Dictionary = cfg("frost")
	var air := Climate.air_c(hours, lat, cool)
	var k := clampf((float(c["at_c"]) - air) / (float(c["at_c"]) - float(c["full_c"])), 0.0, 1.0)
	var raining := air > float(GameData.climate("weather")["snow_below_c"]) and float(Weather.at(hours)["precip"]) > float(c["dry_below"])
	if k <= 0.0 or raining:
		return 0.0
	return k


## 0 early, 1 mid, 2 late autumn; -1 in the other seasons.
static func autumn_part(hours: float) -> int:
	if Climate.is_fixed() or Calendar.season_index(hours) != AUTUMN:
		return -1
	return Calendar.month(hours) % int(Calendar.cfg()["months_per_season"])


## The skein overhead now, or {}: {"t": 0 to 1 along its way, "birds",
## "key": one number per passing, the same for every player}.
static func geese(hours: float) -> Dictionary:
	if autumn_part(hours) != 2:
		return {}
	var c: Dictionary = cfg("geese")
	var into := fposmod(Calendar.day_of_year(hours), Calendar.month_days())   # days into late autumn
	if into >= float(c["days"]):
		return {}
	var day := floori(hours / 24.0)
	var tod := fposmod(hours, 24.0)
	var long := float(c["pass_h"])
	var passes: Array = c["passes_h"]
	for i in passes.size():
		var key := day * 8 + i
		var start := float(passes[i]) + WorldGenerator.hash3(key, 0, 0, 7301)   # up to an hour late
		if tod >= start and tod < start + long:
			var n: Array = c["birds"]
			var birds := int(n[0]) + int(WorldGenerator.hash3(key, 1, 0, 7302) * float(int(n[1]) - int(n[0]) + 1))
			return {"t": (tod - start) / long, "birds": birds, "key": key}
	return {}


## The thought for looking up at the sky in autumn, "" otherwise.
static func sky_thought(hours: float) -> String:
	var p := autumn_part(hours)
	return "" if p < 0 else str((cfg("sky") as Array)[p])


## What camp people add when traded with in autumn, "" otherwise.
static func camp_talk(hours: float) -> String:
	var p := autumn_part(hours)
	return "" if p < 0 else str((cfg("talk") as Array)[p])
