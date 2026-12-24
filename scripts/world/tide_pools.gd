class_name TidePools
extends RefCounted
## Rock shelves and tide pools along the sea's low shores (asked for by Kyle,
## 2026-12-24, question 4957: "tide pools on rock shelves with small shore
## life"; first draft).
##
## Some stretches of the low coast (a share SHARE of it, in stretches about
## CELL_M long, from the seed alone) are bare rock instead of a sand beach:
## a shelf. Its seaward part (out to SHELF_OUT_M) lies a metre under high
## water, so the low spring tides bare it; its landward part (SHELF_IN_M)
## lies at high water, level with the sea at the top of the tide. Hollows in
## that landward part hold sea water at high-water level whatever the tide:
## the pools. They take no tide (the flow map marks them still,
## `ChunkRenderer`; `Sea.surface_shift` gives them none), are salt like the
## sea (`Salt`), and hold weed and shore crabs (`GenPlacement`, a plant's
## "pools" density). Pure functions of the seed and position, safe on the
## generator's worker threads.

const SHARE := 0.3           # of the low coast that is a rock shelf
const ROCKY_FROM := 0.627    # rocky() above this on SHARE of the shore (the smoothed noise has few extremes)
const CELL_M := 96.0         # stretches of shore vary over about this far
const SHELF_OUT_M := 6.0     # the shelf runs this far out under the sea
const SHELF_IN_M := 9.0      # and this far in from the shore line
const OUT_DEPTH := 1.0       # its seaward part lies this deep at high water (a whole block: there is no rock bed half state), bared at spring lows
const POOL_FROM_M := 4.5     # pools lie this far in from the shore line: the flow map marks rock within ChunkRenderer.SEA_EDGE_M as sea, and the shader reads it smoothed, so a pool nearer would be drawn half lowered at low water
const POOL_TO_M := 8.5       # to this far in
const POOL_CELL := 5         # a pool in a cell of this many blocks, or none
const POOL_CHANCE := 0.55
const POOL_R := Vector2(1.0, 2.2)   # its radius, m
const POOL_DEPTH := 1.0     # its depth, m (a whole block: a half-block bed would need a rock half state)
const SALT := 49570


## How rocky the shore is round (x, z), 0 to 1 (value noise over CELL_M
## cells, smoothed).
static func rocky(x: float, z: float, sd: int) -> float:
	var gx := x / CELL_M
	var gz := z / CELL_M
	var ix := floori(gx)
	var iz := floori(gz)
	var fx := gx - ix
	var fz := gz - iz
	fx = fx * fx * (3.0 - 2.0 * fx)
	fz = fz * fz * (3.0 - 2.0 * fz)
	var a := WorldGenerator.hash3(ix, SALT, iz, sd)
	var b := WorldGenerator.hash3(ix + 1, SALT, iz, sd)
	var c := WorldGenerator.hash3(ix, SALT, iz + 1, sd)
	var d := WorldGenerator.hash3(ix + 1, SALT, iz + 1, sd)
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fz)


## Is (x, z) on a rock shelf, `sdist` from the shore (below 0 at sea)?
static func shelf(x: float, z: float, sd: int, sdist: float) -> bool:
	if sdist < -SHELF_OUT_M or sdist > SHELF_IN_M:
		return false
	return rocky(x, z, sd) > ROCKY_FROM


## The depth of the pool at block column (x, z) in metres (0: none), the
## column `sdist` from the shore. Only on a shelf, between POOL_FROM_M and
## POOL_TO_M in from the shore line.
static func pool_depth(x: int, z: int, sd: int, sdist: float) -> float:
	if sdist < POOL_FROM_M or sdist > POOL_TO_M or not shelf(x + 0.5, z + 0.5, sd, sdist):
		return 0.0
	var cx := floori(float(x) / POOL_CELL)
	var cz := floori(float(z) / POOL_CELL)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var kx := cx + dx
			var kz := cz + dz
			if WorldGenerator.hash3(kx, SALT + 1, kz, sd) > POOL_CHANCE:
				continue
			var px := (kx + 0.2 + 0.6 * WorldGenerator.hash3(kx, SALT + 2, kz, sd)) * POOL_CELL
			var pz := (kz + 0.2 + 0.6 * WorldGenerator.hash3(kx, SALT + 3, kz, sd)) * POOL_CELL
			var r := lerpf(POOL_R.x, POOL_R.y, WorldGenerator.hash3(kx, SALT + 4, kz, sd))
			var d := Vector2(x + 0.5 - px, z + 0.5 - pz).length()
			if d < r:
				return POOL_DEPTH
	return 0.0


## Is block column (x, z) a tide pool's water in `world`?
static func at(world: VoxelWorld, x: int, z: int) -> bool:
	if world == null:
		return false
	var sdist := Basins.sea_dist_at(x + 0.5, z + 0.5, world.world_seed)
	return pool_depth(x, z, world.world_seed, sdist) > 0.0
