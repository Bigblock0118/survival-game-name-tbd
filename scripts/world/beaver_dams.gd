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
			var s := _site_at(w, gen, x, z, levels, lo)
			if not s.is_empty():
				s["r"] = r
				found.append(s)
				break
	list.append_array(found)
	if found.is_empty():
		list.append({"r": r, "none": true})   # remembered, so the region isn't searched again


## A dam site at stream column (x, z), or {} if the stream doesn't suit
## there. The stream runs along x here.
static func _site_at(w: VoxelWorld, gen: WorldGenerator, x: int, z: int, levels: PackedInt32Array, lo: int) -> Dictionary:
	var c := cfg()
	var li := x - lo
	if li < 3 or li >= levels.size() - 3:
		return {}
	var level := levels[li]
	if level < 0 or w.base_water_surface(x, z) != level:
		return {}
	for d in range(-3, 4):
		if levels[li + d] != level or w.base_water_surface(x + d, z) != level:
			return {}   # not on one of the stream's steps
	var f := w.base_flow_at(x, z)
	if absf(f.x) < 0.03:
		return {}
	if gen.biome_at(float(x), float(z)) != "lowland_forest":
		return {}
	var top := level + int(c.get("height", 1))
	var reach := int(c.get("bank_reach", 6))
	# Across the channel (along z) out to banks as high as the dam's top.
	var zs: Array[int] = []
	for way in [-1, 1]:
		var zz := z if way == 1 else z - 1
		var steps := 0
		while true:
			if steps > reach + int(c.get("max_width", 6)):
				return {}
			if w.base_water_surface(x, zz) < 0 and w.gen_height(x, zz) >= top:
				break
			if w.gen_height(x, zz) < 0:
				return {}
			zs.append(zz)
			zz += way
			steps += 1
	var wet := 0
	for zz in zs:
		if w.base_water_surface(x, zz) >= 0:
			wet += 1
	if wet > int(c.get("max_width", 6)):
		return {}
	var up := -1 if f.x > 0.0 else 1
	var dam_cols := {}
	for zz in zs:
		dam_cols[Vector2i(x, zz)] = true
	if not _holds(w, Vector2i(x + up, z), top, dam_cols, int(c.get("max_pool_cols", 4000))):
		return {}   # the water would find its way round
	var blocks: Array = []
	for zz in zs:
		for y in range(w.gen_height(x, zz) + 1, top + 1):
			blocks.append(Vector3i(x, y, zz))
	# The lodge: a 2 x 2 mound two blocks high on the bank upstream.
	var zl: int = zs.max() + 1
	var lx := x + up * int(c.get("lodge_up", 6))
	var lodge := Vector3(lx + 0.5, float(w.gen_height(lx, zl)) + 1.0, zl + 0.5)
	for dx in 2:
		for dz in 2:
			var bx := lx + dx * up
			var bz: int = zl + dz
			if w.base_water_surface(bx, bz) >= 0 or w.gen_height(bx, bz) < 0:
				continue
			var g := w.gen_height(bx, bz)
			for y in range(g + 1, g + 3):
				blocks.append(Vector3i(bx, y, bz))
	return {"x": x, "z": z, "level": level, "top": top, "up": up, "seed": Vector2i(x + up, z),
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
			var qh := w.gen_height(q.x, q.y)
			if qh >= top or w.base_water_surface(q.x, q.y) >= top:
				continue
			todo.append(q)
	return true


## Lay the dams and lodges on filled chunk columns `cols` (Vector2i; all
## when empty), as generator output (the chunks stay unmodified), and hand
## each dam that crosses water to the authority's pools (`VoxelWorld.dam_seeds`).
static func stamp(w: VoxelWorld, cols: Array = []) -> void:
	if not w.has_meta(META):
		return
	var id := BlockRegistry.id("beaver_dam")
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
			if m != VoxelDefs.AIR and m != VoxelDefs.WATER:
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
