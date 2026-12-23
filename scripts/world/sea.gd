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
