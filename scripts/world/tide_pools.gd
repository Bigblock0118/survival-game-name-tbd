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
##
## Low sea cliffs (question 4957 and 4956; the coordinator's pick for Kyle,
## 2026-12-24, so that sea caves and bird cliffs have cliffs near the start):
## part of the rocky shore (cliff_h, CLIFF_FROM of a second noise) rises as
## a cliff CLIFF_H high instead of the shelf's flat, from a foot ledge
## CLIFF_FOOT_M wide at high water, falling back to the land behind it. No
## pools on a cliff, and its foot lies CLIFF_FOOT_DEPTH under the sea. Sea
## caves are cut into the cliffs at high-water level by `Caves` (`_sea_caves`):
## their floors hold sea water that takes the whole tide, flooded at high
## water and bared at low (`cave_sea`).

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
const CLIFF_CELL := 64.0          # cliffs come and go along the rocky shore over about this far
const CLIFF_FROM := 0.5           # the second noise above this makes a rocky stretch a cliff
const CLIFF_H := Vector2(5.0, 12.0)   # a cliff's height over high water, m
const CLIFF_MIN := 2.0            # lower than this (at a cliff's ends) it is a plain shelf
const CLIFF_FOOT_M := 1.0         # the ledge at its foot, at high water, this far in from the shore line
const CLIFF_TOP_M := 14.0         # its top stays level this far in from the shore line
const CLIFF_FALL := 0.25          # then falls this many metres a metre till it meets the land
const CLIFF_BARE_M := 4.0         # its lip is bare rock this far in
const CLIFF_FOOT_DEPTH := 2.0     # the sea lies this deep at its foot
const CLIFF_RIVER_M := Vector2(8.0, 30.0)   # no cliff nearer a river, stream or pond than x, full height from y
const CAVE_REACH_M := 30.0        # sea cave water lies within this far of the shore
# Nest ledges for bird cliffs (Kyle, question 4956): part way down some high
# cliffs, too far above the foot to walk to, within a rope ladder of the top.
const LEDGE_CELL := 24.0          # ledges come and go along a cliff over about this far
const LEDGE_FROM := 0.55          # a third noise above this cuts a ledge
const LEDGE_MIN_H := 7.0          # only in a cliff this high over high water
const LEDGE_DROP := 3             # the ledge lies this far under the cliff's top (a rope ladder reaches 4)
const LEDGE_IN_M := 2.0           # and runs this far in from the face


## How rocky the shore is round (x, z), 0 to 1 (value noise over CELL_M
## cells, smoothed).
static func rocky(x: float, z: float, sd: int) -> float:
	return _vnoise(x, z, sd, CELL_M, SALT)


## Smoothed value noise over cells of `cell` metres, 0 to 1.
static func _vnoise(x: float, z: float, sd: int, cell: float, salt: int) -> float:
	var gx := x / cell
	var gz := z / cell
	var ix := floori(gx)
	var iz := floori(gz)
	var fx := gx - ix
	var fz := gz - iz
	fx = fx * fx * (3.0 - 2.0 * fx)
	fz = fz * fz * (3.0 - 2.0 * fz)
	var a := WorldGenerator.hash3(ix, salt, iz, sd)
	var b := WorldGenerator.hash3(ix + 1, salt, iz, sd)
	var c := WorldGenerator.hash3(ix, salt, iz + 1, sd)
	var d := WorldGenerator.hash3(ix + 1, salt, iz + 1, sd)
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fz)


## Is (x, z) on a rock shelf, `sdist` from the shore (below 0 at sea)?
static func shelf(x: float, z: float, sd: int, sdist: float) -> bool:
	if sdist < -SHELF_OUT_M or sdist > SHELF_IN_M:
		return false
	return rocky(x, z, sd) > ROCKY_FROM


## The pool laid out in cell (kx, kz) of POOL_CELL blocks: Vector3(x, z,
## radius), radius 0 for none. Only its columns that lie on a shelf at the
## right distance from the shore hold water (`pool_depth`).
static func pool_in_cell(kx: int, kz: int, sd: int) -> Vector3:
	if WorldGenerator.hash3(kx, SALT + 1, kz, sd) > POOL_CHANCE:
		return Vector3.ZERO
	return Vector3((kx + 0.2 + 0.6 * WorldGenerator.hash3(kx, SALT + 2, kz, sd)) * POOL_CELL,
		(kz + 0.2 + 0.6 * WorldGenerator.hash3(kx, SALT + 3, kz, sd)) * POOL_CELL,
		lerpf(POOL_R.x, POOL_R.y, WorldGenerator.hash3(kx, SALT + 4, kz, sd)))


## The depth of the pool at block column (x, z) in metres (0: none), the
## column `sdist` from the shore. Only on a shelf, between POOL_FROM_M and
## POOL_TO_M in from the shore line.
static func pool_depth(x: int, z: int, sd: int, sdist: float) -> float:
	if sdist < POOL_FROM_M or sdist > POOL_TO_M or not shelf(x + 0.5, z + 0.5, sd, sdist):
		return 0.0
	if cliff_h(x + 0.5, z + 0.5, sd) >= CLIFF_MIN:
		return 0.0   # a cliff, not a shelf
	var cx := floori(float(x) / POOL_CELL)
	var cz := floori(float(z) / POOL_CELL)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var p := pool_in_cell(cx + dx, cz + dz, sd)
			if p.z > 0.0 and Vector2(x + 0.5 - p.x, z + 0.5 - p.y).length() < p.z:
				return POOL_DEPTH
	return 0.0


## Is block column (x, z) a tide pool's water in `world`?
static func at(world: VoxelWorld, x: int, z: int) -> bool:
	if world == null:
		return false
	var sdist := Basins.sea_dist_at(x + 0.5, z + 0.5, world.world_seed)
	return pool_depth(x, z, world.world_seed, sdist) > 0.0 and Deltas.at(world, x + 0.5, z + 0.5) < Deltas.MUDDY


## For the mesher (ChunkMesher._mark_pools): 1 for each block column of chunk
## `cc` that is a tide pool (x + z * 16); empty when the chunk holds none.
static func mesh_input(world: VoxelWorld, cc: Vector3i) -> PackedByteArray:
	var out := PackedByteArray()
	if cc.y != Basins.SEA_LEVEL >> 4 or not world.has_column_data():
		return out
	var seas := Basins.seas_for(Rect2(cc.x * 16, cc.z * 16, 16, 16), world.world_seed, SHELF_IN_M)
	if seas.is_empty():
		return out
	for z in 16:
		for x in 16:
			var bx := cc.x * 16 + x
			var bz := cc.z * 16 + z
			var sdist := Basins.sea_dist(seas, bx + 0.5, bz + 0.5, world.world_seed)
			if pool_depth(bx, bz, world.world_seed, sdist) <= 0.0 or world.water_surface(bx, bz) != Basins.SEA_LEVEL:
				continue
			if Deltas.at(world, bx + 0.5, bz + 0.5) >= Deltas.MUDDY:
				continue   # a river's delta has no pools
			if out.is_empty():
				out.resize(256)
			out[x + z * 16] = 1
	return out


## The height of the sea cliff at (x, z) over high water, m (0 where the
## shore is no cliff; below CLIFF_MIN at a cliff's ends, where it is a
## shelf), before the generator lowers it near rivers (CLIFF_RIVER_M).
static func cliff_h(x: float, z: float, sd: int) -> float:
	var r := rocky(x, z, sd)
	if r <= ROCKY_FROM:
		return 0.0
	var c := _vnoise(x, z, sd, CLIFF_CELL, SALT + 20)
	if c <= CLIFF_FROM:
		return 0.0
	var k := smoothstep(ROCKY_FROM, ROCKY_FROM + 0.03, r) * smoothstep(CLIFF_FROM, CLIFF_FROM + 0.06, c)
	return lerpf(CLIFF_H.x, CLIFF_H.y, clampf((c - CLIFF_FROM) / (1.0 - CLIFF_FROM) * 1.6, 0.0, 1.0)) * k


## The ground's height over high water across a cliff `ch` high, `sdist`
## in from the shore line: the foot ledge, the face, the level top, then
## falling back.
static func cliff_ground(sdist: float, ch: float) -> float:
	if sdist < CLIFF_FOOT_M:
		return 0.0
	return ch - maxf(0.0, sdist - CLIFF_TOP_M) * CLIFF_FALL


## Is the column at (x, z), `sdist` in from the shore on a cliff `ch` high, a
## nest ledge?
static func ledge(x: float, z: float, sd: int, sdist: float, ch: float) -> bool:
	if ch < LEDGE_MIN_H or sdist < CLIFF_FOOT_M or sdist >= CLIFF_FOOT_M + LEDGE_IN_M:
		return false
	return _vnoise(x, z, sd, LEDGE_CELL, SALT + 40) > LEDGE_FROM


## A nest ledge's height over high water in a cliff `ch` high, m.
static func ledge_ground(ch: float) -> int:
	return roundi(ch) - LEDGE_DROP


## Is block column (x, z) a sea cave's water (or its mouth's) in `world`,
## which takes the whole tide?
static func cave_sea(world: VoxelWorld, x: int, z: int) -> bool:
	if world == null or cliff_h(x + 0.5, z + 0.5, world.world_seed) < CLIFF_MIN:
		return false
	if Caves.pool_at(world, x, z) != Basins.SEA_LEVEL and world.water_surface(x, z) != Basins.SEA_LEVEL:
		return false
	var sdist := Basins.sea_dist_at(x + 0.5, z + 0.5, world.world_seed)
	return sdist >= 0.0 and sdist < CAVE_REACH_M
