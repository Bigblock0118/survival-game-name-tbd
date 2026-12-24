class_name SeaSurfacing
extends RefCounted
## Sea animals that breathe air rise to the surface now and then (asked for
## by Kyle, 2026-12-24: "porpoises and dolphins: pods that surface in deeper
## water"). A species with "surfaces" {"every_s": [min, max], "up_s"} in
## data/animals.json keeps to its swimming depth (FishHabits) and, every
## every_s seconds (its own interval, from its id), comes up for up_s seconds
## with its back and fin out of the water. The time is the game clock's,
## counted in the real seconds a game day takes, so a save or a co-op client
## sees the same roll. Called from Animals.step; it only changes the height.
##
## Also `in_months`, the months a species is about in ("months" [from, to],
## counted from early spring as 0, as in PlantGrowth; wrapping past the
## year's end): the basking shark only from late spring to early autumn.

## How far under the surface a surfaced animal's middle keeps (metres):
## enough that its middle stays in the water's top cell, so its back and fin
## show over it.
const UNDER_M := 0.1


## Seconds of play on the game clock (a game day is REAL_SECONDS_PER_DAY).
static func clock_s(hours: float) -> float:
	return hours * GameClock.REAL_SECONDS_PER_DAY / 24.0


## Is the animal with this id and "surfaces" spec up at the surface at game
## hour `hours`?
static func up(id: int, sf: Dictionary, hours: float) -> bool:
	var ev: Array = sf.get("every_s", [20.0, 20.0])
	var period := lerpf(float(ev[0]), float(ev[ev.size() - 1]), WorldGenerator.hash3(id, 0, 0, 7731))
	var offset := WorldGenerator.hash3(id, 1, 0, 7731) * period
	return fposmod(clock_s(hours) + offset, period) < float(sf.get("up_s", 1.5))


## Set a surfacing animal's height: at the surface while it is up, at its
## swimming depth otherwise. Nothing for other species.
static func step(a: GameAuthority, e: Dictionary) -> void:
	var s := Animals.spec(e["species"])
	if not s.has("surfaces") or str(s.get("habitat", "")) != "water":
		return
	var pos: Vector3 = e["pos"]
	var wh := FishHabits.water_here(a, pos.x, pos.z, pos.y + 1.0)
	if wh.x <= 0.6:
		return   # too little water to rise and dive in: keep the height it has
	var is_up := up(int(e.get("id", 0)), s["surfaces"], a.clock.hours)
	var y := wh.y + wh.x - UNDER_M
	if not is_up:
		y = wh.y + wh.x * clampf(FishHabits.swim_share(e["species"], a.clock.hour_of_day()), 0.05, 0.9)
	if absf(y - pos.y) < 0.02:
		return
	var np := Vector3(pos.x, y, pos.z)
	if not Animals._water_at(a, np):
		return   # the tide's top cell has gone: stay where it is
	e["pos"] = np
	a.entities.moved(int(e["id"]))


## Is month m (0 = early spring ... 11) inside [from, to], wrapping past the
## year's end?
static func in_months(range_m: Array, m: int) -> bool:
	var from := int(range_m[0])
	var to := int(range_m[range_m.size() - 1])
	if from <= to:
		return m >= from and m <= to
	return m >= from or m <= to
