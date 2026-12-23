class_name Sea
extends RefCounted
## The sea (asked for by Kyle, 2026-12-23; questions 2450 and 2452; first
## draft). Some drainage basins are sea (`Basins.is_sea`): a sheet of salt
## water at `Basins.SEA_LEVEL` with a winding shore (`Basins.sea_dist`), a
## sand beach along it, and the rivers and lake outflows of the land round
## it running into it through widening mouths. The generator lays it
## (`WorldGenerator._column_data`); this file answers what the rest of the
## game asks about it. Sea water is salt water: too salty to drink, drawn
## as weak brine (`Salt`) that boils down to salt.

## Is block column (x, z) out at sea (from the seed alone)?
static func at(world: VoxelWorld, x: int, z: int) -> bool:
	return world != null and Basins.sea_dist_at(x + 0.5, z + 0.5, world.world_seed) < 0.0


## Metres from (x, z) to the sea's shore (below 0 out at sea; INF with no
## sea within a basin or so).
static func shore_dist(world: VoxelWorld, x: float, z: float) -> float:
	return Basins.sea_dist_at(x, z, world.world_seed)


## A place on the beach of the sea nearest `from` (x, z), a few metres up
## from the water, or Vector2(INF, INF) with no sea within `reach` basins
## (the F6 panel's "To the nearest sea shore", tests).
static func nearest_shore(world: VoxelWorld, from: Vector2, reach := 5) -> Vector2:
	var s := world.world_seed
	var b0 := Basins.cell_of(from.x, from.y)
	var best := Vector2(INF, INF)
	var best_d := INF
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var b := b0 + Vector2i(dx, dz)
			if not Basins.is_sea(b, s):
				continue
			var lk := Basins.lake(b, s)
			var c := Vector2(lk.x, lk.y)
			if c.distance_to(from) >= best_d + lk.z + Basins.SEA_WOBBLE:
				continue
			# Out from the sea's middle toward `from`, to the first dry land.
			var dir := (from - c).normalized() if from.distance_to(c) > 1.0 else Vector2.RIGHT
			var r := 0.0
			var p := c
			while r < Basins.CELL:
				p = c + dir * r
				if Basins.sea_dist_at(p.x, p.y, s) > 4.0:
					break
				r += 4.0
			if r < Basins.CELL and world.in_map_xz(floori(p.x), floori(p.y)) and p.distance_to(from) < best_d:
				best_d = p.distance_to(from)
				best = p
	return best


## Does the sea at shore distance `d` (below 0 out at sea) and row z stay
## open water in the cold (Kyle, question 2455)? Salt water freezes late:
## everywhere but a strip by the shore in the far north
## (data/climate.json winter "sea_ice_lat_deg", "sea_ice_shore_m"). False on
## land and fresh water. Static, from the place alone.
## Even there only parts of the shore can freeze (Kyle, 2026-12-23: "only a
## chance for parts to freeze in the winter"): patches along it, about
## "sea_ice_share" of its length, from the place alone (given x).
static func open_at_dist(d: float, z: float, x := NAN) -> bool:
	if d >= 0.0:
		return false
	var c := Snow.cfg()
	if WorldGenerator.latitude_deg(z) < float(c.get("sea_ice_lat_deg", 15.0)) \
			or d < -float(c.get("sea_ice_shore_m", 40.0)):
		return true
	if is_nan(x):
		return false
	# A slow wave along the coast, 0 to 1: the lowest share of it freezes.
	var v := 0.5 + 0.3 * sin(x * 0.013 + 1.7 * sin(z * 0.007)) + 0.2 * sin(z * 0.019 + x * 0.005 + 2.1)
	return v > float(c.get("sea_ice_share", 0.5))


## Is the water of block column (x, z) sea that never freezes over?
static func ice_free(world: VoxelWorld, x: int, z: int) -> bool:
	return world != null and open_at_dist(Basins.sea_dist_at(x + 0.5, z + 0.5, world.world_seed), z + 0.5, x + 0.5)


## The tide (decided by Kyle, questions 2505 and 2456; data/climate.json
## "tides"): how far the sea's surface stands below its generated level at
## a game time (0 or less, metres). High water comes twice each time the
## moon goes round the sky, when the moon is highest and lowest
## (SkyLight.moon_phase: the moon trails the sun by its phase). At full and
## new moon it moves the whole spring range, at the half moons only the
## neap range, about the middle. The same for every player: only the clock.
static func tide_m(hours: float) -> float:
	var c := GameData.climate("tides")
	var spring := float(c.get("spring_range_m", 1.0))
	var neap := float(c.get("neap_range_m", 0.5))
	var phase := SkyLight.moon_phase(hours)
	var moon_angle := (hours / 24.0 - phase) * TAU   # the moon's hour angle
	var r := lerpf(neap, spring, 0.5 + 0.5 * cos(phase * 2.0 * TAU))
	return -0.5 * spring + 0.5 * r * cos(2.0 * moon_angle)


## Tell the world the tide (each frame, with Ice.refresh).
static func refresh(world: VoxelWorld, hours: float) -> void:
	world.tide_m = 0.0 if Climate.is_fixed() else tide_m(hours)


## How far the tide runs up a river from the shore line (metres): the
## river's last reach lies at the sea's level (Basins.SEA_FLAT, from at
## least twice this far inland), and its water falls and rises with the
## sea, less and less the farther up, to nothing before the river's first
## step up (Kyle, 2026-12-23: the river stood a step above the sea at low
## water, ending in a wall).
const TIDE_REACH := 12.0


## The share of the tide that water at the sea's level takes at shore
## distance `d` (below 0 out at sea): all of it at sea, fading to none
## TIDE_REACH up a river. Water above the sea's level takes none.
static func tide_share(d: float) -> float:
	return 1.0 if d <= 0.0 else 1.0 - smoothstep(0.0, TIDE_REACH, d)


## The flow map's alpha for fresh water at the sea's level at shore
## distance `d` (0 or more): 255 for no tide, down to 192 for all of it
## (the water shader reads the tide's share from it; under 192 is the sea).
static func tide_alpha(d: float) -> int:
	return 255 - int(round(63.0 * tide_share(d)))


## How far the water's surface at (x, z) (metres) stands off its blocks'
## top: the tide out at sea and, fading, up the last reach of a river that
## lies at the sea's level (tide_share); nothing in other fresh water.
## Cheap when the tide is at its top.
static func surface_shift(world: VoxelWorld, x: float, z: float) -> float:
	if world == null or world.tide_m >= -0.001:
		return 0.0
	var d := Basins.sea_dist_at(x, z, world.world_seed)
	if d < 0.0:
		return world.tide_m
	if d >= TIDE_REACH or world.water_surface(floori(x), floori(z)) != Basins.SEA_LEVEL:
		return 0.0
	return world.tide_m * tide_share(d)
