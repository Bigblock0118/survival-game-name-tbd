class_name Camps
extends RefCounted
## Abandoned camps (asked for by Block, 2026-12-17; the second immersive
## progression aid): world generation places a few old campsites, so a new
## player learns by seeing what was possible and can loot a few starter
## parts. Each camp has a cold fire pit with a drill and wood beside it; the
## first (near the spawn) also has a lean-to (posts and a beam, thatched
## rafters, wattle side walls and a leaf bed, all real placed pieces a player
## can take down, reuse or mend; spare poles, withies and cord lie by), a knapping
## spot (flakes, a core, a botched axe head and a hammerstone) and a snare set
## on the way down to water. The others get some of those parts.
##
## Old camps have fallen in (Block, 2026-12-21, question 1211): the first camp
## stands whole and so, rarely, do others, but most lean-tos are in one of
## DECAY_STATES, from thatch weathered off the middle to a stub of a post, with
## what fell lying about as items. The state is rolled once per site from the
## world seed (`decay`, `side` in the site), so co-op and saves agree. What
## lies about is the baseline loot, varied a little per camp (`loot_for`).
##
## WorldGenerator calls `place_region` as it makes each region (the sites and their
## entities, generated entities with stable ids, see GeneratedEntities);
## VoxelWorld calls `stamp` for the standing blocks once the chunks are
## finished, and again for columns regenerated on load. Deterministic from the seed and
## the terrain. Numbers in data/discovery.json "camps".

const SALT := 9137
const PARTS := ["lean_to", "knapping", "snare"]
const META := "camp_sites"
const LEAN_FRONT := 2   # blocks from the fire to the lean-to's open front
const REGION_M := WorldGenerator.REGION   # "count" camps per region
## How far a lean-to has fallen in: 0 whole, 1 the thatch gone from the middle,
## 2 also one side fallen, 3 mostly down (one side's posts and beam, low roof
## pieces and the bed left), 4 a stub of a post and what fell.
const DECAY_STATES := ["whole", "weathered", "sagging", "fallen", "ruin"]


static func cfg() -> Dictionary:
	return GameData.discovery().get("camps", {})


## The camp sites of `world` ([{"pos": Vector3 ground point at the fire,
## "fwd": Vector3i toward the lean-to, "parts": [..]}]), set by `place_region`.
static func sites_of(world: VoxelWorld) -> Array:
	return world.get_meta(META, [])


## Region r's camps (world generation phase 2: regions on demand): find its
## sites among `trees` (the region's), add them to the world's sites and
## return their entities. Region (0, 0) also gets the first camp near the
## spawn.
static func place_region(gen: WorldGenerator, r: Vector2i, trees: Array) -> Array:
	var sites := find_sites_region(gen, r, trees)
	var all: Array = gen.world.get_meta(META, [])
	all.append_array(sites)
	gen.world.set_meta(META, all)
	var out: Array = []
	for i in sites.size():
		out.append_array(_entities(gen, sites[i], _site_key(r, i)))
	# Old bark maps go after every other camp entity, so each lands last in
	# its column and no generated id moves (Block, 2026-12-22).
	for i in sites.size():
		var fm := _found_map(gen, sites[i], _site_key(r, i))
		if not fm.is_empty():
			out.append(fm)
	return out


## An old birch bark map lying by the fire (data/discovery.json "camps"
## "found_map"; asked for by Block, 2026-12-22: maps useful early): always at
## the first camp, at others with its chance. It carries "found" (where the
## camp is) and is marked when first carried (Maps.fill_found).
static func _found_map(gen: WorldGenerator, s: Dictionary, k: int) -> Dictionary:
	var fm: Dictionary = cfg().get("found_map", {})
	if fm.is_empty():
		return {}
	if not s.get("first", false) and WorldGenerator.hash3(k, 61, 1, gen.seed + SALT) >= float(fm.get("chance", 0.0)):
		return {}
	var st := _loot(fm)
	var g: Vector3 = s["pos"]
	st["found"] = {"x": g.x, "z": g.z, "name": str(fm.get("sign_name", ""))}
	var f := Vector3(s["fwd"])
	var r := Vector3(-f.z, 0, f.x)
	return WorldGenerator._item(st, _at(gen, g - r * 1.2 - f * 0.9))


## A salt per region and site, for the site's own rolls (its snare spot).
static func _site_key(r: Vector2i, i: int) -> int:
	return (r.x * 131 + r.y * 7919) * 16 + i


static func find_sites_region(gen: WorldGenerator, r: Vector2i, trees: Array) -> Array:
	var c := cfg()
	if c.is_empty():
		return []
	var sites: Array = []
	var tries := int(c.get("tries", 60))
	var rk := r.x * 1009 + r.y * 917
	if r == Vector2i.ZERO:
		var near: Array = c.get("first_near", [108, 128])
		var fm: Array = c.get("first_m", [30, 70])
		for k in tries:
			var ang := WorldGenerator.hash3(k, 1, 0, gen.seed + SALT) * TAU
			var dist := lerpf(float(fm[0]), float(fm[1]), WorldGenerator.hash3(k, 2, 0, gen.seed + SALT))
			var s := _site(gen, trees, sites, float(near[0]) + cos(ang) * dist, float(near[1]) + sin(ang) * dist, k)
			if not s.is_empty():
				s["parts"] = ["fire"] + PARTS
				s["first"] = true   # stands whole, with the baseline loot
				sites.append(s)
				break
	var count := int(c.get("count", 5))
	var w := gen.world
	var x0 := r.x * REGION_M
	var z0 := r.y * REGION_M
	var span_x := mini(REGION_M, w.size_blocks.x - x0) - 24
	var span_z := mini(REGION_M, w.size_blocks.z - z0) - 24
	var k2 := 0
	while sites.size() < count and k2 < tries * count:
		Crumb.n = 120
		k2 += 1
		var x := x0 + 12.0 + WorldGenerator.hash3(k2, 3, rk, gen.seed + SALT) * span_x
		var z := z0 + 12.0 + WorldGenerator.hash3(k2, 4, rk, gen.seed + SALT) * span_z
		var s := _site(gen, trees, sites, x, z, 1000 + k2 + rk * 4096)
		if s.is_empty():
			continue
		var parts: Array = ["fire"]
		var pick := PARTS.duplicate()
		var off := int(WorldGenerator.hash3(k2, 5, rk, gen.seed + SALT) * PARTS.size())
		for i in mini(int(c.get("extra_parts", 2)), PARTS.size()):
			parts.append(pick[(off + i) % PARTS.size()])
		s["parts"] = parts
		if parts.has("lean_to"):
			s["decay"] = _roll_decay(WorldGenerator.hash3(k2, 8, rk, gen.seed + SALT))
			s["side"] = 1 if WorldGenerator.hash3(k2, 9, rk, gen.seed + SALT) < 0.5 else -1
		sites.append(s)
	_island_sites(gen, r, trees, sites, rk)
	return sites


## Islands keep an old camp more often than the mainland (Kyle, question
## 3510, 2026-12-23: a likelier old camp, a reason to cross the water): each
## island of at least "island_min_r" in this region holds a whole camp, with
## every part, by the chance "island_chance". After the region's other camps,
## so theirs stay as they were.
static func _island_sites(gen: WorldGenerator, r: Vector2i, trees: Array, sites: Array, rk: int) -> void:
	var c := cfg()
	var chance := float(c.get("island_chance", 0.0))
	if chance <= 0.0:
		return
	var rect := Rect2(r.x * REGION_M, r.y * REGION_M, REGION_M, REGION_M)
	var b0 := Basins.cell_of(rect.get_center().x, rect.get_center().y)
	var n := 0
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for isle in Basins.islands_of(b0 + Vector2i(dx, dz), gen.seed):
				n += 1
				if isle.z < float(c.get("island_min_r", 60.0)) or not rect.has_point(Vector2(isle.x, isle.y)):
					continue
				if WorldGenerator.hash3(n, 11, rk, gen.seed + SALT) >= chance:
					continue
				for k in int(c.get("tries", 60)):
					var ang := WorldGenerator.hash3(k, 12, rk + n, gen.seed + SALT) * TAU
					var d := isle.z * 0.75 * sqrt(WorldGenerator.hash3(k, 13, rk + n, gen.seed + SALT))
					var s := _site(gen, trees, sites, isle.x + cos(ang) * d, isle.y + sin(ang) * d, 900000 + k + n * 97 + rk * 4096, true)
					if s.is_empty():
						continue
					s["parts"] = ["fire"] + PARTS
					s["island"] = true
					s["decay"] = _roll_decay(WorldGenerator.hash3(k, 14, rk + n, gen.seed + SALT))
					s["side"] = 1 if WorldGenerator.hash3(k, 15, rk + n, gen.seed + SALT) < 0.5 else -1
					sites.append(s)
					break


## The decay state (index in DECAY_STATES) for a roll in [0, 1), by the
## weights in data/discovery.json "camps" "decay".
static func _roll_decay(h: float) -> int:
	var wts: Array = (cfg().get("decay", {}) as Dictionary).get("weights", [1, 0, 0, 0, 0])
	var total := 0.0
	for x in wts:
		total += float(x)
	var acc := 0.0
	for i in wts.size():
		acc += float(wts[i]) / maxf(total, 0.0001)
		if h < acc:
			return i
	return 0


## How far site `s` has fallen in (0 = whole); the first camp never has.
static func decay_of(s: Dictionary) -> int:
	return int(s.get("decay", 0))


## Lay the camps' standing pieces (the lean-to: posts, a beam, thatched
## rafters, wattle side walls and a leaf bed, each keeping its item like a
## placed piece). Called by VoxelWorld once generated chunks are finished, and
## again with `cols` (Vector2i chunk columns) after those columns are
## regenerated on load, so only those get their pieces back.
static func stamp(w: VoxelWorld, cols: Array = []) -> void:
	var kinds: Dictionary = cfg().get("lean_to_pieces", {})
	for s in _sites_near(w, cols):
		if not (s["parts"] as Array).has("lean_to"):
			continue
		stamp_lean_to(w, s, cols, kinds)


## Lay one site's lean-to (as it stands now) and its bed; with `cols`, only
## the pieces in those chunk columns. Shared with the band camps
## (SettlementSites), whose lean-tos are whole camp lean-tos.
static func stamp_lean_to(w: VoxelWorld, s: Dictionary, cols: Array, kinds: Dictionary) -> void:
	var ground_y := _base(s).y
	for piece in lean_to_blocks(s):
		var b: Vector3i = piece[0]
		if not cols.is_empty() and not cols.has(Vector2i(b.x >> 4, b.z >> 4)):
			continue
		if not w.in_bounds_block(b.x, b.y, b.z) or w.get_block(b.x, b.y, b.z) != VoxelDefs.AIR:
			continue
		var st: int = piece[2]
		if st < 0:
			continue
		# The campers levelled the ground: a half-height block under a piece
		# (quarter-block terrain) is filled up to its whole block.
		if b.y == ground_y and w.is_half_block(b.x, b.y - 1, b.z):
			w.set_block(b.x, b.y - 1, b.z, w.ground_block(b.x, b.y - 1, b.z))
			w.chunk_at(Vector3i(b.x >> 4, (b.y - 1) >> 4, b.z >> 4)).modified = false
		w.set_block(b.x, b.y, b.z, st)
		var d: Dictionary = kinds.get(str(piece[1]), {})
		if not d.is_empty():
			w.set_block_data(b, Shapes.DATA_KEY, _loot(d), 0.0)
		# Generator output, not a player edit.
		w.chunk_at(Vector3i(b.x >> 4, b.y >> 4, b.z >> 4)).modified = false
	# The leaf bed lies two blocks long under the roof (Block, 2026-12-20:
	# every bed is two blocks): its foot in the open front, its head under
	# the middle of the roof, laid whole by Shapes.stamp_generated.
	# (a ruin's bed has rotted away.)
	if decay_of(s) < 4:
		var bed := str((kinds.get("bed", {}) as Dictionary).get("item", "leaf_litter"))
		Shapes.stamp_generated(w, bed_block(s), bed, Vector3(s["fwd"]), cols)


## How far a lean-to's blocks (and its bed) reach from the fire, in blocks.
const REACH := LEAN_FRONT + 4
## The world's index of lean-to sites by the chunk columns they reach into
## (`_sites_near`): {"sites": the sites array it was built from, "n": how many
## of them it holds, "map": {Vector2i column: [site index, ...]}}. Never saved.
const COL_META := "camp_site_cols"


## The camp sites with a lean-to reaching into one of `cols` (all of them
## when `cols` is empty), in their order. Stamping runs for every column the
## world fills, and looking through every camp there held frames 0.1 to 0.6 s
## on High once a few hundred camps were known (Block's F10 run, 2026-12-20):
## the index finds a column's few camps at once, and grows as regions add sites.
static func _sites_near(w: VoxelWorld, cols: Array, meta := META, col_meta := COL_META) -> Array:
	var all: Array = w.get_meta(meta, [])
	if cols.is_empty():
		return all
	var ix: Dictionary = w.get_meta(col_meta) if w.has_meta(col_meta) else {}
	if not ix.has("sites") or not is_same(ix["sites"], all) or int(ix["n"]) > all.size():
		ix = {"sites": all, "n": 0, "map": {}}
	var m: Dictionary = ix["map"]
	for i in range(int(ix["n"]), all.size()):
		var site: Dictionary = all[i]
		if not (site["parts"] as Array).has("lean_to"):
			continue
		var b := _base(site)
		for cx in range((b.x - REACH) >> 4, ((b.x + REACH) >> 4) + 1):
			for cz in range((b.z - REACH) >> 4, ((b.z + REACH) >> 4) + 1):
				var k := Vector2i(cx, cz)
				if not m.has(k):
					m[k] = []
				(m[k] as Array).append(i)
	ix["n"] = all.size()
	w.set_meta(col_meta, ix)
	var ids := {}
	for c in cols:
		for i in m.get(c, []):
			ids[i] = true
	var order: Array = ids.keys()
	order.sort()
	var out: Array = []
	for i in order:
		out.append(all[int(i)])
	return out


## The block above the ground the fire is on (its top may be half-height).
static func _base(s: Dictionary) -> Vector3i:
	var g: Vector3 = s["pos"]
	return Vector3i(floori(g.x), floori(g.y + 0.5), floori(g.z))


## The lean-to's blocks (Block, 2026-12-20: the camps' wattle panels stand as
## a simple lean-to): [[block, piece kind, block state], ...], the kind naming
## its item in "lean_to_pieces" (data/discovery.json "camps"). Three blocks
## wide and three deep, its open front LEAN_FRONT blocks out from the fire:
## two posts at each front corner carry a hewn beam across the front, 2 m up;
## a rafter on each side leans from the ground at the back up to the beam at
## a 1:1 pitch, thatched, with the middle row of thatch held between them; a
## wattle panel closes each side under the rafter's upper piece (and carries
## it). The leaf-litter bed is laid by `stamp` (`bed_block`), two blocks long.
static func whole_blocks(s: Dictionary) -> Array:
	var base := _base(s)
	var f: Vector3i = s["fwd"]
	var r := Vector3i(-f.z, 0, f.x)
	var up := Vector3i.UP
	var front := base + f * LEAN_FRONT
	var mid := front + f
	var back := mid + f
	var kinds: Dictionary = cfg().get("lean_to_pieces", {})
	var roof := str(Roofs.cover_of(str((kinds.get("roof", {}) as Dictionary).get("item", "thatch_bundle"))).get("roof", "thatch"))
	var rises := Beams._facing_of(-f)   # the roof climbs toward the fire
	var post := BlockRegistry.state_of("post")
	var beam := BlockRegistry.state_of("beam", {"axis": "x" if r.x != 0 else "z", "level": "low"})
	var panel := ItemDefs.places_shape("wattle_panel")
	var out: Array = []
	for j in [-1, 1]:
		out.append([front + r * j, "post", post, "post_lo:%d" % j])
		out.append([front + r * j + up, "post", post, "post_hi:%d" % j])
		out.append([mid + r * j, "wall", Shapes.state_for(panel, Vector3(r * j)), "wall:%d" % j])
	for j in [-1, 0, 1]:
		out.append([front + r * j + up * 2, "beam", beam, "beam:%d" % j])
		var frame := "none" if j == 0 else "rafter"
		var st := BlockRegistry.state_of(roof + "_roof", {"facing": rises, "pitch": "1_1", "part": "low", "frame": frame, "corner": "none"})
		out.append([back + r * j, "roof", st, "roof_back:%d" % j])
		out.append([mid + r * j + up, "roof", st, "roof_up:%d" % j])
	return out


## The lean-to as it stands now (see DECAY_STATES): `whole_blocks` less what
## has fallen. Every piece left still rests on the ground or on a piece that
## stays: a side's upper rafter goes with its wall, a beam end with its post.
static func lean_to_blocks(s: Dictionary) -> Array:
	var whole := whole_blocks(s)
	var d := decay_of(s)
	if d <= 0:
		return whole
	var keep: int = int(s.get("side", 1))   # the side that stays up longer
	var gone: Array = _fallen_tags(d, keep)
	var out: Array = []
	for piece in whole:
		var stays: bool = _kept_when_down(piece[3], d, keep) if d >= 3 else not gone.has(piece[3])
		if stays:
			out.append(piece)
	return out


## The pieces that have come down by state `d` (1 and 2; states 3 and 4 name
## what stays instead, `_kept_when_down`).
static func _fallen_tags(d: int, keep: int) -> Array:
	var out: Array = ["roof_back:0", "roof_up:0"]
	if d >= 2:
		out.append_array(["wall:%d" % -keep, "roof_up:%d" % -keep])
	return out


## What still stands in a fallen-in lean-to (state 3: one side's posts and beam
## end, the other's lower post, the low roof pieces at the back on that side
## and the middle; state 4: one post's foot).
static func _kept_when_down(tag: String, d: int, keep: int) -> bool:
	if d >= 4:
		return tag == "post_lo:%d" % -keep
	return tag in ["post_lo:%d" % keep, "post_hi:%d" % keep, "beam:%d" % keep, "post_lo:%d" % -keep,
		"roof_back:%d" % keep, "roof_back:0"]


## The foot of the lean-to's leaf bed: the front row's middle block, the head
## one block on under the roof (laid by `stamp`, not in lean_to_blocks).
static func bed_block(s: Dictionary) -> Vector3i:
	return _base(s) + (s["fwd"] as Vector3i) * LEAN_FRONT


## The lean-to's footprint: the ground columns it stands on, at the fire's
## ground level.
static func lean_to_footprint(s: Dictionary) -> Array:
	var base := _base(s)
	var f: Vector3i = s["fwd"]
	var r := Vector3i(-f.z, 0, f.x)
	var out: Array = []
	for a in range(LEAN_FRONT, LEAN_FRONT + 3):
		for j in [-1, 0, 1]:
			out.append(base + f * a + r * j)
	return out


# --- sites ---------------------------------------------------------------------

## How many camps a world of this size gets: "count" per 512 m region.
static func target_count(w: VoxelWorld) -> int:
	var span := w.size_blocks - w.min_blocks
	var regions := maxi(1, (span.x / REGION_M) * (span.z / REGION_M))
	return int(cfg().get("count", 5)) * regions


## A camp site at (x, z), or {}: open, nearly flat grass or dirt, not too far
## from water and not on its bank, clear of trees and other camps, with room
## for the lean-to.
static func _site(gen: WorldGenerator, trees: Array, sites: Array, fx: float, fz: float, k: int, island := false) -> Dictionary:
	var c := cfg()
	var x := floori(fx)
	var z := floori(fz)
	if not gen._inside(x, z, 10):
		return {}
	var fw: Array = c.get("from_water_m", [8.0, 60.0])
	var wd := gen._wdist(x, z)
	if wd < float(fw[0]) or (wd > float(fw[1]) and not island):
		return {}   # (on an island the sea is never far, however far the shore)
	var y := gen._surface(x, z)
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			var yy := gen._surface(x + dx, z + dz)
			if absi(yy - y) > 1:
				return {}
	# Grass or dirt, whole or half-height (quarter-block terrain).
	var top := gen.gen_ground(x, y, z)
	if top != VoxelDefs.GRASS and top != VoxelDefs.DIRT:
		return {}
	var g := gen._ground(x, z)
	if g == Vector3.INF:
		return {}
	var spacing := float(c.get("spacing_m", 90.0))
	for s in sites:
		if (s["pos"] as Vector3).distance_to(g) < spacing:
			return {}
	var fwds := [Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(-1, 0, 0), Vector3i(0, 0, -1)]
	var fwd: Vector3i = fwds[int(WorldGenerator.hash3(k, 6, 0, gen.seed + SALT) * 4.0) % 4]
	var s2 := {"pos": g, "fwd": fwd, "parts": []}
	return s2 if lean_to_fits(gen, trees, s2) else {}


## True when a whole lean-to fits at site `s` ("pos" the fire's ground point,
## "fwd" toward the lean-to): its footprint on the fire's ground level with
## open air above, nothing in the way of its pieces, and clear of trees.
## Also used for the band camps' second lean-to (SettlementSites).
static func lean_to_fits(gen: WorldGenerator, trees: Array, s: Dictionary) -> bool:
	var g: Vector3 = s["pos"]
	var y := gen._surface(floori(g.x), floori(g.z))
	var clear := float(cfg().get("tree_clear_m", 3.5))
	var spots: Array = [g]
	for b in lean_to_footprint(s):
		# Same ground level as the fire, open air above it.
		if gen._surface(b.x, b.z) != y or gen.gen_block(b.x, b.y, b.z) != VoxelDefs.AIR \
				or not (VoxelDefs.solid(gen.gen_block(b.x, b.y - 1, b.z)) or gen.gen_is_half(b.x, b.y - 1, b.z)):
			return false
		spots.append(Vector3(b) + Vector3(0.5, 0, 0.5))
	for piece in whole_blocks(s):
		var pb: Vector3i = piece[0]
		if gen.gen_block(pb.x, pb.y, pb.z) != VoxelDefs.AIR:
			return false
	for p in spots:
		if GenPlacement._near_trees(gen, trees, p, clear, false) > 0:
			return false
	return true


# --- entities -----------------------------------------------------------------

static func _loot(d: Dictionary) -> Dictionary:
	var item := str(d["item"])
	var n := int(d.get("count", 1))
	var st: Dictionary
	if d.has("material"):
		st = Gathering.stack_of(item, str(d["material"]), str(d.get("condition", "")), n)
	else:
		st = Quality.make_stack(item, n)
	if d.has("q_mult") and float(st.get("q", -1.0)) >= 0.0:
		st["q"] = float(st["q"]) * float(d["q_mult"])
	if d.has("dur") and st.has("dur"):
		st["dur"] = maxi(1, int(round(float(st["dur"]) * float(d["dur"]))))
	return st


## Ground point near `p` (on the same open ground), or `p` itself.
static func _at(gen: WorldGenerator, p: Vector3) -> Vector3:
	var g := gen._ground(floori(p.x), floori(p.z), fposmod(p.x, 1.0), fposmod(p.z, 1.0))
	return p if g == Vector3.INF else g


## A part's loot for camp `k` (see "loot_vary" in data/discovery.json "camps"):
## the baseline list is what the first camp has; every other camp rolls each
## entry, so some have more (a bigger stack of what can be counted, one more of
## the rest from the extras pool at the fire) and some less (a smaller stack, or
## something lost), and the more fallen in a lean-to, the likelier. Deterministic
## from the seed and `k`.
static func loot_for(gen: WorldGenerator, s: Dictionary, k: int, part: String) -> Array:
	var base: Array = (cfg().get("loot", {}) as Dictionary).get(part, [])
	if s.get("first", false):
		return base
	var v: Dictionary = cfg().get("loot_vary", {})
	var sd: int = gen.seed + SALT
	var pi: int = PARTS.find(part) + 2   # a salt per part (the fire has -1 + 2)
	var less: float = float(v.get("less", 0.0)) + float(v.get("decay_less", 0.0)) * decay_of(s)
	var more: float = float(v.get("more", 0.0))
	var out: Array = []
	for i in base.size():
		var d: Dictionary = (base[i] as Dictionary).duplicate()
		var h := WorldGenerator.hash3(k, 30 + pi * 8 + i, 1, sd)
		var n: int = int(d.get("count", 1))
		if d.get("vary", false):
			if h < less:
				d["count"] = maxi(1, n - 1 - int(h / maxf(less, 0.0001) * float(v.get("less_max", 1))))
			elif h > 1.0 - more:
				d["count"] = n + 1 + int((h - (1.0 - more)) / maxf(more, 0.0001) * float(v.get("more_max", 2)))
		elif h < float(v.get("lost", 0.0)):
			continue   # a tool or part that someone took away
		out.append(d)
	if part == "fire":
		var pool: Array = v.get("pool", [])
		if not pool.is_empty() and WorldGenerator.hash3(k, 29, 2, sd) < float(v.get("pool_chance", 0.0)):
			var n_extra := 1 + int(WorldGenerator.hash3(k, 29, 3, sd) * float(v.get("pool_max", 2)))
			var at := int(WorldGenerator.hash3(k, 29, 4, sd) * pool.size())
			for j in mini(n_extra, pool.size()):
				out.append(pool[(at + j) % pool.size()])
	return out


## What fell from the lean-to (the "decay" "fallen" lists in data/discovery.json
## "camps", by state), lying on the lean-to's bare ground cells: the footprint
## less the cells a piece or the bed stands on.
static func _fallen_items(gen: WorldGenerator, s: Dictionary, k: int) -> Array:
	var d := decay_of(s)
	var lists: Array = (cfg().get("decay", {}) as Dictionary).get("fallen", [])
	if d <= 0 or d > lists.size():
		return []
	var base := _base(s)
	var f: Vector3i = s["fwd"]
	var taken := {}
	for piece in lean_to_blocks(s):
		var pb: Vector3i = piece[0]
		if pb.y == base.y:
			taken[Vector2i(pb.x, pb.z)] = true
	if d < 4:
		var bb := bed_block(s)
		taken[Vector2i(bb.x, bb.z)] = true
		taken[Vector2i(bb.x + f.x, bb.z + f.z)] = true
	var free: Array = []
	for b in lean_to_footprint(s):
		if not taken.has(Vector2i(b.x, b.z)):
			free.append(b)
	var out: Array = []
	if free.is_empty():
		return out
	var sd: int = gen.seed + SALT
	var list: Array = lists[d - 1]
	for i in list.size():
		var cell: Vector3i = free[int(WorldGenerator.hash3(k, 40 + i, 5, sd) * free.size())]
		var p := Vector3(cell) + Vector3(0.25 + 0.5 * WorldGenerator.hash3(k, 40 + i, 6, sd), 0, 0.25 + 0.5 * WorldGenerator.hash3(k, 40 + i, 7, sd))
		p.y = float(base.y)
		out.append(WorldGenerator._item(_loot(list[i]), _at(gen, p)))
	return out


static func _entities(gen: WorldGenerator, s: Dictionary, k: int) -> Array:
	var out: Array = []
	var g: Vector3 = s["pos"]
	var f := Vector3(s["fwd"])
	var r := Vector3(-f.z, 0, f.x)
	var parts: Array = s["parts"]
	# A cold fire pit, with what lit it lying beside.
	var pit := Fires.make_fire(g)
	pit["ash"] = 0.6
	out.append(pit)
	var i := 0
	for d in loot_for(gen, s, k, "fire"):
		out.append(WorldGenerator._item(_loot(d), _at(gen, g + r * (1.1 + 0.35 * i) - f * 0.6)))
		i += 1
	if parts.has("lean_to"):
		i = 0
		for d in loot_for(gen, s, k, "lean_to"):
			out.append(WorldGenerator._item(_loot(d), _at(gen, g + f * 2.2 + r * (2.4 + 0.4 * i))))
			i += 1
		out.append_array(_fallen_items(gen, s, k))
	if parts.has("knapping"):
		i = 0
		for d in loot_for(gen, s, k, "knapping"):
			out.append(WorldGenerator._item(_loot(d), _at(gen, g - r * (2.2 + 0.3 * i) + f * (0.3 * (i % 2)))))
			i += 1
	if parts.has("snare"):
		var sp := snare_spot(gen, g, k)
		if sp != Vector3.INF:
			out.append({"type": "trap", "kind": "snare", "pos": sp, "stack": Quality.make_stack("snare"), "kept": [],
				"rolled_h": 0.0, "catch": "", "caught_h": -1.0})
	return out


## Where the camp's snare was set: a few metres from the fire on the way down
## to water, where game walks (game trails run from cover to water).
static func snare_spot(gen: WorldGenerator, g: Vector3, k: int) -> Vector3:
	var sm: Array = cfg().get("snare_m", [6.0, 12.0])
	var best := Vector3.INF
	var bd := INF
	for a in 16:
		var ang := TAU * a / 16.0
		var dist := lerpf(float(sm[0]), float(sm[1]), WorldGenerator.hash3(k, 7, a, gen.seed + SALT))
		var px := g.x + cos(ang) * dist
		var pz := g.z + sin(ang) * dist
		var gp := gen._ground(floori(px), floori(pz), fposmod(px, 1.0), fposmod(pz, 1.0))
		if gp == Vector3.INF:
			continue
		var wd := gen._wdist(floori(px), floori(pz))
		if wd < 2.0:
			continue
		if wd < bd:
			bd = wd
			best = gp
	return best
