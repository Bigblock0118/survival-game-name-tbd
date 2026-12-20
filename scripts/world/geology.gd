class_name Geology
extends RefCounted
## The rock under the soil (world generation phase 2, step 3; Block, Q36 and
## Q162): granite at the bottom, then beds of sandstone, shale and limestone
## (with chert), folded into long waves and broken by a fault in each 512 m
## region, with copper ore (malachite-stained rock) in the sandstone and
## shale near faults and along the sandstone-shale contact. No erosion: the
## ground's shape doesn't follow the rock.
## Volcanic country (2026-12-20, Block chose knappable stones plus volcanic
## rock): some regions hold an old volcano, a field of basalt laid over the
## beds to a depth that grows toward its vent (VENT_*), with obsidian near
## the ground round the vent. The generator raises a low, broad rise there
## and leaves its middle bare (WorldGenerator._column_data).
##
## Static and stateless on purpose: WorldGenerator.fill_column runs on worker
## threads (see ChunkMesher's threading rule). Callers make their own noises
## with noises() and look the block ids up once with ids().

const BASE_Y := 12            # bottom of the beds (granite below), before folding
const SHALE_FROM := 7         # bed heights above BASE_Y: sandstone below, shale from here
const LIMESTONE_FROM := 13    # limestone (with chert) from here up
const BASE_NOISE := 3.0       # the old strata wobble, blocks
const FOLD_AMP := 9.0         # fold height, blocks (up: older rock comes higher)
const FOLD_WAVE := 300.0      # fold wavelength, metres
const FOLD_WARP := 80.0       # how far the fold axes wander, metres
const FAULT_REACH := 150.0    # a fault's displacement dies out this far from its centre
const FAULT_ZONE := 10.0      # broken ground either side of a fault plane, metres
const FAULT_THROW := [4, 9]   # blocks the far side is dropped or raised by
const CHERT_CHANCE := 0.035
const ORE_FAULT_CHANCE := 0.22   # per block of sandstone or shale on a fault plane
const ORE_CONTACT_CHANCE := 0.04 # per block at the sandstone-shale contact
const SALT := 131
const REGION := 512
## Volcanic fields: one region in VOLCANO_CHANCE has one; in the first map
## exactly one of the three regions away from the start does (never the
## start's own region, so the first days stay as they were).
const VOLCANO_CHANCE := 0.3
const VENT_R := [70.0, 120.0]      # field radius, metres
const VENT_WARP := 0.35            # how far the field's edge wanders, share of its radius
const BASALT_DEPTH := [2, 12]      # basalt thickness at the field's edge and at its vent, blocks
const OBSIDIAN_FROM := 0.7         # field strength from which obsidian shows near the ground
const OBSIDIAN_DEPTH := 3          # within this many blocks of the ground
const OBSIDIAN_CHANCE := 0.3
## Field strength above which the ground is bare basalt, and above which its
## soil is thin (the generator reads these).
const BARE_FROM := 0.78
const THIN_FROM := 0.5


## [strata wobble, fold warp] noises for this seed. Make a pair per thread.
static func noises(world_seed: int) -> Array[FastNoiseLite]:
	var strata := FastNoiseLite.new()
	strata.seed = world_seed + 71
	strata.frequency = 0.02
	strata.fractal_octaves = 1
	strata.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var fold := FastNoiseLite.new()
	fold.seed = world_seed + SALT
	fold.frequency = 0.004
	fold.fractal_octaves = 2
	fold.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	return [strata, fold]


## Block states [sandstone, shale, copper_ore, basalt, obsidian] (main
## thread; pass to workers).
static func ids() -> PackedInt32Array:
	return PackedInt32Array([BlockRegistry.id("sandstone"), BlockRegistry.id("shale"), BlockRegistry.id("copper_ore"),
		BlockRegistry.id("basalt"), BlockRegistry.id("obsidian")])


## The volcanic field of region (rx, rz): [vent x, vent z, radius], or empty
## when it has none. Kept inside the region with its wandering edge, so a
## column needs only its own region's field.
static func vent_of(rx: int, rz: int, world_seed: int) -> PackedFloat32Array:
	var has := false
	if rx >= 0 and rz >= 0 and rx * REGION < Basins.FIRST and rz * REGION < Basins.FIRST:
		if rx == 0 and rz == 0:
			return PackedFloat32Array()
		# The first map: exactly one of the regions away from the start.
		var best := Vector2i(-1, -1)
		var best_h := 2.0
		for c in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			if c.x * REGION >= Basins.FIRST or c.y * REGION >= Basins.FIRST:
				continue
			var hv := WorldGenerator.hash3(c.x, SALT + 20, c.y, world_seed)
			if hv < best_h:
				best_h = hv
				best = c
		has = best == Vector2i(rx, rz)
	else:
		has = WorldGenerator.hash3(rx, SALT + 20, rz, world_seed) < VOLCANO_CHANCE
	if not has:
		return PackedFloat32Array()
	var rad: float = VENT_R[0] + WorldGenerator.hash3(rx, SALT + 21, rz, world_seed) * (VENT_R[1] - VENT_R[0])
	var margin := rad * (1.0 + VENT_WARP) + 8.0
	var cx: float = rx * REGION + margin + WorldGenerator.hash3(rx, SALT + 22, rz, world_seed) * (REGION - 2.0 * margin)
	var cz: float = rz * REGION + margin + WorldGenerator.hash3(rx, SALT + 23, rz, world_seed) * (REGION - 2.0 * margin)
	return PackedFloat32Array([cx, cz, rad])


## How deep into a volcanic field column (x, z) lies: 0 outside, 1 at the
## vent. Its edge wanders with the strata noise.
static func volcanic(x: float, z: float, world_seed: int, strata: FastNoiseLite) -> float:
	var v := vent_of(floori(x / REGION), floori(z / REGION), world_seed)
	if v.is_empty():
		return 0.0
	var d := Vector2(x + 0.5 - v[0], z + 0.5 - v[1]).length()
	var wob := strata.get_noise_2d(x * 0.6 + 900.0, z * 0.6) * 0.7 + strata.get_noise_2d(x * 2.5 - 700.0, z * 2.5) * 0.3
	var r := v[2] * (1.0 + wob * VENT_WARP)
	return clampf(1.0 - d / r, 0.0, 1.0)


## Height of the fold at column (x, z), blocks.
static func fold_offset(x: float, z: float, fold: FastNoiseLite) -> float:
	var u := x * 0.8 + z * 0.6 + fold.get_noise_2d(x, z) * FOLD_WARP
	return FOLD_AMP * sin(u * TAU / FOLD_WAVE)


## The fault of region (rx, rz): [centre x, centre z, strike x, strike z,
## throw]. Its centre sits far enough inside the region that its reach never
## crosses a region edge, so each column needs only its own region's fault.
static func fault_of(rx: int, rz: int, world_seed: int) -> PackedFloat32Array:
	var margin := FAULT_REACH + 10.0
	var cx: float = rx * REGION + margin + WorldGenerator.hash3(rx, SALT + 1, rz, world_seed) * (REGION - 2.0 * margin)
	var cz: float = rz * REGION + margin + WorldGenerator.hash3(rx, SALT + 2, rz, world_seed) * (REGION - 2.0 * margin)
	var ang: float = WorldGenerator.hash3(rx, SALT + 3, rz, world_seed) * PI
	var throw: float = float(FAULT_THROW[0]) + floorf(WorldGenerator.hash3(rx, SALT + 4, rz, world_seed) * float(int(FAULT_THROW[1]) - int(FAULT_THROW[0]) + 1))
	if WorldGenerator.hash3(rx, SALT + 5, rz, world_seed) < 0.5:
		throw = -throw
	return PackedFloat32Array([cx, cz, cos(ang), sin(ang), throw])


## The beds at column (x, z): x = the height of the bottom of the beds
## (BASE_Y with wobble, fold and fault), y = how close the column is to a
## fault plane (1 on it, 0 from FAULT_ZONE away or outside its reach), z =
## how deep into a volcanic field it lies (volcanic()).
static func column(x: int, z: int, world_seed: int, strata: FastNoiseLite, fold: FastNoiseLite) -> Vector3:
	var base := BASE_Y + int(strata.get_noise_2d(x, z) * BASE_NOISE) + fold_offset(x, z, fold) + roundi(Basins.tilt_at(x, z, world_seed))
	var f := fault_of(floori(x / float(REGION)), floori(z / float(REGION)), world_seed)
	var rx := x + 0.5 - f[0]
	var rz := z + 0.5 - f[1]
	var along := rx * f[2] + rz * f[3]
	var across := -rx * f[3] + rz * f[2]
	var w := 1.0 - (along * along + across * across) / (FAULT_REACH * FAULT_REACH)
	var close := 0.0
	if w > 0.0:
		if across > 0.0:
			base += f[4] * w
		close = clampf(1.0 - absf(across) / FAULT_ZONE, 0.0, 1.0) * minf(1.0, w * 4.0)
	return Vector3(base, close, volcanic(x, z, world_seed, strata))


## The rock at (x, y, z) in a column whose beds are col (from column()) and
## whose ground is at height h (basalt lies under the ground of a volcanic
## field, obsidian near it round the vent). ore_ids: from ids().
static func rock(x: int, y: int, z: int, world_seed: int, col: Vector3, ore_ids: PackedInt32Array, h: int) -> int:
	if col.z > 0.0:
		var depth := h - y
		if depth < roundi(lerpf(float(BASALT_DEPTH[0]), float(BASALT_DEPTH[1]), col.z)):
			if col.z >= OBSIDIAN_FROM and depth < OBSIDIAN_DEPTH \
					and WorldGenerator.hash3(x, y, z, world_seed + SALT + 24) < OBSIDIAN_CHANCE * (col.z - OBSIDIAN_FROM) / (1.0 - OBSIDIAN_FROM) * 1.2:
				return ore_ids[4]
			return ore_ids[3]
	var s := y - col.x
	if s < 0.0:
		return VoxelDefs.GRANITE
	if s >= LIMESTONE_FROM:
		return VoxelDefs.CHERT if WorldGenerator.hash3(x, y, z, world_seed) < CHERT_CHANCE else VoxelDefs.LIMESTONE
	var roll := WorldGenerator.hash3(x, y, z, world_seed + SALT)
	if col.y > 0.0 and roll < ORE_FAULT_CHANCE * col.y:
		return ore_ids[2]
	if absf(s - SHALE_FROM) < 1.0 and roll < ORE_CONTACT_CHANCE:
		return ore_ids[2]
	return ore_ids[0] if s < SHALE_FROM else ore_ids[1]
