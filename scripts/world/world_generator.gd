class_name WorldGenerator
extends RefCounted
## Deterministic map generator (same seed -> same world).
## World generation phase 1 (decided by Block): a temperate early-spring
## landscape of biome layers (lowland forest, open plains, conifer hills with
## thin soil and bare rock), a river crossing the map from north to south,
## streams that join it, and ponds in hollows. Every river reach, stream and
## pond has its own still water level; the river and streams drop in steps.
## Limestone outcrops with chert nodules, granite basement rock and a few
## granite erratic boulders (cobbles, knapping stones).

## World generation phase 2 (Block, Q32: a 1024 m map): the map is laid out
## in REGION-sized squares. Each region column has its own river running north
## to south; each region has its own streams, outcrops, fords and ponds from
## the seed. Region (0, 0) keeps the phase 1 layout (OUTCROPS, STREAMS,
## FORD_Z), so the start area is unchanged. The endless map will add regions
## on demand.
const REGION := 512
const STREAM_HALF_WIDTH := 2.5  # streams; also the bank in water_dist terms
const VALLEY_HALF_WIDTH := 14.0
const VOLCANO_RISE := 7.0   # metres a volcanic field's vent stands above the land round it
## The granite moor (Block's biome plan, 2026-12-23, question 2510): a granite
## dome's ground is a rolling upland this far above the land round it, under
## heath on two blocks of thin soil, with tors, boulders and peat hollows.
const MOOR_RISE := 10.0
const MOOR_HILL := 8.0       # what is left of a hill's height (of 20 to 32 m) over the dome
const MOOR_FULL := 0.4       # dome strength from which the upland is at its full height
const MOOR_ROLL := 2.5       # how far the upland rolls up and down, metres
const MOOR_EDGE := 0.07      # dome strength at which heath takes over from grass...
const MOOR_EDGE_BAND := 0.09 # ...give or take this, by noise, so the edge is a ragged band (question 2508)
const MOOR_BOULDERS := 0.006 # share of the upland's columns with a boulder on them
const MOOR_PEAT_FROM := 0.2  # dome strength from which hollows hold peat
const MOOR_PEAT_DIP := 1.5   # how far a peat hollow lies below the ground round it, metres
const RIVER_HALF_WIDTH := 5.0
## Column half marker for a bare rock top that ends halfway up its block: the
## rock itself comes from Geology (fill_column, gen_block). -1 is never a state.
const ROCK_HALF := -1
const RIVER_VALLEY := 26.0
# Banks taper into the water (asked for by Block, 2026-12-19): within
# BANK_TAPER metres of the water's edge the bank floor dips BANK_DIP lower,
# so the ground ends on a half block at the water before the full bank.
const BANK_TAPER := 2.5
const BANK_DIP := 0.5
# Where the land beside water lies lower than the water (a pond or reach on a
# slope), the bank is a low earth rise: level for BANK_FLAT metres from the
# water's edge, then falling BANK_FALL metres a metre until it meets the
# slope, at most BANK_REACH metres beyond the valley (asked for by Kyle,
# 2026-12-23: the bank stood level to the valley's edge and ended in a sheer
# dirt wall).
const BANK_FLAT := 3.0
const BANK_FALL := 1.0 / 3.0
const BANK_REACH := 24.0
# The outermost ring of every river, stream, pond and lake, columns whose
# centre is within SHALLOW_RING metres of the water's edge, is only
# SHALLOW_DEPTH deep: a half block on the bed with water over it, so the bank
# tapers under the water too (Block, 2026-12-20, question 920).
const SHALLOW_RING := 1.0
const SHALLOW_DEPTH := 0.5
## Clay (Block, 2026-12-28: clay was too common): a bank within 6 m of water is clay where the clay noise is over CLAY_BANK_FROM (was -0.25, about three quarters of it), a still pond's bed where it is over CLAY_POND_FROM (was -0.1), the rest sand. Tuning numbers, as built until a playtest (question file q101800).
const CLAY_BANK_FROM := 0.25
const CLAY_POND_FROM := 0.3
const RIVER_TOP := 24 + Basins.LIFT           # river level at the north edge (z = 0)
const RIVER_STEP := 128         # the river drops a block every this many blocks (first region)
const RIVER_STEP_FAR := 256     # and every this many beyond it, so far valleys stay shallow
const RIVER_STEP_OUT := 640     # and every this many north of z 0 and south of TILT_SOUTH
const RIVER_FLOOR := 4 + Basins.LIFT          # never below this, however far south (only the first map's strips read it)
const TILT_SOUTH := 1024        # the first map's south edge: the land tilts beyond it
## Regions a new game opens on each side of region (0, 0) (VoxelWorld.set_span):
## 65,536 blocks each way, the most the engine's single-precision positions
## hold well (they step about 4 mm at the border; Block, question 91001,
## replacing the 8 km of question 164). What each screen draws is kept round
## its own camera (WorldOrigin), so nothing shakes on the way there.
const SPAN_REGIONS := 128
## Latitude in three bands each way from the start (Block, questions 91000
## and 91005, replacing questions 160 and 164): the temperate band for
## BAND_TEMPERATE_M, drifting evenly from the start's own climate to
## LAT_EDGE_DEG degrees at its edge (Block, question 91007: the coldest part
## of winter about 5 degrees colder at its north edge and 5 warmer at its
## south edge), then the middle climate (LAT_MIDDLE_DEG degrees) for
## BAND_MIDDLE_M, then the far one (LAT_FAR_DEG) to the border. Each change
## between bands is spread over the first BAND_BLEND_M of the band it leads
## into, so there is no hard line. `latitude_deg` and `z_of_latitude` are the
## only readers: a biome placed by latitude turns its degrees into a distance
## with `z_of_latitude`, never with a degrees-per-km number of its own, and
## one meant to begin past the temperate band takes more than LAT_EDGE_DEG.
const BAND_TEMPERATE_M := 10000.0
const BAND_MIDDLE_M := 30000.0
const BAND_BLEND_M := 3000.0
const LAT_EDGE_DEG := 6.0
const LAT_MIDDLE_DEG := 10.0
const LAT_FAR_DEG := 25.0
# The southern wildwood of beech and linden (Block's biome list, number 5;
# first draft): it begins WILDWOOD_FROM_DEG degrees south of the start (past
# the temperate band's edge, about 11,200 blocks south), its
# edge wandering WILDWOOD_WANDER_M either way with the forest noise and
# blending over WILDWOOD_EDGE_M (edges blend over tens of metres: Block,
# question 2508). All of it lies south of the first map (question 2502).
const WILDWOOD_FROM_DEG := 7.6
const WILDWOOD_WANDER_M := 90.0
const WILDWOOD_EDGE_M := 60.0
# Besides that, each climate forest's edge swings in slow bays up to this far
# beyond the line its latitude gives, never short of it, so the line begins
# where Block put it and no edge runs dead straight from east to west (Kyle,
# 2026-12-28, "keep it ralistike"; Woodlands).
const CLIMATE_BAY_M := 1200.0
const WILDWOOD_CANOPY := 0.78   # the wildwood is a closed wood: its canopy is at least this, off the plains
# The northern forests (Block's biome list, number 4; first draft): north of
# MIXED_FROM_DEG degrees the oaks, elms and yews give way to birch, pine and
# spruce (a mixed forest, more conifers the further north), and north of
# TAIGA_FROM_DEG to the taiga: spruce and pine with birch and larch. Each
# edge wanders NORTH_WANDER_M either way with the forest noise and blends
# over NORTH_EDGE_M (Block, question 2508). Where they lie on the climate
# bands is Block's (question 4400, on a card, 2026-12-26): the mixed forest
# is a belt across the blend past the temperate band, from about 10,000 to
# 13,000 blocks north of the start, and the taiga begins with the middle
# band, 13,000 blocks north, and runs to the border. The mixed forest's
# number is just past LAT_EDGE_DEG (10,150 blocks), so its wandering edge
# never reaches into the temperate band.
const MIXED_FROM_DEG := 6.2
const TAIGA_FROM_DEG := 10.0
const NORTH_WANDER_M := 90.0
const NORTH_EDGE_M := 60.0
# Floodplains along the big rivers (Block's biome list, number 6; first
# draft). Beside a basin river, where the land round it lies low, the valley
# floor is a wide flat plain FLOOD_SOIL blocks of alluvial silt deep, just
# above the river (FLOOD_RISE more toward its edge), FLOOD_W metres out from
# the river's line (FLOOD_WANDER either way with a noise), fading over
# FLOOD_EDGE metres and over FLOOD_LOW to FLOOD_HIGH metres of land above the
# river, so it ends against the valley sides like a terrace. Only on stretches
# where its noise is above FLOOD_PATCH. Old cut-off river loops lie on it as
# oxbow ponds at the river's level: ribbons of a noise OXBOW_HALF metres
# either side, OXBOW_DEEP deep in the middle. None in the first map (Block,
# question 2502: it keeps its biomes).
const FLOOD_W := 72.0
const FLOOD_WANDER := 22.0
const FLOOD_EDGE := 20.0
const FLOOD_LOW := 6.0
const FLOOD_HIGH := 13.0
const FLOOD_RISE := 1.0
const FLOOD_PATCH := -0.3
const SUBSOIL_FROM := 3          # soil this deep or more has subsoil as its lowest block (not a floodplain's silt), question 98805
const MUD_SHORE_M := 3.0         # still water's muddy low shore reaches this far from the water's edge (question 98803)
const MUD_ESTUARY_M := 60.0      # estuary mud: within this of a river or stream by the sea, fading out (question 98806)
const MUD_FLAT_DEPTH := 1.5      # and on the sea's shallows no deeper than this at high water
const FLOOD_SOIL := 6           # soil depth on the plain (elsewhere at most 4): Soil and placement read it
const FLOOD_REACH := FLOOD_W + FLOOD_WANDER + 2.0
const OXBOW_HALF := 4.5
const OXBOW_DEEP := 1.5
const STREAM_RISE := 22         # a stream may rise a block every this many blocks upstream
const POND_CELL := 128
const SPRING_RADIUS := 2.5      # the pool a stream rises from
const FORD_Z := [150, 310, 450]  # rough ford positions down the river (+/- 12)
const FORD_HALF := 5.0           # a ford is this many blocks either side of its z
const BAR_WIDTH := 3.0           # gravel bar beside the channel at a ford
# A waterfall's plunge pool (decided by Kyle, question 644): the bed at the
# fall's foot is scoured deeper, by PLUNGE_PER_DROP of the drop (at most
# PLUNGE_MAX metres more), in a round pool centred PLUNGE_OFF metres past the
# lip and PLUNGE_R across (or the channel's width if that is less).
const PLUNGE_PER_DROP := 0.5
const PLUNGE_MAX := 2.5
const PLUNGE_OFF := 2.5
const PLUNGE_R := 3.5
const MARSH_M := 6.0
const SEA_DEEP := 6.0             # the sea's depth away from the shore, metres
const SEA_SHELF := 220.0          # and how far out it reaches that
const SEA_DROP := 44.0            # past the shelf the bed falls this much more, to the open sea's floor (Kyle, 2026-12-23: "make the open sea way deeper")
const SEA_DROP_FROM := 220.0      # from the shelf's edge
const SEA_DROP_FULL := 560.0      # to this far from the shore
const SEA_HOLE := 24.0            # deeps: this much deeper again in places far out (Kyle, 2026-12-23; with the rest 74 m at most, the bed 4 m over the world's floor under Basins.LIFT)
const SEA_HOLE_FROM := 140.0      # deeps start this far from the shore
const SEA_HOLE_FULL := 560.0      # and can reach their full depth from here
const BEACH_M := 11.0             # a sand beach this wide along the shore
const BEACH_VARY := 6.0           # give or take this
const BEACH_RISE := 3.0           # and only on ground this far above the sea or less
const LAKE_MIN := 20.0            # ponds wider than this are lakes (pond_r)
const LAKE_STILL := 0.6            # a river's current is gone this far in toward a lake's middle (where its channel ends)
const LAKE_DRIFT := 0.03           # a lake's water moves this slowly (m/s) to where its river runs out, over the whole lake
const POOL_DRIFT := 0.5            # and in the small pool where rivers meet, this share of a river's current
const LAKE_LOBE := 0.25             # marsh plants grow this far beyond a pond's edge
## The first outcrop is the original one (tests and saves know it). These are
## region (0, 0)'s; other regions get OUTCROPS_PER_REGION from the seed.
const OUTCROP_CENTER := Vector2(176, 160)
const OUTCROPS: Array[Vector2] = [Vector2(176, 160), Vector2(460, 90), Vector2(96, 455), Vector2(452, 392)]
const OUTCROP_RADIUS := 30.0
const OUTCROP_BARE := 0.8   # outcrop_r inside which the rock has no soil on it
const OUTCROPS_PER_REGION := 4
## Water further than this is never the nearest water placement cares about.
const CULL_M := 96.0
## Share of bank and gravel-bar cobbles that are chert nodules washed down
## from the hills instead of hammerstones (M6 playtest: chert was hard to
## find, as it lay only on the limestone outcrops far from spawn).
const BANK_CHERT := 0.2
## Streams in region (0, 0): [side the source is on (-1 west, 1 east), z at the
## source, phase]. Other regions get STREAMS.size() streams from the seed.
const STREAMS := [[-1, 96.0, 0.0], [-1, 372.0, 2.1], [1, 236.0, 4.2]]

var world: VoxelWorld
var seed := 1
var _columns: Array = []   # per chunk column: Dictionary filled by its worker
var _solid := VoxelDefs.solid_table()   # read once per column by the workers
## Quarter-block terrain (Block): full ground block -> its half-height state,
## so dry ground rises in 0.5 m steps. Read once per column by the workers.
var _half_variant: PackedInt32Array = BlockRegistry.tables()["half_variant"]
var _half_base: PackedInt32Array = BlockRegistry.tables()["half_base"]
var _bed_half_variant: PackedInt32Array = BlockRegistry.tables()["bed_half_variant"]
var _half_top: PackedInt32Array = BlockRegistry.tables()["half_top"]
## Water network, built once on the main thread before the workers run.
## Each stream: {"side", "z0", "phase", "x0", "x1", "levels": PackedInt32Array per x}.
var _streams: Array = []
## Each pond: Vector4(x, z, radius, level). Spring pools are in here too.
var _ponds: Array[Vector4] = []
var _fords := PackedInt32Array()   # z of each ford's centre
var _ford_rx := PackedInt32Array()   # the region column (river) of each ford
## Outcrop centres over the whole map (region (0, 0) first, as OUTCROPS).
var _outcrops := PackedVector2Array()
## Per-region caches of the network (see _reset_network); _streams, _ponds,
## _fords and _outcrops above list every piece laid out so far (stats, tests).
var _net_streams := {}
var _net_fords := {}
var _net_outcrops := {}
var _net_ponds := {}
var _net_salt := {}    # Vector2i region -> its salt spring (SaltSprings.of_region)
var _net_hot := {}     # Vector2i region -> its hot spring group (HotSprings.of_region)
var _net_n := {}
var _basins := {}      # Vector2i basin -> Basins.layout (drainage basins, Block, question 161)
var _net_isles := {}   # Vector2i basin -> Basins.isles_and_shoals, for Basins.seas_for
var _net_chan := {}    # Vector2i region -> the basin channels reaching it
var _net_bford := {}   # Vector2i region -> the basin fords in it
var _hab_oc := PackedVector2Array()   # outcrops near the column being placed (_habitat)
## Current speeds (m/s) from data/survival.json "water", read on the main thread.
var _river_mps := 0.9
var _stream_mps := 0.6
var _outcrop_noise: FastNoiseLite   # set while placing scatter (plant habitats)
var _forest_noise: FastNoiseLite    # the same, for the northern forests' plants (_habitat)
const TREE_CELL := 8.0
var _tree_grid := {}      # Vector2i cell -> trees in it (see _near_trees)
var _tree_grid_of = null  # the tree list the grid was built from
var _geo_main: Array[FastNoiseLite] = []   # gen_block's Geology.noises (main thread only)
var _forest_floor: int = BlockRegistry.id("forest_floor")   # leaf litter under the wildwood's closed canopy
var _salt_crust: int = BlockRegistry.id("salt_crust")   # the ground round a salt spring (SaltSprings)
var _sinter_crust: int = BlockRegistry.id("sinter_crust")   # the ground round a hot spring's pool (HotSprings)
var _sulphur_crust: int = BlockRegistry.id("sulphur_crust")   # the ground of a hot spring's steam vents (HotSprings)
var _weathered := BlockRegistry.id("weathered_limestone")
# Mountain columns alone append 256 exposure thresholds to the soil triples.
const FACE_OFFSET := 256 * 3
var _heath: int = BlockRegistry.id("heath")   # the granite moor's turf
var _peat: int = BlockRegistry.id("peat")     # blanket peat in the moor's wet hollows
var _bog_moss: int = BlockRegistry.id("bog_moss")   # the living moss of a raised bog, over peat (Fens)
var _bog_iron: int = BlockRegistry.id("bog_iron")   # the bed of bog iron under some fen peat hollows (Fens.IRON_SOIL)
var _subsoil: int = BlockRegistry.id("subsoil")   # the paler earth under the topsoil (question 98801)
var _mud: int = BlockRegistry.id("mud")   # wet earth of still-water beds, muddy shores and estuary flats (question 98803)
var _geo_ids: PackedInt32Array = Geology.ids()   # [sandstone, shale, copper_ore, basalt, obsidian, slate, hematite_ore, limonite_ore, chalk, flint_band, coal, grey_copper_ore]
## Each built region's cave passages as laid out (Caves.layout, before the
## carving lowered the mouths; Caves.STRIDE floats each), for tools and tests.
var cave_passages := {}
## Cave springs of each region built: their streams' block columns (Caves.water_some).
var cave_springs := {}
var _cave_ids := PackedInt32Array()     # Caves.cave_block's [stalagmite, stalactite, clay] (main thread, for workers)
var _cave_ch := PackedFloat32Array()    # and its chances (data/caves.json "formations")
## How far a plant clump reaches from its parent (blocks), and how far
## around a column trees are looked at (sticks, deadfall, plant sites).
const CLUMP_REACH := 6
const TREE_MARGIN := 12
var _tree_cache := {}     # chunk column -> its trees (GenPlacement._trees_of_column)
var _built := {}          # Vector2i region -> true once build_region made it
var _col_todo: Array[Vector2i] = []   # the chunk columns _column_data(i) makes (build_region)
var _job: Dictionary = {}   # the region being made (build_region, start_region): r, stage data
var _stats := {}
var _ignore_erratics := false   # gen_block leaves erratics out (entity placement)
var _place_noises := {}  # _noises() kept for _trees_around
var _clump_cache := {}   # chunk column of a parent cell -> {Vector2i(gx, gz): [[species' index in _plant_rows, the parent's clump stands], ...]} (GenPlacement._cell_clumps)
var _plant_rows: Array = []   # the species placement goes through, in order (GenPlacement._plant_table)
var _clump_rows := PackedInt32Array()     # of those, the ones that grow in clumps (index in _plant_rows)...
var _clump_add := PackedInt64Array()      # ...each one's own part of its parent roll's hash...
var _clump_most := PackedFloat64Array()   # ...and the most that roll can be and still pass (GenPlacement._cell_clumps)
## region -> {chunk column: true} holding entries in the two caches above, so
## a finished region drops the ones no region still to be made can read
## (GenPlacement.drop_settled; question 1602: they grew ~20 MB a region).
var _cache_cols := {}
var _cache_check: Array[Vector2i] = []   # regions whose cached columns are to be looked at again (GenPlacement.drop_some)
var _cache_scan := {}                    # where drop_some is in the first of them




func _init(w: VoxelWorld, p_seed: int) -> void:
	world = w
	seed = p_seed
	_cave_ids = PackedInt32Array([BlockRegistry.id("stalagmite"), BlockRegistry.id("stalactite"), VoxelDefs.CLAY])
	var fm: Dictionary = Caves.cfg().get("formations", {})
	_cave_ch = PackedFloat32Array([float(fm.get("stalagmite_chance", 0.05)), float(fm.get("stalactite_chance", 0.08)),
		float(fm.get("clay_share", 0.3)), float(fm.get("formation_depth", 4))])


static func hash3(x: int, y: int, z: int, s: int) -> float:
	var h: int = (x * 374761393 + y * 668265263 + z * 1442695041 + s * 144665) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	return float(h & 0xFFFF) / 65536.0


func _noises() -> Dictionary:
	var mk := func(freq: float, off: int, octaves: int) -> FastNoiseLite:
		var n := FastNoiseLite.new()
		n.seed = seed + off
		n.frequency = freq
		n.fractal_octaves = octaves
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		return n
	return {
		"large": mk.call(0.006, 11, 3),
		"detail": mk.call(0.035, 23, 2),
		"stream": mk.call(0.02, 37, 2),
		"clay": mk.call(0.08, 41, 1),
		"bed": mk.call(0.12, 53, 1),
		"outcrop": mk.call(0.05, 67, 2),
		"strata": mk.call(0.02, 71, 1),
		"forest": mk.call(0.012, 83, 2),
		"species": mk.call(0.02, 97, 2),
		"hills": mk.call(0.0045, 101, 2),
		"ridge": mk.call(0.018, 103, 3),
		"plains": mk.call(0.005, 107, 2),
		"river": mk.call(0.008, 109, 2),
		"mount": Mountains.noise(seed),   # mountain ranges (Block, question 3220)
		"flood": mk.call(0.0025, 113, 2),   # floodplain stretches and their width
		"oxbow": mk.call(0.011, 127, 1),    # oxbow ponds on a floodplain
		"sand": mk.call(0.0008, 137, 3),    # poor sandy ground against rich (Woodlands)
		"damp": mk.call(0.0009, 139, 3),    # damp ground against dry (Woodlands)
		"young": mk.call(0.0013, 149, 2),   # where the old wood was cleared (Woodlands)
	}


## Static on purpose: worker threads must not call methods on script objects
## (see ChunkMesher's threading rule).
## Region column rx's river (rx 0 is the phase 1 river). It stays between
## 230 and 370 m into its region, so its valley never crosses a region edge.
static func river_center(z: float, s: int, river: FastNoiseLite, rx := 0) -> float:
	return rx * REGION + 300.0 + sin(z * 0.011 + float((s + rx * 3) % 5)) * 45.0 + river.get_noise_1d(z + rx * 7919.0) * 25.0


## The river's water level at z. Rivers run south (+z) for ever: north of
## the first map (z < 0) they come from higher up, and south of it (z past
## TILT_SOUTH) they keep dropping, at RIVER_STEP_OUT; the land tilts with
## them (`tilt`) so valleys keep their depth.
static func river_level(z: int) -> int:
	if z < 0:
		return RIVER_TOP + (-z) / RIVER_STEP_OUT
	if z < REGION:
		return RIVER_TOP - z / RIVER_STEP
	if z < TILT_SOUTH:
		return RIVER_TOP - REGION / RIVER_STEP - (z - REGION) / RIVER_STEP_FAR
	return maxi(RIVER_FLOOR, RIVER_TOP - REGION / RIVER_STEP - (TILT_SOUTH - REGION) / RIVER_STEP_FAR - (z - TILT_SOUTH) / RIVER_STEP_OUT)


## How much of the wildwood a column is, 0 (none: everywhere in and north of
## the first map) to 1 (wholly), from the latitude and `forest` (the forest
## noise, which bends the edge). Static, so workers can call it.
static func wildwood(x: float, z: float, forest: FastNoiseLite) -> float:
	var south_m := z - z_of_latitude(-WILDWOOD_FROM_DEG)
	if south_m < -WILDWOOD_WANDER_M - WILDWOOD_EDGE_M:
		return 0.0
	south_m -= _climate_bay(x, z, forest, Vector2(1900.0, -700.0))
	return smoothstep(-0.5, 0.5, (south_m + forest.get_noise_2d(x * 0.6 + 3100.0, z * 0.6 - 1700.0) * WILDWOOD_WANDER_M) / WILDWOOD_EDGE_M)


## How much of a northern forest band starting `from_deg` degrees north a
## column is, 0 to 1, its edge bent by the forest noise (`off` keeps each
## band's edge its own). 0 everywhere in and south of the first map.
static func north_share(x: float, z: float, forest: FastNoiseLite, from_deg: float, off: Vector2) -> float:
	var north_m := z_of_latitude(from_deg) - z
	if north_m < -NORTH_WANDER_M - NORTH_EDGE_M:
		return 0.0
	north_m -= _climate_bay(x, z, forest, off)
	return smoothstep(-0.5, 0.5, (north_m + forest.get_noise_2d(x * 0.6 + off.x, z * 0.6 + off.y) * NORTH_WANDER_M) / NORTH_EDGE_M)


## How far beyond its latitude's line a climate forest's edge lies at a
## column, 0 to CLIMATE_BAY_M: slow bays a few kilometres long.
static func _climate_bay(x: float, z: float, forest: FastNoiseLite, off: Vector2) -> float:
	return clampf(0.5 + forest.get_noise_2d(x * 0.035 + off.y, z * 0.035 + off.x), 0.0, 1.0) * CLIMATE_BAY_M


## The northern mixed forest's share at a column (it goes on under the
## taiga: the taiga is the far end of it). Static, so workers can call it.
static func mixed_north(x: float, z: float, forest: FastNoiseLite) -> float:
	return north_share(x, z, forest, MIXED_FROM_DEG, Vector2(-2300.0, 4100.0))


## The taiga's share at a column. Static, so workers can call it.
static func taiga(x: float, z: float, forest: FastNoiseLite) -> float:
	return north_share(x, z, forest, TAIGA_FROM_DEG, Vector2(5300.0, 900.0))


## How far north into the mixed forest a column lies, 0 at its southern
## edge to 1 at the taiga's: the mixed forest holds more conifers further north.
## The nearest dry point of taiga north of `from` (x, z), or (INF, INF): the
## F6 panel's "To the nearest taiga" (asked for by Kyle, 2026-12-24). Reads
## only the generator's noise and column data, never blocks.
static func nearest_taiga(w: VoxelWorld, from: Vector2) -> Vector2:
	var z0 := minf(from.y, z_of_latitude(TAIGA_FROM_DEG) + 200.0)
	for step in 60:
		var z := z0 - float(step) * 40.0
		for k in 15:
			var dx := float((k + 1) >> 1) * 60.0 * (1.0 if k % 2 == 1 else -1.0)
			var x := from.x + dx
			if Wind.biome_at(w, x, z) == "taiga" and w.water_surface(floori(x), floori(z)) < 0:
				return Vector2(x, z)
	return Vector2(INF, INF)


static func north_frac(z: float) -> float:
	# By distance, so it reads the same wherever the two edges are put.
	var from_z := z_of_latitude(MIXED_FROM_DEG)
	return clampf((from_z - z) / (from_z - z_of_latitude(TAIGA_FROM_DEG)), 0.0, 1.0)


## How closed the canopy is at a column, 0 to 0.85: the chance tree placement
## gives each 5 m cell (open plains keep only a few lone trees).
static func canopy(x: float, z: float, forest: FastNoiseLite, plains: FastNoiseLite) -> float:
	return clampf(0.35 + forest.get_noise_2d(x, z) * 0.6, 0.0, 0.85) * (1.0 - 0.92 * plains_mask(x, z, plains))


## The canopy with the wildwood's share `ww` (`wildwood`) closing it.
static func wild_canopy(x: float, z: float, forest: FastNoiseLite, plains: FastNoiseLite, ww: float) -> float:
	var c := canopy(x, z, forest, plains)
	if ww <= 0.0:
		return c
	return lerpf(c, maxf(c, WILDWOOD_CANOPY * (1.0 - 0.92 * plains_mask(x, z, plains))), ww)


## Degrees north of the start at z (north is -z, so the south is negative), in
## three bands each way from the middle of the first 1024 m map (Block,
## questions 91000, 91005 and 91007): rising evenly from 0 to LAT_EDGE_DEG
## across BAND_TEMPERATE_M, LAT_MIDDLE_DEG for the next BAND_MIDDLE_M,
## LAT_FAR_DEG beyond, each change between bands spread over the first
## BAND_BLEND_M of the next band. Climate's `latitude_at` reads this. Static,
## so workers can call it.
static func latitude_deg(z: float) -> float:
	var north_m := TILT_SOUTH * 0.5 - z
	var d := absf(north_m)
	var lat := LAT_EDGE_DEG * d / BAND_TEMPERATE_M
	if d > BAND_TEMPERATE_M + BAND_MIDDLE_M:
		lat = lerpf(LAT_MIDDLE_DEG, LAT_FAR_DEG, minf((d - BAND_TEMPERATE_M - BAND_MIDDLE_M) / BAND_BLEND_M, 1.0))
	elif d > BAND_TEMPERATE_M:
		lat = lerpf(LAT_EDGE_DEG, LAT_MIDDLE_DEG, minf((d - BAND_TEMPERATE_M) / BAND_BLEND_M, 1.0))
	return lat if north_m >= 0.0 else -lat


## The z where the latitude first reaches `lat` degrees going out from the
## start (north for a positive one, south for a negative one): where a biome
## placed by latitude begins. The middle of the first map for 0, and the far
## band's first full row for anything past LAT_FAR_DEG.
static func z_of_latitude(lat: float) -> float:
	var a := absf(lat)
	var d := a / LAT_EDGE_DEG * BAND_TEMPERATE_M
	if a > LAT_MIDDLE_DEG:
		d = BAND_TEMPERATE_M + BAND_MIDDLE_M + minf((a - LAT_MIDDLE_DEG) / (LAT_FAR_DEG - LAT_MIDDLE_DEG), 1.0) * BAND_BLEND_M
	elif a > LAT_EDGE_DEG:
		d = BAND_TEMPERATE_M + (a - LAT_EDGE_DEG) / (LAT_MIDDLE_DEG - LAT_EDGE_DEG) * BAND_BLEND_M
	return TILT_SOUTH * 0.5 - (d if lat >= 0.0 else -d)


## Stable keys for the water network's pieces, used to salt placement so a
## piece's cobbles and plants don't depend on the order the network was
## built in (regions on demand). Distinct for pieces in the same place.
static func stream_key(s: Dictionary) -> int:
	return (int(s["rx"]) * 7919 + int(floor(float(s["z0"])))) & 0xFFFF


static func ford_key(fz: int, rx: int) -> int:
	return (rx * 7919 + fz) & 0xFFFF


static func pond_key(p: Vector4) -> int:
	return (int(p.x) * 31 + int(p.y) * 977) & 0xFFFF


## A pond's radius toward (x, z): a lake (radius over LAKE_MIN) has a
## lobed shore, up to LAKE_LOBE wider or narrower; smaller ponds are round.
## Static: workers call it.
static func pond_r(p: Vector4, x: float, z: float) -> float:
	if p.z <= LAKE_MIN:
		if HotSprings.is_hot(p):
			return HotSprings.lobed(p.x, p.y, p.z, atan2(z - p.y, x - p.x))
		return p.z
	var k := pond_key(p)
	var a := atan2(z - p.y, x - p.x)
	return p.z * (1.0 + LAKE_LOBE * (0.65 * sin(3.0 * a + float(k % 7)) + 0.35 * sin(5.0 * a + float(k % 11))))


## Region column of block column x (the river that x drains to).
static func region_of(x: float) -> int:
	return int(floor(x / REGION))


static func stream_z(x: float, z0: float, phase: float, stream: FastNoiseLite) -> float:
	return z0 + sin(x * 0.025 + phase) * 12.0 + stream.get_noise_1d(x + phase * 100.0) * 6.0


## 0 on low ground, 1 in the hills.
static func hill_mask(x: float, z: float, hills: FastNoiseLite) -> float:
	return smoothstep(0.08, 0.42, hills.get_noise_2d(x, z))


## The lowest the ground may lie `d` metres from the edge of water whose
## full bank stands at `fl` (see BANK_FLAT).
static func bank_floor(fl: float, d: float) -> float:
	return fl - maxf(0.0, d - BANK_FLAT) * BANK_FALL


## Ground height before valleys, ponds and outcrops are cut in. t: how far
## the land is raised there (`Basins.tilt_at`, 0 over the first map). The
## mountain ranges (`Mountains`, Block, question 3220) are in it, whole:
## `_column_data` fades them by the first map's fixed river and streams and
## by lakes, from `base_height` and `Mountains.rise`.
static func natural_height(x: float, z: float, large: FastNoiseLite, detail: FastNoiseLite,
		hills: FastNoiseLite, ridge: FastNoiseLite, t: float, mount: FastNoiseLite) -> float:
	return Mountains.soften(base_height(x, z, large, detail, hills, ridge, t) + Mountains.rise(x, z, mount, large, ridge, hills))


## `natural_height` without the mountains: the hills and the land's tilt.
static func base_height(x: float, z: float, large: FastNoiseLite, detail: FastNoiseLite,
		hills: FastNoiseLite, ridge: FastNoiseLite, t: float) -> float:
	var hm := hill_mask(x, z, hills)
	var rg := 1.0 - absf(ridge.get_noise_2d(x, z)) * 2.0
	return 30.0 + Basins.LIFT + t + large.get_noise_2d(x, z) * 6.0 + detail.get_noise_2d(x, z) * 2.0 + hm * (20.0 + rg * 12.0)


## Distance from (x, z) to the nearest outcrop centre, in outcrop radii (with noise).
static func outcrop_r(x: float, z: float, outcrop: FastNoiseLite, centres: PackedVector2Array) -> float:
	var best := 1e9
	for c in centres:
		best = minf(best, Vector2(x, z).distance_to(c))
	return best / OUTCROP_RADIUS + outcrop.get_noise_2d(x, z) * 0.3


## 0 where trees grow normally, up to 1 in the middle of open plains.
static func plains_mask(x: float, z: float, plains: FastNoiseLite) -> float:
	return smoothstep(0.0, 0.3, plains.get_noise_2d(x, z))


## How far granite dome d (Geology.dome_of) moves the ground at (x, z), in
## metres: its broad rise and roll, and the hills over it worn down to a
## swell (no ridges, and only part of a hill's height). Without the peat
## hollows, boulders and tors. Static: the column workers and the basins'
## stream levels (Basins._levels) both use it.
static func moor_lift(d: PackedFloat32Array, x: float, z: float, strata: FastNoiseLite,
		hills: FastNoiseLite, ridge: FastNoiseLite) -> float:
	var mt := Geology.moor_in(d, x, z, strata)
	if mt <= 0.0:
		return 0.0
	var up := smoothstep(0.0, MOOR_FULL, mt)
	var out := up * (MOOR_RISE + strata.get_noise_2d(x * 0.8 + 5200.0, z * 0.8) * MOOR_ROLL)
	var hm := hill_mask(x, z, hills)
	if hm > 0.0:
		var rg := 1.0 - absf(ridge.get_noise_2d(x, z)) * 2.0
		out -= up * hm * (20.0 + rg * 12.0 - MOOR_HILL)
	return out


## Is (x, z) heath or peat ground of dome d: inside its ragged edge band
## (question 2508)?
static func on_moor(d: PackedFloat32Array, x: float, z: float, strata: FastNoiseLite) -> bool:
	var mt := Geology.moor_in(d, x, z, strata)
	return mt > 0.0 and mt + strata.get_noise_2d(x * 3.0 - 4100.0, z * 3.0) * MOOR_EDGE_BAND > MOOR_EDGE


## The biome layer at a column, for the player's Surroundings panel:
## "moor" on a granite dome's heath (Kyle, question 3333), else
## "taiga" (hills and woods alike beyond TAIGA_FROM_DEG, off the plains),
## "conifer_hills", "open_plains", "wildwood", "mixed_forest" or
## "lowland_forest" (the same masks the terrain and tree placement use).
## Wind.biome_at keeps a cached copy: the two change together.
func biome_at(x: float, z: float) -> String:
	var n := _noises()
	var dome := Geology.dome_of(floori(x / Geology.REGION), floori(z / Geology.REGION), seed)
	if not dome.is_empty() and on_moor(dome, x, z, Geology.noises(seed)[0]):
		return "moor"
	if z < 0.0 and taiga(x, z, n["forest"]) > 0.5 and plains_mask(x, z, n["plains"]) <= 0.5:
		return "taiga"
	if hill_mask(x, z, n["hills"]) > 0.5:
		return "conifer_hills"
	if plains_mask(x, z, n["plains"]) > 0.5:
		return "open_plains"
	if wildwood(x, z, n["forest"]) > 0.5:
		return "wildwood"
	if z < 0.0 and mixed_north(x, z, n["forest"]) > 0.5:
		return "mixed_forest"
	return "lowland_forest"


## Is column (x, z) on a river floodplain (FLOOD_W)? Read from the soil the
## generator recorded (only the floodplain's silt is FLOOD_SOIL deep), so it
## costs one lookup; false where the column isn't loaded.
static func on_floodplain(w: VoxelWorld, x: int, z: int) -> bool:
	return w != null and w.soil_at(x, z).y >= FLOOD_SOIL


func run(threaded: bool, all_regions := true) -> void:
	var t0 := Time.get_ticks_usec()
	_columns.clear()
	_col_todo.clear()
	_tree_cache.clear()
	_clump_cache.clear()
	_cache_cols.clear()
	_cache_check.clear()
	_cache_scan.clear()
	_built.clear()
	cave_passages.clear()
	cave_springs.clear()
	_job = {}
	world.generated_entities = []
	world.generated_cols = {}
	world.set_meta(Camps.META, [])
	world.set_meta(CaveCamps.META, [])
	OldSites.reset(world)
	Ruins.reset(world)
	TinCamps.reset(world)
	GreatCavern.reset(world)
	world.set_meta(SettlementSites.META, [])
	world.set_meta(SettlementSites.LEAN_META, [])
	world.set_meta(VillageSites.META, [])
	_reset_network()
	_place_noises = _noises()
	_stats = {"terrain_ms": 0.0, "features_ms": (Time.get_ticks_usec() - t0) / 1000.0}
	if all_regions:
		var lo := region_min()
		var rs := regions_across()
		for rz in range(lo.y, rs.y):
			for rx in range(lo.x, rs.x):
				build_region(Vector2i(rx, rz), threaded)
		GenPlacement.drop_some(self, -1)   # every region is made: none of the caches is read again
	_update_stats()


## The region past the map's east and south edges (x, z): regions run from
## region_min() up to this, exclusive.
func regions_across() -> Vector2i:
	return Vector2i(ceili(float(world.size_blocks.x) / REGION), ceili(float(world.size_blocks.z) / REGION))


## The map's north-west region (0, 0 or negative; VoxelWorld.set_span).
func region_min() -> Vector2i:
	return Vector2i(floori(float(world.min_blocks.x) / REGION), floori(float(world.min_blocks.z) / REGION))


func region_in_map(r: Vector2i) -> bool:
	var lo := region_min()
	var hi := regions_across()
	return r.x >= lo.x and r.y >= lo.y and r.x < hi.x and r.y < hi.y


## The region of chunk column cc.
static func region_of_column(cc: Vector2i) -> Vector2i:
	return Vector2i(floori(cc.x * VoxelDefs.CHUNK / float(REGION)), floori(cc.y * VoxelDefs.CHUNK / float(REGION)))

## The regions made so far, in the order they were made.
func built_regions() -> Array:
	return _built.keys()


func is_built(r: Vector2i) -> bool:
	return _built.has(r)


## Make region r (world generation phase 2, step 3: regions on demand): the
## generator's data for its chunk columns and the ring of columns around it
## (placement near its edge looks a little way out), its erratic boulders,
## then its generated entities column by column and its camps. Returns the
## new entities (also appended to world.generated_entities). Deterministic:
## a region comes out the same whichever regions were made before it, and
## whether it was made at once here or a little each frame (`start_region`).
func build_region(r: Vector2i, threaded: bool) -> Array:
	if _job.has("r"):
		return []   # finish the region in progress first (VoxelWorld does)
	if _built.has(r) or not region_in_map(r):
		return []
	_begin(r)
	if threaded and _col_todo.size() > 1:
		var gid := WorkerThreadPool.add_group_task(_column_data, _col_todo.size(), WorkerThreads.count(), true, "worldgen")
		LoadProgress.wait_group(gid, _col_todo.size(), 0.0, 0.45)
	else:
		for i in _col_todo.size():
			_column_data(i)
	_columns_done()
	_place_some(-1)
	return _finish_job()


## Start making region r in the background (faster region building, asked
## for by Block): its column data is worked out on worker threads while the
## game runs (on `WorkerThreads.background_count()` of them, so chunk fills
## and meshing started meanwhile still find a free one), then `step_job`
## carves its caves and places its entities a few columns a frame.
## One region at a time; false when one is already being made, r is made or
## outside the map.
func start_region(r: Vector2i) -> bool:
	if _job.has("r") or _built.has(r) or not region_in_map(r):
		return false
	_begin(r)
	if _col_todo.size() > 0:
		_job["gid"] = WorkerThreadPool.add_group_task(_column_data, _col_todo.size(), WorkerThreads.background_count(), true, "worldgen")
	else:
		_columns_in()
		_job["phase"] = "faces"
	return true


## Wait for the background region's column workers, if any are running
## (the world is leaving the tree: freed under them, they call into a freed
## generator; the walk test's exit on CI, 2026-12-21). The region is left
## unfinished: only for a world that is going away.
func wait_workers() -> void:
	if _job.has("gid"):
		WorkerThreadPool.wait_for_group_task_completion(int(_job["gid"]))
		_job.erase("gid")


## The region being made in the background, or null.
func job_region() -> Variant:
	return _job.get("r")


## True while region r is being made in the background.
func is_building(r: Vector2i) -> bool:
	return _job.has("r") and _job["r"] == r


## Work on the region in progress for about `budget_ms` of this frame.
## Returns its entities once it is finished (as build_region does), else
## null. `budget_ms` < 0 finishes it now, waiting for its workers.
## The steps, each a frame's share or more frames (the frame hitches pass,
## 2026-12-19: the caves and the hand-over ran in one frame, ~110 ms):
## the column workers; their data handed to the world; the caves laid out;
## carved a few columns a frame; cave water and boulders; the entities a few
## columns a frame; cave camps; camps and ids.
func step_job(budget_ms: float) -> Variant:
	if not _job.has("r"):
		return null
	var now := budget_ms < 0.0
	if _job.has("gid") or _job.has("cols_ready"):
		if _job.has("gid"):
			var gid: int = _job["gid"]
			if not now and not WorkerThreadPool.is_group_task_completed(gid):
				return null
			WorkerThreadPool.wait_for_group_task_completion(gid)
			_job.erase("gid")
		_job.erase("cols_ready")   # or _net_hold waited for them already
		_columns_in()
		_job["phase"] = "faces"
		if not now:
			return null   # assembling took this frame's share
	if _job.get("phase", "") == "faces":
		if not _faces_some(budget_ms):
			return null
		_job["phase"] = "caves"
		if not now:
			return null
	if _job.get("phase", "") == "caves":
		if not _job.has("cave"):
			_job["cave"] = Caves.carve_begin(self, _job["r"])
			if not now:
				return null
		if not Caves.carve_some(self, _job["cave"], budget_ms):
			return null
		_job["phase"] = "water"
		if not now:
			return null
	if _job.get("phase", "") == "water":
		if not Caves.water_some(self, _job["r"], _job["cave"], budget_ms):
			return null
		if not now and not _job.has("watered"):
			_job["watered"] = true
			return null   # the pools get a frame of their own
		_caves_done(_job["cave"])
		_job.erase("cave")
		_job["phase"] = "place"
		if not now:
			return null
	if not _place_some(budget_ms):
		return null
	if not _job.has("cave_camps"):
		# Cave camps (rare) search their rooms in a frame of their own (a few ms).
		var rooms: Array = _job.get("cave_rooms", [])
		_job["cave_camps"] = CaveCamps.place_region(self, _job["r"], rooms)
		if not now and not rooms.is_empty():
			return null
	# The abandoned camps and the old work sites each get a frame of their
	# own too (walking into new land on Low, 2026-12-28: with the ids they
	# held one frame 30 to 45 ms). The same calls in the same order as at once.
	if not now and not _job.has("camps"):
		_job["camps"] = Camps.place_region(self, _job["r"], _job["trees"])
		return null
	# (One kind of work site a call: some searches take several ms.)
	if not now and not _job.has("old_sites"):
		var st: Dictionary = _job.get_or_add("old_st", {})
		if OldSites.place_some(self, _job["r"], _job["trees"], _job["by_col"], st, budget_ms):
			_job["old_sites"] = st["out"]
		return null
	# A granite moor's old tin camp (TinCamps) looks for its place over as many
	# frames as it takes; a region with no moor has nothing to look for.
	if not now:
		if not _job.has("tin_camp"):
			_job["tin_camp"] = TinCamps.find_begin(self, _job["r"])
		if not TinCamps.find_some(self, _job["tin_camp"], _job["trees"], budget_ms):
			return null
		# So does a stone village's.
		if not _job.has("stone_village"):
			_job["stone_village"] = VillageSites.stone_begin(self, _job["r"])
		if not VillageSites.stone_some(self, _job["stone_village"], budget_ms):
			return null
	return _finish_job()


## Lay out the network around r and list the chunk columns to work out
## (main thread). The column workers read only what this made.
func _begin(r: Vector2i) -> void:
	_built[r] = true
	_job = {"r": r, "t0": Time.get_ticks_usec(), "k": 0, "by_col": {}, "order": [], "trees": []}
	var per := REGION / VoxelDefs.CHUNK
	var c0 := r * per
	# The water network and outcrops of every region whose columns are made
	# here or read by them (workers read the caches only).
	_ensure_nets(r, 2)
	_col_todo.clear()
	var sample_only: Array[Vector2i] = []
	for cz in range(c0.y - 1, c0.y + per + 1):
		for cx in range(c0.x - 1, c0.x + per + 1):
			var cc := Vector2i(cx, cz)
			if not world.in_map_column(cx, cz):
				continue
			if not world.columns.has(cc):
				_col_todo.append(cc)
			elif (cx < c0.x or cx >= c0.x + per) != (cz < c0.y or cz >= c0.y + per):
				# Already loaded halo heights can include later terrain edits.
				# Sample the four sides from seed, without publishing them again.
				sample_only.append(cc)
	_job["publish_count"] = _col_todo.size()
	_col_todo.append_array(sample_only)
	_columns.clear()
	for i in _col_todo.size():
		_columns.append({})
	var order: Array = _job["order"]
	for cz in range(c0.y, c0.y + per):
		for cx in range(c0.x, c0.x + per):
			if world.in_map_column(cx, cz):
				order.append(Vector2i(cx, cz))


## The column data is in: hand it to the world, carve the caves and place
## the boulders (a region made at once; `step_job` does the same in steps).
func _columns_done() -> void:
	_columns_in()
	_faces_some(-1.0)
	var st := Caves.carve_begin(self, _job["r"])
	Caves.carve_some(self, st, -1.0)
	_caves_done(st)


## The column data is in: hand it to the world.
func _columns_in() -> void:
	# A background fill (VoxelWorld.prefill_start) may still be reading the
	# world's columns and erratics, which this writes: let it finish first.
	world.prefill_poll(true)
	# Reuse fresh halo columns before assembly clears the worker results.
	var edge_heights := {}
	for i in _col_todo.size():
		if region_of_column(_col_todo[i]) != _job["r"]:
			edge_heights[_col_todo[i]] = _columns[i]["heights"]
	_assemble(range(_job["publish_count"]))
	_job["edge_heights"] = edge_heights
	_job["face_index"] = 0
	_col_todo.clear()
	_columns.clear()


## Keep boundary comparisons within the streaming budget before cave carving.
func _faces_some(budget_ms: float) -> bool:
	var start := Time.get_ticks_usec()
	var order: Array = _job["order"]
	var i: int = _job["face_index"]
	while i < order.size():
		var cc: Vector2i = order[i]
		var data: Array = world.column(cc)
		var gr: PackedInt32Array = data[3]
		if gr.size() > FACE_OFFSET:
			_finish_faces(cc, data[0], gr, _job["edge_heights"])
		i += 1
		if budget_ms >= 0.0 and Time.get_ticks_usec() - start >= budget_ms * 1000.0:
			_job["face_index"] = i
			return false
	_job.erase("edge_heights")
	_job.erase("face_index")
	var t1 := Time.get_ticks_usec()
	_stats["terrain_ms"] = float(_stats.get("terrain_ms", 0.0)) + (t1 - int(_job["t0"])) / 1000.0
	_job["t1"] = t1
	return true


## Karst caves (world generation phase 3) are carved into the region's
## column data before anything is placed on it: their water, then the
## boulders. `st` is Caves.carve_begin's state with every column carved.
func _caves_done(st: Dictionary) -> void:
	# Fill workers read the world's erratics, which the boulders add to.
	world.prefill_poll(true)
	var segs := Caves.carve_end(self, _job["r"], st)
	cave_passages[_job["r"]] = segs
	_job["cave_rooms"] = st.get("rooms", [])   # where a cave camp could go (CaveCamps)
	GreatCavern.carve(self, _job["r"])   # the one great cavern, in the region that holds it
	_stats["cave_passages"] = int(_stats.get("cave_passages", 0)) + segs.size() / Caves.STRIDE
	_place_erratics(_job["r"])


## Place the generated entities of the next chunk columns, for about
## `budget_ms` (all of them when < 0). True when every column is done.
## Each column's from the seed and the column data around it alone, with ids
## from the column (GeneratedEntities.id_for). Erratics are left out while
## placing (they belong to their own region, which may not be made yet) and
## anything that would stand in one is dropped afterwards.
func _place_some(budget_ms: float) -> bool:
	var order: Array = _job["order"]
	var by_col: Dictionary = _job["by_col"]
	var trees: Array = _job["trees"]
	var k: int = _job["k"]
	var t0 := Time.get_ticks_usec()
	var n := _place_noises
	_ignore_erratics = true
	while k < order.size():
		var cc: Vector2i = order[k]
		var list: Array = []
		for e in GenPlacement.entities_for_column(self, cc, n):
			if not _in_erratic(e["pos"]) and not GreatCavern.keeps_clear(world, e["pos"]):
				list.append(e)
		by_col[cc] = list
		for e in list:
			if e["type"] == "tree":
				trees.append(e)
		k += 1
		if budget_ms < 0.0:
			LoadProgress.at(0.55 + 0.45 * k / order.size())
		if budget_ms >= 0.0 and (Time.get_ticks_usec() - t0) / 1000.0 >= budget_ms:
			break
	_ignore_erratics = false
	_job["k"] = k
	_job["feat_us"] = int(_job.get("feat_us", 0)) + (Time.get_ticks_usec() - t0)
	return k >= order.size()


## Camps, ids and the region's entity list, last.
func _finish_job() -> Array:
	var r: Vector2i = _job["r"]
	var order: Array = _job["order"]
	var by_col: Dictionary = _job["by_col"]
	var t2 := Time.get_ticks_usec()
	# Abandoned camps (Block's progression aids): found per region, each
	# camp's entities going to its column, last.
	var camps: Array = _job["camps"] if _job.has("camps") else Camps.place_region(self, r, _job["trees"])
	for e in camps:
		var p: Vector3 = e["pos"]
		var cc := Vector2i(floori(p.x) >> 4, floori(p.z) >> 4)
		if by_col.has(cc):
			(by_col[cc] as Array).append(e)
	# Cave camps (Kyle, 2026-12-23), rare, after the camps.
	var cave_camps: Array = _job["cave_camps"] if _job.has("cave_camps") else CaveCamps.place_region(self, r, _job.get("cave_rooms", []))
	for e in cave_camps:
		var p: Vector3 = e["pos"]
		var cc := Vector2i(floori(p.x) >> 4, floori(p.z) >> 4)
		if by_col.has(cc):
			(by_col[cc] as Array).append(e)
	# Old work sites that teach a technique (Block, question 2212), after those.
	var old_sites: Array = _job["old_sites"] if _job.has("old_sites") else OldSites.place_region(self, r, _job["trees"], by_col, _job.get("old_st", {}))
	for e in old_sites:
		var p: Vector3 = e["pos"]
		var cc := Vector2i(floori(p.x) >> 4, floori(p.z) >> 4)
		if by_col.has(cc):
			(by_col[cc] as Array).append(e)
	# The old tinners' camp on a granite moor (Block, 2026-12-28), after those
	# and before the ruins, which keep clear of it.
	for e in TinCamps.place_region(self, r, _job["trees"], by_col, _job.get("tin_camp", {})):
		var p: Vector3 = e["pos"]
		var cc := Vector2i(floori(p.x) >> 4, floori(p.z) >> 4)
		if by_col.has(cc):
			(by_col[cc] as Array).append(e)
	# Stone Age ruins beyond the first map (Block, question 95506), after those.
	for e in Ruins.place_region(self, r, _job["trees"]):
		var p: Vector3 = e["pos"]
		var cc := Vector2i(floori(p.x) >> 4, floori(p.z) >> 4)
		if by_col.has(cc):
			(by_col[cc] as Array).append(e)
	# Stone Age band camps (settlements, first test version; Block,
	# 2026-12-23): their fire pits, after every other camp.
	for e in SettlementSites.place_region(self, r, _job["trees"]):
		var p: Vector3 = e["pos"]
		var cc := Vector2i(floori(p.x) >> 4, floori(p.z) >> 4)
		if by_col.has(cc):
			(by_col[cc] as Array).append(e)
	VillageSites.place_region(self, r, _job.get("stone_village", {}))   # where villages can stand, once their age has come (Villages)
	var out: Array = []
	var base := world.generated_entities.size()
	for cc in order:
		var list: Array = by_col[cc]
		for k in list.size():
			(list[k] as Dictionary)["id"] = GeneratedEntities.id_for(cc, k)
		if not list.is_empty():   # where the column's entities sit, for a quick save
			world.generated_cols[GeneratedEntities.column_key(cc)] = Vector2i(base + out.size(), list.size())
		out.append_array(list)
	world.generated_entities.append_array(out)
	GenPlacement.drop_settled(self, r)
	_stats["features_ms"] = float(_stats.get("features_ms", 0.0)) + (int(_job.get("feat_us", 0)) + Time.get_ticks_usec() - t2) / 1000.0
	_job = {}
	return out


## True when an erratic boulder stands in the column under p.
func _in_erratic(p: Vector3) -> bool:
	var e = world.erratics.get(Vector2i(floori(p.x), floori(p.z)))
	return e != null and p.y >= float((e as Vector3i).x) - 0.01


func _update_stats() -> void:
	world.gen_stats = {"terrain_ms": _stats.get("terrain_ms", 0.0), "features_ms": _stats.get("features_ms", 0.0),
		"entities": world.generated_entities.size(), "streams": _streams.size(), "ponds": _ponds.size(),
		"springs": world.springs.size(), "fords": _fords.size(), "ford_z": Array(_fords),
		"ford_x": _ford_centres(), "regions": regions_across(), "built_regions": _built.size(),
		"outcrops": _outcrops.size()}


## The river's centre x at each ford (for tests and debugging).
func _ford_centres() -> Array:
	var river: FastNoiseLite = _noises()["river"]
	var out: Array = []
	for k in _fords.size():
		out.append(int(round(river_center(_fords[k], seed, river, _ford_rx[k]))))
	return out


## The water network (rivers, streams, spring pools, ponds, fords) and the
## limestone outcrops are laid out region by region, each from the seed and
## its region alone (world generation phase 2, step 3: regions on demand),
## and cached: `_streams_of`, `_fords_of`, `_outcrops_of`, `_ponds_of`. A
## region's pieces only ever look at its neighbours' streams and outcrops,
## so a region comes out the same whichever regions were laid out first.
## Worker threads read the caches only after `_ensure_nets` filled them.
func _reset_network() -> void:
	var wc := GameData.survival_cfg("water")
	_river_mps = float(wc.get("river_mps", 0.9))
	_stream_mps = float(wc.get("stream_mps", 0.6))
	_net_streams.clear()
	_net_fords.clear()
	_net_outcrops.clear()
	_net_ponds.clear()
	_net_salt.clear()
	_net_hot.clear()
	_basins.clear()
	_net_isles.clear()
	_net_chan.clear()
	_net_bford.clear()
	_streams.clear()
	_ponds.clear()
	_fords = PackedInt32Array()
	_ford_rx = PackedInt32Array()
	_outcrops = PackedVector2Array()
	world.springs = PackedVector3Array()
	world.falls = {}
	world.fall_spots = PackedVector3Array()
	world.fall_feet = []
	world.fall_sheet = {}
	world.outcrops = PackedVector2Array()
	_net_n = {}


## Main thread, on a network cache miss, before the cache gets its new key:
## the background region's column workers (`start_region`) read these caches
## (`_net_*`) while the game runs, and adding to a Dictionary or Array while
## workers read it can move its storage under them and crash the game
## (.claude/rules/frame-time.md; the generator crash hunt, 2026-12-24). So a
## miss while they run waits for them first, and `step_job` then hands their
## data over as usual. Every region's own caches are filled in `_begin`
## before its workers start, so this waits only for a lookup of land further
## off (the F6 panel's nearest floodplain, a new caller). Workers never get
## here: they only read the caches.
func _net_hold() -> void:
	if _job.has("gid") and OS.get_thread_caller_id() == OS.get_main_thread_id():
		WorkerThreadPool.wait_for_group_task_completion(int(_job["gid"]))
		_job.erase("gid")
		_job["cols_ready"] = true


func _region_ok(r: Vector2i) -> bool:
	return region_in_map(r)


## Lay out the network of every region within `reach` of r (main thread),
## so workers can read it.
func _ensure_nets(r: Vector2i, reach: int) -> void:
	_streams_of(r)
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			LoadProgress.at(0.0)
			_chans_of(r + Vector2i(dx, dz))
			_ponds_of(r + Vector2i(dx, dz))
			_fords_of(r + Vector2i(dx, dz))


## Streams run from a spring near their region's edge to its river. Their
## level is set from the river upward: it rises a block at most every
## STREAM_RISE blocks, and only while the ground beside it is at least 2
## blocks higher, so water always runs downhill and rarely needs a raised
## bank. `levels` is indexed by x - `lo` (the region's west edge).
func _streams_of(r: Vector2i) -> Array:
	if _net_streams.has(r):
		return _net_streams[r]
	_net_hold()
	var out: Array = []
	_net_streams[r] = out
	if not _region_ok(r):
		return out
	var n := _net_noises()
	var large: FastNoiseLite = n["large"]
	var detail: FastNoiseLite = n["detail"]
	var hills: FastNoiseLite = n["hills"]
	var ridge: FastNoiseLite = n["ridge"]
	var river: FastNoiseLite = n["river"]
	var stream: FastNoiseLite = n["stream"]
	var w := world.size_blocks.x
	var d := world.size_blocks.z
	for sp in _stream_specs(r, d):
		var side: int = sp[0]
		var z0: float = sp[1]
		var phase: float = sp[2]
		var rx: int = sp[3]
		var lo := rx * REGION
		var hi := mini(lo + REGION, w) - 1
		var levels := PackedInt32Array()
		levels.resize(REGION)
		levels.fill(-1)
		# The stream rises from a spring a little way in from its region's
		# edge (world generation phase 1 details, asked for by Block).
		var inset := 24 + int(hash3(int(z0), 90, 0, seed) * 32.0)
		var x_src := lo + inset if side < 0 else hi - inset
		# Walk from the spring toward the river to find the junction.
		var x := x_src
		var x_end := x
		while x >= lo and x <= hi:
			var zc := stream_z(x, z0, phase, stream)
			var rc := river_center(zc, seed, river, rx)
			if (side < 0 and x >= rc) or (side > 0 and x <= rc):
				break
			x_end = x
			x -= side
		# Levels from the junction back up to the source.
		var lev := river_level(clampi(floori(stream_z(x_end, z0, phase, stream)), world.min_blocks.z, d - 1))
		var run_len := 0
		x = x_end
		while (side < 0 and x >= x_src) or (side > 0 and x <= x_src):
			var zc := stream_z(x, z0, phase, stream)
			run_len += 1
			# The mountains fade out round the first map's streams (`_column_data`), so the stream reads the land without them.
			if run_len >= STREAM_RISE and base_height(x, zc, large, detail, hills, ridge, Basins.tilt_at(x, zc, seed)) - 3.0 > lev:
				lev += 1
				run_len = 0
			levels[x - lo] = lev
			x += side
		var x0 := mini(x_end, x_src)
		var x1 := maxi(x_end, x_src)
		var st := {"side": side, "z0": z0, "phase": phase, "rx": rx, "lo": lo, "x0": x0, "x1": x1, "levels": levels,
			"junction_z": stream_z(x_end, z0, phase, stream),
			"spring": Vector3(x_src + 0.5, float(levels[x_src - lo]), stream_z(x_src, z0, phase, stream))}
		out.append(st)
		_streams.append(st)
		world.springs.append(Vector3(x_src + 0.5, float(levels[x_src - lo]) + 1.0, st["spring"].z))
	return out


## Fords: shallow, wide crossings with gravel bars, away from the river's
## steps and from stream mouths; FORD_Z.size() in each region's river.
func _fords_of(r: Vector2i) -> PackedInt32Array:
	if _net_fords.has(r):
		return _net_fords[r]
	_net_hold()
	var out := PackedInt32Array()
	_net_fords[r] = out
	if not _region_ok(r) or not in_first_map(r):
		return out
	var d := world.size_blocks.z
	for k in FORD_Z.size():
		var fz: int = r.y * REGION + FORD_Z[k] + int(hash3(k, 91, r.x * 101 + r.y, seed) * 24.0) - 12
		if fz > world.min_blocks.z + 8 and fz < d - 8 and river_level(fz - 9) == river_level(fz + 8) and not _junction_near(r.x, fz):
			out.append(fz)
			_fords.append(fz)
			_ford_rx.append(r.x)
	_net_fords[r] = out
	return out


## Ponds sit in hollows away from running water, at the ground's level
## there; a region's spring pools come first.
func _ponds_of(r: Vector2i) -> Array[Vector4]:
	if _net_ponds.has(r):
		return _net_ponds[r]
	_net_hold()
	var out: Array[Vector4] = []
	_net_ponds[r] = out
	if not _region_ok(r):
		return out
	var n := _net_noises()
	var large: FastNoiseLite = n["large"]
	var detail: FastNoiseLite = n["detail"]
	var hills: FastNoiseLite = n["hills"]
	var ridge: FastNoiseLite = n["ridge"]
	var river: FastNoiseLite = n["river"]
	var stream: FastNoiseLite = n["stream"]
	var outcrop: FastNoiseLite = n["outcrop"]
	var mount: FastNoiseLite = n["mount"]
	var springs: Array[Vector2] = []
	for st in _streams_of(r):
		var sp: Vector3 = st["spring"]
		out.append(Vector4(sp.x, sp.z, SPRING_RADIUS, sp.y))
		springs.append(Vector2(sp.x, sp.z))
	# Drainage basins: the spring pools of their rivers and streams, and lakes.
	var rr := Rect2(r.x * REGION, r.y * REGION, REGION, REGION)
	for ch in _chans_of(r):
		var p0: Vector2 = (ch["pts"] as PackedVector2Array)[0]
		if rr.has_point(p0) and not ch.has("outflow") and not ch.has("branch"):   # an outflow starts in its lake, a delta's side channel in its river
			out.append(Vector4(p0.x, p0.y, SPRING_RADIUS, float((ch["lev"] as PackedInt32Array)[0])))
			springs.append(p0)
	for b in _basins_near(r):
		var lk: Vector4 = _basin(b)["lake"]
		if rr.has_point(Vector2(lk.x, lk.y)) and not _basin(b)["sea"]:   # a sea basin has no lake (its sea is no pond)
			out.append(lk)
			springs.append(Vector2(lk.x, lk.y))
	# The region's salt spring (SaltSprings): a small pool on its fault.
	var salt := SaltSprings.pond_of(self, r)
	if salt.z > 0.0:
		out.append(salt)
		springs.append(Vector2(salt.x, salt.y))
	# The region's hot spring (HotSprings): a warm pool on a volcanic field's flank.
	var hot := HotSprings.pond_of(self, r)
	if hot.z > 0.0:
		out.append(hot)
		springs.append(Vector2(hot.x, hot.y))
	var near_oc := _outcrops_near(r)
	var per := REGION / POND_CELL
	var gz1 := mini((r.y + 1) * per, floori(float(world.size_blocks.z) / POND_CELL))
	var gx1 := mini((r.x + 1) * per, floori(float(world.size_blocks.x) / POND_CELL))
	for gz in range(maxi(r.y * per, floori(float(world.min_blocks.z) / POND_CELL)), gz1):
		for gx in range(maxi(r.x * per, floori(float(world.min_blocks.x) / POND_CELL)), gx1):
			for k in 2:
				if hash3(gx, 80 + k, gz, seed) > 0.55:
					continue
				var px := gx * POND_CELL + 20 + int(hash3(gx, 82 + k, gz, seed) * (POND_CELL - 40))
				var pz := gz * POND_CELL + 20 + int(hash3(gx, 84 + k, gz, seed) * (POND_CELL - 40))
				var rad := 5.0 + hash3(gx, 86 + k, gz, seed) * 6.0
				if hill_mask(px, pz, hills) > 0.35 or outcrop_r(px, pz, outcrop, near_oc) < 1.6:
					continue
				if Mountains.rise(px, pz, mount, large, ridge, hills) > 1.0:
					continue   # ponds lie in the low land, not on a mountain's slopes
				if _channel_dist(px, pz, river, stream) < rad + 24.0:
					continue
				var clash := false
				for sp in springs:
					if sp.distance_to(Vector2(px, pz)) < rad + 20.0:
						clash = true
				if _lake_dist(px, pz) < rad + 24.0 or Basins.sea_dist_at(px, pz, seed) < rad + Basins.SEA_COAST:
					clash = true
				for p in out:
					if Vector2(p.x, p.y).distance_to(Vector2(px, pz)) < p.z + rad + 12.0:
						clash = true
				if clash:
					continue
				var lev := int(floor(natural_height(px, pz, large, detail, hills, ridge, Basins.tilt_at(px, pz, seed), mount))) - 1
				out.append(Vector4(px, pz, rad, lev))
				_ponds.append(Vector4(px, pz, rad, lev))
	return out


## True if a stream joins region column rx's river within a ford's reach of z
## (a ford stays knee-deep only away from a stream mouth).
func _junction_near(rx: int, z: int) -> bool:
	var rz := floori(float(z) / REGION)
	for dz in range(-1, 2):
		for st in _streams_of(Vector2i(rx, rz + dz)):
			if absf(float(st["junction_z"]) - z) < FORD_HALF + VALLEY_HALF_WIDTH:
				return true
	return false


## True for the four regions of the first 1024 m map, which keep the strip
## layout (a river per region column, STREAMS-style streams, FORD_Z fords).
static func in_first_map(r: Vector2i) -> bool:
	return r.x >= 0 and r.y >= 0 and r.x * REGION < Basins.FIRST and r.y * REGION < Basins.FIRST


## Drainage basin b, laid out once (main thread); its springs in the map go
## to world.springs.
func _basin(b: Vector2i) -> Dictionary:
	if _basins.has(b):
		return _basins[b]
	var bas := Basins.layout(self, b)
	_basins[b] = bas
	for ch in bas["chans"]:
		_note_falls(ch)
		if ch.has("outflow") or ch.has("branch"):
			continue   # starts in its lake (or its river), not at a spring
		var p0: Vector2 = (ch["pts"] as PackedVector2Array)[0]
		if world.in_map_xz(floori(p0.x), floori(p0.y)):
			world.springs.append(Vector3(p0.x + 0.5, float((ch["lev"] as PackedInt32Array)[0]) + 1.0, p0.y))
			_streams.append(ch)
	return bas


## Metres the river bed at p is scoured deeper by the plunge pool of the
## waterfall on the channel segment from a along ab (the lip is at its
## middle), which drops `drop` blocks; hw is the channel's half width. 0
## above the lip and outside the pool. Deepest under the falling water,
## shelving up to the pool's rim (decided by Kyle, question 644).
static func plunge_extra(p: Vector2, a: Vector2, ab: Vector2, drop: int, hw: float) -> float:
	var dir := ab.normalized()
	var lip := a + ab * 0.5
	if (p - lip).dot(dir) < 0.0:
		return 0.0
	var r := minf(PLUNGE_R, hw * 0.85)
	var d := p.distance_to(lip + dir * minf(PLUNGE_OFF, r))
	if d >= r:
		return 0.0
	return minf(float(drop) * PLUNGE_PER_DROP, PLUNGE_MAX) * (1.0 - smoothstep(0.35, 1.0, d / r))


## Channel ch's waterfalls into world.falls: the block columns across the
## channel where the water drops, with their drop (Vector3(1, drop in
## metres, -1: the river's own water), read like a dam's spill.
func _note_falls(ch: Dictionary) -> void:
	var pts: PackedVector2Array = ch["pts"]
	var hw: float = ch["hw"]
	for f in ch.get("falls", []):
		var i: int = f[0]
		var a := pts[i]
		var b := pts[i + 1]
		var mid := (a + b) * 0.5
		var dir := (b - a).normalized()
		var across := Vector2(-dir.y, dir.x)
		world.fall_spots.append(Vector3(mid.x, float(f[1]), mid.y))
		# Its foot, on the plunge pool's surface (FallMist's spray and mist).
		world.fall_feet.append({"pos": Vector3(mid.x, float((ch["lev"] as PackedInt32Array)[i + 1]) + 1.0, mid.y),
			"dir": dir, "hw": hw, "drop": float(f[1])})
		FallSheet.note(world, mid, dir, hw)   # one smooth sheet over a slanting lip (Block, question 921)
		var k := -hw
		while k <= hw:
			for along in [-1.0, 0.0, 1.0]:
				var p: Vector2 = mid + across * k + dir * along
				world.falls[Vector2i(floori(p.x), floori(p.y))] = Vector3(1.0, float(f[1]), -1.0)
			k += 0.5


## The basins whose channels can reach region r.
func _basins_near(r: Vector2i) -> Array:
	var c := Basins.cell_of(r.x * REGION + REGION * 0.5, r.y * REGION + REGION * 0.5)
	var out: Array = []
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			out.append(c + Vector2i(dx, dz))
	return out


## The basin channels (rivers, streams) reaching region r, rivers first
## (main thread; workers read the cache after _ensure_nets).
func _chans_of(r: Vector2i) -> Array:
	if _net_chan.has(r):
		return _net_chan[r]
	_net_hold()
	# Channels whose valleys reach the region, and those near enough to keep
	# its mountains back (Mountains.RIVER_GAP, `_column_data`).
	var rr := Rect2(r.x * REGION, r.y * REGION, REGION, REGION).grow(8.0 + Mountains.RIVER_GAP)
	var rivers: Array = []
	var streams: Array = []
	var fords: Array = []
	for b in _basins_near(r):
		if not _net_isles.has(b):
			_net_isles[b] = Basins.isles_and_shoals(b, seed)
		var bas := _basin(b)
		for ch in bas["chans"]:
			if (ch["rect"] as Rect2).intersects(rr):
				if int(ch["kind"]) == Basins.RIVER:
					rivers.append(ch)
				else:
					streams.append(ch)
		for f in bas["fords"]:
			if Rect2(r.x * REGION, r.y * REGION, REGION, REGION).has_point(f["pos"]):
				fords.append(f)
	rivers.append_array(streams)
	_net_chan[r] = rivers
	_net_bford[r] = fords
	return rivers


## The basin fords in region r.
func _bfords_of(r: Vector2i) -> Array:
	_chans_of(r)
	return _net_bford[r]


## Distance from (x, z) to the nearest lake's edge.
func _lake_dist(x: float, z: float) -> float:
	var best := INF
	for b in _basins_near(Vector2i(floori(x / REGION), floori(z / REGION))):
		var lk: Vector4 = _basin(b)["lake"]
		best = minf(best, Vector2(x, z).distance_to(Vector2(lk.x, lk.y)) - lk.z * (1.0 + LAKE_LOBE))
	return best


## The streams to lay out in region r: [side, z0, phase, region column].
## Region (0, 0) keeps STREAMS; every other region gets as many, one in
## each third of its north-south span, rising on a side picked from the seed.
func _stream_specs(r: Vector2i, d: int) -> Array:
	var out: Array = []
	if not in_first_map(r):
		return out   # drainage basins lay out the rest (Basins)
	if r == Vector2i.ZERO:
		for st in STREAMS:
			out.append([int(st[0]), float(st[1]), float(st[2]), 0])
		return out
	for k in STREAMS.size():
		var h := r.x * 131 + r.y * 17 + k
		var side := -1 if hash3(h, 92, 0, seed) < 0.5 else 1
		var z0 := r.y * REGION + 40.0 + k * 150.0 + hash3(h, 93, 0, seed) * 100.0
		if z0 > d - 24:
			continue
		out.append([side, z0, hash3(h, 94, 0, seed) * TAU, r.x])
	return out


## Outcrop centres: region (0, 0) keeps OUTCROPS; every other region gets
## OUTCROPS_PER_REGION, kept clear of its river and streams and of each other.
func _outcrops_of(r: Vector2i) -> PackedVector2Array:
	if _net_outcrops.has(r):
		return _net_outcrops[r]
	_net_hold()
	var out := PackedVector2Array()
	_net_outcrops[r] = out
	if not _region_ok(r):
		return out
	if r == Vector2i.ZERO:
		out = PackedVector2Array(OUTCROPS)
	else:
		var n := _net_noises()
		var river: FastNoiseLite = n["river"]
		var w := world.size_blocks.x
		var d := world.size_blocks.z
		for k in OUTCROPS_PER_REGION:
			for attempt in 8:
				var h := (r.x * 131 + r.y * 17) * 16 + k * 8 + attempt
				var c := Vector2(r.x * REGION + 40.0 + hash3(h, 95, 0, seed) * (REGION - 80.0),
					r.y * REGION + 40.0 + hash3(h, 96, 0, seed) * (REGION - 80.0))
				if c.x > w - 40 or c.y > d - 40:
					continue
				if _channel_dist(c.x, c.y, river, n["stream"]) < OUTCROP_RADIUS + 30.0:
					continue
				var clash := false
				for o in out:
					if o.distance_to(c) < OUTCROP_RADIUS * 4.0:
						clash = true
				if not clash:
					out.append(c)
					break
	_net_outcrops[r] = out
	_outcrops.append_array(out)
	world.outcrops.append_array(out)
	return out


## The outcrops of region r and the eight around it.
func _outcrops_near(r: Vector2i) -> PackedVector2Array:
	var out := PackedVector2Array()
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			out.append_array(_outcrops_of(r + Vector2i(dx, dz)))
	return out


## The outcrops around block column (x, z) (its region and the eight around).
func _outcrops_at(x: float, z: float) -> PackedVector2Array:
	return _outcrops_near(Vector2i(floori(x / REGION), floori(z / REGION)))


## The streams of region r and the eight around it.
func _streams_near(r: Vector2i) -> Array:
	var out: Array = []
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			out.append_array(_streams_of(r + Vector2i(dx, dz)))
	return out


## The ponds and spring pools of region r and the eight around it.
func _ponds_near(r: Vector2i) -> Array[Vector4]:
	var out: Array[Vector4] = []
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			out.append_array(_ponds_of(r + Vector2i(dx, dz)))
	return out


## The fens whose lakes lie in the regions round (x, z), as Fens.among gives
## them; kept per region (placement asks column by column). Main thread.
var _fens_by_region: Dictionary = {}
func fens_near(x: float, z: float) -> Array:
	var reg := Vector2i(floori(x / REGION), floori(z / REGION))
	if not _fens_by_region.has(reg):
		_fens_by_region[reg] = Fens.among(_ponds_near(reg), seed)
	return _fens_by_region[reg]


## The streams whose region is r's or above or below it (a chunk column's
## stream banks); r is a chunk column's rect.
func _streams_col(r: Rect2i) -> Array:
	var reg := Vector2i(floori(float(r.position.x) / REGION), floori(float(r.position.y) / REGION))
	var out: Array = []
	for dz in range(-1, 2):
		out.append_array(_streams_of(reg + Vector2i(0, dz)))
	return out


## The ford z's of the river through chunk column rect r (its region and
## the regions above and below).
func _fords_col(r: Rect2i) -> PackedInt32Array:
	var reg := Vector2i(floori(float(r.position.x) / REGION), floori(float(r.position.y) / REGION))
	var out := PackedInt32Array()
	for dz in range(-1, 2):
		out.append_array(_fords_of(reg + Vector2i(0, dz)))
	return out


func _net_noises() -> Dictionary:
	if _net_n.is_empty():
		_net_n = _noises()
	return _net_n


## Distance from (x, z) to the nearest river or stream centre line.
func _channel_dist(x: float, z: float, river: FastNoiseLite, stream: FastNoiseLite) -> float:
	var rx := region_of(x)
	var rz := floori(z / REGION)
	var best := INF
	# The first map's strip rivers (Basins: the rest are basin channels).
	if z >= 0.0 and z < Basins.FIRST:
		for k in [rx, rx + (1 if fposmod(x, REGION) >= REGION * 0.5 else -1)]:
			if k >= 0 and k * REGION < Basins.FIRST and k * REGION >= world.min_blocks.x and k * REGION < world.size_blocks.x:
				best = minf(best, absf(x - river_center(z, seed, river, k)))
	var p := Vector2(x, z)
	for ch in _chans_of(Vector2i(rx, rz)):
		if (ch["rect"] as Rect2).grow(40.0).has_point(p):
			best = minf(best, Basins.dist_to(ch, p))
	for dz in range(-1, 2):
		for s in _streams_of(Vector2i(rx, rz + dz)):
			if x >= int(s["x0"]) and x <= int(s["x1"]):
				best = minf(best, absf(z - stream_z(x, s["z0"], s["phase"], stream)))
	return best


## Hand each worker's column data to the world (copies: packed arrays in a
## Dictionary are shared by reference).
func _assemble(indices: Array) -> void:
	for i in indices:
		var col: Dictionary = _columns[i]
		var hs: PackedInt32Array = col["heights"]
		var wd: PackedFloat32Array = col["water_dist"]
		var fl: PackedVector2Array = col["water_flow"]
		var gr: PackedInt32Array = col["grounds"]
		var tp: PackedInt32Array = col["tops"]
		var hv: PackedInt32Array = col["halves"]
		world.set_column(_col_todo[i],
			hs.duplicate(), wd.duplicate(), fl.duplicate(), gr.duplicate(), tp.duplicate(), hv.duplicate())
		col.clear()


## Interior faces were resolved by the column worker. Only boundary cells
## need the neighbouring heights. Ignore missing land at the world border.
func _finish_faces(cc: Vector2i, hs: PackedInt32Array, gr: PackedInt32Array, edge_heights: Dictionary) -> void:
	var sides: Array[PackedInt32Array] = []
	for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var near := cc + step
		if region_of_column(near) == region_of_column(cc):
			sides.append(world.column(near)[0])
		else:
			sides.append(edge_heights.get(near, PackedInt32Array()))
	for k: int in 16:
		for ci: int in [k, 240 + k, k * 16, k * 16 + 15]:
			var line := gr[FACE_OFFSET + ci]
			if line <= 0:
				continue
			var x := ci & 15
			var low := hs[ci]
			if x > 0:
				low = mini(low, hs[ci - 1])
			elif not sides[0].is_empty():
				low = mini(low, sides[0][ci + 15])
			if x < 15:
				low = mini(low, hs[ci + 1])
			elif not sides[1].is_empty():
				low = mini(low, sides[1][ci - 15])
			if ci >= 16:
				low = mini(low, hs[ci - 16])
			elif not sides[2].is_empty():
				low = mini(low, sides[2][ci + 240])
			if ci < 240:
				low = mini(low, hs[ci + 16])
			elif not sides[3].is_empty():
				low = mini(low, sides[3][ci - 240])
			gr[FACE_OFFSET + ci] = maxi(line, mini(hs[ci], low + 1))


## Worker: the generator's data for chunk column i (index cx + cz * size_x):
## surface heights, water distance, current, soil and water surface per
## column. The blocks come later, from this data (`fill_column`).
func _column_data(i: int) -> void:
	_sample_column(_col_todo[i].x, _col_todo[i].y, _columns[i])


func _sample_column(cx: int, cz: int, result: Dictionary) -> void:
	var n := _noises()
	var tops := PackedInt32Array()
	tops.resize(256)
	# Quarter-block terrain: the half-height state of each column's top block
	# (0 when the top is a whole block).
	var halves := PackedInt32Array()   # block states: any state can be generated
	halves.resize(256)
	var half_of: PackedInt32Array = _half_variant
	var bed_half_of: PackedInt32Array = _bed_half_variant
	var heights := PackedInt32Array()
	heights.resize(256)
	var wdists := PackedFloat32Array()
	wdists.resize(256)
	var flows := PackedVector2Array()
	flows.resize(256)
	# Soil per column (Block, Q54): the generated top soil block (0 = bare
	# rock), its depth in blocks, and how far into the hills (0-255).
	var grounds := PackedInt32Array()   # the top soil is a block state: any state can be generated
	grounds.resize(256 * 3)
	var river_mps := _river_mps
	var stream_mps := _stream_mps
	var large: FastNoiseLite = n["large"]
	var detail: FastNoiseLite = n["detail"]
	var clayn: FastNoiseLite = n["clay"]
	var bedn: FastNoiseLite = n["bed"]
	var streamn: FastNoiseLite = n["stream"]
	var outn: FastNoiseLite = n["outcrop"]
	var hillsn: FastNoiseLite = n["hills"]
	var ridgen: FastNoiseLite = n["ridge"]
	var rivern: FastNoiseLite = n["river"]
	var forestn: FastNoiseLite = n["forest"]
	var plainsn: FastNoiseLite = n["plains"]
	var forest_floor := _forest_floor
	var mountn: FastNoiseLite = n["mount"]
	var floodn: FastNoiseLite = n["flood"]
	var oxn: FastNoiseLite = n["oxbow"]
	var sd := seed
	# Thread-local packed copies of the water network (see ChunkMesher's rule).
	# A chunk column never straddles a region edge, so one river serves it.
	var rx := region_of(cx * 16)
	var reg := Vector2i(rx, floori(cz * 16.0 / REGION))
	# The network of the regions around, read from the caches build_region
	# filled first (_ensure_nets); thread-local packed copies.
	var near_streams: Array = []
	var near_ponds: Array = []
	var near_oc := PackedVector2Array()
	var fords := PackedInt32Array()
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var nr := reg + Vector2i(dx, dz)
			near_streams.append_array(_net_streams.get(nr, []))
			near_ponds.append_array(_net_ponds.get(nr, []))
			near_oc.append_array(_net_outcrops.get(nr, PackedVector2Array()))
			if dx == 0:
				fords.append_array(_net_fords.get(nr, PackedInt32Array()))
	var ns := near_streams.size()
	var s_x0 := PackedInt32Array()
	var s_x1 := PackedInt32Array()
	var s_lo := PackedInt32Array()
	var s_z0 := PackedFloat32Array()
	var s_ph := PackedFloat32Array()
	var s_side := PackedInt32Array()
	var s_lv: Array[PackedInt32Array] = []
	for s in near_streams:
		s_x0.append(int(s["x0"]))
		s_x1.append(int(s["x1"]))
		s_lo.append(int(s["lo"]))
		s_z0.append(float(s["z0"]))
		s_ph.append(float(s["phase"]))
		s_side.append(int(s["side"]))
		var lv: PackedInt32Array = s["levels"]
		s_lv.append(lv)
	# Only ponds near enough to shape this column or to be its nearest water
	# within placement range (CULL_M) are looked at; further ones can't
	# change anything placement reads.
	var centre := Vector2(cx * 16 + 8, cz * 16 + 8)
	# Mountain ranges (Block, question 3220) can rise somewhere in this chunk
	# column: the waters near enough to keep them back (Mountains.*_GAP) are
	# looked at too.
	var mtn_col := Mountains.may_rise(mountn, centre.x, centre.y)
	var pond_reach := CULL_M + (Mountains.POND_GAP if mtn_col else 0.0)
	var ponds := PackedVector4Array()
	for p in near_ponds:
		if centre.distance_to(Vector2(p.x, p.y)) < p.z * (2.0 + 2.0 * LAKE_LOBE) + pond_reach:
			ponds.append(p)
	# Salt springs whose crust can reach this chunk column (SaltSprings).
	var salts := PackedVector4Array()
	for s in SaltSprings.cached_near(self, reg):
		if centre.distance_to(Vector2(s.x, s.y)) < s.z + SaltSprings.CRUST_M + SaltSprings.CRUST_WOBBLE + 12.0:
			salts.append(s)
	var salt_crust := _salt_crust
	var hot_group := HotSprings.cached(self, reg)   # this region's hot spring group (a chunk column never straddles a region)
	var sinter_crust := _sinter_crust
	var sulphur_crust := _sulphur_crust
	var heath := _heath
	var peat := _peat
	var outcrops := PackedVector2Array()
	for o in near_oc:
		if centre.distance_to(o) < OUTCROP_RADIUS * 1.6 + 24.0:
			outcrops.append(o)
	# Drainage basins (Block, question 161): the land's tilt, and the basin
	# channels and fords near this chunk column as packed copies. The first
	# map keeps its strip river and streams and no basin channel reaches it.
	var crect := Rect2(cx * 16, cz * 16, 16, 16)
	var cones := Basins.cones_for(crect, sd)
	var strip := in_first_map(reg)
	var c_seg0 := PackedInt32Array()   # per channel: its first segment in the seg arrays
	var c_hw := PackedFloat32Array()
	var c_valley := PackedFloat32Array()
	var c_deep := PackedFloat32Array()
	var c_kind := PackedInt32Array()
	var seg_a := PackedVector2Array()
	var seg_b := PackedVector2Array()
	var seg_la := PackedInt32Array()
	var seg_lb := PackedInt32Array()
	var seg_hw := PackedFloat32Array()   # half width per segment: a river widens into the sea (Basins "mouth")
	var bf_pos := PackedVector2Array()
	var bf_dir := PackedVector2Array()
	var bf_hw := PackedFloat32Array()
	# Segments further than a channel's valley that only keep the mountains
	# back (Mountains.gap): ends, the valley width and the gap's reach.
	var g_a := PackedVector2Array()
	var g_b := PackedVector2Array()
	var g_v := PackedFloat32Array()
	var g_r := PackedFloat32Array()
	# River segments near enough for a floodplain (FLOOD_REACH), with their
	# levels and half widths: a separate list, so the valleys stay as they were.
	var f_a := PackedVector2Array()
	var f_b := PackedVector2Array()
	var f_la := PackedInt32Array()
	var f_lb := PackedInt32Array()
	var f_hw := PackedFloat32Array()
	if not strip:
		for ch in _net_chan.get(reg, []):
			if int(ch["kind"]) == Basins.RIVER and (ch["rect"] as Rect2).grow(FLOOD_REACH).intersects(crect):
				var fr := crect.grow(FLOOD_REACH)
				var fpts: PackedVector2Array = ch["pts"]
				var flev: PackedInt32Array = ch["lev"]
				for pi in fpts.size() - 1:
					var a := fpts[pi]
					var b := fpts[pi + 1]
					if minf(a.x, b.x) > fr.end.x or maxf(a.x, b.x) < fr.position.x or minf(a.y, b.y) > fr.end.y or maxf(a.y, b.y) < fr.position.y:
						continue
					f_a.append(a)
					f_b.append(b)
					f_la.append(flev[pi])
					f_lb.append(flev[pi + 1])
					f_hw.append(float(ch["hw"]))
			var vw0 := float(ch["valley"])
			var gap_r := Mountains.RIVER_GAP if int(ch["kind"]) == Basins.RIVER else Mountains.STREAM_GAP
			var cr := crect.grow(vw0 + 1.0 + maxf(BANK_REACH, Mountains.RIVER_GAP if mtn_col else 0.0))
			if not (ch["rect"] as Rect2).intersects(cr):
				continue
			var crn := crect.grow(vw0 + BANK_REACH + 1.0)
			var pts: PackedVector2Array = ch["pts"]
			var lev: PackedInt32Array = ch["lev"]
			var first := seg_a.size()
			var far := PackedInt32Array()
			var near_d := INF
			for pi in pts.size() - 1:
				var a := pts[pi]
				var b := pts[pi + 1]
				if minf(a.x, b.x) > cr.end.x or maxf(a.x, b.x) < cr.position.x or minf(a.y, b.y) > cr.end.y or maxf(a.y, b.y) < cr.position.y:
					continue
				if mtn_col:
					near_d = minf(near_d, Basins.seg_dist(centre, a, b))
				if minf(a.x, b.x) > crn.end.x or maxf(a.x, b.x) < crn.position.x or minf(a.y, b.y) > crn.end.y or maxf(a.y, b.y) < crn.position.y:
					far.append(pi)
					continue
				seg_a.append(a)
				seg_b.append(b)
				seg_la.append(lev[pi])
				seg_lb.append(lev[pi + 1])
				var shw: float = float(ch["hw"])
				if ch.has("mouth"):
					var left := float(pts.size() - 2 - pi) * Basins.STEP
					shw *= lerpf(Basins.MOUTH_WIDE, 1.0, smoothstep(0.0, Basins.MOUTH_M, left))
				seg_hw.append(shw)
			# Of the far segments, only those that can be nearest to some
			# spot of this chunk column (within its half diagonal, twice).
			for pi in far:
				if Basins.seg_dist(centre, pts[pi], pts[pi + 1]) <= near_d + 22.7:
					g_a.append(pts[pi])
					g_b.append(pts[pi + 1])
					g_v.append(vw0)
					g_r.append(gap_r)
			if seg_a.size() == first:
				continue
			c_seg0.append(first)
			c_hw.append(float(ch["hw"]))
			c_valley.append(float(ch["valley"]))
			c_deep.append(float(ch["deep"]))
			c_kind.append(int(ch["kind"]))
		for f in _net_bford.get(reg, []):
			if crect.grow(FORD_HALF + 12.0).has_point(f["pos"]):
				bf_pos.append(f["pos"])
				bf_dir.append(f["dir"])
				bf_hw.append(float(f["hw"]))
	var nch := c_seg0.size()
	c_seg0.append(seg_a.size())
	# Where each of those ponds' water runs out, if a river starts in it: the
	# current always leads on toward the sea (Kyle, 2026-12-28).
	var pond_out := PackedVector2Array()
	for p in ponds:
		pond_out.append(Vector2(INF, INF))
		if strip or p.z < Basins.MEET_R:
			continue
		for ch in _net_chan.get(reg, []):
			if not ch.has("outflow"):
				continue
			var pts: PackedVector2Array = ch["pts"]
			if pts[0].distance_to(Vector2(p.x, p.y)) >= p.z:
				continue
			for q in pts:
				if q.distance_to(Vector2(p.x, p.y)) > pond_r(p, q.x, q.y):
					pond_out[pond_out.size() - 1] = q
					break
	# The sea near this chunk column (Basins.seas_for; empty inland).
	var seas := PackedVector4Array()
	var seas_all := PackedVector4Array()   # the same with its shoals' banks and reefs
	var deltas := PackedVector4Array()   # the big rivers' muddy mouths near it (Deltas)
	if not strip:
		seas_all = Basins.seas_for(crect, sd, Basins.SEA_COAST, _net_isles)
		seas = Basins.without_banks(seas_all)
		if not seas.is_empty():
			deltas = Deltas.near(_net_chan.get(reg, []), crect)
	# The volcanic field of this column's geology region (a chunk column never
	# straddles one), with its own strata noise (Geology.volcanic).
	var vent := Geology.vent_of(floori(cx * 16.0 / Geology.REGION), floori(cz * 16.0 / Geology.REGION), sd)
	var vstrata: FastNoiseLite = null
	if not vent.is_empty():
		vstrata = Geology.noises(sd)[0]
	# The noises of the chalk belts (Geology.chalk).
	var chalk_n := Geology.noises(sd)
	# The granite dome of this column's geology region, and its tors.
	var dome := Geology.dome_of(floori(cx * 16.0 / Geology.REGION), floori(cz * 16.0 / Geology.REGION), sd)
	var dstrata: FastNoiseLite = null
	var dtors := PackedVector2Array()
	if not dome.is_empty():
		dstrata = Geology.noises(sd)[0]
		dtors = Geology.tors(dome, sd)
	# The fens round basin lakes (Fens; Kyle, question 3101): one entry per
	# pond, empty for a pond without one.
	var pond_fens: Array[PackedFloat32Array] = []
	var any_fen := false
	for p in ponds:
		var pf := Fens.of_pond(p, sd)
		pond_fens.append(pf)
		any_fen = any_fen or not pf.is_empty()
	var bog_moss := _bog_moss
	for lz in 16:
		var z := cz * 16 + lz
		var rc := river_center(z, sd, rivern, rx)
		var rl := river_level(z)
		# The river runs south (+z) along its own bends.
		var rdir := Vector2(river_center(z + 1, sd, rivern, rx) - river_center(z - 1, sd, rivern, rx), 2.0).normalized()
		var at_ford := false
		for fz in fords:
			if absf(float(z - fz)) <= FORD_HALF:
				at_ford = true
		for lx in 16:
			var x := cx * 16 + lx
			var fh := base_height(x, z, large, detail, hillsn, ridgen, Basins.tilt_from(cones, x, z))
			var hm := hill_mask(x, z, hillsn)
			var surface := VoxelDefs.GRASS
			var sub := VoxelDefs.DIRT
			var soil := 3 + int(detail.get_noise_2d(x + 500, z) * 1.5)
			var rock_line := 0
			var scree := false   # loose stone on the mountains (Mountains.cover)
			if hm > 0.5:
				# Thin, stony soil on the hills; bare rock on the high ridges.
				soil = maxi(1, soil - 1)
				if hm > 0.85 and ridgen.get_noise_2d(x, z) * ridgen.get_noise_2d(x, z) < 0.004:
					soil = 0
			# Limestone outcrops (bare rock in the middle, thin soil at the rim).
			var r := outcrop_r(x, z, outn, outcrops)
			if r < 1.0:
				fh += (1.0 - r) * (1.0 - r) * 14.0
				if r < OUTCROP_BARE:
					soil = 0
				else:
					soil = 1
			# Volcanic fields (Block, 2026-12-20): a low broad rise round the
			# vent, thin soil over the basalt, bare rock near the vent.
			if not vent.is_empty():
				var vt := Geology.volcanic(x, z, sd, vstrata)
				if vt > 0.0:
					fh += vt * vt * VOLCANO_RISE
					# Bare basalt in ragged patches through the thin soil.
					if vt + vstrata.get_noise_2d(x * 2.0 + 300.0, z * 2.0) * 0.4 > Geology.BARE_FROM:
						soil = 0
					elif vt > Geology.THIN_FROM:
						soil = mini(soil, 1)
			# Granite moor: a rolling upland over the dome, heath on two blocks
			# of soil, tors and boulders of bare granite, peat in its hollows.
			if not dome.is_empty():
				var mt := Geology.moor_in(dome, x, z, dstrata)
				if mt > 0.0:
					var up := smoothstep(0.0, MOOR_FULL, mt)
					fh += moor_lift(dome, x, z, dstrata, hillsn, ridgen)
					if on_moor(dome, x, z, dstrata):
						surface = heath
						soil = 2
						var wet := dstrata.get_noise_2d(x * 1.1 + 7300.0, z * 1.1)
						if mt > MOOR_PEAT_FROM and wet > 0.42:
							var dip := smoothstep(0.42, 0.62, wet)
							fh -= dip * MOOR_PEAT_DIP
							if dip > 0.35:
								surface = peat
								soil = 3
						elif hash3(x, 93, z, sd) < MOOR_BOULDERS * up:
							soil = 0
							fh += 0.5 + floorf(hash3(x, 94, z, sd) * 2.0) * 0.5
						for tp in dtors:
							var th := Geology.tor_height(tp, x, z, sd)
							if th > 0.0:
								soil = 0
								fh += th
			# Chalk downs (Block, 2026-12-27, question 98601): thin, pale soil over
			# a chalk belt, the chalk bare in ragged patches along its middle.
			if vent.is_empty() and dome.is_empty():
				var ch := Geology.chalk(x, z, sd, chalk_n[0], chalk_n[1])
				if ch > 0.0:
					if ch > 0.6 and hash3(x >> 1, 97, z >> 1, sd) < (ch - 0.6) * 0.3:
						soil = 0
					elif ch > Geology.CHALK_THIN_FROM:
						soil = mini(soil, 2)
			var fh_nat := fh   # the land before the waters shape it (floodplains)
			var wet_floor := -INF   # the highest floor a water's valley keeps the ground at here
			# Valleys: each river reach, stream and pond pulls the ground down
			# to just above its own water level and keeps it from dipping below.
			var wd := 1e9
			var ch_level := -1
			var ch_depth := 1.0   # water depth in metres, rounded to 0.5 m below
			var ch_kind := 0   # 1 river, 2 stream, 3 pond
			var flow := Vector2.ZERO
			var dr := absf(float(x) - rc) if strip else INF
			# How much of the mountains' rise is left here: they fall away
			# toward every river, stream and pond (Mountains.gap).
			var gap := Mountains.gap(dr, RIVER_VALLEY, Mountains.RIVER_GAP)
			if dr < RIVER_VALLEY + BANK_REACH:
				var t := smoothstep(RIVER_HALF_WIDTH, RIVER_VALLEY, dr)
				var fl := rl + 1.0 - BANK_DIP * (1.0 - smoothstep(RIVER_HALF_WIDTH, RIVER_HALF_WIDTH + BANK_TAPER, dr))
				var low := WorldGenerator.bank_floor(fl, dr - RIVER_HALF_WIDTH)
				fh = maxf(lerpf(fl, fh, t), low)
				wet_floor = maxf(wet_floor, low)
			wd = dr - RIVER_HALF_WIDTH + STREAM_HALF_WIDTH
			if dr < RIVER_HALF_WIDTH:
				ch_kind = 1
				ch_level = rl
				# Deepening smoothly toward the middle, in half-metre steps (Block, question 192).
				ch_depth = lerpf(3.0, 1.0, smoothstep(0.3, 0.85, dr / RIVER_HALF_WIDTH))
				if at_ford:
					ch_depth = 1.0   # knee to waist deep all the way across
				if dr >= RIVER_HALF_WIDTH - SHALLOW_RING:
					ch_depth = SHALLOW_DEPTH   # the shallow ring at the edge (question 920)
				# Fastest mid-channel, slower toward the banks.
				var e := dr / RIVER_HALF_WIDTH
				flow = rdir * river_mps * (1.0 - 0.6 * e * e)
			for si in ns:
				if x < s_x0[si] or x > s_x1[si]:
					if mtn_col:
						# Round the stream's spring end too.
						var xe := clampi(x, s_x0[si], s_x1[si])
						var de := Vector2(x - xe, float(z) - stream_z(xe, s_z0[si], s_ph[si], streamn)).length()
						gap = minf(gap, Mountains.gap(de, VALLEY_HALF_WIDTH, Mountains.STREAM_GAP))
					continue
				var sl: int = s_lv[si][x - s_lo[si]]
				var ds := absf(float(z) - stream_z(x, s_z0[si], s_ph[si], streamn))
				gap = minf(gap, Mountains.gap(ds, VALLEY_HALF_WIDTH, Mountains.STREAM_GAP))
				if ds < VALLEY_HALF_WIDTH + BANK_REACH:
					var t := smoothstep(STREAM_HALF_WIDTH, VALLEY_HALF_WIDTH, ds)
					var fl := sl + 1.0 - BANK_DIP * (1.0 - smoothstep(STREAM_HALF_WIDTH, STREAM_HALF_WIDTH + BANK_TAPER, ds))
					var low := WorldGenerator.bank_floor(fl, ds - STREAM_HALF_WIDTH)
					fh = maxf(lerpf(fl, fh, t), low)
					wet_floor = maxf(wet_floor, low)
				wd = minf(wd, ds)
				if ds < STREAM_HALF_WIDTH and ch_kind == 0:
					ch_kind = 2
					ch_level = sl
					ch_depth = lerpf(2.0, 1.0, smoothstep(0.7, 1.9, ds))
					if ds >= STREAM_HALF_WIDTH - SHALLOW_RING:
						ch_depth = SHALLOW_DEPTH
					# Streams run from their source edge toward the river (-side in x).
					var sdz := stream_z(x + 1, s_z0[si], s_ph[si], streamn) - stream_z(x - 1, s_z0[si], s_ph[si], streamn)
					var e := ds / STREAM_HALF_WIDTH
					flow = Vector2(2.0, sdz).normalized() * (-1.0 if s_side[si] > 0 else 1.0) * stream_mps * (1.0 - 0.6 * e * e)
			# Basin channels: each pulls the ground down to its nearest
			# point's level like the strip river and streams; rivers first.
			var bbar := false
			var bford := false
			var bford_lev := -1
			var pc := Vector2(x + 0.5, z + 0.5)
			var curtain := -1   # a waterfall's sheet: water up to the fall's top just below its lip
			var pool_extra := 0.0   # a waterfall's plunge pool: metres deeper than the channel's own bed
			var keep := -INF   # the banks of the channels and ponds here: the coast doesn't pull the ground below them
			var vt := 1.0      # 0 in a basin channel, 1 outside its valley (a fen leaves valleys as they are)
			for ci in nch:
				var best := INF
				var bl := 0
				var bdir := Vector2.ZERO
				var bcurt := -1
				var bhw := c_hw[ci]
				var fall_bank := -1   # the fall's top, for banks beside a waterfall's sheet
				var plunge := 0.0     # metres the bed is scoured deeper here, in a fall's plunge pool
				for si in range(c_seg0[ci], c_seg0[ci + 1]):
					var a := seg_a[si]
					var ab := seg_b[si] - a
					var t := clampf((pc - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
					var dd := pc.distance_to(a + ab * t)
					if seg_la[si] - seg_lb[si] >= 3 and t >= 0.5 and (t - 0.5) * ab.length() <= 1.5:
						# The banks beside the sheet stand at the fall's top
						# too, so the sheet pours from a notch in the ledge
						# instead of standing free of it (Block, 2026-12-19).
						fall_bank = maxi(fall_bank, seg_la[si])
					if seg_la[si] - seg_lb[si] >= 3:
						plunge = maxf(plunge, WorldGenerator.plunge_extra(pc, a, ab, seg_la[si] - seg_lb[si], c_hw[ci]))
					if dd < best:
						best = dd
						bl = seg_la[si] if t < 0.5 else seg_lb[si]
						bdir = ab
						bhw = seg_hw[si]
						# Just below a waterfall's lip (Basins "falls"), the water
						# stands to the top of the fall, a sheet over the drop.
						bcurt = seg_la[si] if seg_la[si] - seg_lb[si] >= 3 and t >= 0.5 and (t - 0.5) * ab.length() <= 1.0 else -1
				var hw := bhw
				var vw := c_valley[ci]
				gap = minf(gap, Mountains.gap(best, vw, Mountains.RIVER_GAP if c_kind[ci] == 1 else Mountains.STREAM_GAP))
				if best < vw + BANK_REACH:
					var t := smoothstep(hw, vw, best)
					var fl := maxi(bl, fall_bank) + 1.0 - BANK_DIP * (1.0 - smoothstep(hw, hw + BANK_TAPER, best))
					var low := WorldGenerator.bank_floor(fl, best - hw)
					fh = maxf(lerpf(fl, fh, t), low)
					keep = maxf(keep, low)
					vt = minf(vt, t)
					wet_floor = maxf(wet_floor, low)
				wd = minf(wd, best - hw + STREAM_HALF_WIDTH)
				var ford_here := false
				if c_kind[ci] == 1:
					for fi in bf_pos.size():
						var rel := pc - bf_pos[fi]
						var fd := bf_dir[fi]
						if absf(rel.dot(fd)) <= FORD_HALF and absf(rel.dot(Vector2(-fd.y, fd.x))) < bf_hw[fi] + BAR_WIDTH:
							ford_here = true
					if ford_here and best >= hw and best < hw + BAR_WIDTH and ch_kind == 0:
						bbar = true
						bford_lev = bl
				if best < hw and ch_kind == 0:
					ch_kind = c_kind[ci]
					ch_level = bl
					curtain = bcurt
					var e := best / hw
					if c_kind[ci] == 1:
						ch_depth = lerpf(c_deep[ci], 1.0, smoothstep(0.3, 0.85, e))
						if ford_here:
							ch_depth = 1.0
							bford = true
						elif plunge > 0.0:
							pool_extra = plunge   # the fall's plunge pool (Kyle, question 644)
						flow = bdir.normalized() * river_mps * (1.0 - 0.6 * e * e)
					else:
						ch_depth = lerpf(2.0, 1.0, smoothstep(0.7, 1.9, best))
						flow = bdir.normalized() * stream_mps * (1.0 - 0.6 * e * e)
					if best >= hw - SHALLOW_RING:
						ch_depth = SHALLOW_DEPTH
			for gi in g_a.size():
				gap = minf(gap, Mountains.gap(Basins.seg_dist(pc, g_a[gi], g_b[gi]), g_v[gi], g_r[gi]))
			var fen_k := 0.0   # how much this column is fen ground, and raised bog (Fens)
			var pond_d := INF   # metres from the nearest pond or lake's edge (negative inside), for muddy shores
			var bog_k := 0.0
			for pi in ponds.size():
				var p := ponds[pi]
				var pr := pond_r(p, x, z)
				var dp := Vector2(x, z).distance_to(Vector2(p.x, p.y)) / pr
				# Distance to water counts every pond, near or far (small spring
				# pools too), so marsh and other placement read it right.
				wd = minf(wd, (dp - 1.0) * pr + STREAM_HALF_WIDTH)
				pond_d = minf(pond_d, (dp - 1.0) * pr)
				var fen := pond_fens[pi] if any_fen else PackedFloat32Array()
				var fen_w := 0.0
				if not fen.is_empty():
					fen_w = Fens.width(fen, atan2(z - p.y, x - p.x))
				gap = minf(gap, Mountains.gap(dp * pr, maxf(2.0 * pr, pr + fen_w + Fens.BLEND) if fen_w > 0.0 else 2.0 * pr, Mountains.pond_gap(pr)))
				if (dp - 2.0) * pr > BANK_REACH and (fen_w <= 0.0 or (dp - 1.0) * pr > fen_w + Fens.BLEND):
					continue
				var pl := int(p.w)
				var t := smoothstep(1.0, 2.0, dp)
				if fen_w > 0.0:
					# A fen's ground lies flat at the lake's bank out to its
					# edge, then rises to the land round it; valleys of the
					# channels that cross it stay as they were.
					var ds := (dp - 1.0) * pr
					var a := atan2(z - p.y, x - p.x)
					t = lerpf(t, minf(t, smoothstep(fen_w, fen_w + Fens.BLEND, ds)), vt)
					var open := vt * smoothstep(6.0, 12.0, wd)
					fen_k = maxf(fen_k, Fens.fen_share(fen, ds, a) * vt)
					bog_k = maxf(bog_k, Fens.bog_share(fen, ds, a, detail.get_noise_2d(x * 2.0 + 900.0, z * 2.0)) * open)
				var fl := pl + 1.0 - BANK_DIP * (1.0 - smoothstep(0.0, BANK_TAPER, (dp - 1.0) * pr))
				var low := WorldGenerator.bank_floor(fl, (dp - 1.0) * pr)
				fh = maxf(lerpf(fl, fh, t), low)
				keep = maxf(keep, low)
				wet_floor = maxf(wet_floor, low)
				if dp < 1.0 and (ch_kind == 0 or (p.z > LAKE_MIN and ch_kind <= 2 and ch_level == pl)):
					var pd := lerpf(3.0, 1.0, smoothstep(0.3, 0.8, dp))
					if (1.0 - dp) * pr <= SHALLOW_RING:
						pd = SHALLOW_DEPTH
					# A river running into or out of a lake (Kyle, 2026-12-28): its
					# current dies away out in the lake, and its bed's shallow edges
					# don't stand up through the deeper lake.
					flow *= smoothstep(LAKE_STILL, 1.0, dp)
					if pond_out[pi].x != INF:
						flow += (pond_out[pi] - pc).normalized() * (LAKE_DRIFT if p.z > LAKE_MIN else POOL_DRIFT * river_mps)
					if ch_kind == 0 or pd >= ch_depth:
						ch_kind = 3
						ch_level = pl
						ch_depth = pd
			# A floodplain beside a big river (FLOOD_W): the floor flattened
			# toward just above the river, deep silt, oxbow ponds.
			var flood := 0.0
			if not f_a.is_empty():
				var fb := INF
				var fbl := 0
				var fhw := 0.0
				var fflat := false
				for fi in f_a.size():
					var a := f_a[fi]
					var ab := f_b[fi] - a
					var t := clampf((pc - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
					var dd := pc.distance_to(a + ab * t)
					if dd < fb:
						fb = dd
						fbl = f_la[fi] if t < 0.5 else f_lb[fi]
						fhw = f_hw[fi]
						fflat = f_la[fi] == f_lb[fi]
				var fw := FLOOD_W + floodn.get_noise_2d(x * 1.7 + 900.0, z * 1.7) * FLOOD_WANDER
				var patch := smoothstep(FLOOD_PATCH, FLOOD_PATCH + 0.2, floodn.get_noise_2d(x, z))
				if fb < fw and patch > 0.0:
					flood = (1.0 - smoothstep(fw - FLOOD_EDGE, fw, fb)) * patch \
						* (1.0 - smoothstep(FLOOD_LOW, FLOOD_HIGH, fh_nat - fbl)) \
						* smoothstep(fhw + BANK_TAPER, fhw + BANK_TAPER + 4.0, fb)
				if flood > 0.0:
					# Low swells of old levees and bars, half a block at most.
					var fl := fbl + 1.0 + FLOOD_RISE * smoothstep(fhw, fw, fb) + maxf(0.0, detail.get_noise_2d(x * 1.3, z * 1.3)) * 0.6
					fh = maxf(lerpf(fh, fl, flood), wet_floor)
					if flood > 0.5:
						fh = maxf(fh, fbl + 1.0)
					hm *= 1.0 - flood
					gap *= 1.0 - flood
					# An oxbow: a ribbon of the oxbow noise in a gated patch,
					# away from the river and from other water, where the
					# river's level doesn't step.
					if ch_kind == 0 and flood > 0.95 and fflat and fb > fhw + 16.0 and fb < fw - 12.0 and wd > 9.0 \
							and wet_floor <= fbl + 1.0 and oxn.get_noise_2d(x * 0.45 + 7000.0, z * 0.45) > 0.0:
						var on := oxn.get_noise_2d(x, z)
						var og := Vector2(oxn.get_noise_2d(x + 1.0, z) - oxn.get_noise_2d(x - 1.0, z),
							oxn.get_noise_2d(x, z + 1.0) - oxn.get_noise_2d(x, z - 1.0)).length() * 0.5
						var od := absf(on) / maxf(og, 0.0005)   # metres from the ribbon's middle line
						wd = minf(wd, od - OXBOW_HALF + STREAM_HALF_WIDTH)
						# Its banks taper into the water as a pond's do.
						if od < OXBOW_HALF + BANK_TAPER:
							fh = minf(fh, fbl + 1.0 - BANK_DIP * (1.0 - smoothstep(OXBOW_HALF, OXBOW_HALF + BANK_TAPER, od)))
							keep = maxf(keep, fh)   # the coast doesn't pull them below the oxbow's water
						if od < OXBOW_HALF:
							ch_kind = 3
							ch_level = fbl
							ch_depth = lerpf(OXBOW_DEEP, 1.0, smoothstep(0.3, 0.8, od / OXBOW_HALF))
							if OXBOW_HALF - od <= SHALLOW_RING:
								ch_depth = SHALLOW_DEPTH
			# Fens and raised bogs (Fens): bare wet peat in the fen's hollows,
			# and the bog's moss over deep peat, a block above the fen.
			if fen_k > 0.0 and ch_kind == 0 and flood <= 0.0 and soil > 0 and surface == VoxelDefs.GRASS:
				if bog_k > 0.0:
					fh += bog_k * Fens.BOG_RISE
					if bog_k > 0.5:
						surface = bog_moss
						soil = 4
				elif fen_k > 0.6 and wd > 6.0 and clayn.get_noise_2d(x * 1.3 + 4100.0, z * 1.3) > Fens.PEAT_FROM:
					surface = peat
					soil = 3
					fh -= 0.5
					# Bog iron settles under the peat where iron-rich water seeps out: in patches, a block under the three of peat.
					if clayn.get_noise_2d(x * 0.6 - 2300.0, z * 0.6 + 900.0) > Fens.IRON_FROM:
						soil = Fens.IRON_SOIL
			# The mountains on top (questions 3220 to 3224): thinning soil
			# toward the tree line, alpine meadow above it, bare rock tops.
			if mtn_col and gap > 0.0:
				var rf := Mountains.rise_face(x, z, mountn, large, ridgen, hillsn)
				var mt := rf.x * gap
				fh = Mountains.soften(fh + mt)   # (a little below 0 where it calms the hills' ridges first)
				if mt > 0.0:
					hm = maxf(hm, Mountains.hill_share(mt))
					var wob := Mountains.wobble(detail, x, z)
					rock_line = ceili(Mountains.TREE_LINE + wob * Mountains.LINE_NOISE)
					var bare := soil == 0
					if rf.y > 0.0:
						soil = 0
					elif rf.z > 0.0:
						scree = true
					elif Mountains.above_tree_line(fh, wob):
						# Above the tree line the slope decides: bare rock where
						# it is steep, scree round it, thin meadow where gentler.
						var r1 := Mountains.rise(x + 2.0, z, mountn, large, ridgen, hillsn) * gap
						var r2 := Mountains.rise(x, z + 2.0, mountn, large, ridgen, hillsn) * gap
						var cv := Mountains.cover(fh, Vector2(r1 - mt, r2 - mt).length() * 0.5, wob, detail.get_noise_2d(x * 2.0 - 517.0, z * 2.0 + 331.0) * 2.0)
						if cv == Mountains.ROCK:
							soil = 0
						elif cv == Mountains.SCREE:
							scree = true
						else:
							soil = mini(soil, 1)
					# Bare rock laid earlier (an outcrop, basalt, a tor) stays rock.
					if scree and not bare:
						surface = VoxelDefs.GRAVEL
						sub = VoxelDefs.GRAVEL
						soil = 2
			# The sea (Kyle, questions 2450 and 2452): the land comes down to
			# its shore, a beach along it, salt water out from it, deepening.
			var beach := false
			var rock_reef := false
			var rock_shelf := false
			var shoal := 0.0
			var pebbles := false   # a lagoon's pebble bar (SeaPlaces)
			var reef := 0.0
			var estuary := 0.0   # how much this coast column lies in a river or stream's mouth: mudflats (question 98803)
			if not seas.is_empty():
				var sdist := Basins.sea_dist(seas, x + 0.5, z + 0.5, sd)
				var wd_inland := wd   # (the rivers', streams' and ponds' alone, for the cliffs)
				estuary = (1.0 - smoothstep(MUD_ESTUARY_M * 0.5, MUD_ESTUARY_M, wd_inland)) * smoothstep(-0.35, 0.25, bedn.get_noise_2d(x * 0.12 + 500.0, z * 0.12))
				# A big river's delta: low mud round its mouth (Deltas; Kyle, 2026-12-28).
				var delta := 0.0 if deltas.is_empty() else Deltas.share(deltas, x + 0.5, z + 0.5)
				estuary = maxf(estuary, delta)
				if delta > 0.0 and sdist > 0.0 and ch_kind == 0:
					fh = maxf(lerpf(fh, Basins.SEA_LEVEL + 1.3 + 0.7 * bedn.get_noise_2d(x * 1.5 + 200.0, z * 1.5), smoothstep(0.0, 0.7, delta)), keep)
				wd = minf(wd, sdist + STREAM_HALF_WIDTH)
				if sdist < Basins.SEA_COAST:
					var st := smoothstep(0.0, Basins.SEA_COAST, sdist)
					var sfl := Basins.SEA_LEVEL + 1.0 - BANK_DIP * (1.0 - smoothstep(0.0, BANK_TAPER, sdist))
					fh = maxf(maxf(lerpf(sfl, fh, st * st), sfl), keep)
				# An island's ground is its own, whatever the sea bed under
				# it: it climbs from its beach to its top (Basins.isle_rise).
				if sdist >= 0.0:
					var rise := Basins.isle_rise(seas, x + 0.5, z + 0.5)
					if Basins.rocky_isle(seas, x + 0.5, z + 0.5):
						soil = 0   # (a skerry or a sea stack is bare rock)
					if rise >= 0.0:
						fh = maxf(Basins.SEA_LEVEL + 1.0 - BANK_DIP * (1.0 - smoothstep(0.0, BANK_TAPER, sdist)), Basins.SEA_LEVEL + 1.0 + rise)
				if sdist < Basins.SEA_COAST:
					if sdist < 0.0:
						var sdeep := lerpf(1.0, SEA_DEEP, smoothstep(0.0, SEA_SHELF, -sdist))
						sdeep += SEA_DROP * smoothstep(SEA_DROP_FROM, SEA_DROP_FULL, -sdist)
						if -sdist > SEA_HOLE_FROM:
							sdeep += SEA_HOLE * smoothstep(0.05, 0.45, bedn.get_noise_2d(x * 0.04 + 300.0, z * 0.04)) * smoothstep(SEA_HOLE_FROM, SEA_HOLE_FULL, -sdist)
						# A shoal's sandbank: a wade deep, bare at low tide (Kyle).
						shoal = Basins.shoal_lift(seas_all, x + 0.5, z + 0.5)
						if shoal > 0.0:
							sdeep = lerpf(sdeep, SHALLOW_DEPTH, shoal)
						# A reef round the skerries: rock tops just under the sea.
						reef = Basins.reef_lift(seas_all, x + 0.5, z + 0.5)
						if reef > 0.0:
							sdeep = minf(sdeep, lerpf(sdeep, Basins.REEF_DEPTH, reef))
						if Basins.rocky_isle(seas, x + 0.5, z + 0.5):
							reef = 1.0   # (the bed round a skerry's foot is rock too)
						# A fishing bank far out, and the boulders of a boulder reef (SeaPlaces; Kyle, 2026-12-28).
						var knoll := false
						if -sdist > float(SeaPlaces.TROUGH_SHORE[0]):
							var bank := SeaPlaces.bank_lift(seas_all, x + 0.5, z + 0.5)
							if bank != Vector3.ZERO:
								sdeep = SeaPlaces.bank_depth(sdeep, bank, -sdist, x + 0.5, z + 0.5)
								knoll = SeaPlaces.knoll_rock(bank, x + 0.5, z + 0.5, sd)
						var boulders := delta < Deltas.MUDDY and reef <= 0.0 and shoal <= 0.0 and not knoll and SeaBiomes.in_boulders(x + 0.5, z + 0.5, -sdist, sd) and sdeep >= SeaBiomes.BOULDER_DEEP
						if boulders:
							sdeep -= SeaBiomes.boulder_rise(x + 0.5, z + 0.5, sdeep, sd)
						if -sdist <= SHALLOW_RING:
							sdeep = SHALLOW_DEPTH
						if delta > 0.0:
							var flat := lerpf(SHALLOW_DEPTH, Deltas.MOST_DEEP, smoothstep(-0.1, 0.45, bedn.get_noise_2d(x * 0.8 + 700.0, z * 0.8)))
							sdeep = minf(sdeep, lerpf(sdeep, flat, smoothstep(0.0, 0.45, delta)))
						if ch_kind == 0 or (ch_level <= Basins.SEA_LEVEL and sdeep > ch_depth):
							ch_kind = 4
							ch_level = Basins.SEA_LEVEL
							ch_depth = sdeep
							flow *= delta   # (a river's current carries on over its delta's flats)
							curtain = -1
							pool_extra = 0.0
							# Sea biomes (Kyle, 2026-12-24): rocky reefs, bare rock
							# on the bed, where the kelp forests grow (SeaBiomes).
							rock_reef = delta < Deltas.MUDDY and (boulders or knoll or SeaBiomes.is_reef(x + 0.5, z + 0.5, -sdist, sdeep, sd))
					elif ch_kind == 0 and soil > 0 and sdist < BEACH_M + bedn.get_noise_2d(x * 0.3, z * 0.3) * BEACH_VARY and fh < Basins.SEA_LEVEL + BEACH_RISE:
						beach = true
					# A rock shelf in place of the beach on some stretches, its
					# hollows holding sea water whatever the tide (TidePools;
					# Kyle, question 4957).
					var rocky := delta < Deltas.MUDDY   # no rock shelf or cliff on a delta's mud
					if rocky and TidePools.shelf(x + 0.5, z + 0.5, sd, sdist) and (ch_kind == 4 or (ch_kind == 0 and fh < Basins.SEA_LEVEL + BEACH_RISE)):
						rock_shelf = true
						beach = false
						if ch_kind == 4:
							ch_depth = TidePools.OUT_DEPTH
						else:
							fh = float(Basins.SEA_LEVEL)
							var pd := TidePools.pool_depth(x, z, sd, sdist)
							if pd > 0.0:
								ch_kind = 5
								ch_level = Basins.SEA_LEVEL
								ch_depth = pd
								flow = Vector2.ZERO
								curtain = -1
								pool_extra = 0.0
					# A low sea cliff on part of the rocky shore (TidePools;
					# question 4957): a foot ledge at high water, the face,
					# its level top falling back to the land behind.
					if rocky and (ch_kind == 4 or (ch_kind == 0 and sdist > -TidePools.SHELF_OUT_M)):
						var cl := TidePools.cliff_h(x + 0.5, z + 0.5, sd)
						if cl >= TidePools.CLIFF_MIN:
							cl *= smoothstep(TidePools.CLIFF_RIVER_M.x, TidePools.CLIFF_RIVER_M.y, wd_inland)
						if cl >= TidePools.CLIFF_MIN:
							if ch_kind == 4:
								# Deeper water at its foot, falling away as the sea's bed does.
								rock_shelf = sdist > -TidePools.SHELF_OUT_M
								ch_depth = maxf(ch_depth, TidePools.CLIFF_FOOT_DEPTH)
							else:
								var top := Basins.SEA_LEVEL + TidePools.cliff_ground(sdist, cl)
								if TidePools.ledge(x + 0.5, z + 0.5, sd, sdist, cl):
									top = float(Basins.SEA_LEVEL + TidePools.ledge_ground(cl))   # a nest ledge (question 4956)
								if sdist < TidePools.CLIFF_FOOT_M:
									fh = float(Basins.SEA_LEVEL)
									rock_shelf = true
									beach = false
								elif top > fh:
									fh = top
									beach = false
									rock_shelf = sdist < TidePools.CLIFF_BARE_M
					# A lagoon behind its pebble bar (SeaPlaces; Kyle, 2026-12-28):
					# still sea water that takes no tide, in from the shore.
					if rocky and ch_kind == 0 and sdist >= 0.0 and wd_inland > SeaPlaces.LAGOON_RIVER_M:
						var lag := SeaPlaces.lagoon_in(seas_all, x + 0.5, z + 0.5, sdist, sd)
						if lag >= 0.0:
							ch_kind = 5
							ch_level = Basins.SEA_LEVEL
							ch_depth = SeaPlaces.lagoon_depth(lag)
							flow = Vector2.ZERO
							curtain = -1
							pool_extra = 0.0
							beach = false
						elif lag > -SeaPlaces.LAGOON_RIM_M:
							fh = minf(fh, Basins.SEA_LEVEL + 1.0 + maxf(0.0, -lag - 2.0) * 0.3)
						wd = minf(wd, -lag + STREAM_HALF_WIDTH)
						if SeaPlaces.on_bar(seas_all, x + 0.5, z + 0.5, sdist, sd) and ch_kind == 0:
							pebbles = true
							fh = Basins.SEA_LEVEL + 1.0 + SeaPlaces.bar_rise(sdist)
			var h := int(round(fh))
			var water_top := -1
			var bed_half := false
			var bar := at_ford and ch_kind == 0 and dr >= RIVER_HALF_WIDTH and dr < RIVER_HALF_WIDTH + BAR_WIDTH
			var bar_lev := rl
			if bbar and ch_kind == 0:
				bar = true
				bar_lev = bford_lev
			if bar:
				# A gravel bar flush with the water, a step down from the bank.
				h = bar_lev
				surface = VoxelDefs.GRAVEL
				sub = VoxelDefs.GRAVEL
				soil = 2
			if ch_kind != 0:
				# Half-metre steps on the bed too (Block, question 192): a depth
				# of k + 0.5 m ends on a half block with water in its upper half.
				# A fall's plunge pool goes deeper than the usual 3 m at most.
				var d2 := clampi(int(round(ch_depth * 2.0)), 1, int((SEA_DEEP + SEA_DROP + SEA_HOLE) * 2.0) if ch_kind == 4 else 6) + int(round(pool_extra * 2.0))
				h = ch_level - (d2 >> 1)
				bed_half = (d2 & 1) == 1
				water_top = maxi(ch_level, curtain)
				if ch_kind == 3:
					surface = VoxelDefs.CLAY if clayn.get_noise_2d(x, z) > CLAY_POND_FROM else VoxelDefs.SAND
					# Still water settles mud on its floor, except in the shallow ring where the shore's sand lies (question 98803).
					if surface == VoxelDefs.SAND and ch_depth > SHALLOW_DEPTH and clayn.get_noise_2d(x * 0.7 + 3000.0, z * 0.7) > -0.2:
						surface = _mud
				elif ch_kind == 4:
					surface = VoxelDefs.GRAVEL if reef > 0.3 else VoxelDefs.SAND if shoal > 0.2 or bedn.get_noise_2d(x * 0.5, z * 0.5) > -0.45 else VoxelDefs.GRAVEL
					# Estuary mudflats: the sea's shallows at a river or stream's mouth (question 98803).
					if estuary > 0.3 and ch_depth <= MUD_FLAT_DEPTH and reef <= 0.3 and not rock_shelf:
						surface = _mud
				elif ch_kind == 1 and (at_ford or bford or pool_extra >= 0.5):
					surface = VoxelDefs.GRAVEL   # (a plunge pool's bed is scoured to gravel)
				else:
					surface = VoxelDefs.SAND if bedn.get_noise_2d(x, z) > 0.0 else VoxelDefs.GRAVEL
				sub = surface
				soil = 0 if rock_shelf else 2   # a shelf's bed and pools are bare rock (TidePools)
				if rock_reef and ch_kind == 4:
					soil = 0   # bare rock from Geology, a whole block on top
					bed_half = false
			elif rock_shelf:
				soil = 0
			elif bar:
				pass
			elif pebbles:
				surface = VoxelDefs.GRAVEL
				sub = VoxelDefs.GRAVEL
				soil = 3
			elif beach:
				if soil > 0:
					surface = _mud if estuary > 0.3 else VoxelDefs.SAND
					sub = surface
					soil = 3
			elif surface == VoxelDefs.GRASS and soil > 0 and pond_d >= 0.0 and pond_d < MUD_SHORE_M + clayn.get_noise_2d(x * 1.9 + 1500.0, z * 1.9) * 1.2 \
					and clayn.get_noise_2d(x * 0.7 + 3000.0, z * 0.7) > -0.35:
				# The low shore of still water: mud where the ground is wet (question 98803).
				surface = _mud
				sub = _mud
				soil = 2
			elif wd < 6.0 and soil > 0 and clayn.get_noise_2d(x, z) > CLAY_BANK_FROM:
				surface = VoxelDefs.CLAY
				sub = VoxelDefs.CLAY
				soil = 3
			# The wildwood's floor: leaf litter where the canopy is closed, in
			# ragged patches toward a clearing and toward the wildwood's edge.
			if surface == VoxelDefs.GRASS and soil > 0 and ch_kind == 0 and not bar and hm <= 0.5 and wd > 5.0 \
					and z >= TILT_SOUTH and flood <= 0.6:
				var ww := wildwood(x, z, forestn)
				if ww > 0.0 and ww * smoothstep(0.3, 0.55, wild_canopy(x, z, forestn, plainsn, ww)) > 0.08 + 0.84 * hash3(x, 91, z, sd):
					surface = forest_floor
			# The floodplain's deep alluvial silt (clay banks by its waters).
			if flood > 0.6 and ch_kind == 0 and not bar and soil > 0:
				soil = FLOOD_SOIL
			# White salt crust round a salt spring's pool (SaltSprings).
			if ch_kind == 0 and not bar and soil > 0 and not salts.is_empty() \
					and SaltSprings.crusted(SaltSprings.edge_dist(salts, x, z), clayn.get_noise_2d(x * 3.0, z * 3.0)):
				surface = salt_crust
				sub = VoxelDefs.DIRT
			# Pale sinter round a hot spring's pool and yellow sulphur ground at its steam vents (HotSprings).
			if ch_kind == 0 and not bar and soil > 0 and not hot_group.is_empty():
				var hw := clayn.get_noise_2d(x * 3.0, z * 3.0)
				var gr := HotSprings.grain(x, z)
				if HotSprings.sinter(HotSprings.pool_dist(hot_group, x, z), hw, gr):
					surface = sinter_crust
				if HotSprings.sulphur(HotSprings.vent_dist(hot_group, x, z), hw + 1.0, gr):
					surface = sulphur_crust
			# Quarter-block terrain (Block, playtest notes): dry soil keeps its
			# height to the nearest 0.5 m, the top block a half block when the
			# ground ends halfway up it. Bare rock does too (ROCK_HALF: the rock
			# comes from Geology when the column is filled) and so do river,
			# stream and pond beds (Block, question 192); gravel bars keep 1 m.
			if ch_kind == 0 and not bar and (soil == 0 or half_of[surface] != 0):
				var s2 := int(round(fh * 2.0))
				h = (s2 + 1) >> 1
				if (s2 & 1) == 1:
					halves[lx + lz * 16] = ROCK_HALF if soil == 0 else half_of[surface]
			elif bed_half and bed_half_of[surface] != 0:
				halves[lx + lz * 16] = bed_half_of[surface]
			heights[lx + lz * 16] = h
			if rock_line > 0 and h - soil >= rock_line:
				if grounds.size() == FACE_OFFSET:
					grounds.resize(FACE_OFFSET + 256)
				grounds[FACE_OFFSET + lx + lz * 16] = rock_line
			wdists[lx + lz * 16] = wd
			grounds[(lx + lz * 16) * 3] = surface if soil > 0 else 0
			grounds[(lx + lz * 16) * 3 + 1] = clampi(soil, 0, 255)
			grounds[(lx + lz * 16) * 3 + 2] = clampi(int(hm * 255.0), 0, 255)
			flows[lx + lz * 16] = flow
			tops[lx + lz * 16] = water_top
	if grounds.size() > FACE_OFFSET:
		for row: int in range(1, 15):
			for ci: int in range(row * 16 + 1, row * 16 + 15):
				var line := grounds[FACE_OFFSET + ci]
				if line > 0:
					var low := mini(mini(heights[ci-1], heights[ci+1]), mini(heights[ci-16], heights[ci+16]))
					grounds[FACE_OFFSET + ci] = maxi(line, mini(heights[ci], low + 1))
	result["heights"] = heights
	result["water_dist"] = wdists
	result["water_flow"] = flows
	result["grounds"] = grounds
	result["tops"] = tops
	result["halves"] = halves


## Fill chunk column cc's chunks with blocks from its column data
## (VoxelWorld.columns) and the erratics: bedrock, granite below the
## limestone strata (with chert), soil, water up to each column's water
## surface. Safe on a worker thread for distinct columns: it reads only the
## column data and writes only that column's chunks (VoxelWorld finishes them
## on the main thread).
func fill_column(cc: Vector2i) -> void:
	var col: Array = world.columns[cc]
	var heights: PackedInt32Array = col[0]
	var grounds: PackedInt32Array = col[3]
	var tops: PackedInt32Array = col[4]
	var halves: PackedInt32Array = col[5]
	var geo := Geology.noises(seed)
	var strata: FastNoiseLite = geo[0]
	var fold: FastNoiseLite = geo[1]
	var belt: FastNoiseLite = geo[2]
	var geo_ids := _geo_ids
	var half_of: PackedInt32Array = _half_variant
	var sd := seed
	var moss_id := _bog_moss
	var peat_id := _peat
	var bog_iron_id := _bog_iron
	var max_y := world.size_blocks.y
	var solid: PackedByteArray = _solid
	# The first states are every chunk's identity palette and go in as raw
	# bytes; any later state gets the next byte of its chunk's own short list
	# (`ext`, `ext_pal`), which VoxelWorld turns into the chunk's palette.
	var ident_n := BlockRegistry.IDENTITY_MAX
	var ext := {}
	var ext_pal: Array[PackedInt32Array] = []
	var cols: Array[ChunkData] = []
	for cy in world.size_chunks.y:
		cols.append(world.chunks[Vector3i(cc.x, cy, cc.y)])
	var bufs: Array[PackedByteArray] = []
	var non_air := PackedInt32Array()
	var opaque := PackedInt32Array()
	non_air.resize(cols.size())
	opaque.resize(cols.size())
	for c in cols:
		var fresh := PackedByteArray()
		fresh.resize(VoxelDefs.CHUNK_VOLUME)
		bufs.append(fresh)
		ext_pal.append(PackedInt32Array())
	var er: Dictionary = world.erratics
	var carves: Dictionary = (col[6] as Dictionary) if col.size() > 6 else {}
	var pools: Dictionary = (col[7] as Dictionary) if col.size() > 7 else {}
	var cave_ids := _cave_ids
	var cave_ch := _cave_ch
	# The granite under the beds is most of a column (the world's lowest 64
	# blocks and more) and needs no call per block: `gran` is how high each
	# cell's plain granite goes (`_granite_top`), and the chunks wholly under
	# every cell's are filled whole (the land loading pass, asked for by Kyle,
	# 2026-12-28). The same blocks as Geology.rock gives, block by block.
	var beds_of: Array[Vector4] = []
	beds_of.resize(256)
	var gran := PackedInt32Array()
	gran.resize(256)
	var gran_min := max_y
	for lz in 16:
		var z := cc.y * 16 + lz
		for lx in 16:
			var ci := lx + lz * 16
			var bd := Geology.column(cc.x * 16 + lx, z, sd, strata, fold, belt)
			beds_of[ci] = bd
			var g := 0
			if carves.is_empty() or not carves.has(ci):
				var hs := heights[ci] - int(grounds[ci * 3 + 1])
				if int(grounds[ci * 3 + 1]) == 0 and int(halves[ci]) == ROCK_HALF:
					hs -= 1   # the half block on top goes the usual way
				g = mini(_granite_top(bd, heights[ci]), mini(hs, max_y - 1))
			gran[ci] = g
			gran_min = mini(gran_min, g)
	var gran_chunks := clampi((gran_min + 1) >> 4, 0, cols.size())   # chunks that are granite all through
	for cy in gran_chunks:
		bufs[cy].fill(VoxelDefs.GRANITE)
		non_air[cy] = VoxelDefs.CHUNK_VOLUME
		opaque[cy] = VoxelDefs.CHUNK_VOLUME
	if gran_chunks > 0:
		for ci in 256:
			bufs[0][ci] = VoxelDefs.BEDROCK   # the layer y = 0 (solid, like granite)
	var gran_from := maxi(1, gran_chunks * 16)
	for lz in 16:
		var z := cc.y * 16 + lz
		for lx in 16:
			var x := cc.x * 16 + lx
			var ci := lx + lz * 16
			var h := heights[ci]
			var cave := PackedInt32Array()
			if not carves.is_empty():
				var cs = carves.get(ci)
				if cs != null:
					cave = cs
			var face := grounds[FACE_OFFSET + ci] if grounds.size() > FACE_OFFSET else 0
			var soil := int(grounds[ci * 3 + 1])
			var surface := int(grounds[ci * 3])
			# Turf (grass, the moor's heath, the wildwood's leaf litter) is one block deep, on dirt; a bog's moss lies on peat.
			var turf := surface == VoxelDefs.GRASS or surface == _heath or surface == _forest_floor
			var sub := VoxelDefs.DIRT if turf else (peat_id if surface == moss_id else surface)
			# Turf lies on topsoil (dirt), and where the soil is deep enough its lowest block is the paler subsoil (question 98801).
			var low_y := (h - soil + 1) if turf and soil >= SUBSOIL_FROM and soil < FLOOD_SOIL else -1
			var low := _subsoil
			if surface == peat_id and soil == Fens.IRON_SOIL:
				low_y = h - soil + 1   # a fen hollow's bog iron, under its peat
				low = bog_iron_id
			var water_top := tops[ci]
			var half := int(halves[ci])
			var beds := beds_of[ci]
			# Chalk downs (Geology.chalk): the upper beds are chalk with bands of flint.
			var chalk_in := Geology.chalk(x, z, sd, strata, fold) if beds.z == 0.0 else 0.0
			var top := maxi(h, water_top)
			var y_from := 0
			var g_top := gran[ci]
			if g_top >= 1:
				# Bedrock and this cell's granite, without a call per block.
				if gran_chunks == 0:
					bufs[0][ci] = VoxelDefs.BEDROCK
					non_air[0] += 1
					opaque[0] += 1
				for y in range(gran_from, g_top + 1):
					bufs[y >> 4][ci + (y & 15) * 256] = VoxelDefs.GRANITE
				if g_top >= gran_from:
					for cy in range(gran_from >> 4, (g_top >> 4) + 1):
						var n_in := mini(g_top, cy * 16 + 15) - maxi(gran_from, cy * 16) + 1
						non_air[cy] += n_in
						opaque[cy] += n_in
				y_from = g_top + 1
			var y_low := y_from   # the first block still to make
			if cave.is_empty() and beds.z <= 0.0 and chalk_in <= 0.0 and int(beds.w) < 8:   # (not in a coal basin: Geology.coal_rock)
				# The limestone under a tall column (a mountain's is most of its
				# height) in one quick run: the same blocks Geology.rock gives
				# (limestone with its chert), without a call per block.
				var lim0 := maxi(1, ceili(beds.x + Geology.LIMESTONE_FROM))
				var lim1 := mini(h - soil, max_y - 1)
				if face > 0:
					lim1 = mini(lim1, face - 1)
				if soil == 0 and half == ROCK_HALF:
					lim1 = mini(lim1, h - 1)   # the half block on top goes the usual way
				if lim1 - lim0 >= 4:
					var base := (x * 374761393 + z * 1442695041 + sd * 144665)
					for y in range(lim0, lim1 + 1):
						var hh := (base + (y - Basins.LIFT) * 668265263) & 0xFFFFFFFF
						hh = ((hh ^ (hh >> 13)) * 1274126177) & 0xFFFFFFFF
						hh = hh ^ (hh >> 16)
						bufs[y >> 4][ci + (y & 15) * 256] = VoxelDefs.CHERT if (hh & 0xFFFF) < CHERT_BELOW else VoxelDefs.LIMESTONE
					var c0 := lim0 >> 4
					var c1 := lim1 >> 4
					for cy in range(c0, c1 + 1):
						var n_in := mini(lim1, cy * 16 + 15) - maxi(lim0, cy * 16) + 1
						non_air[cy] += n_in
						opaque[cy] += n_in   # limestone and chert are both solid
					# The rest of the column round that run, block by block.
					for y in range(y_low, mini(top + 1, max_y)):
						if y >= lim0 and y <= lim1:
							continue
						var m := _fill_block(x, y, z, sd, h, soil, half, surface, sub if y != low_y else low, beds, geo_ids, half_of, 0.0, face, _weathered)
						var cy := y >> 4
						var b := m
						if m >= ident_n:
							b = _ext_byte(ext, ext_pal, cy, m)
							if b < 0:
								continue
						bufs[cy][ci + (y & 15) * 256] = b
						non_air[cy] += 1
						if solid[m] == 1:
							opaque[cy] += 1
					y_from = max_y
			for y in range(y_from, mini(top + 1, max_y)):
				var m: int
				if y == 0:
					m = VoxelDefs.BEDROCK
				elif y > h:
					m = VoxelDefs.WATER
				elif y > h - soil:
					m = (half if half != 0 else surface) if y == h else (low if y == low_y else sub)
				else:
					m = Geology.rock(x, y, z, sd, beds, geo_ids, h, chalk_in)
					if face > 0 and y >= face and m == VoxelDefs.LIMESTONE:
						m = _weathered
					if y == h and half == ROCK_HALF and half_of[m] != 0:
						m = half_of[m]
				if not cave.is_empty() and y <= h:
					var cm := Caves.cave_block(x, y, z, sd, cave, h, cave_ids, cave_ch)
					if cm == VoxelDefs.AIR or cm >= BlockRegistry.IDENTITY_MAX:
						if pools.is_empty() or y > int(pools.get(ci, -1)):
							continue   # formations (shapes past the identity palette) are laid by Caves.stamp
						m = VoxelDefs.WATER   # a still cave pool (question 666)
					elif cm > 0:
						m = cm
				var cy := y >> 4
				var b := m
				if m >= ident_n:
					b = _ext_byte(ext, ext_pal, cy, m)
					if b < 0:
						continue
				bufs[cy][ci + (y & 15) * 256] = b
				non_air[cy] += 1
				if solid[m] == 1:
					opaque[cy] += 1
			var e = er.get(Vector2i(x, z))
			if e != null:
				var span: Vector3i = e   # first y, last y, block state (granite, or the local rock of a boulder)
				for y in range(span.x, mini(span.y + 1, max_y)):
					var cy := y >> 4
					var bi := ci + (y & 15) * 256
					var nb: int = span.z
					if nb >= ident_n:
						nb = _ext_byte(ext, ext_pal, cy, span.z)
						if nb < 0:
							continue
					var old: int = bufs[cy][bi]
					if old >= ident_n:
						old = ext_pal[cy][old - ident_n]
					if old == VoxelDefs.AIR:
						non_air[cy] += 1
					if solid[old] == 1:
						opaque[cy] -= 1
					bufs[cy][bi] = nb
					if solid[span.z] == 1:
						opaque[cy] += 1
	for k in cols.size():
		cols[k].blocks = bufs[k]
		cols[k].gen_extra = ext_pal[k]
		cols[k].blocks_shared = false
		cols[k].micro = {}
		cols[k].version += 1
		cols[k].non_air = non_air[k]
		cols[k].opaque_full = opaque[k]


## The highest y of a column's plain granite under its beds `col` (from
## Geology.column) where the ground is at h: every block from 1 up to it is
## granite by Geology.rock (below the beds, under any basalt of a volcanic
## field), 0 when none is. The same test as rock makes, so the two can't
## differ by a rounding. Static: fill_column's workers.
static func _granite_top(col: Vector4, h: int) -> int:
	var lift := 0.0
	if col.z < 0.0:
		lift = Geology.DOME_LIFT * smoothstep(0.0, Geology.DOME_LIFT_FULL, -col.z)
	var g := ceili(col.x + lift) - 1
	while g >= 1 and not _granite_at(g, col.x, lift, col.z):
		g -= 1
	while _granite_at(g + 1, col.x, lift, col.z):
		g += 1
	if col.z > 0.0:
		g = mini(g, h - int(Geology.BASALT_DEPTH[1]))   # basalt lies at most this deep
	return maxi(g, 0)


static func _granite_at(y: int, base: float, lift: float, vol: float) -> bool:
	var s := y - base
	if vol < 0.0:
		s -= lift
	return s < 0.0


## The byte of block state m (past the identity palette) in chunk cy of a
## column being filled: its place in that chunk's short list `pal[cy]`,
## added the first time (`ext` remembers it). -1 when the chunk's palette is
## full (255 entries; the generator writes a handful past the identity
## palette). Static and touching only what it is given: fill_column's workers.
static func _ext_byte(ext: Dictionary, pal: Array[PackedInt32Array], cy: int, m: int) -> int:
	var key := (cy << 16) | m
	var b: Variant = ext.get(key)
	if b != null:
		return b
	var list: PackedInt32Array = pal[cy]
	var n := BlockRegistry.IDENTITY_MAX + list.size()
	if n >= ChunkData.SUBDIV:
		return -1
	list.append(m)
	pal[cy] = list
	ext[key] = n
	return n


## Chert in the limestone: hash3's low 16 bits below this (the same test as
## hash3(...) < Geology.CHERT_CHANCE, which Geology.rock makes).
const CHERT_BELOW := 2294


## One block of a column without caves or a volcanic field, as fill_column's
## own loop makes it (the blocks round the quick limestone run).
static func _fill_block(x: int, y: int, z: int, sd: int, h: int, soil: int, half: int, surface: int, sub: int,
		beds: Vector4, geo_ids: PackedInt32Array, half_of: PackedInt32Array, chalk_in: float, face: int, weathered: int) -> int:
	if y == 0:
		return VoxelDefs.BEDROCK
	if y > h:
		return VoxelDefs.WATER
	if y > h - soil:
		return (half if half != 0 else surface) if y == h else sub
	var m := Geology.rock(x, y, z, sd, beds, geo_ids, h, chalk_in)
	if face > 0 and y >= face and m == VoxelDefs.LIMESTONE:
		m = weathered
	if y == h and half == ROCK_HALF and half_of[m] != 0:
		m = half_of[m]
	return m


## The ground gen_block's block is made of: a half-height top gives its full
## block (grass_half -> grass), like VoxelWorld.ground_block.
func gen_ground(x: int, y: int, z: int) -> int:
	var b := gen_block(x, y, z)
	return _half_base[b] if b < _half_base.size() and _half_base[b] != 0 else b


## True when the generator's block at (x, y, z) is a bed half block with water
## in its upper half (the shallow ring at the water's edge, question 920).
func gen_is_wet_half(x: int, y: int, z: int) -> bool:
	var b := gen_block(x, y, z)
	return b < _half_top.size() and _half_base[b] != 0 and _half_top[b] == VoxelDefs.WATER


## True when the generator's block at (x, y, z) is a half-height top.
func gen_is_half(x: int, y: int, z: int) -> bool:
	var b := gen_block(x, y, z)
	return b < _half_base.size() and _half_base[b] != 0


## The block the generator puts at (x, y, z), from the column data and the
## erratics, without filling the chunk: placement reads this, so generating
## the entities needs no blocks. Matches fill_column (camp pieces, stamped
## later, are not included).
func gen_block(x: int, y: int, z: int) -> int:
	if y < 0:
		return VoxelDefs.BEDROCK
	if y >= world.size_blocks.y:
		return VoxelDefs.AIR
	var col = world.column(Vector2i(x >> 4, z >> 4))
	if col == null:
		return VoxelDefs.AIR
	var ci := (x & 15) + (z & 15) * 16
	var e = null if _ignore_erratics else world.erratics.get(Vector2i(x, z))
	if e != null and y >= (e as Vector3i).x and y <= (e as Vector3i).y:
		return (e as Vector3i).z
	var h: int = (col[0] as PackedInt32Array)[ci]
	var gr: PackedInt32Array = col[3]
	if y == 0:
		return VoxelDefs.BEDROCK
	if y > h:
		return VoxelDefs.WATER if y <= (col[4] as PackedInt32Array)[ci] else VoxelDefs.AIR
	if (col as Array).size() > 6:
		var cs = (col[6] as Dictionary).get(ci)
		if cs != null:
			var cm := Caves.cave_block(x, y, z, seed, cs, h, _cave_ids, _cave_ch)
			if cm >= BlockRegistry.IDENTITY_MAX and world.has_meta(GreatCavern.META) \
					and GreatCavern.in_the_road(world.get_meta(GreatCavern.META), x, y, z):
				return VoxelDefs.AIR
			if cm >= 0:
				if (cm == VoxelDefs.AIR or cm >= BlockRegistry.IDENTITY_MAX) and (col as Array).size() > 7 \
						and y <= int((col[7] as Dictionary).get(ci, -1)):
					return VoxelDefs.WATER
				return cm
	if world.has_meta(GreatCavern.META):
		var gc := GreatCavern.block(world.get_meta(GreatCavern.META), x, y, z, _geo_ids, _weathered)
		if gc >= 0:
			return gc
	var soil := int(gr[ci * 3 + 1])
	var surface := int(gr[ci * 3])
	if y > h - soil:
		if y == h:
			var hv: int = (col[5] as PackedInt32Array)[ci]
			return hv if hv != 0 else surface
		if surface == VoxelDefs.GRASS or surface == _heath or surface == _forest_floor:
			return _subsoil if soil >= SUBSOIL_FROM and soil < FLOOD_SOIL and y == h - soil + 1 else VoxelDefs.DIRT
		if surface == _peat and soil == Fens.IRON_SOIL and y == h - soil + 1:
			return _bog_iron
		return _peat if surface == _bog_moss else surface
	if _geo_main.is_empty():
		_geo_main = Geology.noises(seed)
	var beds := Geology.column(x, z, seed, _geo_main[0], _geo_main[1], _geo_main[2])
	var chalk_in := Geology.chalk(x, z, seed, _geo_main[0], _geo_main[1]) if beds.z == 0.0 else 0.0
	var r := Geology.rock(x, y, z, seed, beds, _geo_ids, h, chalk_in)
	if r == VoxelDefs.LIMESTONE and gr.size() > FACE_OFFSET and gr[FACE_OFFSET + ci] > 0 and y >= gr[FACE_OFFSET + ci]:
		r = _weathered
	if y == h and (col[5] as PackedInt32Array)[ci] == ROCK_HALF and _half_variant[r] != 0:
		return _half_variant[r]
	return r


func _surface(x: int, z: int) -> int:
	return world.gen_height(x, z)


## Generator distance from column (x, z) to water (2.5 at a stream's bank).
func _wdist(x: int, z: int) -> float:
	return world.wdist(x, z)


## Erratic boulders of region r: one chance per 40 m cell, kept wholly
## inside the region so a region's boulders never reach a column of another.
## Granite wherever they stand (carried in from elsewhere), in varied shapes
## and sizes (Block, 2026-12-27; MarkerStones.lay_blob).
func _place_erratics(r: Vector2i) -> void:
	var cell := 40
	var w := world.size_blocks.x
	var d := world.size_blocks.z
	var lo := r * REGION
	var hi := Vector2i(mini(lo.x + REGION, w), mini(lo.y + REGION, d))
	var classes: Array = MarkerStones.cfg().get("erratics", {}).get("classes", [])
	var reach := MarkerStones.reach_of(classes)
	for gz in range(floori(float(lo.y) / cell), ceili(float(hi.y) / cell)):
		for gx in range(floori(float(lo.x) / cell), ceili(float(hi.x) / cell)):
			if hash3(gx, 1, gz, seed) > 0.6:
				continue
			var x := gx * cell + 4 + int(hash3(gx, 2, gz, seed) * (cell - 8))
			var z := gz * cell + 4 + int(hash3(gx, 3, gz, seed) * (cell - 8))
			if x - reach < lo.x or z - reach < lo.y or x + reach >= hi.x or z + reach >= hi.y:
				continue
			if _wdist(x, z) < 5.0:
				continue
			MarkerStones.lay_blob(self, classes, Vector2i(x, z), gx, gz, seed + MarkerStones.SALT + 2, VoxelDefs.GRANITE)
	MarkerStones.place_boulders(self, r)   # boulders of the local rock (Block, 2026-12-27)




## The first of start, start + step, ... that is at least lo.
## True for block column (x, z) at least `margin` blocks inside the map.
func _inside(x: int, z: int, margin: int) -> bool:
	return x >= world.min_blocks.x + margin and z >= world.min_blocks.z + margin \
		and x < world.size_blocks.x - margin and z < world.size_blocks.z - margin


static func _first_step(start: int, step: int, lo: int) -> int:
	if lo <= start:
		return start
	return start + ceili(float(lo - start) / step) * step


## Ground position on top of column (x, z), or Vector3.INF if it's water or
## not open ground.
func _ground(x: int, z: int, fx := 0.5, fz := 0.5) -> Vector3:
	if not _inside(x, z, 1):
		return Vector3.INF
	var y := _surface(x, z)
	var top := gen_block(x, y, z)
	if top == VoxelDefs.WATER or gen_block(x, y + 1, z) != VoxelDefs.AIR:
		return Vector3.INF
	return Vector3(x + fx, _top_of(x, y, z), z + fz)


## Height of the ground's top surface in column (x, z), whose top block is y
## (half a block lower on a half-height block: quarter-block terrain).
func _top_of(x: int, y: int, z: int) -> float:
	return y + 0.5 if gen_is_half(x, y, z) else y + 1.0


static func _item(st: Dictionary, pos: Vector3) -> Dictionary:
	st["type"] = "item"
	st["pos"] = pos
	return st

