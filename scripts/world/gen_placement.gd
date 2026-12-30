class_name GenPlacement
extends RefCounted
## Entities a chunk column is generated with (split out of WorldGenerator by
## the second code review, 2026-12-18): trees, sticks, cobbles, chert, plants,
## marsh and shallows plants, dead fallen logs and cave finds. Static
## functions that read the generator `gen` (its seed, noises and column data);
## they run on the main thread while a region is placed (WorldGenerator
## _place_some), never on the generator's workers. Same order and same rolls
## as before, so generated entity ids don't change.


## Everything generated in chunk column cc except camps: trees, then sticks,
## cobbles, chert and plants, then dead fallen logs. Reads only the seed and
## the column data around cc, so a column always gets the same entities
## (ids are given by the caller, GeneratedEntities.id_for).
static func entities_for_column(gen: WorldGenerator, cc: Vector2i, n: Dictionary) -> Array:
	var r := Rect2i(cc.x * 16, cc.y * 16, 16, 16)
	var own: Array = _trees_of_column(gen, cc, n)
	# Trees within TREE_MARGIN of the column (sticks, deadfall and plant
	# sites near trees), from the 3 x 3 columns around it.
	var near: Array = []
	var nr := r.grow(WorldGenerator.TREE_MARGIN)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for t in _trees_of_column(gen, cc + Vector2i(dx, dz), n):
				var tp: Vector3 = t["pos"]
				if nr.has_point(Vector2i(floori(tp.x), floori(tp.z))):
					near.append(t)
	var out: Array = own.duplicate()
	out.append_array(_place_scatter(gen, n, near, r))
	out.append_array(_place_deadfall(gen, near, r))
	# Sandstone grinding slabs on the ford gravel bars (ground stone axes, M5).
	var fz_list := gen._fords_col(r)
	var frx := PackedInt32Array()
	for k in fz_list.size():
		frx.append(WorldGenerator.region_of(r.position.x))
	out.append_array(GroundStone.place_slabs(gen, fz_list, frx, n["river"], r))
	out.append_array(GroundStone.place_basin_slabs(gen, gen._bfords_of(Vector2i(floori(float(r.position.x) / WorldGenerator.REGION), floori(float(r.position.y) / WorldGenerator.REGION))), r))
	out.append_array(_cave_finds(gen, cc))
	out.append_array(_volcanic_stones(gen, r))
	out.append_array(MarkerStones.place(gen, r))   # stones that show the rock below (Block, 2026-12-27)
	return out


## Knapping stones (Block, 2026-12-20): which stone a river-worn stone on a
## bank or bar is, from its own roll (BANK_STONES: chert most, then flint,
## quartzite and vein quartz); basalt inside a volcanic field.
const BANK_STONES := [["chert", 0.55], ["flint", 0.75], ["quartzite", 0.9], ["quartz", 1.0]]
## Share of the outcrops' surface stones and the caves' finds that are flint
## (flint forms in limestone like chert).
const OUTCROP_FLINT := 0.3
const CAVE_FLINT := 0.3
## Volcanic field stones: one chance per FIELD_CELL m cell; basalt cobbles
## from FIELD_BASALT_FROM field strength, obsidian lumps from FIELD_OBSIDIAN_FROM.
const FIELD_CELL := 4
const FIELD_BASALT_FROM := 0.15
const FIELD_BASALT_CHANCE := 0.1
const FIELD_OBSIDIAN_FROM := 0.6
const FIELD_OBSIDIAN_CHANCE := 0.15


static func bank_stone(gen: WorldGenerator, a: int, b: int, c: int, x: int, z: int) -> String:
	var roll := WorldGenerator.hash3(a, b, c, gen.seed + 977)
	if field_at(gen, x, z) > 0.0 and roll < 0.5:
		return "basalt"
	for e in BANK_STONES:
		if roll < float(e[1]):
			return str(e[0])
	return "chert"


## The stone of a river-worn cobble (a knapping stone like the chert, struck
## into a hammerstone on a rock; Block, 2026-12-25): the limestone or granite the
## roll gave (`base`), but some granite-share cobbles are quartzite and, on a
## volcanic field, half are basalt: both are classic hard hammers (Block,
## question 1042, 2026-12-21). Only the stone changes, never how many cobbles lie.
static func cobble_stone(gen: WorldGenerator, base: String, a: int, b: int, c: int, x: int, z: int) -> String:
	var roll := WorldGenerator.hash3(a, b, c, gen.seed + 1042)
	if roll < 0.5 and field_at(gen, x, z) > 0.0:
		return "basalt"
	if base == "granite" and roll >= 0.88:
		return "quartzite"
	return base


static func field_at(gen: WorldGenerator, x: int, z: int) -> float:
	if Geology.vent_of(floori(x / float(Geology.REGION)), floori(z / float(Geology.REGION)), gen.seed).is_empty():
		return 0.0
	if gen._geo_main.is_empty():
		gen._geo_main = Geology.noises(gen.seed)
	return Geology.volcanic(x, z, gen.seed, gen._geo_main[0])


## Basalt cobbles and obsidian lumps lying on a volcanic field in the block
## rectangle r (Block chose volcanic rock, 2026-12-20). Last in a column's
## list, so the ids of everything else stay as they were.
static func _volcanic_stones(gen: WorldGenerator, r: Rect2i) -> Array:
	var out: Array = []
	var v := Geology.vent_of(floori(r.position.x / float(Geology.REGION)), floori(r.position.y / float(Geology.REGION)), gen.seed)
	if v.is_empty():
		return out
	var reach := v[2] * (1.0 + Geology.VENT_WARP) + 4.0
	if Vector2(r.get_center()).distance_to(Vector2(v[0], v[1])) > reach + 12.0:
		return out
	var cell := FIELD_CELL
	for gz in range(floori(r.position.y / float(cell)), floori((r.end.y - 1) / float(cell)) + 1):
		for gx in range(floori(r.position.x / float(cell)), floori((r.end.x - 1) / float(cell)) + 1):
			var x := gx * cell + int(WorldGenerator.hash3(gx, 60, gz, gen.seed) * cell)
			var z := gz * cell + int(WorldGenerator.hash3(gx, 61, gz, gen.seed) * cell)
			if not r.has_point(Vector2i(x, z)):
				continue
			var t := field_at(gen, x, z)
			if t < FIELD_BASALT_FROM:
				continue
			var roll := WorldGenerator.hash3(gx, 62, gz, gen.seed)
			var stone := ""
			if t >= FIELD_OBSIDIAN_FROM and roll < 0.05 + FIELD_OBSIDIAN_CHANCE * (t - FIELD_OBSIDIAN_FROM) / (1.0 - FIELD_OBSIDIAN_FROM):
				stone = "obsidian"
			elif roll < FIELD_BASALT_CHANCE + 0.05 * t:
				stone = "basalt"
			if stone == "":
				continue
			var g := gen._ground(x, z, 0.2 + WorldGenerator.hash3(gx, 63, gz, gen.seed) * 0.6, 0.2 + WorldGenerator.hash3(gx, 64, gz, gen.seed) * 0.6)
			if g == Vector3.INF:
				continue
			var hc := WorldGenerator.hash3(gx, 65, gz, gen.seed)
			var cond := "flawed" if hc < 0.15 else ("weathered" if hc < 0.35 else "sound")
			out.append(WorldGenerator._item(Gathering.stack_of("chert_nodule", stone, cond), g))
	return out


## Finds on the floors of chunk column cc's caves (question 663): old bones,
## red ochre seams and chert stones washed out of the limestone, deep enough
## in (data/caves.json "finds"). Last in the column's list, so the ids of
## everything else stay as they were.
static func _cave_finds(gen: WorldGenerator, cc: Vector2i) -> Array:
	var out: Array = []
	var col = gen.world.column(cc)
	if col == null or (col as Array).size() < 7 or (col[6] as Dictionary).is_empty():
		return out
	var fd: Dictionary = Caves.cfg().get("finds", {})
	var bone := float(fd.get("bone_chance", 0.0))
	var ochre := float(fd.get("ochre_chance", 0.0))
	var chert := float(fd.get("chert_chance", 0.0))
	var depth := int(gen._cave_ch[3])
	var carves: Dictionary = col[6]
	var heights: PackedInt32Array = col[0]
	var cis: Array = carves.keys()
	cis.sort()
	for ci in cis:
		var sp: PackedInt32Array = carves[ci]
		var x: int = cc.x * 16 + (int(ci) & 15)
		var z: int = cc.y * 16 + (int(ci) >> 4)
		for s in range(0, sp.size(), 2):
			var y0 := sp[s]
			if sp[s + 1] - y0 < 1 or heights[ci] - sp[s + 1] < depth:
				continue
			if gen.gen_block(x, y0, z) != VoxelDefs.AIR:
				continue   # a stalagmite stands there
			var roll := WorldGenerator.hash3(x, y0 - Basins.LIFT, z, gen.seed + Caves.SALT + 7)
			var pos := Vector3(x + 0.5, float(y0), z + 0.5)
			if roll < bone:
				out.append(WorldGenerator._item(Gathering.stack_of("bone", "bone", "sound"), pos))
			elif roll < bone + ochre:
				if not _is_rock(gen.gen_ground(x, y0 - 1, z)):
					continue   # a clay patch: seams show only in the rock (Kyle, 2026-12-28)
				out.append(Gathering.make_plant("ochre_seam", pos))
			elif roll < bone + ochre + chert:
				var cave_stone := "flint" if WorldGenerator.hash3(x, y0 - Basins.LIFT, z, gen.seed + Caves.SALT + 8) < CAVE_FLINT else "chert"
				out.append(WorldGenerator._item(Gathering.stack_of("chert_nodule", cave_stone, "sound"), pos))
	return out


## The trees standing in chunk column cc, placed once and shared by the
## columns around it (each column looks TREE_MARGIN beyond its edge), until
## no region still to be made can read them (`drop_settled`). Cleared by run().
static func _trees_of_column(gen: WorldGenerator, cc: Vector2i, n: Dictionary) -> Array:
	var trees = gen._tree_cache.get(cc)
	if trees is int or trees is PackedByteArray:
		trees = FarLand.cached(gen, gen._tree_cache, cc)   # stowed with a far region, or packed: as it was
	if trees == null:
		trees = _place_trees(gen, n, Rect2i(cc.x * 16, cc.y * 16, 16, 16))
		gen._tree_cache[cc] = trees
		_note_cached(gen, cc)
	return trees


## How many chunk columns from its own a column's cached trees and clumps are
## read: a column looks at the trees of the columns next to it, plant sites
## reach CLUMP_REACH plus a parent cell beyond the column, and a site looks
## for trees a few blocks round it.
const CACHE_READ_COLS := 2


static func _note_cached(gen: WorldGenerator, cc: Vector2i) -> void:
	var q := WorldGenerator.region_of_column(cc)
	if not gen._cache_cols.has(q):
		gen._cache_cols[q] = {}
	gen._cache_cols[q][cc] = true


## Region r was just made: the cached trees and clumps (`_tree_cache`,
## `_clump_cache`) of the columns in r and the regions round it are looked at
## again, a few a frame (`drop_some`), and those of the columns every region
## able to read them has made are dropped, since nothing reads them again
## (efficiency audit, question 1602: over a walk of 2 km they held ~600 MB).
## The others wait for their neighbour region. Entities come out the same: a
## column still to be placed finds every entry it can read.
static func drop_settled(gen: WorldGenerator, r: Vector2i) -> void:
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var q := r + Vector2i(dx, dz)
			if gen._cache_cols.has(q) and not gen._cache_check.has(q):
				gen._cache_check.append(q)


## Time a frame spends dropping cached trees and clumps (`drop_some`):
## freeing a region's millions of clump entries in one go held a frame
## ~100 ms.
const DROP_BUDGET_US := 1000


## Look through the regions `drop_settled` queued for about `budget_us`
## (all of them when < 0), dropping the settled columns' cache entries.
static func drop_some(gen: WorldGenerator, budget_us := DROP_BUDGET_US) -> void:
	var t0 := Time.get_ticks_usec()
	while not gen._cache_check.is_empty():
		var q: Vector2i = gen._cache_check[0]
		var cols: Dictionary = gen._cache_cols.get(q, {})
		var st: Dictionary = gen._cache_scan
		if st.get("q") != q:
			st.clear()
			st["q"] = q
			st["keys"] = cols.keys()
			st["i"] = 0
		var keys: Array = st["keys"]
		var i: int = st["i"]
		while i < keys.size():
			var cc: Vector2i = keys[i]
			i += 1
			if _settled(gen, cc):
				gen._tree_cache.erase(cc)
				gen._clump_cache.erase(cc)
				cols.erase(cc)
			if budget_us >= 0 and Time.get_ticks_usec() - t0 >= budget_us:
				break
		st["i"] = i
		if i < keys.size():
			return
		if cols.is_empty():
			gen._cache_cols.erase(q)
		gen._cache_check.pop_front()
		st.clear()


## True when every region within CACHE_READ_COLS columns of cc is made (or
## outside the map), so no column still to be placed reads cc's cache.
static func _settled(gen: WorldGenerator, cc: Vector2i) -> bool:
	var d := CACHE_READ_COLS
	for c in [cc + Vector2i(-d, -d), cc + Vector2i(d, -d), cc + Vector2i(-d, d), cc + Vector2i(d, d)]:
		var q := WorldGenerator.region_of_column(c)
		if gen.region_in_map(q) and not gen.is_built(q):
			return false
	return true


## Floodplains (WorldGenerator.FLOOD_W): within CARR_M of water (water_dist
## units) the carr's canopy is at least CARR_CANOPY and CARR_ALDER of its
## trees are alders; further out the flood meadow keeps MEADOW_TREES of the
## trees it would have had.
const CARR_M := 24.0
const CARR_CANOPY := 0.55
const CARR_ALDER := 0.8
const MEADOW_TREES := 0.15


## Trees standing in the block rectangle r (one chance per 5 m cell, the
## tree's cell kept in its position: floor(pos / 5)).
## The northern forests' tree shares (Block's biome list, number 4; first
## draft, the numbers are open: question 4401). North of
## WorldGenerator.MIXED_FROM_DEG the oaks, ashes, maples, elms and yews give way: up to
## MIXED_CONIFER of them at the mixed forest's south edge, MIXED_CONIFER_N
## at the taiga's, become pine, spruce or birch (MIXED_SPLIT: spruce, then
## pine, the rest birch). The taiga's own trees come from Woodlands.TAIGA_MIX.
## Hashes of their own, so every tree south of the north keeps its place,
## species and size.
const MIXED_CONIFER := 0.3
const MIXED_CONIFER_N := 0.75
const MIXED_SPLIT := [0.4, 0.75]
## The broadleaves a kind of wood gives (Woodlands) that the elms by the water,
## the odd yew, the mixed forest's conifers and the wildwood take the place of.
const BROADLEAVES := ["oak", "birch", "ash", "maple"]
## Bilberry's share of its moor density on the taiga's floor.
const TAIGA_BILBERRY := 0.5


## [species, height] of the tree cell (gx, gz) at (x, z) in the north, from
## the species `sp` and `height` it would have had further south.
static func _northern(gen: WorldGenerator, forest: FastNoiseLite, x: int, z: int, gx: int, gz: int, sp: String, height: float) -> Array:
	var mx := WorldGenerator.mixed_north(x, z, forest)
	if mx <= 0.0 or not sp in ["oak", "elm", "yew", "ash", "maple"]:
		return [sp, height]
	var h01 := WorldGenerator.hash3(gx, 14, gz, gen.seed)
	var pick := WorldGenerator.hash3(gx, 24, gz, gen.seed)
	if WorldGenerator.hash3(gx, 25, gz, gen.seed) < mx * lerpf(MIXED_CONIFER, MIXED_CONIFER_N, WorldGenerator.north_frac(z)):
		if pick < MIXED_SPLIT[0]:
			return ["spruce", 11.0 + h01 * 6.0]
		if pick < MIXED_SPLIT[1]:
			return ["pine", 11.0 + h01 * 6.0]
		return ["birch", 9.0 + h01 * 5.0]
	return [sp, height]


## Share of the lowland wood's tree cells the wildwood keeps: its beeches and
## lindens are bigger trees standing further apart, their crowns still closing.
const WILDWOOD_KEEP := 0.55
## Below this share of wildwood (its blending edge) and round its glades the
## fruit trees stand, this share of the trees there (half crab apple, half wild cherry).
const WILDWOOD_EDGE := 0.85
const WILDWOOD_GLADE := 0.4   # the lowland wood's own canopy below this: a glade's rim
const WILDWOOD_FRUIT := 0.3


static func _place_trees(gen: WorldGenerator, n: Dictionary, r: Rect2i) -> Array:
	var out: Array = []
	if gen._geo_main.is_empty():
		gen._geo_main = Geology.noises(gen.seed)
	var geo := gen._geo_main
	var cell := 5
	var forest: FastNoiseLite = n["forest"]
	var species_n: FastNoiseLite = n["species"]
	var plains: FastNoiseLite = n["plains"]
	var hills: FastNoiseLite = n["hills"]
	var tree_oc := gen._outcrops_at(float(r.get_center().x), float(r.get_center().y))
	var fens := gen.fens_near(r.get_center().x, r.get_center().y)
	for gz in range(floori(r.position.y / float(cell)), floori((r.end.y - 1) / float(cell)) + 1):
		for gx in range(floori(r.position.x / float(cell)), floori((r.end.x - 1) / float(cell)) + 1):
			var x := gx * cell + int(WorldGenerator.hash3(gx, 10, gz, gen.seed) * cell)
			var z := gz * cell + int(WorldGenerator.hash3(gx, 11, gz, gen.seed) * cell)
			if not r.has_point(Vector2i(x, z)):
				continue
			if not gen._inside(x, z, 2):
				continue
			if not gen.world.columns.has(Vector2i(x >> 4, z >> 4)):
				continue
			var y := gen._surface(x, z)
			var tree_ground := gen.gen_ground(x, y, z)
			if (tree_ground != VoxelDefs.GRASS and tree_ground != gen._forest_floor) or gen.gen_block(x, y + 1, z) != VoxelDefs.AIR:
				continue
			if gen._wdist(x, z) < 7.0 or WorldGenerator.outcrop_r(x, z, n["outcrop"], tree_oc) < 1.05:
				continue
			# Open plains keep only a few lone trees.
			var ww := 0.0
			if z >= WorldGenerator.TILT_SOUTH:
				ww = WorldGenerator.wildwood(x, z, forest)
			# Fewer and smaller trees up toward the mountains' tree line, none
			# above it (Block, question 3222).
			var share := Mountains.tree_share(y, Mountains.wobble(n["detail"], x, z))
			# A floodplain (WorldGenerator.FLOOD_W): alder carr along its
			# waters, open flood meadow further out with the odd lone tree.
			# It keeps its own trees where it runs through the wildwood.
			var flood_wd := -1.0
			if WorldGenerator.on_floodplain(gen.world, x, z):
				flood_wd = gen._wdist(x, z)
				ww = 0.0
			var p := WorldGenerator.wild_canopy(x, z, forest, plains, ww)
			if flood_wd >= 0.0:
				p = maxf(p, CARR_CANOPY) if flood_wd < CARR_M else p * MEADOW_TREES
			p *= share
			var roll := WorldGenerator.hash3(gx, 12, gz, gen.seed)
			if roll >= p:   # no chance, no tree, even on a roll of 0 (Block, question 3452)
				continue
			# A fen is open ground: the odd small birch on it, none on the
			# bog's moss or the bare peat (neither is grass).
			var fen := Fens.share_in(fens, x, z) if not fens.is_empty() else 0.0
			if fen > 0.0 and WorldGenerator.hash3(gx, 19, gz, gen.seed) < fen * Fens.TREES_LOST:
				continue
			var hs := WorldGenerator.hash3(gx, 13, gz, gen.seed)
			var sp: String
			var height: float
			# Pine and spruce on higher ground and the hills, oak and birch below.
			if species_n.get_noise_2d(x, z) + (y - 32 - Basins.LIFT) * 0.03 > 0.05:
				sp = "pine" if hs < 0.5 else "spruce"
				height = 11.0 + WorldGenerator.hash3(gx, 14, gz, gen.seed) * 6.0
			else:
				sp = "oak" if hs < 0.55 else "birch"
				height = 9.0 + WorldGenerator.hash3(gx, 14, gz, gen.seed) * 5.0
			# Outside the first map the ground picks the kind of wood instead:
			# oak, birch, pine, spruce, ash, yew or larch (Woodlands; Kyle, 2026-12-28).
			var in_taiga := false
			var woods := Woodlands.share(x, z)
			var kinds := woods > 0.0 and WorldGenerator.hash3(gx, 26, gz, gen.seed) < woods
			if kinds:
				var tg := WorldGenerator.taiga(x, z, forest) if z < 0 else 0.0
				in_taiga = WorldGenerator.hash3(gx, 23, gz, gen.seed) < tg
				var kw := Woodlands.weights(x, z, y, gen.seed, n, geo, tg)
				sp = Woodlands.species(kw, WorldGenerator.hash3(gx, 27, gz, gen.seed), WorldGenerator.hash3(gx, 28, gz, gen.seed), in_taiga)
				height = Woodlands.height(sp, WorldGenerator.hash3(gx, 14, gz, gen.seed))
			# Bow woods (M4.1): elms along the lowland waters, the odd yew
			# under the forest canopy. A separate hash, so every other tree
			# keeps its place and size.
			var hb := WorldGenerator.hash3(gx, 18, gz, gen.seed)
			if in_taiga:
				pass   # (neither grows so far north)
			elif sp in BROADLEAVES:
				if hb < 0.3 and gen._wdist(x, z) < 40.0:
					sp = "elm"
					height = 12.0 + WorldGenerator.hash3(gx, 14, gz, gen.seed) * 5.0
				elif hb > 0.93:
					sp = "yew"
					height = 6.0 + WorldGenerator.hash3(gx, 14, gz, gen.seed) * 4.0
			elif hb > 0.95:
				sp = "yew"
				height = 6.0 + WorldGenerator.hash3(gx, 14, gz, gen.seed) * 4.0
			# The northern forests (Block's biome list, number 4): the mixed
			# forest's conifers and birches (_northern); the taiga's trees are
			# picked above.
			if kinds and sp in BROADLEAVES and flood_wd < 0.0 and not in_taiga and gen._wdist(x, z) < Woodlands.ALDER_M \
					and WorldGenerator.hash3(gx, 29, gz, gen.seed) < Woodlands.ALDER_SHARE:
				sp = "alder"   # alders line the water
				height = 11.0 + WorldGenerator.hash3(gx, 14, gz, gen.seed) * 6.0
			if z < 0 and not in_taiga:
				var north := _northern(gen, forest, x, z, gx, gz, sp, height)
				sp = north[0]
				height = north[1]
			# The southern wildwood (Block's biome list, number 5): beech and
			# linden take the lowland wood's place, taller and wider apart
			# (WILDWOOD_KEEP of the cells), with the odd oak among them. Elms
			# by the water and yews stay.
			# Pines and spruces off the hills give way too; the hills keep their
			# own woods (question 3306).
			var big := false
			var small := false
			if (sp in BROADLEAVES or sp == "pine" or sp == "spruce") and ww > 0.0 and WorldGenerator.hill_mask(x, z, hills) <= 0.5:
				var open_c := WorldGenerator.canopy(x, z, forest, plains)
				var h01 := WorldGenerator.hash3(gx, 14, gz, gen.seed)
				# Where the wildwood thins out (its blending edge, and the
				# rims of its glades) the fruit trees stand, in the light
				# (asked for by Kyle, 2026-12-23; the shares are open,
				# question 3440).
				if ww > 0.02 and (ww < WILDWOOD_EDGE or open_c < WILDWOOD_GLADE) and WorldGenerator.hash3(gx, 21, gz, gen.seed) < WILDWOOD_FRUIT:
					if roll > open_c * share:
						continue
					sp = "crab_apple" if WorldGenerator.hash3(gx, 22, gz, gen.seed) < 0.5 else "wild_cherry"
					height = 5.0 + h01 * 3.0 if sp == "crab_apple" else 10.0 + h01 * 5.0
					small = true
				elif ww > 0.0 and WorldGenerator.hash3(gx, 19, gz, gen.seed) < ww:
					if roll > p * WILDWOOD_KEEP:
						continue
					var hw := WorldGenerator.hash3(gx, 20, gz, gen.seed)
					var beech := Woodlands.beech_share(x, z, gen.seed, n, geo)
					if hw < beech:
						sp = "beech"
						height = 15.0 + h01 * 6.0
						big = true
					elif hw < Woodlands.WILD_TWO:
						sp = "linden"
						height = 14.0 + h01 * 5.0
						big = true
					elif hw < 0.8:
						sp = "hornbeam"   # the understorey tree, in the big trees' shade
						height = 9.0 + h01 * 5.0
					elif hw < 0.88:
						sp = "ash"
						height = 16.0 + h01 * 6.0
						big = true
					elif hw < 0.94:
						sp = "maple"
						height = 12.0 + h01 * 5.0
					else:
						sp = "oak"
				elif ww > 0.0 and roll > open_c * share:
					continue   # only the wildwood's own trees close its canopy
			elif ww > 0.0 and roll > WorldGenerator.canopy(x, z, forest, plains) * share:
				continue   # (hill conifers, elms and yews keep their own spacing)
			# Black alder in the carr (and now and then out on the meadow).
			if flood_wd >= 0.0 and (flood_wd < CARR_M or hb < 0.4) and WorldGenerator.hash3(gx, 21, gz, gen.seed) < CARR_ALDER:
				sp = "alder"
				height = 13.0 + WorldGenerator.hash3(gx, 14, gz, gen.seed) * 6.0
			# Thicker trunks for real (suggested by Kyle, decided by Block, Q91):
			# 0.2-0.45 m radius, so big trees take more chops and give more timber.
			var radius := 0.2 + WorldGenerator.hash3(gx, 15, gz, gen.seed) * 0.25
			if big:
				radius = 0.3 + WorldGenerator.hash3(gx, 15, gz, gen.seed) * 0.15   # old trees, still within question 91's 0.45 m
			elif small:
				radius = 0.2 + WorldGenerator.hash3(gx, 15, gz, gen.seed) * 0.08   # fruit trees stay slight
			if fen > 0.5:
				sp = "birch"
				height = 5.0 + WorldGenerator.hash3(gx, 14, gz, gen.seed) * 3.0
				radius = 0.2
			if share < 1.0:
				height *= lerpf(0.45, 1.0, share)   # stunted near the tree line
				radius *= lerpf(0.7, 1.0, share)
			var lean_dir := WorldGenerator.hash3(gx, 16, gz, gen.seed) * TAU
			var lean := WorldGenerator.hash3(gx, 17, gz, gen.seed) * 8.0
			out.append(TreeLogic.make_tree(sp, Vector3(x + 0.5, gen._top_of(x, y, z), z + 0.5), height, radius, lean_dir, lean))
	return out


## M4 fire (decided by Kyle): dead fallen logs lie in the woods, so dry
## wood (for a fire drill's hearth board and good fuel) exists on day 1.
## Fresh-felled wood is green and takes 2 game days to season. Placed after
## the scatter so the rest of the world stays as it was for the same seed.
static func _place_deadfall(gen: WorldGenerator, trees: Array, r: Rect2i) -> Array:
	var out: Array = []
	for t in trees:
		var tp: Vector3 = t["pos"]
		var gx := floori(tp.x / 5.0)
		var gz := floori(tp.z / 5.0)
		if WorldGenerator.hash3(gx, 70, gz, gen.seed) > 0.14:
			continue
		var ang := WorldGenerator.hash3(gx, 71, gz, gen.seed) * TAU
		var start := tp + Vector3(cos(ang), 0.0, sin(ang)) * (2.0 + WorldGenerator.hash3(gx, 72, gz, gen.seed) * 2.0)
		if not r.has_point(Vector2i(floori(start.x), floori(start.z))):
			continue
		var dir_ang := WorldGenerator.hash3(gx, 73, gz, gen.seed) * TAU
		var dir := Vector3(cos(dir_ang), 0.0, sin(dir_ang))
		var length := snappedf(2.5 + WorldGenerator.hash3(gx, 74, gz, gen.seed) * 2.5, 0.25)
		var g0 := gen._ground(int(floor(start.x)), int(floor(start.z)), fposmod(start.x, 1.0), fposmod(start.z, 1.0))
		var end := start + dir * length
		var g1 := gen._ground(int(floor(end.x)), int(floor(end.z)), fposmod(end.x, 1.0), fposmod(end.z, 1.0))
		if g0 == Vector3.INF or g1 == Vector3.INF or absf(g0.y - g1.y) > 0.6:
			continue
		var radius := 0.1 + WorldGenerator.hash3(gx, 75, gz, gen.seed) * 0.08
		var species: String = t["species"]
		var cond := "punky" if WorldGenerator.hash3(gx, 76, gz, gen.seed) < 0.25 else "deadwood"
		out.append({"type": "log", "species": species, "condition": cond, "pos": Vector3(g0.x, maxf(g0.y, g1.y) + radius, g0.z),
			"dir": dir, "length": length, "radius": radius, "bark": 0})
	return out


## Milestone 2 gathering: fallen sticks under trees, cobbles (knapping stones
## of granite, limestone, quartzite or basalt) along the stream, chert nodules on the limestone hill, nettle patches in
## the damp valley. Deterministic from the seed.
## Cobbles along the banks of the drainage basins' rivers and streams (a
## sample every 5 m along each channel, either side) and on their fords'
## gravel bars, in chunk column rect r of region reg.
static func _basin_cobbles(gen: WorldGenerator, r: Rect2i, reg: Vector2i) -> Array:
	var out: Array = []
	if WorldGenerator.in_first_map(reg):
		return out
	var rf := Rect2(r).grow(8.0)
	for ch in gen._chans_of(reg):
		if not (ch["rect"] as Rect2).intersects(rf):
			continue
		var pts: PackedVector2Array = ch["pts"]
		var hw: float = ch["hw"]
		var salt := int(ch["key"]) * 1000
		var along := 0.0
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			var seg := a.distance_to(b)
			if seg <= 0.0:
				continue
			var d := (b - a) / seg
			var nrm := Vector2(-d.y, d.x)
			var t := fposmod(-along, 5.0)
			while t < seg:
				var c := a + d * t
				var key := int(along + t)
				t += 5.0
				if not rf.has_point(c):
					continue
				for side in [-1, 1]:
					var hz := WorldGenerator.hash3(key + salt, 40 + side, 1, gen.seed)
					if hz > 0.7:
						continue
					var q: Vector2 = c + nrm * float(side) * (hw + 0.5 + WorldGenerator.hash3(key + salt, 42, side, gen.seed) * 2.5)
					var x := floori(q.x)
					var z := floori(q.y)
					if not r.has_point(Vector2i(x, z)):
						continue
					var g := gen._ground(x, z, 0.3 + hz * 0.4, 0.5)
					if g == Vector3.INF:
						continue
					if WorldGenerator.hash3(key + salt, 49, side, gen.seed) < WorldGenerator.BANK_CHERT:
						var hc := WorldGenerator.hash3(key + salt, 54, side, gen.seed)
						out.append(WorldGenerator._item(Gathering.stack_of("chert_nodule", bank_stone(gen, key + salt, 55, side, x, z), "flawed" if hc < 0.25 else ("weathered" if hc < 0.6 else "sound")), g))
						continue
					if CoalFuel.bank_lump(gen, x, z, key + salt, 57, side):
						out.append(WorldGenerator._item(Quality.make_stack("coal", 1), g))   # washed out of a coal seam (question 100602)
						continue
					var mat := "limestone" if WorldGenerator.hash3(key + salt, 43, side, gen.seed) < 0.3 else "granite"
					var cond := "weathered" if WorldGenerator.hash3(key + salt, 44, side, gen.seed) < 0.3 else "sound"
					out.append(WorldGenerator._item(Gathering.stack_of("chert_nodule", cobble_stone(gen, mat, key + salt, 56, side, x, z), cond), g))
			along += seg
	for f in gen._bfords_of(reg):
		var fp: Vector2 = f["pos"]
		if not rf.grow(8.0).has_point(fp):
			continue
		var fd: Vector2 = f["dir"]
		var nrm := Vector2(-fd.y, fd.x)
		var fi: int = f["key"]
		var hw: float = f["hw"]
		for j in 8:
			var side := -1.0 if j % 2 == 0 else 1.0
			var q := fp + fd * (WorldGenerator.hash3(fi, 45, j, gen.seed) * 9.0 - 4.5) + nrm * side * (hw + 0.3 + WorldGenerator.hash3(fi, 46, j, gen.seed) * (WorldGenerator.BAR_WIDTH - 0.6))
			var x := floori(q.x)
			var z := floori(q.y)
			if not r.has_point(Vector2i(x, z)) or gen._wdist(x, z) > WorldGenerator.BAR_WIDTH + WorldGenerator.STREAM_HALF_WIDTH:
				continue
			var g := gen._ground(x, z, 0.2 + WorldGenerator.hash3(fi, 47, j, gen.seed) * 0.6, 0.5)
			if g == Vector3.INF:
				continue
			if WorldGenerator.hash3(fi, 49, j, gen.seed) < WorldGenerator.BANK_CHERT:
				out.append(WorldGenerator._item(Gathering.stack_of("chert_nodule", bank_stone(gen, fi, 55, j, x, z), "weathered"), g))
				continue
			out.append(WorldGenerator._item(Gathering.stack_of("chert_nodule", cobble_stone(gen, "limestone" if WorldGenerator.hash3(fi, 48, j, gen.seed) < 0.3 else "granite", fi, 56, j, x, z), "sound"), g))
	return out


static func _place_scatter(gen: WorldGenerator, n: Dictionary, trees: Array, r: Rect2i) -> Array:
	var out: Array = []
	for t in trees:
		var tp: Vector3 = t["pos"]
		var gx := floori(tp.x / 5.0)
		var gz := floori(tp.z / 5.0)
		var h := WorldGenerator.hash3(gx, 30, gz, gen.seed)
		if h > 0.55:
			continue
		var ang := WorldGenerator.hash3(gx, 31, gz, gen.seed) * TAU
		var dist := 1.2 + WorldGenerator.hash3(gx, 32, gz, gen.seed) * 2.0
		var px := tp.x + cos(ang) * dist
		var pz := tp.z + sin(ang) * dist
		if not r.has_point(Vector2i(floori(px), floori(pz))):
			continue
		var g := gen._ground(int(floor(px)), int(floor(pz)), fposmod(px, 1.0), fposmod(pz, 1.0))
		if g == Vector3.INF:
			continue
		var cond := "punky" if WorldGenerator.hash3(gx, 33, gz, gen.seed) < 0.2 else "deadwood"
		out.append(WorldGenerator._item(Gathering.stack_of("stick", t["species"], cond, 1 + int(h < 0.2)), g))
	var river: FastNoiseLite = n["river"]
	var stream: FastNoiseLite = n["stream"]
	# Cobbles (knapping stones, the hard ones struck into hammerstones) along both banks of the river and every stream.
	var banks: Array = []   # [x, z, half width, salt]
	var rx := WorldGenerator.region_of(r.position.x)
	var reg := Vector2i(rx, floori(float(r.position.y) / WorldGenerator.REGION))
	# Only the sample points inside r (every 5 blocks from 4 along the river,
	# from x0 + 2 along a stream), stepped to directly.
	if WorldGenerator.in_first_map(reg):
		for z in range(WorldGenerator._first_step(gen.world.min_blocks.z + 4, 5, r.position.y), mini(gen.world.size_blocks.z - 4, r.end.y), 5):
			banks.append([WorldGenerator.river_center(z, gen.seed, river, rx), float(z), WorldGenerator.RIVER_HALF_WIDTH, rx * 100000, true])
	for s in gen._streams_col(r):
		var x0 := int(s["x0"]) + 2
		for x in range(WorldGenerator._first_step(x0, 5, r.position.x), mini(int(s["x1"]) - 1, r.end.x), 5):
			banks.append([float(x), WorldGenerator.stream_z(x, s["z0"], s["phase"], stream), WorldGenerator.STREAM_HALF_WIDTH, 1000 * WorldGenerator.stream_key(s), false])
	for b in banks:
		var bx: float = b[0]
		var bz: float = b[1]
		var hw: float = b[2]
		var salt: int = b[3]
		var along_z: bool = b[4]
		var key := int(bz) if along_z else int(bx)
		for side in [-1, 1]:
			var hz := WorldGenerator.hash3(key + salt, 40 + side, 0, gen.seed)
			if hz > 0.7:
				continue
			var off: float = side * (hw + 0.5 + WorldGenerator.hash3(key + salt, 42, side, gen.seed) * 2.5)
			var x := int(round(bx + off)) if along_z else int(round(bx))
			var z := int(round(bz)) if along_z else int(round(bz + off))
			if not r.has_point(Vector2i(x, z)):
				continue
			var g := gen._ground(x, z, 0.3 + hz * 0.4, 0.5)
			if g == Vector3.INF:
				continue
			if CoalFuel.bank_lump(gen, x, z, key + salt, 57, side):
				out.append(WorldGenerator._item(Quality.make_stack("coal", 1), g))   # washed out of a coal seam (question 100602)
				continue
			var mat := "limestone" if WorldGenerator.hash3(key + salt, 43, side, gen.seed) < 0.3 else "granite"
			var cond := "weathered" if WorldGenerator.hash3(key + salt, 44, side, gen.seed) < 0.3 else "sound"
			if WorldGenerator.hash3(key + salt, 49, side, gen.seed) < WorldGenerator.BANK_CHERT:
				# Chert washed out of the limestone hills: river-worn, so
				# more often weathered or flawed than hill nodules.
				var hc := WorldGenerator.hash3(key + salt, 54, side, gen.seed)
				out.append(WorldGenerator._item(Gathering.stack_of("chert_nodule", bank_stone(gen, key + salt, 55, side, x, z), "flawed" if hc < 0.25 else ("weathered" if hc < 0.6 else "sound")), g))
				continue
			out.append(WorldGenerator._item(Gathering.stack_of("chert_nodule", cobble_stone(gen, mat, key + salt, 56, side, x, z), cond), g))
	# Cobbles pile up on the gravel bars at the fords.
	for fz in gen._fords_col(r):
		if fz + 5 < r.position.y or fz - 5 >= r.end.y:
			continue
		var fi := WorldGenerator.ford_key(fz, rx)
		for j in 8:
			var side := -1 if j % 2 == 0 else 1
			var z := fz - 4 + int(WorldGenerator.hash3(fi, 45, j, gen.seed) * 9.0)
			var x := int(floor(WorldGenerator.river_center(z, gen.seed, river, rx) + side * (WorldGenerator.RIVER_HALF_WIDTH + 0.3 + WorldGenerator.hash3(fi, 46, j, gen.seed) * (WorldGenerator.BAR_WIDTH - 0.6))))
			if not r.has_point(Vector2i(x, z)):
				continue
			# Only on the bar itself (the river bends, so a column can fall just past it).
			if gen._wdist(x, z) > WorldGenerator.BAR_WIDTH + WorldGenerator.STREAM_HALF_WIDTH:
				continue
			var g := gen._ground(x, z, 0.2 + WorldGenerator.hash3(fi, 47, j, gen.seed) * 0.6, 0.5)
			if g == Vector3.INF:
				continue
			if CoalFuel.bank_lump(gen, x, z, fi, 58, j):
				out.append(WorldGenerator._item(Quality.make_stack("coal", 1), g))   # washed out of a coal seam (question 100602)
				continue
			var mat := "limestone" if WorldGenerator.hash3(fi, 48, j, gen.seed) < 0.3 else "granite"
			if WorldGenerator.hash3(fi, 49, j, gen.seed) < WorldGenerator.BANK_CHERT:
				out.append(WorldGenerator._item(Gathering.stack_of("chert_nodule", bank_stone(gen, fi, 55, j, x, z), "weathered"), g))
				continue
			out.append(WorldGenerator._item(Gathering.stack_of("chert_nodule", cobble_stone(gen, mat, fi, 56, j, x, z), "sound"), g))
	out.append_array(_basin_cobbles(gen, r, reg))
	var outcrop: FastNoiseLite = n["outcrop"]
	gen._outcrop_noise = outcrop
	gen._forest_noise = n["forest"]
	var cell := 5
	var near_oc := PackedVector2Array()
	var centre := Vector2(r.get_center())
	gen._hab_oc = gen._outcrops_at(r.get_center().x, r.get_center().y)
	for oc in gen._hab_oc:
		if centre.distance_to(oc) < WorldGenerator.OUTCROP_RADIUS * 1.6 + 24.0:
			near_oc.append(oc)
	if not near_oc.is_empty():
		for gz in range(floori(r.position.y / float(cell)), floori((r.end.y - 1) / float(cell)) + 1):
			for gx in range(floori(r.position.x / float(cell)), floori((r.end.x - 1) / float(cell)) + 1):
				var x := gx * cell + int(WorldGenerator.hash3(gx, 50, gz, gen.seed) * cell)
				var z := gz * cell + int(WorldGenerator.hash3(gx, 51, gz, gen.seed) * cell)
				if not r.has_point(Vector2i(x, z)):
					continue
				if WorldGenerator.outcrop_r(x, z, outcrop, near_oc) > 0.95 or WorldGenerator.hash3(gx, 52, gz, gen.seed) > 0.45:
					continue
				var g := gen._ground(x, z)
				if g == Vector3.INF:
					continue
				var hc := WorldGenerator.hash3(gx, 53, gz, gen.seed)
				var cond := "flawed" if hc < 0.15 else ("weathered" if hc < 0.4 else "sound")
				var oc_stone := "flint" if WorldGenerator.hash3(gx, 56, gz, gen.seed) < OUTCROP_FLINT else "chert"
				out.append(WorldGenerator._item(Gathering.stack_of("chert_nodule", oc_stone, cond), g))
	# The blocks something lies on already by an outcrop: no ochre seam or
	# pyrite nodule comes up on a chert stone.
	var lain := {}
	if not near_oc.is_empty():
		for e in out:
			if e["type"] == "item":
				lain[Vector2i(floori(e["pos"].x), floori(e["pos"].z))] = true
	cell = 7
	# Plants grow in patches and clumps (PlantPlacement); one stand per block.
	var taken := {}
	# The fallen logs that can lie in r (from trees up to TREE_MARGIN away),
	# so no stand comes up inside a log or a trunk (_free_site).
	var logs := _place_deadfall(gen, trees, r.grow(WorldGenerator.TREE_MARGIN))
	# The ponds around, listed once for every pond and marsh species.
	var near_ponds := gen._ponds_near(reg)
	var table := _plant_table(gen)
	# Parents whose clumps can reach r (CLUMP_REACH), every species' at once:
	# the stands of each parent cell are worked out once for all the species
	# (`_cell_clumps`: a parent near a column edge serves up to 4 columns)
	# and only the species with a clump there are listed, so a column no
	# longer asks about every species in every cell (51 species in 16 to 25
	# cells, most of them with nothing; the 2026-12-24 loading pass: two
	# thirds of the time a region's entities took to place).
	# `by_sp` keeps each species' clumps in the cells' order.
	var by_sp := {}   # index in `table` -> [stands of one parent, ...]
	var pr := r.grow(WorldGenerator.CLUMP_REACH)
	for gz in range(maxi(floori(gen.world.min_blocks.z / float(cell)), floori(pr.position.y / float(cell))), floori((pr.end.y - 1) / float(cell)) + 1):
		for gx in range(maxi(floori(gen.world.min_blocks.x / float(cell)), floori(pr.position.x / float(cell))), floori((pr.end.x - 1) / float(cell)) + 1):
			var pc := Vector2i((gx * cell) >> 4, (gz * cell) >> 4)   # the parent cell's column (drop_settled)
			var per = gen._clump_cache.get(pc)
			if per is int or per is PackedByteArray:
				per = FarLand.cached(gen, gen._clump_cache, pc)   # stowed with a far region, or packed: as it was
			if per == null:
				per = {}
				gen._clump_cache[pc] = per
				_note_cached(gen, pc)
			var key := Vector2i(gx, gz)
			var found = (per as Dictionary).get(key)
			if found == null:
				found = _cell_clumps(gen, table, gx, gz, cell, trees)
				(per as Dictionary)[key] = found
			for f in found:
				var si: int = f[0]
				if not by_sp.has(si):
					by_sp[si] = []
				(by_sp[si] as Array).append(f[1])
	# Each species in turn (its order decides who gets a block two would
	# take): its pond shallows, marsh ring or sea band, then its clumps.
	# Stands are kept only inside r, after every earlier claim on the block.
	var sea_basins = null
	var sea_all := PackedVector4Array()   # the same with its banks, reefs and lagoons
	var out_ms := PackedFloat32Array()   # _place_sea's distances out to sea, shared by its species
	var boulders_done := false
	for si in table.size():
		var row: Array = table[si]
		var sp: String = row[0]
		var pd: Dictionary = row[1]
		var where: String = row[2]
		var dens: float = row[3]
		var salt: int = row[4]
		if pd.has("delta"):
			out.append_array(_place_delta(gen, sp, pd, float(pd["delta"]), salt + 41, taken, r, row[6]))
		if where == "stream_edge":
			out.append_array(_place_pond_shallows(gen, sp, dens, salt, taken, r, near_ponds))
		if where == "marsh":
			out.append_array(_place_marsh(gen, sp, dens, salt, taken, r, near_ponds, logs))
			continue
		if where.begins_with("sea_"):
			if sea_basins == null:
				sea_all = Basins.seas_for(Rect2(r), gen.seed)
				sea_basins = Basins.without_banks(sea_all)   # once for every sea species
				if not (sea_basins as PackedVector4Array).is_empty():
					@warning_ignore("integer_division")
					out_ms.resize((r.size.x / 2 + 1) * (r.size.y / 2 + 1))
					out_ms.fill(INF)
			if where == "sea_boulders":
				if not boulders_done:
					boulders_done = true
					out.append_array(_place_boulder_growth(gen, table, taken, r, sea_basins))   # all of them at once
				continue
			out.append_array(_place_sea(gen, sp, pd, dens, salt, taken, r, sea_basins, out_ms, row[6]))
			if sp == "gull_nest":
				out.append_array(_place_ledge_nests(gen, taken, r, sea_basins))   # the bird cliffs
			if pd.has("pools"):
				out.append_array(_place_pools(gen, sp, float(pd["pools"]), salt + 31, taken, r))   # tide pools too (question 4957)
			if pd.has("lagoon"):
				out.append_array(_place_lagoon(gen, sp, float(pd["lagoon"]), salt + 37, taken, r, sea_all))   # and lagoons (Kyle, 2026-12-28)
			continue
		for stands in by_sp.get(si, []):
			for e in stands:
				var ep: Vector3 = e["pos"]
				var b := Vector2i(floori(ep.x), floori(ep.z))
				if where == "outcrop" and lain.has(b):
					continue
				if r.has_point(b) and not taken.has(b) and _free_site(gen, ep, logs):
					taken[b] = true
					out.append(e)
		if sp == "ramps":
			out.append_array(_place_wildwood_ramps(gen, taken, r, logs))
	return out


## The plant species the generator places, in the order they claim ground
## (by name), each as [species, its data, where, density, salt, the most its
## parent roll can be and still pass, the most its parent weight can be]. Worked out once per generator
## (`gen._plant_rows`). Stump shoots are left out: they come up only on a
## felled stump (StumpShoots), are never generated and take no salt.
## A species added later names its own place_salt, so the species before it
## keep their salts (and their stands where they were).
static func _plant_table(gen: WorldGenerator) -> Array:
	if not gen._plant_rows.is_empty():
		return gen._plant_rows
	gen._clump_rows = PackedInt32Array()
	gen._clump_add = PackedInt64Array()
	gen._clump_most = PackedFloat64Array()
	var species: Array = GameData.plants_cfg("species").keys()
	species.sort()
	var spi := 0
	var rows: Array = []
	for sp in species:
		var pd := GameData.plant(sp)
		if str(pd["where"]) == "stump" or str(pd["where"]) == "farmed":
			continue
		if not pd.has("place_salt"):
			spi += 1
		var dens := float(pd["density"])
		# A parent's roll passes at most at density times the weight inside
		# a colony (PlantPlacement.parent_weight), in its full habitat.
		var cover := float(pd.get("patch_cover", 1.0))
		var most := 1.0 / PlantPlacement.mean_clump(pd)
		if cover < 1.0:
			most = 1.0 / ((cover + (1.0 - cover) * PlantPlacement.OFF_PATCH) * PlantPlacement.mean_clump(pd))
		var where := str(pd["where"])
		var salt := int(pd.get("place_salt", 100 * spi))
		if where != "marsh" and not where.begins_with("sea_"):   # the species that grow in clumps (_cell_clumps)
			gen._clump_rows.append(rows.size())
			gen._clump_add.append((62 + salt) * 668265263)
			gen._clump_most.append(dens * most)
		rows.append([str(sp), pd, where, dens, salt, dens * most, most])
	gen._plant_rows = rows
	return rows


## The clumps whose parent stand is in 7 m cell (gx, gz), for every species
## that grows in clumps: [[index in `table`, its stands], ...], only the
## species with a stand. Most species have none in a cell: a parent's roll
## is looked at first, against the most it could ever need (`table`'s last
## entry: the same roll `_clump_stands` makes, so the outcome is the same),
## and only one that could pass has its habitat and colony worked out.
static func _cell_clumps(gen: WorldGenerator, table: Array, gx: int, gz: int, cell: int, trees: Array) -> Array:
	var found: Array = []
	var s := gen.seed
	# WorldGenerator.hash3(gx, 62 + salt, gz, seed), with the part that is
	# the same for every species worked out once and each species' own part
	# read from a list (`_plant_table` made both lists).
	var base := gx * 374761393 + gz * 1442695041 + s * 144665
	var which: PackedInt32Array = gen._clump_rows
	var add: PackedInt64Array = gen._clump_add
	var most: PackedFloat64Array = gen._clump_most
	for k in which.size():
		var h: int = (base + add[k]) & 0xFFFFFFFF
		h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
		h = h ^ (h >> 16)
		var roll := float(h & 0xFFFF) / 65536.0
		if roll > most[k]:
			continue
		var si := which[k]
		var row: Array = table[si]
		var salt: int = row[4]
		var x := gx * cell + int(WorldGenerator.hash3(gx, 60 + salt, gz, s) * cell)
		var z := gz * cell + int(WorldGenerator.hash3(gx, 61 + salt, gz, s) * cell)
		if not gen._inside(x, z, 0):
			continue
		var stands := _clump_stands(gen, row[0], row[1], row[2], row[3], x, z, gx, gz, salt, trees, roll, row[6])
		if not stands.is_empty():
			found.append([si, stands])
	return found


## Whether a plant stand can come up at g: not on a tree's block (trees
## stand at block centres, like plants) and not under a fallen log of `logs`
## (asked for by Kyle, 2026-12-20: plants came up inside each other).
static func _free_site(gen: WorldGenerator, g: Vector3, logs: Array) -> bool:
	if _trees_around(gen, g, 0.5, false) > 0:
		return false
	return not log_over(logs, g)


## Whether one of the fallen logs `logs` lies over ground point p (within its
## radius and LOG_CLEAR of its line, seen from above).
const LOG_CLEAR := 0.3
static func log_over(logs: Array, p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	for lg in logs:
		var a: Vector3 = lg["pos"]
		var d: Vector3 = lg["dir"]
		var b := a + d * float(lg["length"])
		var c := Geometry2D.get_closest_point_to_segment(q, Vector2(a.x, a.z), Vector2(b.x, b.z))
		if c.distance_to(q) < float(lg["radius"]) + LOG_CLEAR:
			return true
	return false


## Every stand the clump of parent cell (gx, gz) can have, before claims:
## [] when the parent cell has no clump. Stand positions are block centres.
## `roll` is the parent's roll when the caller has made it already, and
## `most` the most PlantPlacement.parent_weight can be for the species (its
## weight inside a colony): a roll that fails even at that is turned down
## before the colony field is worked out (16 hashes), which is most of them
## outside the species' habitat.
static func _clump_stands(gen: WorldGenerator, sp: String, pd: Dictionary, where: String, dens: float, x: int, z: int, gx: int, gz: int, salt: int, trees: Array, roll := -1.0, most := INF) -> Array:
	var p := _habitat(gen, where, x, z) * dens
	# A plant of the south ("not_taiga") thins out into the taiga and is
	# gone in it (wild grains, blackberry, elder, ramsons; question 4403).
	if p > 0.0 and z < 0 and bool(pd.get("not_taiga", false)):
		p *= 1.0 - WorldGenerator.taiga(x, z, gen._forest_noise)
	if p <= 0.0:
		return []
	if roll < 0.0:
		roll = WorldGenerator.hash3(gx, 62 + salt, gz, gen.seed)
	if roll > p * most or roll > p * PlantPlacement.parent_weight(pd, x, z, salt, gen.seed):
		return []
	var g := _plant_site(gen, where, x, z, trees)
	if g == Vector3.INF:
		return []
	return _plant_clump(gen, sp, pd, where, x, z, g, salt, trees, {})


## How suitable column (x, z) is for a plant of this `where`: 1 in its
## habitat, a trickle (0.08) outside it for valley and meadow plants, else 0.
static func _habitat(gen: WorldGenerator, where: String, x: int, z: int) -> float:
	var dist := gen._wdist(x, z)
	match where:
		"valley":
			return 1.0 if dist > 5.0 and dist < 14.0 else 0.08
		"meadow":
			return 1.0 if dist >= 14.0 else 0.08
		"bank":
			return 1.0 if dist >= WorldGenerator.STREAM_HALF_WIDTH and dist < 6.0 else 0.0
		"stream_edge":
			return 1.0 if dist >= 1.3 and dist < WorldGenerator.STREAM_HALF_WIDTH - 0.2 else 0.0
		"forest", "under_oak", "under_birch", "under_beech", "under_crab_apple", "under_wild_cherry":
			return 1.0
		"outcrop":
			# The bare middle of a limestone outcrop, where the ground has no
			# soil (_plant_site checks for the rock itself).
			return 1.0 if WorldGenerator.outcrop_r(x, z, gen._outcrop_noise, gen._hab_oc) < WorldGenerator.OUTCROP_BARE else 0.0
		"floodplain":
			# The flood meadows (WorldGenerator.FLOOD_W), off the water's edge.
			return 1.0 if dist >= 4.0 and WorldGenerator.on_floodplain(gen.world, x, z) else 0.0
		"moor", "moor_wet":
			# The granite moor (Block's biome plan): its heath, and the peat
			# of its wet hollows (_plant_site checks the ground itself).
			return 0.0 if Geology.dome_of(floori(x / float(Geology.REGION)), floori(z / float(Geology.REGION)), gen.seed).is_empty() else 1.0
		"fen", "bog", "bog_pool":
			# Fens and raised bogs (Fens): the fen's wet grass, the bog's
			# moss (_plant_site checks the ground), the fen lake's edge.
			var fens := gen.fens_near(x, z)
			if fens.is_empty():
				return 0.0
			if where == "bog_pool":
				return 1.0 if Fens.shore_in(fens, x, z) < Fens.POOL_EDGE else 0.0
			return 1.0 if Fens.share_in(fens, x, z) > 0.5 else 0.0
		"taiga":
			# The taiga's floor (Block's biome list, number 4), off the water's edge.
			return 0.0 if z >= 0 or dist < 5.0 else WorldGenerator.taiga(x, z, gen._forest_noise)
		"taiga_wet":
			# The taiga's wet ground: round its ponds, streams and bogs.
			return 0.0 if z >= 0 or dist < 2.5 or dist > 12.0 else WorldGenerator.taiga(x, z, gen._forest_noise)
		"moor_taiga":
			# The moor's heath and the taiga's floor alike (bilberry).
			if not Geology.dome_of(floori(x / float(Geology.REGION)), floori(z / float(Geology.REGION)), gen.seed).is_empty():
				return 1.0
			return 0.0 if z >= 0 or dist < 5.0 else WorldGenerator.taiga(x, z, gen._forest_noise) * TAIGA_BILBERRY
	return 0.0


## The habitats whose plants grow on the wildwood's leaf litter.
const FLOOR_WHERES := ["forest", "under_oak", "under_birch", "under_beech", "under_crab_apple", "under_wild_cherry"]


## Where a stand of this `where` goes at column (x, z), or Vector3.INF: the
## stream bed under shallow water for stream_edge, bare rock for outcrop (the
## ochre seams and pyrite nodules; Kyle, 2026-12-28), else a grass block top
## (near trees for forest, near an oak for under_oak).
static func _plant_site(gen: WorldGenerator, where: String, x: int, z: int, trees: Array) -> Vector3:
	if not gen._inside(x, z, 1):
		return Vector3.INF
	if where == "stream_edge":
		var bed := _shallow_bed(gen, x, z)
		if bed != Vector3.INF and SeaPlaces.in_lagoon_water(gen.seed, bed):
			return Vector3.INF   # salt: no cattails or crayfish (Kyle's lagoons, 2026-12-28)
		return bed
	# The trees a woodland plant needs near it are looked for first: that
	# reads only the cached trees, a fifth of what reading the ground costs,
	# and most sites of an under-a-tree species have no such tree (a stand
	# is at its block's centre, and only x and z count).
	var c := Vector3(x + 0.5, 0.0, z + 0.5)
	if where == "forest" and _trees_around(gen, c, 4.0, false) == 0:
		return Vector3.INF
	if where == "under_oak" and _trees_around(gen, c, 3.0, true) == 0:
		return Vector3.INF
	if where == "under_beech" and _trees_around(gen, c, 4.0, false, "beech") == 0:
		return Vector3.INF   # beech mast (the wildwood)
	if where == "under_crab_apple" and _trees_around(gen, c, 3.0, false, "crab_apple") == 0:
		return Vector3.INF   # fallen fruit (the wildwood's edges)
	if where == "under_wild_cherry" and _trees_around(gen, c, 3.0, false, "wild_cherry") == 0:
		return Vector3.INF
	if where == "under_birch" and _trees_around(gen, c, 3.0, false, "birch") == 0:
		return Vector3.INF   # ceps and fly agarics (Block, question 2020)
	var g := gen._ground(x, z)
	if g == Vector3.INF:
		return Vector3.INF
	if where == "outcrop":
		return g if _is_rock(gen.gen_ground(x, gen._surface(x, z), z)) else Vector3.INF
	var on := VoxelDefs.GRASS
	if where == "moor" or (where == "moor_taiga" and not Geology.dome_of(floori(x / float(Geology.REGION)), floori(z / float(Geology.REGION)), gen.seed).is_empty()):
		on = gen._heath
	elif where == "moor_wet":
		on = gen._peat
	elif where == "bog":
		on = gen._bog_moss
	var top := gen.gen_ground(x, gen._surface(x, z), z)
	# On the wildwood's leaf litter only woodland plants come up: under the
	# closed canopy there is little undergrowth.
	if top != on and not (top == gen._forest_floor and where in FLOOR_WHERES) and not (where == "bog_pool" and (top == VoxelDefs.CLAY or top == gen._mud)):
		return Vector3.INF
	if (where == "taiga" or (where == "moor_taiga" and on == VoxelDefs.GRASS)) and _trees_around(gen, g, 5.0, false) == 0:
		return Vector3.INF   # the dwarf shrubs and lichens of the taiga's floor grow under its trees
	return g


## Whether block state m is solid rock (what ochre seams and pyrite nodules
## lie on), not soil, clay, gravel or rubble.
static func _is_rock(m: int) -> bool:
	return VoxelDefs.harvest_class(m) == VoxelDefs.CLASS_STONE


## A clump: the first stand at g, more around it on suitable ground that no
## other plant has taken (PlantPlacement.clump_offsets).
static func _plant_clump(gen: WorldGenerator, sp: String, pd: Dictionary, where: String, x: int, z: int, g: Vector3, salt: int, trees: Array, taken: Dictionary) -> Array:
	var out: Array = []
	if not taken.has(Vector2i(x, z)):
		taken[Vector2i(x, z)] = true
		out.append(PlantPlacement.maybe_young(Gathering.make_plant(sp, g), x, z, salt, gen.seed))
	for o in PlantPlacement.clump_offsets(pd, x, z, salt, gen.seed):
		var cx: int = x + o.x
		var cz: int = z + o.y
		if not gen._inside(cx, cz, 1):
			continue
		if taken.has(Vector2i(cx, cz)) or _habitat(gen, where, cx, cz) <= 0.0:
			continue
		var cg := _plant_site(gen, where, cx, cz, trees)
		if cg == Vector3.INF:
			continue
		taken[Vector2i(cx, cz)] = true
		out.append(PlantPlacement.maybe_young(Gathering.make_plant(sp, cg), cx, cz, salt, gen.seed))
	return out


## Marsh edges (asked for by Block): wet ground in a ring up to MARSH_M
## beyond the water's edge of every pond and spring pool, on grass or clay,
## thicker close to the water and in patches along the shore.
static func _place_marsh(gen: WorldGenerator, sp: String, dens: float, salt: int, taken: Dictionary, r: Rect2i, near_ponds: Array[Vector4], logs: Array) -> Array:
	var out: Array = []
	var pd := GameData.plant(sp)
	for pi in near_ponds.size():
		var p := near_ponds[pi]
		var pk := WorldGenerator.pond_key(p)
		var reach := int(p.z * (1.0 + WorldGenerator.LAKE_LOBE) + WorldGenerator.MARSH_M) + 1
		if not Rect2i(floori(p.x) - reach - 2, floori(p.y) - reach - 2, reach * 2 + 5, reach * 2 + 5).intersects(r):
			continue
		# Only the grid points that can land in r (each is nudged 0 or 1
		# block), in the same order as the whole grid: walking a lake's
		# whole ring for every column and species was a quarter of the time
		# a region's plants took to place (the 2026-12-19 bug test).
		var mx := floori(p.x)
		var mz := floori(p.y)
		for dz in range(WorldGenerator._first_step(-reach, 2, r.position.y - mz - 1), mini(reach, r.end.y - 1 - mz) + 1, 2):
			for dx in range(WorldGenerator._first_step(-reach, 2, r.position.x - mx - 1), mini(reach, r.end.x - 1 - mx) + 1, 2):
				var x := floori(p.x) + dx + int(WorldGenerator.hash3(dx, 64 + salt, dz + pk, gen.seed) * 2.0)
				var z := floori(p.y) + dz + int(WorldGenerator.hash3(dx, 65 + salt, dz + pk, gen.seed) * 2.0)
				if not r.has_point(Vector2i(x, z)):
					continue
				var beyond := Vector2(x + 0.5, z + 0.5).distance_to(Vector2(p.x, p.y)) - WorldGenerator.pond_r(p, x + 0.5, z + 0.5)
				_marsh_site(gen, sp, pd, dens, salt, taken, logs, out, x, z, beyond, p.w, dx, dz + pk)
	if sp != "reeds" and sp != "rushes":
		return out
	# Oxbows have no pond centre. Use the same jittered two metre grid
	# in generation coordinates and the terrain's distance to the bank.
	var equator := roundi(WorldGenerator.z_of_latitude(0.0))
	for gz in range(r.position.y - posmod(r.position.y - equator, 2), r.end.y, 2):
		for gx in range(r.position.x - posmod(r.position.x, 2), r.end.x, 2):
			var x := gx + int(WorldGenerator.hash3(gx, 64 + salt, gz, gen.seed) * 2.0)
			var z := gz + int(WorldGenerator.hash3(gx, 65 + salt, gz, gen.seed) * 2.0)
			if not r.has_point(Vector2i(x, z)) or not WorldGenerator.on_floodplain(gen.world, x, z):
				continue
			var beyond := gen._wdist(x, z) - WorldGenerator.STREAM_HALF_WIDTH
			if beyond < 0.5 or beyond > WorldGenerator.MARSH_M:
				continue
			var level := _still_level(gen.world, x, z, ceili(beyond) + 1)
			if level >= 0:
				_marsh_site(gen, sp, pd, dens, salt, taken, logs, out, x, z, beyond, level, gx, gz)
	return out


static func _still_level(w: VoxelWorld, x: int, z: int, radius: int) -> int:
	# Clip to the region, not the 16 m placement chunk. A neighbour may
	# not exist yet, and generating it must not change the bank we pick.
	var size := WorldGenerator.REGION
	var lx := posmod(x, size)
	var lz := posmod(z, size)
	for dz: int in range(maxi(-radius, -lz), mini(radius + 1, size - lz)):
		for dx: int in range(maxi(-radius, -lx), mini(radius + 1, size - lx)):
			if dx * dx + dz * dz > radius * radius:
				continue
			var level := w.water_surface(x + dx, z + dz)
			if level >= 0 and w.flow_at(x + dx, z + dz) == Vector2.ZERO:
				return level
	return -1


static func _marsh_site(gen: WorldGenerator, sp: String, pd: Dictionary, dens: float, salt: int, taken: Dictionary, logs: Array, out: Array, x: int, z: int, beyond: float, level: float, hx: int, hz: int) -> void:
	if beyond < 0.5 or beyond > WorldGenerator.MARSH_M or taken.has(Vector2i(x, z)):
		return
	# Thicker close to the water, and in patches along the shore.
	var w := dens * (1.0 - 0.6 * beyond / WorldGenerator.MARSH_M) * PlantPlacement.parent_weight(pd, x, z, salt, gen.seed) * PlantPlacement.mean_clump(pd)
	if WorldGenerator.hash3(hx, 66 + salt, hz, gen.seed) > w:
		return
	var g := gen._ground(x, z)
	# Only low, wet ground: not the banks of a spring's ravine.
	if g == Vector3.INF or g.y > level + 3.0:
		return
	var top := gen.gen_ground(x, gen._surface(x, z), z)
	if top != VoxelDefs.GRASS and top != VoxelDefs.CLAY:
		return
	if not _free_site(gen, g, logs):
		return
	taken[Vector2i(x, z)] = true
	out.append(PlantPlacement.maybe_young(Gathering.make_plant(sp, g), x, z, salt, gen.seed))


## Wide, ragged carpets of wild leek (ramps) on the wildwood's leaf-litter
## floor (Block, question 3304 (a); tuning numbers, as built until a playtest).
const WILDWOOD_RAMPS_PATCH_M := 32.0
const WILDWOOD_RAMPS_COVER := 0.35
const WILDWOOD_RAMPS_FILL := 0.6
const WILDWOOD_RAMPS_STEP := 2
const WILDWOOD_RAMPS_SALT := 13030


static func _place_wildwood_ramps(gen: WorldGenerator, taken: Dictionary, r: Rect2i, logs: Array) -> Array:
	var min_z := int(WorldGenerator.z_of_latitude(-WorldGenerator.WILDWOOD_FROM_DEG) - WorldGenerator.WILDWOOD_WANDER_M - WorldGenerator.WILDWOOD_EDGE_M - 16.0)
	if r.end.y < min_z:
		return []
	var out: Array = []
	var cut := PlantPlacement.cut_for(WILDWOOD_RAMPS_COVER)
	for z in range(r.position.y + posmod(-r.position.y, WILDWOOD_RAMPS_STEP), r.end.y, WILDWOOD_RAMPS_STEP):
		for x in range(r.position.x + posmod(-r.position.x, WILDWOOD_RAMPS_STEP), r.end.x, WILDWOOD_RAMPS_STEP):
			if taken.has(Vector2i(x, z)) or not gen._inside(x, z, 1):
				continue
			var top := gen.gen_ground(x, gen._surface(x, z), z)
			if top != gen._forest_floor:
				continue
			var f := PlantPlacement.field(x + 0.5, z + 0.5, WILDWOOD_RAMPS_PATCH_M, WILDWOOD_RAMPS_SALT, gen.seed)
			var rag := (WorldGenerator.hash3(x, WILDWOOD_RAMPS_SALT + 1, z, gen.seed) - 0.5) * 0.08
			if f + rag <= cut:
				continue
			if WorldGenerator.hash3(x, WILDWOOD_RAMPS_SALT + 2, z, gen.seed) > WILDWOOD_RAMPS_FILL:
				continue
			var g := gen._ground(x, z)
			if g == Vector3.INF or not _free_site(gen, g, logs):
				continue
			taken[Vector2i(x, z)] = true
			var leek := PlantPlacement.maybe_young(Gathering.make_plant("ramps", g), x, z, WILDWOOD_RAMPS_SALT, gen.seed)
			leek["spring_only"] = true   # the carpets die back; the valley's leeks don't
			out.append(leek)
	return out


## Cattails and other shallow-water plants also stand in the shallows
## around every pond (marsh edges, asked for by Block), in dense stands
## with open water between them.
static func _place_pond_shallows(gen: WorldGenerator, sp: String, dens: float, salt: int, taken: Dictionary, r: Rect2i, near_ponds: Array[Vector4]) -> Array:
	var out: Array = []
	var pd := GameData.plant(sp)
	for pi in near_ponds.size():
		var p := near_ponds[pi]
		var pk := WorldGenerator.pond_key(p)
		var reach := int(p.z * (1.0 + WorldGenerator.LAKE_LOBE)) + 1
		if not Rect2i(floori(p.x) - reach - 1, floori(p.y) - reach - 1, reach * 2 + 3, reach * 2 + 3).intersects(r):
			continue
		# Only the grid points inside r, in the same order as the whole grid.
		var sx := floori(p.x)
		var sz := floori(p.y)
		for dz in range(WorldGenerator._first_step(-reach, 2, r.position.y - sz), mini(reach, r.end.y - 1 - sz) + 1, 2):
			for dx in range(WorldGenerator._first_step(-reach, 2, r.position.x - sx), mini(reach, r.end.x - 1 - sx) + 1, 2):
				var x := floori(p.x) + dx
				var z := floori(p.y) + dz
				if not r.has_point(Vector2i(x, z)):
					continue
				var inside := WorldGenerator.pond_r(p, x + 0.5, z + 0.5) - Vector2(x + 0.5, z + 0.5).distance_to(Vector2(p.x, p.y))
				if inside < 0.0 or inside > 3.0 or taken.has(Vector2i(x, z)):
					continue
				var w := dens * PlantPlacement.parent_weight(pd, x, z, salt + 7, gen.seed) * PlantPlacement.mean_clump(pd)
				if WorldGenerator.hash3(dx, 67 + salt, dz + pk, gen.seed) > w:
					continue
				var gb := _shallow_bed(gen, x, z)
				if gb != Vector3.INF:
					taken[Vector2i(x, z)] = true
					out.append(PlantPlacement.maybe_young(Gathering.make_plant(sp, gb), x, z, salt, gen.seed))
	return out


## The reeds, cattails and rushes of a river's delta (Deltas; Kyle,
## 2026-12-28): on its mud and in water no deeper than SHALLOW_DEPTH, in
## stands with open flats between, `dens` thick at the mouth.
static func _place_delta(gen: WorldGenerator, sp: String, pd: Dictionary, dens: float, salt: int, taken: Dictionary, r: Rect2i, most := INF) -> Array:
	var out: Array = []
	var reg := Vector2i(floori(float(r.position.x) / WorldGenerator.REGION), floori(float(r.position.y) / WorldGenerator.REGION))
	var deltas := Deltas.near(gen._net_chan.get(reg, []), Rect2(r))
	if deltas.is_empty():
		return out
	var w := dens * PlantPlacement.mean_clump(pd)
	for z in range(r.position.y + posmod(-r.position.y, 2), r.end.y, 2):
		for x in range(r.position.x + posmod(-r.position.x, 2), r.end.x, 2):
			var roll := WorldGenerator.hash3(x, 72 + salt, z, gen.seed)
			if roll > w * most or taken.has(Vector2i(x, z)) or not gen._inside(x, z, 1):
				continue
			var in_it := Deltas.share(deltas, x + 0.5, z + 0.5)
			if in_it < 0.15 or roll > w * minf(1.0, in_it * 1.5) * PlantPlacement.parent_weight(pd, x, z, salt, gen.seed):
				continue
			if gen.gen_ground(x, gen._surface(x, z), z) != gen._mud:
				continue
			var bed := _sea_bed(gen, x, z, 2)
			if bed.w > WorldGenerator.SHALLOW_DEPTH + 0.1:
				continue
			taken[Vector2i(x, z)] = true
			out.append(PlantPlacement.maybe_young(Gathering.make_plant(sp, Vector3(bed.x, bed.y, bed.z)), x, z, salt, gen.seed))
	return out


## Sea life (asked for by Kyle, 2026-12-23; docs/design/sea-life.md): where
## each sea `where` grows, as [nearest, furthest] metres out from the shore
## (Basins.sea_dist below 0 at sea), [least, most] metres of water over the
## bed, and the bed it needs (-1: any).
const SEA_WHERE := {
	"sea_beach": {"out": [-8.0, -0.5], "deep": [0.0, 0.0], "bed": VoxelDefs.SAND},   # dry sand along the tide line
	"sea_edge": {"out": [0.0, 5.0], "deep": [0.4, 1.1], "bed": -1},
	"sea_flats": {"out": [0.0, 60.0], "deep": [0.4, 1.0], "bed": VoxelDefs.SAND},   # sand the low tide bares
	"sea_sand": {"out": [2.0, 90.0], "deep": [0.4, 2.6], "bed": VoxelDefs.SAND},
	"sea_gravel": {"out": [3.0, 200.0], "deep": [0.9, 6.1], "bed": VoxelDefs.GRAVEL},
	# Seabird nests on the dry land of the islands out at sea, skerries and
	# stacks too, never a shoal's islets (Kyle, 2026-12-24; Animals.on_island).
	"sea_island": {"out": [-INF, 0.0], "deep": [0.0, 0.0], "bed": -1},
	# Sea biomes (asked for by Kyle, 2026-12-24; SeaBiomes): kelp forests on
	# the rocky reefs, seagrass meadows on sheltered sand, mussel beds on the
	# rock and gravel of the low-water line. "bed" ROCK_BED is any bare rock.
	"sea_meadow": {"out": [3.0, 140.0], "deep": [0.4, 4.1], "bed": VoxelDefs.SAND, "zone": "meadow"},
	"sea_reef": {"out": [12.0, 900.0], "deep": [2.0, 24.0], "bed": ROCK_BED, "zone": "reef"},
	"sea_rocks": {"out": [0.0, 40.0], "deep": [0.4, 2.1], "bed": ROCK_OR_GRAVEL},
	"sea_oyster": {"out": [4.0, 150.0], "deep": [0.4, 6.1], "bed": ROCK_OR_GRAVEL},
}
const ROCK_BED := -2
const ROCK_OR_GRAVEL := -3


## The sea plants and shore crabs of one sea `where` in r: a grid point every
## 2 blocks inside its band, kept by density and the species' patches
## (PlantPlacement.parent_weight), standing on the bed under the water.
## `seas`: Basins.seas_for(r), listed once by the caller for every sea
## species. `most`: the most the species' patch weight can be (`_plant_table`):
## a point whose roll fails even at that is passed over before its patch
## field is worked out, which is most points (the loading pass, 2026-12-24:
## a region at the coast took three times as long to place as one inland).
static func _place_sea(gen: WorldGenerator, sp: String, pd: Dictionary, dens: float, salt: int, taken: Dictionary, r: Rect2i, seas: PackedVector4Array, out_ms: PackedFloat32Array, most := INF) -> Array:
	var out: Array = []
	if seas.is_empty():
		return out
	@warning_ignore("integer_division")
	var side := r.size.x / 2 + 1
	var wh: Dictionary = SEA_WHERE[pd["where"]]
	var band: Array = wh["out"]
	var deep: Array = wh["deep"]
	var w := dens * PlantPlacement.mean_clump(pd)
	for z in range(r.position.y + posmod(-r.position.y, 2), r.end.y, 2):
		for x in range(r.position.x + posmod(-r.position.x, 2), r.end.x, 2):
			if taken.has(Vector2i(x, z)) or not gen._inside(x, z, 1):
				continue
			var roll := WorldGenerator.hash3(x, 69 + salt, z, gen.seed)
			if roll > w * most or roll > w * PlantPlacement.parent_weight(pd, x, z, salt + 7, gen.seed):
				continue
			var at := ((x - r.position.x) >> 1) + ((z - r.position.y) >> 1) * side
			var out_m := out_ms[at]
			if out_m == INF:   # (not asked for by an earlier species)
				out_m = -Basins.sea_dist(seas, x + 0.5, z + 0.5, gen.seed)
				out_ms[at] = out_m
			if out_m < float(band[0]) or out_m > float(band[1]):
				continue
			if pd["where"] == "sea_island" and not _seabird_isle(seas, gen.seed, x + 0.5, z + 0.5):
				continue
			# Ground below the sea's level along a larger island's shore is under
			# the sea in the world even where the generator's column holds no
			# water over it, so a nest there lay in the water (pull request 732).
			if pd["where"] == "sea_island" and gen._surface(x, z) < Basins.SEA_LEVEL:
				continue
			if wh.get("zone", "") == "meadow" and not SeaBiomes.in_meadow(x + 0.5, z + 0.5, out_m, gen.seed):
				continue
			# Kelp leaves the boulder reefs to the anemones and sea fans.
			if wh.get("zone", "") == "reef" and SeaBiomes.in_boulders(x + 0.5, z + 0.5, out_m, gen.seed):
				continue
			var bed := _sea_bed(gen, x, z, floori(float(deep[1])) + 1)   # one more than allowed, so deeper water shows
			if bed.w < float(deep[0]) or bed.w > float(deep[1]):
				continue
			if not _sea_bed_is(gen, x, z, int(wh["bed"])):
				continue
			taken[Vector2i(x, z)] = true
			out.append(PlantPlacement.maybe_young(Gathering.make_plant(sp, Vector3(bed.x, bed.y, bed.z)), x, z, salt, gen.seed))
	return out


## Gull nests on the nest ledges of the sea cliffs (bird cliffs; Kyle,
## question 4956). Only the shore is looked at, a LEDGE_SCAN square at a time.
const LEDGE_NEST_CHANCE := 0.12   # of a ledge's columns hold a nest
const LEDGE_SCAN := 8
const LEDGE_SALT := 49560


static func _place_ledge_nests(gen: WorldGenerator, taken: Dictionary, r: Rect2i, seas: PackedVector4Array) -> Array:
	var out: Array = []
	if seas.is_empty():
		return out
	for cz in range(r.position.y, r.end.y, LEDGE_SCAN):
		for cx in range(r.position.x, r.end.x, LEDGE_SCAN):
			var mid := Basins.sea_dist(seas, cx + LEDGE_SCAN * 0.5, cz + LEDGE_SCAN * 0.5, gen.seed)
			if mid < -6.0 or mid > 10.0:
				continue   # no ledge lies within this square
			for z in range(cz, mini(cz + LEDGE_SCAN, r.end.y)):
				for x in range(cx, mini(cx + LEDGE_SCAN, r.end.x)):
					if WorldGenerator.hash3(x, LEDGE_SALT, z, gen.seed) > LEDGE_NEST_CHANCE or taken.has(Vector2i(x, z)):
						continue
					if not ledge_at(gen, seas, x, z):
						continue
					var g := gen._ground(x, z)
					if g == Vector3.INF:
						continue
					taken[Vector2i(x, z)] = true
					out.append(Gathering.make_plant("gull_nest", g))
	return out


## Was a nest ledge really cut at column (x, z): on a ledge's line, and at a
## ledge's height (a cliff lowered near a river is left without nests)? Reads
## only its own column, so a chunk column always gets the same nests.
static func ledge_at(gen: WorldGenerator, seas: PackedVector4Array, x: int, z: int) -> bool:
	var px := x + 0.5
	var pz := z + 0.5
	var ch := TidePools.cliff_h(px, pz, gen.seed)
	if not TidePools.ledge(px, pz, gen.seed, Basins.sea_dist(seas, px, pz, gen.seed), ch):
		return false
	return gen._surface(x, z) == Basins.SEA_LEVEL + TidePools.ledge_ground(ch)


## Is (x, z) on an island out at sea, or a skerry or stack, where seabirds
## nest (as Animals.on_island has it, from the seas alone)? Static.
static func _seabird_isle(seas: PackedVector4Array, s: int, x: float, z: float) -> bool:
	if Basins.sea_dist(seas, x, z, s, false) >= 0.0:
		return false
	var isle := Basins.island_at(seas, x, z)
	return isle.z >= Basins.ISLE_R_LO or isle.w >= Basins.SKERRY_W


## Is the bed at (x, z) of the kind a sea `where` asks for: a block id, -1
## any, ROCK_BED bare rock, ROCK_OR_GRAVEL either.
static func _sea_bed_is(gen: WorldGenerator, x: int, z: int, want: int) -> bool:
	if want == -1:
		return true
	var g := gen.gen_ground(x, gen._surface(x, z), z)
	if want >= 0:
		return g == want
	if want == ROCK_OR_GRAVEL and g == VoxelDefs.GRAVEL:
		return true
	return VoxelDefs.harvest_class(g) == VoxelDefs.CLASS_STONE and g != VoxelDefs.GRAVEL


## Weed and shore crabs in the tide pools on the rock shelves (TidePools;
## Kyle, question 4957): a chance `dens` per pool block, on its bed.
static func _place_pools(gen: WorldGenerator, sp: String, dens: float, salt: int, taken: Dictionary, r: Rect2i) -> Array:
	var out: Array = []
	var seas := Basins.seas_for(Rect2(r), gen.seed)
	if seas.is_empty():
		return out
	for z in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if taken.has(Vector2i(x, z)) or not gen._inside(x, z, 1):
				continue
			if WorldGenerator.hash3(x, 71 + salt, z, gen.seed) > dens:
				continue
			var sdist := Basins.sea_dist(seas, x + 0.5, z + 0.5, gen.seed)
			if TidePools.pool_depth(x, z, gen.seed, sdist) <= 0.0 or Deltas.at_gen(gen, x + 0.5, z + 0.5) >= Deltas.MUDDY:
				continue
			var bed := _sea_bed(gen, x, z)
			if bed.w < 0.4:
				continue
			taken[Vector2i(x, z)] = true
			out.append(Gathering.make_plant(sp, Vector3(bed.x, bed.y, bed.z)))
	return out


const GROWTH_CELL := 8        # boulder reefs are looked for in squares this wide
const GROWTH_SIDES := 0.36     # a metre of a boulder's side has this share of a top's chance
const GROWTH_FLAT := 0.15     # and so has the flat rock between the boulders
const GROWTH_DEEP := 2.0      # the least water over it


## What grows on the boulder reefs (Kyle, 2026-12-28: "big rocks covered in
## anemones, sponges and sea fans"): every "sea_boulders" species at once, on
## the boulders' tops and, a stand with "wall" (PlantPlacement.WALL_OUT), on
## their sides. A species' `density` is its chance on a metre of top, in
## thicker and thinner patches.
static func _place_boulder_growth(gen: WorldGenerator, table: Array, taken: Dictionary, r: Rect2i, seas: PackedVector4Array) -> Array:
	var out: Array = []
	if seas.is_empty():
		return out
	var rows: Array = table.filter(func(row: Array) -> bool: return str(row[2]) == "sea_boulders")
	var s := gen.seed
	var band: Array = SeaBiomes.BOULDER_OUT
	for gz in range(r.position.y, r.end.y, GROWTH_CELL):
		for gx in range(r.position.x, r.end.x, GROWTH_CELL):
			var mx := gx + GROWTH_CELL * 0.5
			var mz := gz + GROWTH_CELL * 0.5
			if not SeaBiomes.boulders_near(mx, mz, s):
				continue
			var mid_out := -Basins.sea_dist(seas, mx, mz, s)
			if mid_out < float(band[0]) - GROWTH_CELL or mid_out > float(band[1]) + GROWTH_CELL:
				continue
			for z in range(gz, mini(gz + GROWTH_CELL, r.end.y)):
				for x in range(gx, mini(gx + GROWTH_CELL, r.end.x)):
					if gen._inside(x, z, 1):
						_boulder_stands(gen, rows, taken, r, seas, x, z, out)
	return out


## The stands of column (x, z) on a boulder reef, added to `out`.
static func _boulder_stands(gen: WorldGenerator, rows: Array, taken: Dictionary, r: Rect2i, seas: PackedVector4Array, x: int, z: int, out: Array) -> void:
	var s := gen.seed
	var h := gen._surface(x, z)
	if h + GROWTH_DEEP > Basins.SEA_LEVEL or not SeaBiomes.in_boulders(x + 0.5, z + 0.5, -Basins.sea_dist(seas, x + 0.5, z + 0.5, s), s):
		return
	var thick := 0.4 + 1.2 * SeaBiomes.zone(x + 0.5, z + 0.5, 6.0, 9341, s)
	var raised := false
	for d in 4:
		var to: Vector3 = PlantPlacement.WALL_OUT[d]
		var nx := x - int(to.x)
		var nz := z - int(to.z)
		if not r.has_point(Vector2i(nx, nz)):
			continue
		var up := gen._surface(nx, nz) - h
		raised = raised or up < 0
		for k in up:   # the side of the boulder next to it, a metre at a time
			var sp := _growth_at(rows, x * 4 + d, z * 32 + k, thick * GROWTH_SIDES, s)
			if sp == "" or not _is_stone(gen, nx, h + 1 + k, nz):
				continue
			var along := Vector3(to.z, 0.0, to.x) * (WorldGenerator.hash3(x * 4 + d, 9343, z * 32 + k, s) - 0.5) * 0.5
			var e := Gathering.make_plant(sp, Vector3(x + 0.5, h + 1.5 + k, z + 0.5) - to * 0.5 + along)
			e["wall"] = d
			out.append(e)
	if taken.has(Vector2i(x, z)) or not _sea_bed_is(gen, x, z, ROCK_BED):
		return
	var on := _growth_at(rows, x * 4, z * 32 + 31, thick * (1.0 if raised else GROWTH_FLAT), s)
	if on == "":
		return
	var bed := _sea_bed(gen, x, z)
	if bed.w >= GROWTH_DEEP:
		taken[Vector2i(x, z)] = true
		out.append(Gathering.make_plant(on, Vector3(bed.x, bed.y, bed.z)))


## Which of `rows` grows on spot (kx, kz), each at `share` of its density, or "".
static func _growth_at(rows: Array, kx: int, kz: int, share: float, s: int) -> String:
	var roll := WorldGenerator.hash3(kx, 9342, kz, s)
	for row in rows:
		roll -= float(row[3]) * share
		if roll < 0.0:
			return str(row[0])
	return ""


static func _is_stone(gen: WorldGenerator, x: int, y: int, z: int) -> bool:
	var g := gen.gen_ground(x, y, z)
	return VoxelDefs.harvest_class(g) == VoxelDefs.CLASS_STONE and g != VoxelDefs.GRAVEL


## Eelgrass, cockles and shore crabs on a lagoon's bed (SeaPlaces; Kyle,
## 2026-12-28): a chance `dens` per other block of it, in half a metre of
## water or more.
static func _place_lagoon(gen: WorldGenerator, sp: String, dens: float, salt: int, taken: Dictionary, r: Rect2i, seas: PackedVector4Array) -> Array:
	var out: Array = []
	if not SeaPlaces.any_lagoon(seas, Rect2(r)):
		return out
	for z in range(r.position.y + posmod(-r.position.y, 2), r.end.y, 2):
		for x in range(r.position.x + posmod(-r.position.x, 2), r.end.x, 2):
			if taken.has(Vector2i(x, z)) or not gen._inside(x, z, 1) or WorldGenerator.hash3(x, 71 + salt, z, gen.seed) > dens:
				continue
			if SeaPlaces.lagoon_in(seas, x + 0.5, z + 0.5, Basins.sea_dist(seas, x + 0.5, z + 0.5, gen.seed), gen.seed) < 0.0:
				continue
			var bed := _sea_bed(gen, x, z)
			if bed.w < 0.4:
				continue
			taken[Vector2i(x, z)] = true
			out.append(PlantPlacement.maybe_young(Gathering.make_plant(sp, Vector3(bed.x, bed.y, bed.z)), x, z, salt, gen.seed))
	return out


## The top of the bed at column (x, z) and the depth of water over it
## (w, metres; 0 on dry ground).
static func _sea_bed(gen: WorldGenerator, x: int, z: int, most := 8) -> Vector4:
	var h := gen._surface(x, z)
	var top := float(h) + (0.5 if gen.gen_is_half(x, h, z) else 1.0)
	var depth := 0.5 if gen.gen_is_wet_half(x, h, z) else 0.0
	var y := h + 1
	while depth < float(most) and gen.gen_block(x, y, z) == VoxelDefs.WATER:
		depth += 1.0
		y += 1
	return Vector4(x + 0.5, top, z + 0.5, depth)


## Top of the bed at column (x, z) under shallow water (half a block deep,
## the ring at the water's edge, or exactly a block deep), or Vector3.INF.
## Works for any river, stream or pond level.
static func _shallow_bed(gen: WorldGenerator, x: int, z: int) -> Vector3:
	if not gen._inside(x, z, 1):
		return Vector3.INF
	var y := gen._surface(x, z) + 1
	if gen.gen_is_wet_half(x, y - 1, z):
		if gen.gen_block(x, y, z) == VoxelDefs.WATER:
			return Vector3.INF   # 1.5 m deep
		return Vector3(x + 0.5, y - 0.5, z + 0.5)
	if gen.gen_block(x, y, z) != VoxelDefs.WATER:
		return Vector3.INF
	while gen.gen_block(x, y + 1, z) == VoxelDefs.WATER:
		y += 1
	var depth := 0
	while y > 0 and gen.gen_block(x, y, z) == VoxelDefs.WATER:
		y -= 1
		depth += 1
	if depth < 1 or depth > 1 or gen.gen_block(x, y, z) == VoxelDefs.AIR:
		return Vector3.INF
	return Vector3(x + 0.5, y + 1, z + 0.5)


## Trees (oaks only if `oaks`) within r of p, through a grid of TREE_CELL
## squares built once per tree list (the scatter asks this for every plant
## site, so scanning every tree made a 1024 m map's placement quadratic).
## Trees (oaks only if `oaks`) within r of p, from the per-column tree
## cache (_trees_of_column), so the answer doesn't depend on which column
## asks. r up to 16.
static func _trees_around(gen: WorldGenerator, p: Vector3, r: float, oaks: bool, only := "") -> int:
	if gen._place_noises.is_empty():
		gen._place_noises = gen._noises()
	var n := 0
	for cz in range(floori(p.z - r) >> 4, (floori(p.z + r) >> 4) + 1):
		for cx in range(floori(p.x - r) >> 4, (floori(p.x + r) >> 4) + 1):
			for t in _trees_of_column(gen, Vector2i(cx, cz), gen._place_noises):
				if oaks and t.get("species", "") != "oak":
					continue
				if only != "" and t.get("species", "") != only:
					continue
				if Vector2((t["pos"] as Vector3).x - p.x, (t["pos"] as Vector3).z - p.z).length() <= r:
					n += 1
	return n


static func _near_trees(gen: WorldGenerator, trees: Array, p: Vector3, r: float, oaks: bool) -> int:
	if not is_same(gen._tree_grid_of, trees):
		gen._tree_grid_of = trees
		gen._tree_grid = {}
		for t in trees:
			var tp: Vector3 = t["pos"]
			var key := Vector2i(floori(tp.x / WorldGenerator.TREE_CELL), floori(tp.z / WorldGenerator.TREE_CELL))
			if not gen._tree_grid.has(key):
				gen._tree_grid[key] = []
			(gen._tree_grid[key] as Array).append(t)
	var n := 0
	for gz in range(floori((p.z - r) / WorldGenerator.TREE_CELL), floori((p.z + r) / WorldGenerator.TREE_CELL) + 1):
		for gx in range(floori((p.x - r) / WorldGenerator.TREE_CELL), floori((p.x + r) / WorldGenerator.TREE_CELL) + 1):
			for t in gen._tree_grid.get(Vector2i(gx, gz), []):
				if oaks and t.get("species", "") != "oak":
					continue
				if Vector2((t["pos"] as Vector3).x - p.x, (t["pos"] as Vector3).z - p.z).length() <= r:
					n += 1
	return n


static func oak_near(trees: Array, p: Vector3, r: float) -> bool:
	for t in trees:
		if t.get("species", "") == "oak" and Vector2((t["pos"] as Vector3).x - p.x, (t["pos"] as Vector3).z - p.z).length() <= r:
			return true
	return false


static func trees_near(trees: Array, p: Vector3, r: float) -> int:
	var n := 0
	for t in trees:
		if Vector2((t["pos"] as Vector3).x - p.x, (t["pos"] as Vector3).z - p.z).length() <= r:
			n += 1
	return n
