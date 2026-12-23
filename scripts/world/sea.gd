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
static func open_at_dist(d: float, z: float) -> bool:
	if d >= 0.0:
		return false
	var c := Snow.cfg()
	return WorldGenerator.latitude_deg(z) < float(c.get("sea_ice_lat_deg", 15.0)) \
		or d < -float(c.get("sea_ice_shore_m", 40.0))


## Is the water of block column (x, z) sea that never freezes over?
static func ice_free(world: VoxelWorld, x: int, z: int) -> bool:
	return world != null and open_at_dist(Basins.sea_dist_at(x + 0.5, z + 0.5, world.world_seed), z + 0.5)
