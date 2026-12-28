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
## (the F6 panel's "To the nearest sea shore", tests). The mainland's shore,
## never an island's (`nearest_island`).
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
				if Basins.sea_dist_at(p.x, p.y, s, false) > 4.0:
					break
				r += 4.0
			if r < Basins.CELL and world.in_map_xz(floori(p.x), floori(p.y)) and p.distance_to(from) < best_d:
				best_d = p.distance_to(from)
				best = p
	return best



## A place on the beach of the island nearest `from` (x, z), on the side
## facing `from`, or Vector2(INF, INF) with none within `reach` basins (the
## F6 panel's "To the nearest island", tests; Kyle, 2026-12-23).
static func nearest_island(world: VoxelWorld, from: Vector2, reach := 5) -> Vector2:
	var s := world.world_seed
	var b0 := Basins.cell_of(from.x, from.y)
	var best := Vector2(INF, INF)
	var best_d := INF
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			for c in Basins.islands_of(b0 + Vector2i(dx, dz), s):
				var mid := Vector2(c.x, c.y)
				if mid.distance_to(from) >= best_d + c.z * 2.0:
					continue
				# In from the sea toward the island's middle, to the first dry land.
				var dir := (mid - from).normalized() if from.distance_to(mid) > 1.0 else Vector2.RIGHT
				var p := mid - dir * c.z * 2.0
				for i in int(c.z * 2.0 / 2.0):
					if Basins.sea_dist_at(p.x, p.y, s) > 4.0:
						break
					p += dir * 2.0
				if world.in_map_xz(floori(p.x), floori(p.y)) and p.distance_to(from) < best_d:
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
	var spring := float(c.get("spring_range_m", 2.0))
	var neap := float(c.get("neap_range_m", 1.0))
	var phase := SkyLight.moon_phase(hours)
	var moon_angle := (hours / 24.0 - phase) * TAU   # the moon's hour angle
	var r := lerpf(neap, spring, 0.5 + 0.5 * cos(phase * 2.0 * TAU))
	return -0.5 * spring + 0.5 * r * cos(2.0 * moon_angle)


## Tell the world the tide (each frame, with Ice.refresh). In the running
## game the surface never jumps: when the clock does (a time skip), it rises
## or falls to its new height at catch_up_mps (Kyle, 2026-12-25: "rise and
## lower slowly instead of snapping to the next tide"). Everything that asks
## for the sea's surface reads this one height, so swimming, aiming and the
## drawn water agree on the way. The first call sets it at once.
static func refresh(world: VoxelWorld, hours: float) -> void:
	var to := 0.0 if Climate.is_fixed() else tide_m(hours)
	if world.tide_eases:
		var now := Time.get_ticks_usec()
		if world.tide_at_us >= 0:
			to = eased(world.tide_m, to, (now - world.tide_at_us) / 1000000.0)
		world.tide_at_us = now
	world.tide_m = to
	world.wave_hours = -1.0 if Climate.is_fixed() else hours   # and the waves (SeaWaves)
	if not Engine.has_meta(SeaWaves.WORLD_META) or (Engine.get_meta(SeaWaves.WORLD_META) as WeakRef).get_ref() != world:
		Engine.set_meta(SeaWaves.WORLD_META, weakref(world))   # the sea its animals ride (SeaWaves.lift_of)


## The sea's surface `real_s` real seconds after it stood at `from`, on its
## way to `to`: at most catch_up_mps (data/climate.json "tides"), slowing
## over the last stretch. The clock's own tide is far slower (about 4 mm a
## second, 4 cm while everyone sleeps), so it is followed without a lag.
## A long frame (loading) counts as a tenth of a second.
static func eased(from: float, to: float, real_s: float) -> float:
	var top := float(GameData.climate("tides").get("catch_up_mps", 0.06))
	var pace := minf(top, 0.03 + absf(to - from) * 0.25)
	return move_toward(from, to, pace * clampf(real_s, 0.0, 0.1))


## How far the tide runs up a river from the shore line (metres): the
## river's last reach lies at the sea's level (Basins.SEA_FLAT, from at
## least twice this far inland), and its water falls and rises with the
## sea, less and less the farther up, to nothing before the river's first
## step up (Kyle, 2026-12-23: the river stood a step above the sea at low
## water, ending in a wall).
const TIDE_REACH := 12.0


## The water a river's tidal reach keeps in its channel at low tide
## (metres), as the water shader draws it (its river_keeps_m).
const RIVER_KEEPS_M := 0.3


## How near the sea's shore the F3 screen shows the tide line (metres): a
## little past how far the tide runs up a river (TIDE_REACH).
const NEAR_SEA_M := 64.0


## The tide as a line for the F3 screen: how far the sea stands below high
## water now, and whether it is rising or falling (Kyle, 2026-12-24: after a
## time skip the sea looked as if it hadn't moved; high water comes round
## about every 12 and a half hours, so half a day's skip lands on the same level).
## With `at` (the player's x, z) the line is left out ("") more than
## NEAR_SEA_M from the shore, so an inland stream shows no tide (the Stone
## Age playtest, 2026-12-24).
static func debug_line(world: VoxelWorld, hours: float, at := Vector2(INF, INF)) -> String:
	if world != null and at.x != INF and shore_dist(world, at.x, at.y) > NEAR_SEA_M:
		return ""
	if world == null or Climate.is_fixed():
		return "Tide off"
	var now := world.tide_m if world.tide_eases else tide_m(hours)   # where it stands, on its way after a time skip
	var soon := tide_m(hours + 0.1)
	var way := "rising" if soon > now + 0.0005 else ("falling" if soon < now - 0.0005 else "turning")
	return "Tide %s below high water, %s" % [Units.length(-now, 2), way]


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
## lies at the sea's level (tide_share), where the river never falls below
## RIVER_KEEPS_M of water (a 2 m tide would bare its bed while the shader
## still draws it running); nothing in other fresh water.
## Cheap when the tide is at its top.
##
## A storm surge's water (StormSurge) is laid in whole cells and stands at
## the surge's own height, whatever those cells' top. With `generated` the
## answer counts from the generated top instead, reading no block: up as well
## as down.
static func surface_shift(world: VoxelWorld, x: float, z: float, generated := false) -> float:
	if world == null:
		return 0.0
	if StormSurge.up(world):
		var lift := StormSurge.lift_m(world, x, z)
		if generated:
			if lift > 0.0 and world.water_surface(floori(x), floori(z)) == Basins.SEA_LEVEL and Basins.sea_dist_at(x, z, world.world_seed) < 0.0:
				return world.tide_m + lift
		else:
			var over := StormSurge.over_m(world, x, z)
			if over > 0.0:
				return world.tide_m + lift - over
			if lift > 0.0 and Basins.sea_dist_at(x, z, world.world_seed) < 0.0:
				return minf(0.0, world.tide_m + lift)
	if world.tide_m >= -0.001:
		return 0.0
	var d := Basins.sea_dist_at(x, z, world.world_seed)
	if d < 0.0:
		return world.tide_m
	if d < TidePools.CAVE_REACH_M and TidePools.cave_sea(world, floori(x), floori(z)):
		return world.tide_m   # a sea cave takes the whole tide (TidePools)
	if d >= TIDE_REACH or world.water_surface(floori(x), floori(z)) != Basins.SEA_LEVEL:
		return 0.0
	# A tide pool keeps its water whatever the tide (TidePools). Asked of its
	# block column, as the generator laid it: by the shore distance at (x, z)
	# itself a pool's edges fell outside the pools' band and took the tide,
	# so weed there lay over and a crab was stranded in a full pool (Kyle,
	# 2026-12-28).
	if d < TidePools.CAVE_REACH_M and TidePools.at(world, floori(x), floori(z)):
		return 0.0
	if SeaPlaces.in_lagoon(world, x, z):
		return 0.0   # a lagoon behind its bar takes no tide (SeaPlaces)
	var deep := maxf(0.5, float(Basins.SEA_LEVEL - world.gen_height(floori(x), floori(z))))
	return maxf(world.tide_m * tide_share(d), RIVER_KEEPS_M - deep)


## Is the water cell (micro mx, my, mz) still under the sea's surface at
## the tide now? The sea's top cells stand empty when the tide is out, as
## far down as it has fallen: they are still water in the world, but
## nothing treats them as water (aiming, animals, plants; Kyle,
## 2026-12-23: crabs and seaweed were left sitting on the dry flats).
## True for fresh water and whenever the tide is in. The caller has seen
## that the cell is water.
static func water_left(world: VoxelWorld, mx: int, my: int, mz: int) -> bool:
	if world == null or (world.tide_m >= -0.001 and not StormSurge.up(world)):
		return true
	var top := my
	var fall := ceili(-world.tide_m * 2.0)   # the cells the tide has fallen
	if StormSurge.up(world):
		fall += int(StormSurge.cfg()["max_cells"])   # and those a surge's water may stand below its cells' top
	while top - my < fall and world.get_micro(mx, top + 1, mz) == VoxelDefs.WATER:
		top += 1
	if top - my >= fall:
		return true   # more water over it than the tide has taken
	var shift := surface_shift(world, (mx + 0.5) * 0.5, (mz + 0.5) * 0.5)
	return (my + 0.5) * 0.5 < (top + 1) * 0.5 + shift


## The water over `pos` (metres): [at high water (its blocks), now (the
## tide)]. [0, 0] where no water stands over it.
static func depth_over(world: VoxelWorld, pos: Vector3) -> Vector2:
	var mx := floori(pos.x * 2.0)
	var mz := floori(pos.z * 2.0)
	var my := floori(pos.y * 2.0 + 0.1)
	if world == null or world.get_micro(mx, my, mz) != VoxelDefs.WATER:
		return Vector2.ZERO
	var top := my
	while top - my < 16 and world.get_micro(mx, top + 1, mz) == VoxelDefs.WATER:
		top += 1
	var high := (top + 1) * 0.5 - pos.y
	return Vector2(high, maxf(0.0, high + surface_shift(world, pos.x, pos.z)))


## depth_over from the generator's column data, with no block read: for
## drawing, which reaches land no one has filled yet (reading a block there
## fills its chunk column on the calling thread; flying along a coast at
## low water held frames 30 to 390 ms a tile of seaweed, Kyle, 2026-12-23).
## It doesn't see water a player has dammed or let in.
static func depth_generated(world: VoxelWorld, pos: Vector3) -> Vector2:
	if world == null:
		return Vector2.ZERO
	var top := world.water_surface(floori(pos.x), floori(pos.z))
	var high := float(top + 1) - pos.y
	if top < 0 or high <= 0.0:
		return Vector2.ZERO
	return Vector2(high, maxf(0.0, high + surface_shift(world, pos.x, pos.z, true)))


## Does this plant lie over when the tide leaves it ("low_tide_lies")?
static func tide_plant(e: Dictionary) -> bool:
	return bool(GameData.plant(str(e.get("species", ""))).get("low_tide_lies", false))


## How high (metres over its foot) a sea plant with "low_tide_lies"
## (data/plants.json) can stand now: the water over it, less a hand so it
## stays under the ripples, 0 out of the water, INF for any other plant.
## Seaweed is held up by the water and goes no higher than its surface: what
## would reach above lies along the surface, and out of the water it lies
## on the bed (Kyle, 2026-12-23: "make the plants lay down that are not in
## the water anymore", and 2026-12-24: "the plants should stay at the top
## of the water not past it"). The same at any tide.
## A hand and a half under, not a few centimetres: the views redraw seaweed
## only each tenth of a metre the tide moves, and the swell's troughs dip
## the surface, so a canopy laid just under it stood out on top of the
## water while the tide fell (Kyle, 2026-12-28: "make it be like the other
## ones under the water barely").
const PLANT_UNDER_M := 0.25


static func plant_reach(world: VoxelWorld, e: Dictionary) -> float:
	if world == null or not tide_plant(e):
		return INF
	# From the column data, never the blocks: drawing reaches land no one
	# has filled, and a block read there fills it on the spot.
	return reach_in(depth_generated(world, e["pos"]).y)


## Water shallower than this holds seaweed up not at all: it lies flat on
## the bed, as it does on the flats (Kyle, 2026-12-26: eelgrass stood up a
## hand high on bare sand at low tide, where the tide left a film the water
## doesn't draw, then "spawned in when the water came back").
const PLANT_DRY_M := 0.2
## From PLANT_DRY_M up to here it rises with the water, so the tide lifts
## it smoothly instead of all at once; deeper, it stands PLANT_UNDER_M
## under the surface.
const PLANT_FLOAT_M := 0.6


## How high (metres) seaweed stands in `depth` metres of water (plant_reach).
static func reach_in(depth: float) -> float:
	if depth <= PLANT_DRY_M:
		return 0.0
	if depth < PLANT_FLOAT_M:
		return (depth - PLANT_DRY_M) / (PLANT_FLOAT_M - PLANT_DRY_M) * (PLANT_FLOAT_M - PLANT_UNDER_M)
	return depth - PLANT_UNDER_M


## How far a plant `height_m` tall that may stand only `reach` metres high
## (plant_reach) is laid over, 0 standing to 1 flat: for a far sprite
## (lean_basis), which tips as a whole so its top meets the water.
static func plant_lean(reach: float, height_m: float) -> float:
	if height_m <= 0.01 or reach >= height_m:
		return 0.0
	return clampf(acos(clampf(reach / height_m, 0.0, 1.0)) / 1.5, 0.0, 1.0)


## The basis of a plant drawn leaning over by `lean` (plant_lean), about
## its foot: its height is laid along the ground in the way `yaw` faces
## while its width stays flat on the bed (a shear, not a turn: a turn would
## stand a wide frond's breadth up on edge like a fan; Kyle, 2026-12-23:
## "these plants need to lay down more flat"). At 1 it lies flat.
static func lean_basis(b: Basis, yaw: float, lean: float) -> Basis:
	if lean <= 0.0:
		return b
	var a := lean * 1.5
	var along := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var up := along * sin(a) + Vector3.UP * cos(a)
	return Basis(Vector3.RIGHT, up, Vector3.BACK) * b
