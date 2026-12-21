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
	return out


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
		sites.append(s)
	return sites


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
static func _sites_near(w: VoxelWorld, cols: Array) -> Array:
	var all := sites_of(w)
	if cols.is_empty():
		return all
	var ix: Dictionary = w.get_meta(COL_META) if w.has_meta(COL_META) else {}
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
	w.set_meta(COL_META, ix)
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
static func lean_to_blocks(s: Dictionary) -> Array:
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
		out.append([front + r * j, "post", post])
		out.append([front + r * j + up, "post", post])
		out.append([mid + r * j, "wall", Shapes.state_for(panel, Vector3(r * j))])
	for j in [-1, 0, 1]:
		out.append([front + r * j + up * 2, "beam", beam])
		var frame := "none" if j == 0 else "rafter"
		var st := BlockRegistry.state_of(roof + "_roof", {"facing": rises, "pitch": "1_1", "part": "low", "frame": frame, "corner": "none"})
		out.append([back + r * j, "roof", st])
		out.append([mid + r * j + up, "roof", st])
	return out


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
static func _site(gen: WorldGenerator, trees: Array, sites: Array, fx: float, fz: float, k: int) -> Dictionary:
	var c := cfg()
	var w := gen.world
	var x := floori(fx)
	var z := floori(fz)
	if not gen._inside(x, z, 10):
		return {}
	var fw: Array = c.get("from_water_m", [8.0, 60.0])
	var wd := gen._wdist(x, z)
	if wd < float(fw[0]) or wd > float(fw[1]):
		return {}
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
	var clear := float(c.get("tree_clear_m", 3.5))
	var fwds := [Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(-1, 0, 0), Vector3i(0, 0, -1)]
	var fwd: Vector3i = fwds[int(WorldGenerator.hash3(k, 6, 0, gen.seed + SALT) * 4.0) % 4]
	var s2 := {"pos": g, "fwd": fwd, "parts": []}
	var spots: Array = [g]
	for b in lean_to_footprint(s2):
		# Same ground level as the fire, open air above it.
		if gen._surface(b.x, b.z) != y or gen.gen_block(b.x, b.y, b.z) != VoxelDefs.AIR \
				or not (VoxelDefs.solid(gen.gen_block(b.x, b.y - 1, b.z)) or gen.gen_is_half(b.x, b.y - 1, b.z)):
			return {}
		spots.append(Vector3(b) + Vector3(0.5, 0, 0.5))
	for piece in lean_to_blocks(s2):
		var pb: Vector3i = piece[0]
		if gen.gen_block(pb.x, pb.y, pb.z) != VoxelDefs.AIR:
			return {}
	for p in spots:
		if GenPlacement._near_trees(gen, trees, p, clear, false) > 0:
			return {}
	return s2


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


static func _entities(gen: WorldGenerator, s: Dictionary, k: int) -> Array:
	var out: Array = []
	var g: Vector3 = s["pos"]
	var f := Vector3(s["fwd"])
	var r := Vector3(-f.z, 0, f.x)
	var loot: Dictionary = cfg().get("loot", {})
	var parts: Array = s["parts"]
	# A cold fire pit, with what lit it lying beside.
	var pit := Fires.make_fire(g)
	pit["ash"] = 0.6
	out.append(pit)
	var i := 0
	for d in loot.get("fire", []):
		out.append(WorldGenerator._item(_loot(d), _at(gen, g + r * (1.1 + 0.35 * i) - f * 0.6)))
		i += 1
	if parts.has("lean_to"):
		i = 0
		for d in loot.get("lean_to", []):
			out.append(WorldGenerator._item(_loot(d), _at(gen, g + f * 2.2 + r * (2.4 + 0.4 * i))))
			i += 1
	if parts.has("knapping"):
		i = 0
		for d in loot.get("knapping", []):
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
