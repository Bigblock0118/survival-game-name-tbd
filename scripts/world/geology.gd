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
## Slate and iron ore (Block, 2026-12-27, questions 98201 and 98202): long,
## winding slate belts cross the land, where the shale beds are slate, and a
## patchy ironstone bed of red hematite lies in the shale (or slate), weathered
## into brown limonite where it comes near the ground.
##
## Chalk downs (Block, 2026-12-27, question 98601; docs/roadmap/chalk-and-flint.md):
## in long winding belts the upper limestone beds are chalk, soft white rock
## with bands of flint a block thick every 4 to 8 blocks (Block, question
## 98602); the generator thins the soil over a belt so the chalk shows.
##
## Coal basins (Block, 2026-12-28, question 100601 (a); docs/roadmap/coal-seams.md):
## in wide basins, one in each COAL_CELL square, the upper beds over the
## limestone are coal measures, shale and sandstone with seams of coal a block
## or two thick, thicker and more of them toward the basin's middle, so a
## slope, stream or cliff cut through a basin shows black stripes.
##
## Static and stateless on purpose: WorldGenerator.fill_column runs on worker
## threads (see ChunkMesher's threading rule). Callers make their own noises
## with noises() and look the block ids up once with ids().

const BASE_Y := 12 + Basins.LIFT            # bottom of the beds (granite below), before folding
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
const ORE_FAULT_CHANCE := 0.35   # per block of sandstone or shale on a fault plane (was 0.22: copper was too rare, Block 2026-12-28)
const ORE_CONTACT_CHANCE := 0.12 # per block at the sandstone-shale contact (was 0.04)
## Grey copper ore (fahlore; arsenical copper, question 107901 (a), built as
## recommended): pockets of the fault copper, GREY_CELL blocks across, are the
## grey ore that carries arsenic. GREY_SHARE of the pockets are grey.
const GREY_CELL := 6
const GREY_SHARE := 0.3
const SALT := 131
## Slate belts (Block, question 98201 (a)): where the belt noise is near zero.
## Its zero line is moved to pass through a point of the first map, so every
## world has a belt there.
const BELT_FREQ := 0.0003          # the belt noise: belts about 1.5 km apart, wandering over kilometres
const BELT_HALF := 0.08            # |noise| below this is slate: belts about 150 to 300 m wide, an eighth of the land
const BELT_RAGGED := 0.02          # how far the strata noise moves a belt's edge, in noise units
const BELT_FROM_START := [250.0, 420.0]   # the first map's belt passes this far from Mountains.START, metres
## The ironstone bed (Block, question 98202 (a)): one or two blocks of
## hematite at IRON_FROM above the bottom of the beds (in the shale), where
## the patch noise is over IRON_PATCH; within LIMONITE_DEPTH of the ground it
## is limonite.
const IRON_FROM := 10
const IRON_PATCH := 0.5            # patch noise over this has the bed (about an eighth of the land; was -0.1, a bit over half: iron was too easy to find, Block 2026-12-28)
const IRON_THICK := 0.62           # patch noise over this: the bed is two blocks thick (was 0.35)
const LIMONITE_DEPTH := 4
## Chalk downs: belts of chalk across the land, one every CHALK_PERIOD metres
## along a direction that is fixed by the seed, wandering with a slow noise, so
## the first map (1024 m, and long enough in every direction used) always holds
## one. A belt's half width wobbles between CHALK_HALF.
const CHALK_PERIOD := 1000.0
const CHALK_HALF := [110.0, 175.0]   # a belt's half width, metres
const CHALK_ANGLE := [0.35, 1.2]     # the belts' direction, radians from the x axis
const CHALK_WANDER := 110.0          # how far a belt wanders, metres (slow noise)
const CHALK_EDGE := 18.0             # ragged edge, metres (fast noise)
const CHALK_THIN_FROM := 0.3        # belt strength from which the soil is thin
const CHALK_FLINT_EVERY := 6         # a flint band in every slot of this many blocks of chalk (band 1 block, somewhere in its first 3)
const CHALK_FLINT_PATCH := 0.65      # share of a band's patches that hold flint
const CHALK_FLINT_WAVE := 1.6        # how far, in blocks, a band rises and falls along a face
## Coal basins: one in each COAL_CELL square (the squares start COAL_OFF from
## 0 so the first map lies inside square (0, 0)), radius COAL_R with a ragged
## edge (COAL_RAGGED of the radius); the first map's basin lies COAL_FIRST from
## Mountains.START with its middle inside the first map (COAL_FIRST_IN), radius
## COAL_FIRST_R, so every world has one there and none at the start. In a
## basin the beds from COAL_BASE blocks above the limestone's bottom (COAL_BASE
## at the edge, 0 from COAL_FULL in) are coal measures, with seams at
## COAL_SEAMS, two blocks thick from COAL_THICK in.
const COAL_CELL := 2800.0
const COAL_OFF := -1000.0
const COAL_R := [300.0, 450.0]
const COAL_MARGIN := 620.0
const COAL_RAGGED := 0.22
const COAL_FIRST := [520.0, 680.0]
const COAL_FIRST_R := [300.0, 340.0]
const COAL_FIRST_IN := 250.0      # the first map's basin middle stays this far inside the map
const COAL_BASE := 12
const COAL_FULL := 0.6
const COAL_SEAMS := [3, 9, 15]
const COAL_THICK := 0.45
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
## Granite domes (Block's biome plan, 2026-12-23, questions 2506 and 2510: the
## granite moor): granite pushed up through the beds in a broad, ragged round
## area, a region feature like a volcanic field. One or two nearby, rare further out
## and none in the first map; never in a region with a volcanic field.
const DOME_R := [140.0, 185.0]     # dome radius, metres (with its wandering edge it must fit inside one region)
const DOME_WARP := 0.3             # how far its edge wanders, share of its radius
const DOME_FAR := [2000.0, 5000.0] # the first dome's distance from the first map's middle, metres
const DOME_FAR_2 := [3500.0, 7000.0]
const DOME_SECOND := 0.5           # chance of a second dome
const FAR_TILE := 16             # one candidate per square of this many regions
const FAR_START := 8000.0         # keep the original near search area clear
const DOME_LIFT := 80.0            # blocks the granite stands higher inside a dome
const DOME_LIFT_FULL := 0.3        # dome strength from which the granite is fully up
## Tors: stacks of weathered granite slabs on a dome's high ground.
const TORS := [3, 5]               # tors a dome
const TOR_WITHIN := 0.42           # of the dome's radius from its middle
const TOR_STACKS := [3, 5]         # stacks of slabs a tor
const TOR_SPREAD := 4.5            # stacks lie within this of the tor's middle, metres
const TOR_REACH := 9.0             # no slab reaches further from the tor's middle than this
const TOR_SLABS := [2, 5]          # slabs a stack
const TOR_HALF := [1.4, 3.0]       # a foot slab's half width, metres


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
	var belt := FastNoiseLite.new()
	belt.seed = world_seed + SALT + 40
	belt.frequency = BELT_FREQ
	belt.fractal_octaves = 1
	belt.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	# Shift the belt noise so its zero line passes through a point of the first map.
	var ang := WorldGenerator.hash3(0, SALT + 41, 0, world_seed) * TAU
	var r := lerpf(float(BELT_FROM_START[0]), float(BELT_FROM_START[1]), WorldGenerator.hash3(0, SALT + 42, 0, world_seed))
	var p := Mountains.START + Vector2(cos(ang), sin(ang)) * r
	p = p.clamp(Vector2(100.0, 100.0), Vector2(Basins.FIRST - 100.0, Basins.FIRST - 100.0))
	var q := _belt_zero(belt, p)
	belt.offset = Vector3(q.x - p.x, q.y - p.y, 0.0)   # sampled at (x, z) + offset, so the zero at q now lies at p
	return [strata, fold, belt]


## A point near p where the belt noise crosses zero: walk east from p until
## its sign changes, then halve the step to the crossing.
static func _belt_zero(belt: FastNoiseLite, p: Vector2) -> Vector2:
	var v0 := belt.get_noise_2d(p.x, p.y)
	var a := p
	var b := p
	for i in 400:
		b = p + Vector2(20.0 * (i + 1), 0.0)
		if signf(belt.get_noise_2d(b.x, b.y)) != signf(v0):
			break
		a = b
	for i in 20:
		var m := (a + b) * 0.5
		if signf(belt.get_noise_2d(m.x, m.y)) == signf(v0):
			a = m
		else:
			b = m
	return (a + b) * 0.5


## Block states [sandstone, shale, copper_ore, basalt, obsidian, slate,
## hematite_ore, limonite_ore, chalk, flint_band, coal, grey_copper_ore] (main
## thread; pass to workers).
static func ids() -> PackedInt32Array:
	return PackedInt32Array([BlockRegistry.id("sandstone"), BlockRegistry.id("shale"), BlockRegistry.id("copper_ore"),
		BlockRegistry.id("basalt"), BlockRegistry.id("obsidian"), BlockRegistry.id("slate"), BlockRegistry.id("hematite_ore"),
		BlockRegistry.id("limonite_ore"), BlockRegistry.id("chalk"), BlockRegistry.id("flint_band"), BlockRegistry.id("coal"),
		BlockRegistry.id("grey_copper_ore")])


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


## The original nearby granite domes: [x, z, radius] for each (one or two).
## Each sits inside one 512 m region with its wandering edge, like a volcanic
## field, in a region that has no field.
static func domes(world_seed: int) -> PackedFloat32Array:
	# Kept for the main thread, like Basins._memo_get: near a dome every moor
	# plant's site, the wind and the pan ask, and looking at the land and sea
	# round it each time tripled what a dome's region took to place.
	var main := OS.get_thread_caller_id() == OS.get_main_thread_id()
	if main and Engine.has_meta(DOMES_META):
		var kept: Array = Engine.get_meta(DOMES_META)
		if int(kept[0]) == world_seed:
			return kept[1]
	var out := _domes(world_seed)
	if main:
		Engine.set_meta(DOMES_META, [world_seed, out])
	return out


const DOMES_META := "geology_domes"   # [seed, its domes]


static func _domes(world_seed: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var mid := Basins.FIRST * 0.5
	var ang := WorldGenerator.hash3(3, SALT + 40, 5, world_seed) * TAU
	for k in 2:
		if k == 1:
			if WorldGenerator.hash3(4, SALT + 41, 6, world_seed) >= DOME_SECOND:
				break
			ang += PI + (WorldGenerator.hash3(5, SALT + 42, 7, world_seed) - 0.5) * 2.0
		var dist := _dome_far(k, world_seed)
		# On land: the seas are wide (Kyle, 2026-12-28), and a dome under one
		# would leave no stream tin near the start, so one that would stand in
		# a sea basin turns round the start, a little either way, to the first
		# spot that is none. Its distance stays, so `_dome_far` can say at once
		# that most regions have none.
		for turn in 17:
			@warning_ignore("integer_division")
			var a := ang + 0.4 * ((turn + 1) / 2) * (1.0 if turn % 2 == 0 else -1.0)
			var rx := floori((mid + cos(a) * dist) / REGION)
			var rz := floori((mid + sin(a) * dist) / REGION)
			if not vent_of(rx, rz, world_seed).is_empty():
				continue   # a volcanic field is there
			var owner := Basins.owner_at((rx + 0.5) * REGION, (rz + 0.5) * REGION, world_seed)
			if Basins.is_sea(Vector2i(int(owner.x), int(owner.y)), world_seed):
				continue
			if out.size() > 0 and floori(out[0] / REGION) == rx and floori(out[1] / REGION) == rz:
				continue   # the first dome's own region
			_append_dome(out, rx, rz, world_seed)
			break
	return out


## How far from the first map's middle dome k of `domes` stands, metres.
static func _dome_far(k: int, world_seed: int) -> float:
	var far: Array = DOME_FAR if k == 0 else DOME_FAR_2
	return float(far[0]) + WorldGenerator.hash3(6 + k, SALT + 43, 8, world_seed) * (float(far[1]) - float(far[0]))


static func _append_dome(out: PackedFloat32Array, rx: int, rz: int, world_seed: int) -> void:
	var rad: float = float(DOME_R[0]) + WorldGenerator.hash3(rx, SALT + 44, rz, world_seed) * (float(DOME_R[1]) - float(DOME_R[0]))
	var margin := rad * (1.0 + DOME_WARP) + 8.0
	out.append(rx * REGION + margin + WorldGenerator.hash3(rx, SALT + 45, rz, world_seed) * (REGION - 2.0 * margin))
	out.append(rz * REGION + margin + WorldGenerator.hash3(rx, SALT + 46, rz, world_seed) * (REGION - 2.0 * margin))
	out.append(rad)


## One seed pick per tile. A negative coordinate belongs to the tile to its
## left, including on the north and west edges of the map.
static func _candidate(tx: int, tz: int, sd: int) -> Vector2i:
	return Vector2i(tx * FAR_TILE + floori(WorldGenerator.hash3(tx, SALT + 47, tz, sd) * FAR_TILE),
		tz * FAR_TILE + floori(WorldGenerator.hash3(tx, SALT + 48, tz, sd) * FAR_TILE))


static func _far_dome(r: Vector2i, sd: int) -> PackedFloat32Array:
	var span := WorldGenerator.SPAN_REGIONS
	if r.x < -span or r.y < -span or r.x >= span or r.y >= span or not vent_of(r.x, r.y, sd).is_empty():
		return PackedFloat32Array()
	var d := PackedFloat32Array()
	_append_dome(d, r.x, r.y, sd)
	var centre := Vector2(d[0], d[1])
	if centre.distance_to(Vector2.ONE * Basins.FIRST * 0.5) < FAR_START + d[2] * (1.0 + DOME_WARP):
		return PackedFloat32Array()
	var owner := Basins.owner_at(d[0], d[1], sd)
	if Basins.is_sea(Vector2i(int(owner.x), int(owner.y)), sd):
		return PackedFloat32Array()
	return d


## The original pair first (their stream keys depend on order), then only
## the far candidates in tiles touching the query. Callers check exact range.
static func domes_near(sd: int, point: Vector2, reach: float) -> PackedFloat32Array:
	var out := domes(sd).duplicate()   # its own copy: the list is kept
	var width := float(FAR_TILE * REGION)
	for tz: int in range(floori((point.y - reach) / width), floori((point.y + reach) / width) + 1):
		for tx: int in range(floori((point.x - reach) / width), floori((point.x + reach) / width) + 1):
			var r := _candidate(tx, tz, sd)
			var d := _far_dome(r, sd)
			if not d.is_empty() and absf(d[0] - point.x) <= reach and absf(d[1] - point.y) <= reach:
				out.append_array(d)
	return out


## F6 only. Stop once no point outside the searched square can be closer.
static func nearest_dome(sd: int, point: Vector2) -> Vector2:
	var reach := float(FAR_TILE * REGION)
	var best := Vector2.INF
	while true:
		var ds := domes_near(sd, point, reach)
		for i: int in range(0, ds.size(), 3):
			var c := Vector2(ds[i], ds[i + 1])
			if point.distance_squared_to(c) < point.distance_squared_to(best):
				best = c
		if point.distance_to(best) <= reach:
			return best
		reach *= 2.0
	return best


## The granite dome of region (rx, rz): [x, z, radius], or empty.
static func dome_of(rx: int, rz: int, world_seed: int) -> PackedFloat32Array:
	if rx >= 0 and rz >= 0 and rx * REGION < Basins.FIRST and rz * REGION < Basins.FIRST:
		return PackedFloat32Array()   # never in the first map (and the common case: no work)
	# The original pair, when the region lies as far out as one of them (asked
	# for every chunk column, so the land and sea round them isn't looked at
	# for the others).
	var out_m := Vector2((rx + 0.5) * REGION, (rz + 0.5) * REGION).distance_to(Vector2.ONE * Basins.FIRST * 0.5)
	if minf(absf(out_m - _dome_far(0, world_seed)), absf(out_m - _dome_far(1, world_seed))) < REGION * 0.71:
		var d := domes(world_seed)
		for i in range(0, d.size(), 3):
			if floori(d[i] / REGION) == rx and floori(d[i + 1] / REGION) == rz:
				return d.slice(i, i + 3)
	var r := Vector2i(rx, rz)
	if _candidate(floori(float(rx) / FAR_TILE), floori(float(rz) / FAR_TILE), world_seed) == r:
		return _far_dome(r, world_seed)
	return PackedFloat32Array()


## How deep into dome d (from dome_of) column (x, z) lies: 0 outside, 1 at
## its middle. Its edge wanders with the strata noise.
static func moor_in(d: PackedFloat32Array, x: float, z: float, strata: FastNoiseLite) -> float:
	if d.is_empty():
		return 0.0
	var dist := Vector2(x + 0.5 - d[0], z + 0.5 - d[1]).length()
	if dist > d[2] * (1.0 + DOME_WARP):
		return 0.0
	var wob := strata.get_noise_2d(x * 0.35 - 1300.0, z * 0.35) * 0.7 + strata.get_noise_2d(x * 1.6 + 2100.0, z * 1.6) * 0.3
	return clampf(1.0 - dist / (d[2] * (1.0 + wob * DOME_WARP)), 0.0, 1.0)


## moor_in for the dome of the column's own region.
static func moor(x: float, z: float, world_seed: int, strata: FastNoiseLite) -> float:
	return moor_in(dome_of(floori(x / REGION), floori(z / REGION), world_seed), x, z, strata)


## The tors of dome d: [x, z] for each, on the high ground round its middle.
static func tors(d: PackedFloat32Array, world_seed: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	if d.is_empty():
		return out
	var cx := floori(d[0])
	var cz := floori(d[1])
	var n: int = int(TORS[0]) + int(WorldGenerator.hash3(cx, SALT + 50, cz, world_seed) * float(int(TORS[1]) - int(TORS[0]) + 1))
	for i in n:
		var a := (float(i) + WorldGenerator.hash3(cx + i, SALT + 51, cz, world_seed)) * TAU / float(n)
		var r := d[2] * TOR_WITHIN * (0.15 + 0.85 * WorldGenerator.hash3(cx + i, SALT + 52, cz, world_seed))
		out.append(Vector2(floorf(d[0] + cos(a) * r) + 0.5, floorf(d[1] + sin(a) * r) + 0.5))
	return out


## How high the slabs of the tor at t stand over the ground at column (x, z),
## metres in half-metre steps (0 off the tor). A tor is a few stacks; a stack
## is slabs lying on each other, each a rounded block a little smaller than,
## and a little off, the one below.
static func tor_height(t: Vector2, x: int, z: int, world_seed: int) -> float:
	var px := float(x) + 0.5
	var pz := float(z) + 0.5
	if absf(px - t.x) > TOR_REACH or absf(pz - t.y) > TOR_REACH:
		return 0.0
	var tx := floori(t.x)
	var tz := floori(t.y)
	var best := 0.0
	var stacks: int = int(TOR_STACKS[0]) + int(WorldGenerator.hash3(tx, SALT + 53, tz, world_seed) * float(int(TOR_STACKS[1]) - int(TOR_STACKS[0]) + 1))
	for s in stacks:
		var sx := t.x + (WorldGenerator.hash3(tx + s, SALT + 54, tz, world_seed) - 0.5) * 2.0 * TOR_SPREAD
		var sz := t.y + (WorldGenerator.hash3(tx + s, SALT + 55, tz, world_seed) - 0.5) * 2.0 * TOR_SPREAD
		var hw: float = float(TOR_HALF[0]) + WorldGenerator.hash3(tx + s, SALT + 56, tz, world_seed) * (float(TOR_HALF[1]) - float(TOR_HALF[0]))
		var hd: float = float(TOR_HALF[0]) + WorldGenerator.hash3(tx + s, SALT + 57, tz, world_seed) * (float(TOR_HALF[1]) - float(TOR_HALF[0]))
		var slabs: int = int(TOR_SLABS[0]) + int(WorldGenerator.hash3(tx + s, SALT + 58, tz, world_seed) * float(int(TOR_SLABS[1]) - int(TOR_SLABS[0]) + 1))
		var h := 0.0
		for l in slabs:
			var hl := WorldGenerator.hash3(tx + s, SALT + 60 + l, tz, world_seed)
			var ox := sx + (WorldGenerator.hash3(tx + s, SALT + 70 + l, tz, world_seed) - 0.5) * 1.2
			var oz := sz + (WorldGenerator.hash3(tx + s, SALT + 80 + l, tz, world_seed) - 0.5) * 1.2
			var shrink := (1.0 - 0.1 * float(l)) * (0.85 + 0.3 * hl)
			var ux := absf(px - ox) / maxf(0.5, hw * shrink)
			var uz := absf(pz - oz) / maxf(0.5, hd * shrink)
			# A rounded block: its corners are worn off.
			if ux * ux * ux + uz * uz * uz > 1.0:
				break
			h += 1.0 if hl < 0.35 else (1.5 if hl < 0.8 else 2.0)
		best = maxf(best, h)
	return best


## How deep into a chalk belt column (x, z) lies: 0 outside, 1 along the
## belt's middle (a static function of the seed, like volcanic()). Belts run
## across the land in one direction, a belt every CHALK_PERIOD metres, with a
## wandering middle and a ragged edge; none over a volcanic field or a moor.
static func chalk(x: float, z: float, world_seed: int, strata: FastNoiseLite, fold: FastNoiseLite) -> float:
	var ang: float = float(CHALK_ANGLE[0]) + WorldGenerator.hash3(11, SALT + 90, 13, world_seed) * (float(CHALK_ANGLE[1]) - float(CHALK_ANGLE[0]))
	var off := WorldGenerator.hash3(12, SALT + 91, 14, world_seed) * CHALK_PERIOD
	var u := x * cos(ang) + z * sin(ang) + fold.get_noise_2d(x * 0.55 + 400.0, z * 0.55 - 250.0) * CHALK_WANDER * 2.0 \
		+ strata.get_noise_2d(x * 0.6 + 40.0, z * 0.6) * CHALK_EDGE
	var p := fposmod(u + off, CHALK_PERIOD) - CHALK_PERIOD * 0.5
	var along := x * -sin(ang) + z * cos(ang)
	var half := lerpf(float(CHALK_HALF[0]), float(CHALK_HALF[1]), 0.5 + 0.5 * fold.get_noise_2d(along * 0.6 - 900.0, 77.0))
	return clampf(1.0 - absf(p) / half, 0.0, 1.0)


## The block at k blocks above the bottom of the limestone beds, in chalk:
## chalk, with a band of flint (flint_band, one block) in each slot of
## CHALK_FLINT_EVERY blocks at a height the seed picks. The bands undulate a
## block or two along the face (CHALK_FLINT_WAVE) instead of running dead level,
## and fill in ragged patches of 2 to 4 m, so a cut shows broken, wandering
## seams of flint (Block, 2026-12-28: the level, evenly dotted rows looked like
## a domino). ore_ids: from ids().
static func chalk_rock(x: int, y: int, z: int, world_seed: int, k: int, ore_ids: PackedInt32Array) -> int:
	var wave := roundi(CHALK_FLINT_WAVE * (0.65 * sin(x * 0.14 + z * 0.10) + 0.35 * sin(x * 0.31 - z * 0.23)))
	var kk := k - wave
	var slot := floori(float(kk) / float(CHALK_FLINT_EVERY))
	var at := kk - slot * CHALK_FLINT_EVERY
	if at != int(WorldGenerator.hash3(slot, SALT + 95, 0, world_seed) * 3.0):
		return ore_ids[8]
	# 4 m patches roughened by a 2 m hash, so the edge of a patch is ragged
	var r := WorldGenerator.hash3(x >> 2, SALT + 96 + slot, z >> 2, world_seed) \
		+ 0.5 * (WorldGenerator.hash3(x >> 1, SALT + 98 + slot, z >> 1, world_seed) - 0.5)
	if r < CHALK_FLINT_PATCH:
		return ore_ids[9]
	return ore_ids[8]


## The coal basin of square (cx, cz) of COAL_CELL: [middle x, middle z,
## radius]. Square (0, 0)'s basin is the first map's, COAL_FIRST from
## Mountains.START and inside the map; every other lies COAL_MARGIN inside its square, so a
## column needs only its own square's basin.
static func coal_basin_of(cx: int, cz: int, world_seed: int) -> PackedFloat32Array:
	if cx == 0 and cz == 0:
		# A direction from the start whose point, kept inside the first map,
		# is still COAL_FIRST[0] away (the first of eight turns that is).
		var ang0 := WorldGenerator.hash3(0, SALT + 100, 0, world_seed) * TAU
		var far := lerpf(float(COAL_FIRST[0]), float(COAL_FIRST[1]), WorldGenerator.hash3(0, SALT + 101, 0, world_seed))
		var m := Vector2.ZERO
		for i in 8:
			var ang := ang0 + TAU * float(i) / 8.0
			m = (Mountains.START + Vector2(cos(ang), sin(ang)) * far).clamp(Vector2(COAL_FIRST_IN, COAL_FIRST_IN), Vector2(Basins.FIRST - COAL_FIRST_IN, Basins.FIRST - COAL_FIRST_IN))
			if m.distance_to(Mountains.START) >= float(COAL_FIRST[0]):
				break
		return PackedFloat32Array([m.x, m.y, lerpf(float(COAL_FIRST_R[0]), float(COAL_FIRST_R[1]), WorldGenerator.hash3(0, SALT + 102, 0, world_seed))])
	var span := COAL_CELL - 2.0 * COAL_MARGIN
	return PackedFloat32Array([
		COAL_OFF + cx * COAL_CELL + COAL_MARGIN + WorldGenerator.hash3(cx, SALT + 103, cz, world_seed) * span,
		COAL_OFF + cz * COAL_CELL + COAL_MARGIN + WorldGenerator.hash3(cx, SALT + 104, cz, world_seed) * span,
		lerpf(float(COAL_R[0]), float(COAL_R[1]), WorldGenerator.hash3(cx, SALT + 105, cz, world_seed))])


## How deep into a coal basin column (x, z) lies: 0 outside, 1 at its middle,
## with a ragged edge (a static function of the seed, like chalk()).
static func coal(x: float, z: float, world_seed: int, strata: FastNoiseLite) -> float:
	var b := coal_basin_of(floori((x - COAL_OFF) / COAL_CELL), floori((z - COAL_OFF) / COAL_CELL), world_seed)
	var dx := x - b[0]
	var dz := z - b[1]
	var r := b[2] * (1.0 + COAL_RAGGED * strata.get_noise_2d(x * 0.5 - 700.0, z * 0.5 + 350.0))
	var d2 := dx * dx + dz * dz
	if d2 >= r * r:
		return 0.0
	return 1.0 - sqrt(d2) / r


## The block at k blocks above the bottom of the limestone beds in a coal basin
## coal_in deep (coal()): limestone (with chert) below the coal measures, which
## start COAL_BASE blocks up at the edge and at the bottom from COAL_FULL in;
## in the measures, coal seams at COAL_SEAMS (two blocks thick from COAL_THICK
## in), the shale over each seam and sandstone between. ore_ids: from ids();
## -1 where the column is limestone here.
static func coal_rock(k: int, coal_in: float, ore_ids: PackedInt32Array) -> int:
	var k0 := roundi(float(COAL_BASE) * (1.0 - smoothstep(0.0, COAL_FULL, coal_in)))
	if k < k0:
		return -1
	var thick := 2 if coal_in >= COAL_THICK else 1
	for seam in COAL_SEAMS:
		var sk := int(seam)
		if sk >= k0 and k >= sk and k < sk + thick:
			return ore_ids[10]
	return ore_ids[0] if posmod(k - 3, 6) >= 4 else ore_ids[1]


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
## how deep into a volcanic field it lies (volcanic()), or, negative, how deep
## into a granite dome (moor()): a region has one or the other; w = 1 if the
## column is in a slate belt (only when the belt noise, noises()[2], is
## given), plus 2 x the ironstone bed's thickness there in blocks (0 to 2),
## plus 8 x how deep into a coal basin it lies (coal()) in fifteenths (0 to
## 15; never over a volcanic field or a granite dome).
static func column(x: int, z: int, world_seed: int, strata: FastNoiseLite, fold: FastNoiseLite, belt: FastNoiseLite = null) -> Vector4:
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
	var vol := volcanic(x, z, world_seed, strata)
	if vol <= 0.0:
		vol = -moor(x, z, world_seed, strata)
	var bits := 0
	if belt != null:
		var nb := absf(belt.get_noise_2d(x, z))
		if nb < BELT_HALF + BELT_RAGGED and nb + strata.get_noise_2d(x * 0.5 + 300.0, z * 0.5) * BELT_RAGGED < BELT_HALF:
			bits = 1
	var patch := strata.get_noise_2d(x * 0.35 - 500.0, z * 0.35 + 200.0)
	if patch > IRON_PATCH:
		bits += 4 if patch > IRON_THICK else 2
	if vol == 0.0:
		bits += 8 * roundi(coal(x, z, world_seed, strata) * 15.0)
	return Vector4(base, close, vol, bits)


## The rock at (x, y, z) in a column whose beds are col (from column()) and
## whose ground is at height h (basalt lies under the ground of a volcanic
## field, obsidian near it round the vent; the ironstone bed is limonite
## within LIMONITE_DEPTH of it). ore_ids: from ids(). chalk_in: how deep into a
## chalk belt the column lies (chalk(); 0 for none).
static func rock(x: int, y: int, z: int, world_seed: int, col: Vector4, ore_ids: PackedInt32Array, h: int, chalk_in := 0.0) -> int:
	if col.z > 0.0:
		var depth := h - y
		if depth < roundi(lerpf(float(BASALT_DEPTH[0]), float(BASALT_DEPTH[1]), col.z)):
			if col.z >= OBSIDIAN_FROM and depth < OBSIDIAN_DEPTH \
					and WorldGenerator.hash3(x, y - Basins.LIFT, z, world_seed + SALT + 24) < OBSIDIAN_CHANCE * (col.z - OBSIDIAN_FROM) / (1.0 - OBSIDIAN_FROM) * 1.2:
				return ore_ids[4]
			return ore_ids[3]
	var s := y - col.x
	if col.z < 0.0:
		# A granite dome: the granite stands far higher, up through the beds.
		s -= DOME_LIFT * smoothstep(0.0, DOME_LIFT_FULL, -col.z)
	if s < 0.0:
		return VoxelDefs.GRANITE
	if s >= LIMESTONE_FROM:
		if chalk_in > 0.0 and col.z == 0.0:
			return chalk_rock(x, y, z, world_seed, y - ceili(col.x + LIMESTONE_FROM), ore_ids)
		if int(col.w) >= 8:
			var m := coal_rock(y - ceili(col.x + LIMESTONE_FROM), float(int(col.w) >> 3) / 15.0, ore_ids)
			if m >= 0:
				return m
		return VoxelDefs.CHERT if WorldGenerator.hash3(x, y - Basins.LIFT, z, world_seed) < CHERT_CHANCE else VoxelDefs.LIMESTONE
	var roll := WorldGenerator.hash3(x, y - Basins.LIFT, z, world_seed + SALT)
	if col.y > 0.0 and roll < ORE_FAULT_CHANCE * col.y:
		var pocket := WorldGenerator.hash3(floori(float(x) / GREY_CELL), floori(float(y - Basins.LIFT) / GREY_CELL), floori(float(z) / GREY_CELL), world_seed + SALT + 41)
		return ore_ids[11] if pocket < GREY_SHARE else ore_ids[2]
	if absf(s - SHALE_FROM) < 1.0 and roll < ORE_CONTACT_CHANCE:
		return ore_ids[2]
	if s < SHALE_FROM:
		return ore_ids[0]
	var w := int(col.w)
	if s >= IRON_FROM and s < IRON_FROM + ((w >> 1) & 3):
		return ore_ids[7] if h - y < LIMONITE_DEPTH else ore_ids[6]
	return ore_ids[5] if w & 1 else ore_ids[1]


## How deep into a coal basin the beds col (from column()) lie, 0 to 1.
static func coal_in(col: Vector4) -> float:
	return float(int(col.w) >> 3) / 15.0
