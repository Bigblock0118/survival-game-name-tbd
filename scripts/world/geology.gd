class_name Geology
extends RefCounted
## The rock under the soil (world generation phase 2, step 3; Block, Q36 and
## Q162): granite at the bottom, then beds of sandstone, shale and limestone
## (with chert), folded into long waves and broken by a fault in each 512 m
## region, with copper ore (malachite-stained rock) in the sandstone and
## shale near faults and along the sandstone-shale contact. No erosion: the
## ground's shape doesn't follow the rock.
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


## Block states [sandstone, shale, copper_ore] (main thread; pass to workers).
static func ids() -> PackedInt32Array:
	return PackedInt32Array([BlockRegistry.id("sandstone"), BlockRegistry.id("shale"), BlockRegistry.id("copper_ore")])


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
## fault plane (1 on it, 0 from FAULT_ZONE away or outside its reach).
static func column(x: int, z: int, world_seed: int, strata: FastNoiseLite, fold: FastNoiseLite) -> Vector2:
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
	return Vector2(base, close)


## The rock at (x, y, z) in a column whose beds are col (from column()).
## ore_ids: [sandstone, shale, copper_ore] from ids().
static func rock(x: int, y: int, z: int, world_seed: int, col: Vector2, ore_ids: PackedInt32Array) -> int:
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
