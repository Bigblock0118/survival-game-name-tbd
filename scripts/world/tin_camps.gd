class_name TinCamps
extends RefCounted
## The old tinners' camp on a granite moor (Block, 2026-12-28: "Old tinners'
## camp you repair"; docs/roadmap/tin-expedition.md, docs/design/tin-camp.md):
## where people washed tin from a moor stream long ago. What is left is
##   the hut: a mossy dry stone footing under a wall of turf, slumped lower in
##     places, its door toward the stream, its roof poles fallen in and a cold
##     hearth and an old heather bed inside;
##   the trough: a long washing trough standing in the stream, choked with
##     gravel, some of its boards gone (TinTroughs), which a player mends;
##   the diggings: a dug-over hollow of bare gravel beside the stream with
##     heaps of washed stones.
## The hut is made of ordinary blocks: its walls are built up again and roofed
## with the pieces every other house uses.
##
## One stands on each granite dome (Geology.dome_of), or none where no place
## fits. WorldGenerator calls `place_region` as it finishes each region outside
## the first map, after the old work sites; the search (`find_some`) is spread
## over frames while playing. Its blocks
## are laid by `stamp` as each chunk column fills, as generator output; the
## trough, the hearth and what lies about are generated entities. Sites are in
## the world's meta (not saved: the same seed finds them again). Numbers, loot
## and texts in data/discovery.json "tin_camp".

const SALT := 11807
const META := "tin_camp_list"
const COLS_META := "tin_camp_cols"
## The search: a place every STEP_M metres, EDGE metres inside the region,
## STRIDE (a prime) places on from one to the next so it goes all over.
const STEP_M := 3
const EDGE := 26
const STRIDE := 7919
## Journal keys: come upon, and the trough mended.
const FOUND := "tin_camp:found"
const MENDED := "tin_camp:mended"


static func cfg() -> Dictionary:
	return GameData.discovery().get("tin_camp", {})


## What is wrong with discovery.json "tin_camp" (GameData's startup check).
static func data_errors(c: Dictionary, items: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if c.is_empty():
		return out
	for d in c.get("loot", []):
		if typeof(d) != TYPE_DICTIONARY or not items.has(str(d.get("item", ""))):
			out.append("discovery.json: tin_camp loot names an unknown item")
	if not items.has(str(c.get("bed", ""))):
		out.append("discovery.json: tin_camp bed must be a known item")
	for b in [str(c.get("footing", "")), str(c.get("turf", "")), str(c.get("turf", "")) + "_half"]:
		if BlockRegistry.id(b) <= 0:
			out.append("discovery.json: tin_camp names an unknown block %s" % b)
	if str(c.get("found", "")) == "" or not str(c.get("page", "")).begins_with("entry:"):
		out.append("discovery.json: tin_camp needs a found text and an entry: page")
	return out


## [{"pos": Vector3 the hut's middle on the ground, "y0": the first block level
## above its floor, "fwd": Vector3i from the hut toward the stream, "trough":
## {"pos", "dir" (Vector2 downstream), "bed" (Vector2i column), "bed_y"},
## "dig": Vector2i the middle of the diggings, "blocks": [[Vector3i, what]],
## "bed": Vector3i the foot of the heather bed, "tin": the stream bed's
## richness there}], set by `place_region`.
static func sites_of(w: VoxelWorld) -> Array:
	return w.get_meta(META, [])


static func reset(w: VoxelWorld) -> void:
	w.set_meta(META, [])
	w.set_meta(COLS_META, {})


# --- placing a region's camp ----------------------------------------------------

## The search for region r's camp, for `find_some` ({} where there is no
## granite dome, so nothing to look for).
static func find_begin(gen: WorldGenerator, r: Vector2i) -> Dictionary:
	if cfg().is_empty() or WorldGenerator.in_first_map(r):
		return {}
	var dome := Geology.dome_of(r.x, r.y, gen.seed)
	return {} if dome.is_empty() else {"r": r, "dome": dome, "i": 0, "found": 0, "best": {}}


## Look on for about `budget_ms` (to the end when < 0); true when done, the
## place found in st["best"]. Every STEP_M metres round the dome is looked at
## in an order from the seed, until "pick_of" level places on the heath have
## been found: of all that fit, the one with the most tin in its stream is
## taken, a place off the heath or cut into a slope counting for less.
static func find_some(gen: WorldGenerator, st: Dictionary, trees: Array, budget_ms: float) -> bool:
	if st.is_empty():
		return true
	var c := cfg()
	var r: Vector2i = st["r"]
	var dome: PackedFloat32Array = st["dome"]
	var lo := r * WorldGenerator.REGION + Vector2i.ONE * EDGE
	var side := (WorldGenerator.REGION - 2 * EDGE) / STEP_M
	var total := side * side
	var first := int(_roll(gen, r.x, r.y) * float(total))
	var reach := dome[2] * float(c.get("within", 1.25))
	var fw: Array = c.get("from_water_m", [8.0, 13.0])
	var t0 := Time.get_ticks_usec()
	var i: int = st["i"]
	while i < total and int(st["found"]) < int(c.get("pick_of", 5)):
		if budget_ms >= 0.0 and i > int(st["i"]) and (i & 15) == 15 and (Time.get_ticks_usec() - t0) / 1000.0 >= budget_ms:
			st["i"] = i
			return false
		var k := (first + i * STRIDE) % total
		i += 1
		var x := lo.x + (k % side) * STEP_M
		var z := lo.y + (k / side) * STEP_M
		var wd := gen._wdist(x, z)
		if wd < float(fw[0]) or wd > float(fw[1]) or Vector2(x - dome[0], z - dome[1]).length() > reach:
			continue
		var s := _site_at(gen, r, trees, x, z)
		if s.is_empty():
			continue
		if int(s["lean"]) <= 1 and bool(s["moor"]):
			st["found"] = int(st["found"]) + 1
		if (st["best"] as Dictionary).is_empty() or _worth(s) > _worth(st["best"]):
			st["best"] = s
	st["i"] = i
	return true


static func _worth(s: Dictionary) -> float:
	return float(s["tin"]) + (float(cfg().get("moor_worth", 0.5)) if bool(s["moor"]) else 0.0) - float(cfg().get("slope_cost", 0.2)) * float(maxi(0, int(s["lean"]) - 1))


## Region r's tin camp, if a granite dome lies in it: its place (from a search
## already done, `st`, or looked for now), added to the world's, and its
## entities. Plants and loose things that `by_col` ({chunk column: [entity]})
## already has where it stands are taken out.
static func place_region(gen: WorldGenerator, r: Vector2i, trees: Array, by_col := {}, st := {}) -> Array:
	if st.is_empty():
		st = find_begin(gen, r)
	find_some(gen, st, trees, -1.0)
	var s: Dictionary = st.get("best", {})
	if s.is_empty():
		return []
	s["blocks"] = _blocks(gen, s)
	var w := gen.world
	var all: Array = sites_of(w)
	all.append(s)
	_index(w, all.size() - 1, s)
	w.set_meta(META, all)
	_clear(by_col, s)
	return _entities(gen, s)


static func _roll(gen: WorldGenerator, a: int, b: int, c := 0) -> float:
	return WorldGenerator.hash3(a, b, c, gen.seed + SALT)


## A camp with its hut round column (x, z), or {} where one doesn't fit.
static func _site_at(gen: WorldGenerator, r: Vector2i, trees: Array, x: int, z: int) -> Dictionary:
	var c := cfg()
	if not _open_ground(gen.gen_ground(x, gen._surface(x, z), z)):
		return {}
	var tr := _trough_at(gen, x, z)
	if tr.is_empty():
		return {}
	var to := Vector2(float((tr["bed"] as Vector2i).x - x), float((tr["bed"] as Vector2i).y - z))
	var fwd := Vector3i(signi(roundi(to.x)), 0, 0) if absf(to.x) > absf(to.y) else Vector3i(0, 0, signi(roundi(to.y)))
	var y := gen._surface(x, z)
	# The hut's ground: open, dry and close to level.
	var most := int(c.get("lean", 2))
	var lean := 0
	for q in _footprint(x, z, fwd):
		var h := gen._surface(q.x, q.y)
		lean = maxi(lean, absi(h - y))
		if lean > most or not _open_ground(gen.gen_ground(q.x, h, q.y)) or gen.gen_block(q.x, h + 1, q.y) != VoxelDefs.AIR:
			return {}
	var pos := Vector3(x + 0.5, y + 1.0, z + 0.5)
	if _too_close(gen, r, pos) or GenPlacement._near_trees(gen, trees, pos, float(c.get("tree_clear_m", 7.0)), false) > 0:
		return {}
	var tin := Panning.tin_richness(gen.world, (tr["bed"] as Vector2i).x, (tr["bed"] as Vector2i).y)
	if tin < float(c.get("min_tin", 0.2)):
		return {}
	var s := {"pos": pos, "y0": y + 1, "fwd": fwd, "trough": tr, "tin": tin, "lean": lean, "moor": gen.gen_ground(x, y, z) != VoxelDefs.GRASS, "blocks": []}
	s["dig"] = _dig_at(gen, s)
	return s


## The columns of the hut (7 along its front, 6 deep, the door on the side
## fwd looks to), its corners first (a slope shows there soonest).
static func _footprint(x: int, z: int, fwd: Vector3i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c in [[-3, -3], [3, 2], [-3, 2], [3, -3]]:
		out.append(_at(x, z, fwd, int(c[0]), int(c[1])))
	for v in range(-3, 3):
		for u in range(-3, 4):
			if absi(u) != 3 or (v != -3 and v != 2):
				out.append(_at(x, z, fwd, u, v))
	return out


## Column of the hut's own (u along the front, v toward the stream).
static func _at(x: int, z: int, fwd: Vector3i, u: int, v: int) -> Vector2i:
	return Vector2i(x + fwd.x * v - fwd.z * u, z + fwd.z * v + fwd.x * u)


static func _open_ground(b: int) -> bool:
	return b == BlockRegistry.id("heath") or b == VoxelDefs.GRASS or b == VoxelDefs.DIRT or b == BlockRegistry.id("peat")


## Too near this region's own camps or old work sites (ruins keep clear of it; only the
## region's own count, so it comes out the same whichever were made before).
static func _too_close(gen: WorldGenerator, r: Vector2i, g: Vector3) -> bool:
	var spacing := float(cfg().get("spacing_m", 40.0))
	for list in [Camps.sites_of(gen.world), OldSites.sites_of(gen.world)]:
		for s in list:
			var p: Vector3 = s["pos"]
			if Vector2i(floori(p.x / WorldGenerator.REGION), floori(p.z / WorldGenerator.REGION)) == r and p.distance_to(g) < spacing:
				return true
	return false


## The trough's place in the stream by column (x, z): walk toward the water
## (down the generator's distance to it) until well inside its near edge, where
## it runs and has water under the trough's whole length; {} where it doesn't.
static func _trough_at(gen: WorldGenerator, x: int, z: int) -> Dictionary:
	var w := gen.world
	var c := cfg()
	var at := Vector2i(x, z)
	var wd := gen._wdist(x, z)
	var inside := float(c.get("trough_in", 1.0))
	for i in int(c.get("trough_reach", 16)):
		if wd <= inside:
			break
		var from := at
		for dz in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				var d := gen._wdist(from.x + dx, from.y + dz)
				if d < wd:
					wd = d
					at = from + Vector2i(dx, dz)
		if at == from:
			return {}
	if wd > inside:
		return {}
	var flow := w.base_flow_at(at.x, at.y)
	var top := w.base_water_surface(at.x, at.y)
	if top < 0 or flow.length() < float(c.get("min_flow", 0.15)):
		return {}
	var dir := flow.normalized()
	for k in range(-2, 3):
		for side in [-0.4, 0.4]:
			var p := Vector2(at.x + 0.5, at.y + 0.5) + dir * TinTroughs.LENGTH * 0.25 * float(k) + Vector2(-dir.y, dir.x) * float(side)
			var qx := floori(p.x)
			var qz := floori(p.y)
			if w.base_water_surface(qx, qz) != top or top - gen._surface(qx, qz) > int(c.get("max_depth", 2)):
				return {}
	var h := gen._surface(at.x, at.y)
	var bed_y := float(h) + (0.5 if gen.gen_is_half(at.x, h, at.y) else 1.0)
	var y := float(top) + 1.0 - ChunkMesher.WATER_DROP - TinTroughs.SUNK
	return {"pos": Vector3(at.x + 0.5, y, at.y + 0.5), "dir": dir, "bed": at, "bed_y": bed_y, "top": top}


## The middle of the diggings: beside the hut along the stream, on whichever
## side has more dry ground to dig over.
static func _dig_at(gen: WorldGenerator, s: Dictionary) -> Vector2i:
	var g: Vector3 = s["pos"]
	var best := Vector2i.ZERO
	var most := -1
	for u in [8, -8, 7, -7]:
		var q := _at(floori(g.x), floori(g.z), s["fwd"], u, 2)
		var n := _dig_cols(gen, s, q).size()
		if n > most:
			most = n
			best = q
	return best


## The columns dug over round `mid`: a ragged round patch of open ground, clear
## of the hut and above the stream.
static func _dig_cols(gen: WorldGenerator, s: Dictionary, mid: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var rad := float(cfg().get("dig_m", 3.8))
	var top: int = (s["trough"] as Dictionary)["top"]
	var y0: int = s["y0"]
	for dz in range(-5, 6):
		for dx in range(-5, 6):
			var q := mid + Vector2i(dx, dz)
			if Vector2(dx, dz).length() > rad + (_roll(gen, q.x, q.y, 900) - 0.5) * 1.6:
				continue
			var h := gen._surface(q.x, q.y)
			if h <= top or absi(h + 1 - y0) > 2 or gen._wdist(q.x, q.y) < 3.6 or gen.gen_block(q.x, h + 1, q.y) != VoxelDefs.AIR:
				continue
			if _open_ground(gen.gen_ground(q.x, h, q.y)):
				out.append(q)
	return out


## The camp's blocks, in the order `stamp` lays them: [block, what], `what`
## one of "floor" (the ground made level up to this whole block, open above),
## "found" (the same, but where the ground falls away the footing's stone goes
## down to it), "dug" (the ground's top dug away half a block, gravel showing), a block's
## name, or a block's name with "_half" for its half-height form.
static func _blocks(gen: WorldGenerator, s: Dictionary) -> Array:
	var c := cfg()
	var g: Vector3 = s["pos"]
	var x := floori(g.x)
	var z := floori(g.z)
	var y0: int = s["y0"]
	var fwd: Vector3i = s["fwd"]
	var foot := str(c.get("footing", "moss_packed_dry_stone_granite"))
	var turf := str(c.get("turf", "heath"))
	var out: Array = []
	for v in range(-3, 3):
		for u in range(-3, 4):
			var q := _at(x, z, fwd, u, v)
			var edge := absi(u) == 3 or v == -3 or v == 2
			if not edge or (u == 0 and v == 2):
				out.append([Vector3i(q.x, y0 - 1, q.y), "floor"])
				continue   # inside, or the doorway
			out.append([Vector3i(q.x, y0 - 1, q.y), "found"])
			out.append([Vector3i(q.x, y0, q.y), foot])
			# The turf above it: whole, slumped to half, or gone.
			var left := _roll(gen, q.x, q.y, 901)
			if left < float(c.get("turf_whole", 0.4)):
				out.append([Vector3i(q.x, y0 + 1, q.y), turf])
			elif left < float(c.get("turf_left", 0.75)):
				out.append([Vector3i(q.x, y0 + 1, q.y), turf + "_half"])
	s["bed"] = _cell(_at(x, z, fwd, -2, -1), y0)
	# The diggings, and the heaps of washed stones round them.
	var mid: Vector2i = s["dig"]
	var cols := _dig_cols(gen, s, mid)
	var heaps := {}
	for i in int(c.get("heaps", 4)):
		var ang := (float(i) + _roll(gen, mid.x, i, 902)) * TAU / float(int(c.get("heaps", 4)))
		var h := mid + Vector2i(roundi(cos(ang) * 2.6), roundi(sin(ang) * 2.6))
		if cols.has(h):
			heaps[h] = true
	# The hut's own ground is never dug or heaped over.
	var hut := {}
	for b in out:
		hut[Vector2i(b[0].x, b[0].z)] = true
	for q in cols:
		if hut.has(q):
			continue
		var h := gen._surface(q.x, q.y)
		var beside := false
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			beside = beside or heaps.has(q + d)
		if heaps.has(q):
			out.append([Vector3i(q.x, h, q.y), "gravel"])
			out.append([Vector3i(q.x, h + 1, q.y), "loose_gravel"])
		elif beside:
			# The heap's skirt, half a block high.
			out.append([Vector3i(q.x, h, q.y), "gravel"])
			if _roll(gen, q.x, q.y, 904) < 0.75:
				out.append([Vector3i(q.x, h + 1, q.y), "gravel_half"])
		else:
			out.append([Vector3i(q.x, h, q.y), "dug"])
	return out


static func _cell(q: Vector2i, y: int) -> Vector3i:
	return Vector3i(q.x, y, q.y)


## Note the chunk columns a camp's blocks reach, for `stamp`.
static func _index(w: VoxelWorld, i: int, s: Dictionary) -> void:
	var m: Dictionary = w.get_meta(COLS_META) if w.has_meta(COLS_META) else {}
	for pair in s["blocks"]:
		var b: Vector3i = pair[0]
		var cc := Vector2i(b.x >> 4, b.z >> 4)
		if not m.has(cc):
			m[cc] = []
		if not (m[cc] as Array).has(i):
			(m[cc] as Array).append(i)
	w.set_meta(COLS_META, m)


## Take the plants and loose things already put where the camp stands out of
## the region's lists (its place is clear of trees).
static func _clear(by_col: Dictionary, s: Dictionary) -> void:
	var taken := {}
	for pair in s["blocks"]:
		var b: Vector3i = pair[0]
		taken[Vector2i(b.x, b.z)] = true
	var cols := {}
	for q: Vector2i in taken:
		cols[Vector2i(q.x >> 4, q.y >> 4)] = true
	for cc in cols:
		if not by_col.has(cc):
			continue
		var kept: Array = []
		for e in by_col[cc]:
			var p: Vector3 = e["pos"]
			if str(e["type"]) == "tree" or not taken.has(Vector2i(floori(p.x), floori(p.z))):
				kept.append(e)
		by_col[cc] = kept


# --- standing blocks -----------------------------------------------------------

## Lay the camps' blocks reaching into chunk columns `cols` (all when empty), as
## generator output. Called by VoxelWorld as each chunk column fills.
static func stamp(w: VoxelWorld, cols: Array = []) -> void:
	if not w.has_meta(META):
		return
	var all := sites_of(w)
	var which: Array = []
	if cols.is_empty():
		which = range(all.size())
	else:
		var m: Dictionary = w.get_meta(COLS_META) if w.has_meta(COLS_META) else {}
		for cc in cols:
			for i in m.get(cc, []):
				if not which.has(i):
					which.append(i)
	for i in which:
		var s: Dictionary = all[int(i)]
		for pair in s["blocks"]:
			var b: Vector3i = pair[0]
			if cols.is_empty() or cols.has(Vector2i(b.x >> 4, b.z >> 4)):
				_lay(w, b, str(pair[1]))
		Shapes.stamp_generated(w, s["bed"], str(cfg().get("bed", "heather_bedding")), -Vector3(s["fwd"]), cols)


static func _lay(w: VoxelWorld, b: Vector3i, what: String) -> void:
	match what:
		"floor", "found":
			# Level: whole ground up to b, nothing standing above it.
			var y := b.y
			while y > b.y - 5 and (w.get_block(b.x, y, b.z) == VoxelDefs.AIR or w.is_half_block(b.x, y, b.z)):
				var fill := VoxelDefs.DIRT
				if what == "found" and w.get_block(b.x, y, b.z) == VoxelDefs.AIR:
					fill = BlockRegistry.id(str(cfg().get("footing", "")))
				_put(w, Vector3i(b.x, y, b.z), fill)
				y -= 1
			for up in range(1, 4):
				if w.get_block(b.x, b.y + up, b.z) != VoxelDefs.AIR:
					_put(w, Vector3i(b.x, b.y + up, b.z), VoxelDefs.AIR)
		"dug":
			if w.is_half_block(b.x, b.y, b.z):
				_put(w, b, VoxelDefs.AIR)
				_put(w, b + Vector3i.DOWN, BlockRegistry.id("gravel"))
			else:
				_put(w, b, BlockRegistry.id("gravel_half"))
		_:
			_put(w, b, BlockRegistry.id(what))


static func _put(w: VoxelWorld, b: Vector3i, state: int) -> void:
	if state < 0 or not w.in_bounds_block(b.x, b.y, b.z):
		return
	w.set_block(b.x, b.y, b.z, state)
	w.chunk_at(Vector3i(b.x >> 4, b.y >> 4, b.z >> 4)).modified = false   # generator output


# --- what lies about -----------------------------------------------------------

## The camp's entities: the silted trough, the cold hearth, the fallen roof
## poles and what the tinners left.
static func _entities(gen: WorldGenerator, s: Dictionary) -> Array:
	var c := cfg()
	var g: Vector3 = s["pos"]
	var fwd: Vector3i = s["fwd"]
	var y0: float = float(int(s["y0"]))
	var out: Array = [TinTroughs.make(s["trough"])]
	var pit := Fires.make_fire(Vector3(g.x, y0, g.z))
	pit["ash"] = float(c.get("ash", 0.4))
	out.append(pit)
	# Round the hearth, clear of it, the bed and the doorway: [u, v] in the hut.
	var spots: Array = [[1.6, -1.4], [1.9, 0.6], [-1.6, 0.9], [0.9, -1.7], [2.0, -0.4], [-0.6, -1.8]]
	var i := 0
	for d: Dictionary in c.get("loot", []):
		i += 1
		if d.has("chance") and _roll(gen, floori(g.x), floori(g.z), 910 + i) >= float(d["chance"]):
			continue
		var p: Vector3
		if str(d.get("at", "hut")) == "dig":
			var mid: Vector2i = s["dig"]
			p = Vector3(mid.x + 0.5, y0, mid.y + 0.5)
			p = Vector3(p.x, _dug_top(gen, s, mid), p.z)
		else:
			var sp: Array = spots[(i - 1) % spots.size()]
			p = Vector3(g.x + fwd.x * float(sp[1]) - fwd.z * float(sp[0]), y0, g.z + fwd.z * float(sp[1]) + fwd.x * float(sp[0]))
		out.append(WorldGenerator._item(Camps._loot(d), p))
	return out


## The ground's top at a column of the diggings once `stamp` has dug it.
static func _dug_top(gen: WorldGenerator, s: Dictionary, q: Vector2i) -> float:
	var top := gen._top_of(q.x, gen._surface(q.x, q.y), q.y)
	for pair in s["blocks"]:
		var b: Vector3i = pair[0]
		if Vector2i(b.x, b.z) != q:
			continue
		match str(pair[1]):
			"dug":
				top -= 0.5
			"gravel_half":
				top = float(b.y) + 0.5
			_:
				top = float(b.y) + 1.0
	return top


# --- finding it ------------------------------------------------------------------

## Called from Journal.step: walking up to a camp notes it once and marks it on
## every map you carry.
static func step(a: GameAuthority, pid: int) -> void:
	var pos: Vector3 = a.players[pid]["pos"]
	var c := cfg()
	for s in sites_of(a.world):
		var g: Vector3 = s["pos"]
		if Vector2(g.x - pos.x, g.z - pos.z).length() > float(c.get("find_m", 14.0)) or absf(g.y - pos.y) > 8.0:
			continue
		if Journal.note(a, pid, FOUND):
			a.feedback.emit(pid, str(c.get("found", "")))
		var marked := Maps.mark_place(a, pid, site_key(s), g, str(c.get("map_sign", "tin_camp")), str(c.get("map_name", "Old tin camp")))
		if not marked.is_empty():
			a.feedback.emit(pid, str(c.get("map_marked", "You mark the %s on your %s.")) % [str(c.get("map_name", "Old tin camp")).to_lower(), " and ".join(marked)])


## A camp's own key on maps: where it stands, so the same camp is one sign.
static func site_key(s: Dictionary) -> String:
	var g: Vector3 = s["pos"]
	return "tin_camp:%d,%d" % [floori(g.x), floori(g.z)]


## The journal line for a tin camp key ("found", "mended"), with a link to the
## guide page.
static func journal_text(id: String) -> String:
	var texts: Dictionary = cfg().get("journal", {})
	return "%s (%s)" % [str(texts.get(id, id)), GuideBook.link(str(cfg().get("page", "")), str(cfg().get("link", "the old tin camp")))]
