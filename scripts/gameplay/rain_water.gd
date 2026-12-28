class_name RainWater
extends RefCounted
## Rain watering tilled plots (asked for by Block, 2026-12-28). Numbers in
## data/soil.json "rain_water".
##
## Stateless like the weather: what rain has left in a plot is worked out
## from the weather of the hours before, so nothing is saved, land that
## wasn't loaded while it rained is just as wet, and co-op clients read the
## same plot as the host. Rain fills a bucket hour by hour that dries like
## poured water (farming "wet_half_h"). It tops a plot up to "top" moisture
## and never past it, so it can't drown a crop. Snow doesn't water, and
## anything overhead that covers keeps the rain off (judged as the plot is
## now: the weather is remembered, a roof that has since come down isn't).

const META := "rain_water_cache"
## Hours of rain kept before the cache starts again (a few fields over a few
## days).
const CACHE_MAX := 20000


static func cfg() -> Dictionary:
	return GameData.soil_cfg().get("rain_water", {})


## Whether rain reaches the plot at block `b`.
static func open_sky(world: VoxelWorld, b: Vector3i) -> bool:
	# Asked from inside the plot block, so a block set right on it covers it.
	return Weather.exposed(world, Vector3(b.x + 0.5, b.y + 0.5, b.z + 0.5))


## What rain adds at game time `hours` to a plot already `already` moist
## (the ground and poured water).
static func adds(a: GameAuthority, b: Vector3i, already: float, hours: float) -> float:
	var room := float(cfg().get("top", 0.55)) - already
	if room <= 0.0:
		return 0.0
	return minf(water(a, b, hours), room)


## The rain still in the plot's soil at game time `hours`, 0 to "max".
static func water(a: GameAuthority, b: Vector3i, hours: float) -> float:
	if Climate.is_fixed() or not open_sky(a.world, b):
		return 0.0
	var c := cfg()
	var per_h := float(c.get("wet_per_h", 0.1))
	var cap := float(c.get("max", 0.3))
	var half := maxf(0.01, float(Farming.cfg().get("wet_half_h", 24.0)))
	var cell := Vector2i(b.x >> 4, b.z >> 4)
	var now := floori(hours)
	var keep := pow(0.5, 1.0 / half)
	var w := 0.0
	for h in range(now - int(c.get("lookback_h", 96)), now):
		w = minf(w * keep + rain(a.world, cell, h) * per_h, cap)
	var part := hours - float(now)
	return minf(w * pow(0.5, part / half) + rain(a.world, cell, now) * per_h * part, cap)


## Rain (0-1, never snow) over column `cell` (16 m) in the game hour starting
## at `hour`. Kept, since each plot of a field asks for the same days.
static func rain(world: VoxelWorld, cell: Vector2i, hour: int) -> float:
	var st := _state(world)
	var rains: Dictionary = st["rain"]
	var key := Vector3i(cell.x, hour, cell.y)
	if rains.has(key):
		return float(rains[key])
	var places: Dictionary = st["place"]
	if not places.has(cell):
		places[cell] = Weather.place(world, Vector3(cell.x * 16 + 8, 0.0, cell.y * 16 + 8))
	var where: Dictionary = places[cell]
	var mid := float(hour) + 0.5
	var p := Weather.precip(mid, where)
	if p > 0.0 and Climate.air_c(mid, float(where["lat"]), float(where["cool"])) < float(Weather.cfg()["snow_below_c"]):
		p = 0.0
	if rains.size() >= CACHE_MAX:
		rains.clear()
	rains[key] = p
	return p


## A line for the plot's reading: rain has wetted it, or a roof keeps it
## off. "" otherwise (and always in a fixed climate).
static func note(a: GameAuthority, b: Vector3i, already: float) -> String:
	if Climate.is_fixed():
		return ""
	if not open_sky(a.world, b):
		return "A roof keeps the rain off it."
	if adds(a, b, already, a.clock.hours) >= float(cfg().get("show_min", 0.02)):
		return "Rain has watered it."
	return ""


## Shared through Engine metadata (static vars can be re-initialised), and
## started again when the world, seed or F6 weather changes.
static func _state(world: VoxelWorld) -> Dictionary:
	var key := [world.get_instance_id(), Climate.weather_seed(), Climate.weather_override()]
	var st: Dictionary = Engine.get_meta(META) if Engine.has_meta(META) else {}
	if st.get("key", []) != key:
		st = {"key": key, "place": {}, "rain": {}}
		Engine.set_meta(META, st)
	return st
