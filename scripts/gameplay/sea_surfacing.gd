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
	if (not s.has("surfaces") and not s.has("cruises")) or str(s.get("habitat", "")) != "water":
		return
	var pos: Vector3 = e["pos"]
	var wh := FishHabits.water_here(a, pos.x, pos.z, pos.y + 1.0)
	if wh.x <= 0.6:
		return   # too little water to rise and dive in: keep the height it has
	var y := 0.0
	if s.has("cruises"):
		y = cruise_y(e["species"], wh)
	else:
		var is_up := up(int(e.get("id", 0)), s["surfaces"], a.clock.hours)
		y = wh.y + wh.x - UNDER_M
		if not is_up:
			y = wh.y + wh.x * clampf(FishHabits.swim_share(e["species"], a.clock.hour_of_day()), 0.05, 0.9)
	if absf(y - pos.y) < 0.02:
		return
	var np := Vector3(pos.x, y, pos.z)
	if not Animals._water_at(a, np):
		return   # the tide's top cell has gone: stay where it is
	e["pos"] = np
	a.entities.moved(int(e["id"]))



## A species that cruises just under the surface ("cruises" {"under_m",
## "leg_m"}: the basking shark, Kyle, 2026-12-26: "basking shark is just
## sitting at the top of the water"): its middle keeps under_m under the
## surface now, which the tide moves, so only its dorsal fin and the tip of
## its tail show; never lower than half its height off the bed. wh is
## FishHabits.water_here: Vector2(depth, bed).
static func cruise_y(species: String, wh: Vector2) -> float:
	var c: Dictionary = Animals.spec(species).get("cruises", {})
	var half := float(Animals.spec(species).get("size", [1.0, 1.0, 1.0])[1]) * 0.5
	return maxf(wh.y + wh.x - float(c.get("under_m", 0.7)), wh.y + half)


## How far a cruising animal swims on each leg (metres): Vector2(min, max),
## or Vector2.ZERO for a species that doesn't cruise.
static func cruise_leg(species: String) -> Vector2:
	var c: Dictionary = Animals.spec(species).get("cruises", {})
	if c.is_empty():
		return Vector2.ZERO
	var lm: Array = c.get("leg_m", [10.0, 30.0])
	return Vector2(float(lm[0]), float(lm[lm.size() - 1]))
