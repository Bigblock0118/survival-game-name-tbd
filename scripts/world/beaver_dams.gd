class_name BeaverDams
extends RefCounted
## Beaver dams (world generation phase 2; held for it by Block, first draft).
## As a region is made, some of its streams get a beaver dam where they run
## narrow through lowland forest: a wall of sticks and mud (`beaver_dam`
## blocks) across the channel, standing a block above the water, with the
## beavers' lodge (a mound of the same) on the bank upstream. The pool behind
## it is a real dam pool (`Dams`, Block chose real pools): it is filled as
## soon as the authority sees the dam, rises to the dam's top, stands still
## and spills over it, so it gives a waterwheel the same head as a dam the
## player built. Pull the dam apart (it breaks into dam sticks and mud, which
## give sticks) and the pool drains like any other. Beavers spawn around a
## lodge (`Animals`, `lodge_near`).
##
## Like the camps' lean-tos, the blocks are stamped onto filled columns
## (`stamp`, from `VoxelWorld._finish_fill`), leaving the chunk unmodified,
## and the sites are found again from the seed when a region is made, so
## nothing is saved but the pool (in `GameAuthority.dams`) and blocks the
## player changed. Numbers: data/survival.json "water" "dams" "beaver".

const META := "beaver_dams"


static func cfg() -> Dictionary:
	var d: Dictionary = GameData.survival_cfg("water").get("dams", {})
	return d.get("beaver", {})


## Every site found so far: [{"r", "x", "z", "level", "top", "up", "seed":
## Vector2i (the upstream water column the pool starts from), "blocks":
## [Vector3i, ...], "lodge": Vector3 (the lodge's foot)}].
static func sites_of(w: VoxelWorld) -> Array:
	if not w.has_meta(META):
		w.set_meta(META, [])
	return w.get_meta(META)


## Find region r's beaver dams (once) from its streams and column data.
static func place_region(w: VoxelWorld, r: Vector2i) -> void:
	var list := sites_of(w)
	for s in list:
		if s["r"] == r:
			return
	var gen := w.gen
	if gen == null:
		return
	var c := cfg()
	var chance := float(c.get("chance", 0.6))
	var margin := int(c.get("end_margin", 30))
	var noise: FastNoiseLite = gen._net_noises()["stream"]
	var salt := r.x * 7919 + r.y * 104729
	var k := 0
	var found: Array = []
	for st in gen._streams_of(r):
		k += 1
		if WorldGenerator.hash3(k, 61, salt, gen.seed) > chance:
			continue
		var x0 := int(st["x0"]) + margin
		var x1 := int(st["x1"]) - margin
		var n := x1 - x0
		if n <= 0:
			continue
		var start := int(WorldGenerator.hash3(k, 62, salt, gen.seed) * float(n))
		var levels: PackedInt32Array = st["levels"]
		var lo := int(st["lo"])
		for i in range(0, n, 3):
			var x := x0 + (start + i) % n
			var z := floori(WorldGenerator.stream_z(float(x), float(st["z0"]), float(st["phase"]), noise))
			var s := _site_at(w, gen, x, z, levels, lo, true)
			if not s.is_empty():
				s["r"] = r
				found.append(s)
				break
	# Drainage basin streams (any direction): the ones rising in this region.
	var rr := Rect2(r.x * WorldGenerator.REGION, r.y * WorldGenerator.REGION, WorldGenerator.REGION, WorldGenerator.REGION)
	for ch in gen._chans_of(r):
		if int(ch["kind"]) != Basins.STREAM:
			continue
		var pts: PackedVector2Array = ch["pts"]
		if not rr.has_point(pts[0]):
			continue
		k += 1
		if WorldGenerator.hash3(k, 61, salt, gen.seed) > chance:
			continue
		var i0 := int(margin / Basins.STEP)
		var n := pts.size() - 2 * i0
		if n <= 0:
			continue
		var start := int(WorldGenerator.hash3(k, 62, salt, gen.seed) * float(n))
		for i in n:
			var p := pts[i0 + (start + i) % n]
			if not rr.grow(-16.0).has_point(p):
				continue   # only where the region's own column data is
			var d := pts[mini(i0 + (start + i) % n + 1, pts.size() - 1)] - pts[maxi(i0 + (start + i) % n - 1, 0)]
			var s := _site_at(w, gen, floori(p.x), floori(p.y), PackedInt32Array(), 0, absf(d.x) >= absf(d.y))
			if not s.is_empty():
				s["r"] = r
				found.append(s)
				break
	list.append_array(found)
	if found.is_empty():
		list.append({"r": r, "none": true})   # remembered, so the region isn't searched again


## A dam site at stream column (x, z), or {} if the stream doesn't suit
## there. The stream runs along x here when `along_x`, else along z (the
## dam then spans x); `levels` (indexed by x - lo) only for a strip stream.
static func _site_at(w: VoxelWorld, gen: WorldGenerator, x0: int, z0: int, levels: PackedInt32Array, lo: int, along_x: bool) -> Dictionary:
	# Work in (u, v): u along the stream, v across it.
	var at := func(u: int, v: int) -> Vector2i:
		return Vector2i(u, v) if along_x else Vector2i(v, u)
	var u0 := x0 if along_x else z0
	var v0 := z0 if along_x else x0
	var c := cfg()
	var level := w.base_water_surface(x0, z0)
	if not levels.is_empty():
		var li := x0 - lo
		if li < 3 or li >= levels.size() - 3:
			return {}
		level = levels[li]
	if level < 0 or w.base_water_surface(x0, z0) != level:
		return {}
	for d in range(-3, 4):
		var q: Vector2i = at.call(u0 + d, v0)
		if (not levels.is_empty() and levels[x0 - lo + d] != level) or w.base_water_surface(q.x, q.y) != level:
			return {}   # not on one of the stream's steps
	var f := w.base_flow_at(x0, z0)
	var fu := f.x if along_x else f.y
	if absf(fu) < 0.03:
		return {}
	if not gen.biome_at(float(x0), float(z0)) in ["lowland_forest", "wildwood", "mixed_forest", "taiga"]:
		return {}
	var top := level + int(c.get("height", 1))
	var reach := int(c.get("bank_reach", 6))
	var gh := func(u: int, v: int) -> int:
		var q: Vector2i = at.call(u, v)
		return w.gen_height(q.x, q.y)
	var ws := func(u: int, v: int) -> int:
		var q: Vector2i = at.call(u, v)
		return w.base_water_surface(q.x, q.y)
	var walls := func(u: int, v: int) -> bool:
		var q: Vector2i = at.call(u, v)
		return bank_holds(w, q, top)
	# Across the channel out to banks as high as the dam's top (whole blocks:
	# the dam runs on over a half-height bank top, packed into it).
	var vs: Array[int] = []
	for way in [-1, 1]:
		var vv := v0 if way == 1 else v0 - 1
		var steps := 0
		while true:
			if steps > reach + int(c.get("max_width", 6)):
				return {}
			if int(ws.call(u0, vv)) < 0 and bool(walls.call(u0, vv)):
				break
			if int(gh.call(u0, vv)) < 0:
				return {}
			vs.append(vv)
			vv += way
			steps += 1
	var wet := 0
	for vv in vs:
		if int(ws.call(u0, vv)) >= 0:
			wet += 1
	if wet > int(c.get("max_width", 6)):
		return {}
	var up := -1 if fu > 0.0 else 1
	var dam_cols := {}
	for vv in vs:
		dam_cols[at.call(u0, vv)] = true
	var seed_col: Vector2i = at.call(u0 + up, v0)
	if not _holds(w, seed_col, top, dam_cols, int(c.get("max_pool_cols", 4000))):
		return {}   # the water would find its way round
	var blocks: Array = []
	for vv in vs:
		var q: Vector2i = at.call(u0, vv)
		var g := w.gen_height(q.x, q.y)
		if g == top:
			blocks.append(Vector3i(q.x, top, q.y))   # a half-height bank top, filled up
		for y in range(g + 1, top + 1):
			blocks.append(Vector3i(q.x, y, q.y))
	# The lodge: a 2 x 2 mound two blocks high on the bank upstream.
	var vl: int = vs.max() + 1
	var ul := u0 + up * int(c.get("lodge_up", 6))
	var lq: Vector2i = at.call(ul, vl)
	var lodge := Vector3(lq.x + 0.5, float(w.gen_height(lq.x, lq.y)) + 1.0, lq.y + 0.5)
	for du in 2:
		for dv in 2:
			var q: Vector2i = at.call(ul + du * up, vl + dv)
			if w.base_water_surface(q.x, q.y) >= 0 or w.gen_height(q.x, q.y) < 0:
				continue
			var g := w.gen_height(q.x, q.y)
			for y in range(g + 1, g + 3):
				blocks.append(Vector3i(q.x, y, q.y))
	return {"x": x0, "z": z0, "level": level, "top": top, "up": up, "seed": seed_col,
		"blocks": blocks, "lodge": lodge}


## Would a pool at height `top` from column `from` hold behind the dam
## columns? A flood over the generator's column data (no blocks read): it
## spreads over ground lower than `top` and fails where the block under the
## water would be open air (the water runs off) or past `cap` columns.
static func _holds(w: VoxelWorld, from: Vector2i, top: int, dam_cols: Dictionary, cap: int) -> bool:
	var seen := {from: true}
	var todo: Array[Vector2i] = [from]
	var n := 0
	while not todo.is_empty():
		var p: Vector2i = todo.pop_back()
		var h := w.gen_height(p.x, p.y)
		if h < 0:
			return false
		var ws := w.base_water_surface(p.x, p.y)
		if h < top - 1 and ws < top - 1:
			return false
		n += 1
		if n > cap:
			return false
		for d in Dams.SIDES:
			var q: Vector2i = p + d
			if seen.has(q) or dam_cols.has(q):
				continue
			seen[q] = true
			if bank_holds(w, q, top) or w.base_water_surface(q.x, q.y) >= top:
				continue
			todo.append(q)
	return true


## Does the generator's ground of column q stand to the top of block `top`,
## so a pool at that height stops at it? A half-height top at `top` doesn't:
## water fills its open upper half and runs on (WaterFlow, `Dams._open`).
static func bank_holds(w: VoxelWorld, q: Vector2i, top: int) -> bool:
	var h := w.gen_height(q.x, q.y)
	if h > top:
		return true
	return h == top and not w.gen.gen_is_half(q.x, top, q.y)


## Lay the dams and lodges on filled chunk columns `cols` (Vector2i; all
## when empty), as generator output (the chunks stay unmodified), and hand
## each dam that crosses water to the authority's pools (`VoxelWorld.dam_seeds`).
static func stamp(w: VoxelWorld, cols: Array = []) -> void:
	if not w.has_meta(META):
		return
	var id := BlockRegistry.id("beaver_dam")
	# Generator output, not a player's edit: no water flow or dam checks
	# (the pond comes from `dam_seeds`). Logged as edits, a dam laid at the
	# edge of new land had water flow fill the chunk columns beside it on
	# this thread, a frame at a time (the spike pass, 2026-12-23).
	var quiet := w.quiet_edits
	w.quiet_edits = true
	for s in sites_of(w):
		if s.has("none"):
			continue
		var laid := false
		for b in s["blocks"]:
			var v: Vector3i = b
			if not cols.is_empty() and not cols.has(Vector2i(v.x >> 4, v.z >> 4)):
				continue
			if not w.in_bounds_block(v.x, v.y, v.z):
				continue
			var m := w.get_block(v.x, v.y, v.z)
			if m == VoxelDefs.SUBDIV and w.is_half_block(v.x, v.y, v.z) and not w.is_wet_half(v.x, v.y, v.z):
				pass   # a half-height bank top the dam is packed into
			elif m != VoxelDefs.AIR and m != VoxelDefs.WATER:
				continue
			# Built on whole ground: a half-height block under it is filled up.
			# Generator output: a chunk the player (or a pool) changed stays
			# changed, one that wasn't stays unchanged.
			if w.is_half_block(v.x, v.y - 1, v.z):
				var below := w.chunk_at(Vector3i(v.x >> 4, (v.y - 1) >> 4, v.z >> 4))
				var was_b := below.modified
				w.set_block(v.x, v.y - 1, v.z, w.ground_block(v.x, v.y - 1, v.z))
				below.modified = was_b
			var ch := w.chunk_at(Vector3i(v.x >> 4, v.y >> 4, v.z >> 4))
			var was := ch.modified
			w.set_block(v.x, v.y, v.z, id)
			ch.modified = was
			laid = true
		if laid:
			w.dam_seeds.append(s["seed"])
	w.quiet_edits = quiet


## The nearest lodge within `m` metres of `pos` (for spawning beavers), or null.
static func lodge_near(w: VoxelWorld, pos: Vector3, m: float) -> Variant:
	var best: Variant = null
	var bd := m
	for s in sites_of(w):
		if s.has("none"):
			continue
		var l: Vector3 = s["lodge"]
		var d := Vector2(l.x - pos.x, l.z - pos.z).length()
		if d <= bd:
			bd = d
			best = l
	return best
