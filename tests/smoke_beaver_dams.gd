extends RefCounted
## Smoke checks for beaver dams (world generation phase 2; BeaverDams on the
## dam pools Block chose). Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- beaver dams")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var dam := BlockRegistry.id("beaver_dam")
	var debris := BlockRegistry.id("beaver_dam_debris")
	t.check(VoxelDefs.breaks_to(dam) == debris and VoxelDefs.cell_yield(debris) == "stick",
		"a beaver dam breaks into dam sticks and mud, which give sticks")
	t.check(VoxelDefs.solid(dam) and VoxelDefs.seals(dam), "a beaver dam is solid and holds water back")
	var sites: Array = []
	for s in BeaverDams.sites_of(w):
		if not s.has("none"):
			sites.append(s)
	t.check(not sites.is_empty(), "streams in lowland forest have beaver dams (%d)" % sites.size())
	if sites.is_empty():
		return
	# Found again from the seed, the same.
	var s0: Dictionary = sites[0]
	var r0: Vector2i = s0["r"]
	var keep: Array = BeaverDams.sites_of(w).duplicate()
	w.set_meta(BeaverDams.META, [])
	BeaverDams.place_region(w, r0)
	var again: Array = BeaverDams.sites_of(w).filter(func(s): return not s.has("none"))
	t.check(not again.is_empty() and again[0]["x"] == s0["x"] and again[0]["z"] == s0["z"],
		"beaver dams come from the seed (found again in the same place)")
	w.set_meta(BeaverDams.META, keep)
	# The dam stands across the channel and its pool is filled at once.
	var x: int = s0["x"]
	var z: int = s0["z"]
	var level: int = s0["level"]
	var top: int = s0["top"]
	var seed: Vector2i = s0["seed"]
	t.check(w.get_block(x, top, z) == dam and w.get_block(x, level, z) == dam,
		"the dam stands in the stream to a block above the water")
	var lodge: Vector3 = s0["lodge"]
	t.check(w.get_block(floori(lodge.x), floori(lodge.y), floori(lodge.z)) == dam, "the beavers' lodge stands on the bank upstream")
	Dams.step(a, -1)
	var pool := -1
	for id in a.dams:
		if a.dams[id]["seed"] == seed or (a.dams[id]["cols"] as Dictionary).has(seed):
			pool = int(id)
	t.check(pool >= 0 and int(a.dams[pool]["level"]) == top and w.get_block(seed.x, top, seed.y) == VoxelDefs.WATER,
		"the pond behind it stands at the dam's top (%d -> %d)" % [level, int(a.dams[pool]["level"]) if pool >= 0 else -1])
	t.check(pool >= 0 and not (a.dams[pool]["spill"] as Array).is_empty(), "and spills over it")
	_pond_edges_kept(t, a, w)
	_held_at_ends(t, a, w, sites)
	t.check(BeaverDams.lodge_near(w, lodge + Vector3(20, 0, 0), 40.0) != null and BeaverDams.lodge_near(w, lodge + Vector3(500, 0, 0), 40.0) == null,
		"beavers find a lodge only near it")
	t.check(bool(Animals.spec("beaver").get("near_lodge", false)), "beavers spawn around their lodge")
	# A bank block beside the pond dug down to its lower half: the pond's water
	# fills the open half (WaterFlow), as it does a half block on the bank.
	var bank := Vector3i(-1, -1, -1)
	var bank_raw := 0
	for c in (a.dams[pool]["cols"] as Dictionary) if pool >= 0 else {}:
		for sd in Dams.SIDES:
			var q: Vector2i = c + sd
			if bank.x < 0 and not (a.dams[pool]["cols"] as Dictionary).has(q) and w.water_surface(q.x, q.y) < top \
					and w.gen_height(q.x, q.y) >= top and w.get_block(q.x, top, q.y) != VoxelDefs.AIR \
					and w.get_block(q.x, top, q.y) != VoxelDefs.WATER and w.get_block(q.x, top, q.y) != dam:
				# Only the pond beside it at its height (not a higher reach of the stream).
				var alone := true
				for sd2 in Dams.SIDES:
					var q2: Vector2i = q + sd2
					alone = alone and ((a.dams[pool]["cols"] as Dictionary).has(q2) or w.water_surface(q2.x, q2.y) < top)
				if alone:
					bank = Vector3i(q.x, top, q.y)
	t.check(bank.x >= 0, "the pond has a bank at its own height")
	var bank_fed := false
	if bank.x >= 0:
		bank_raw = w.get_block_raw(bank.x, bank.y, bank.z)
		for ci in 4:
			w.set_micro(bank.x * 2 + (ci & 1), bank.y * 2 + 1, bank.z * 2 + (ci >> 1), VoxelDefs.AIR)
		WaterFlow.fill(w, bank)
		bank_fed = w.get_micro(bank.x * 2, bank.y * 2 + 1, bank.z * 2) == VoxelDefs.WATER
	t.check(bank_fed, "the pond's water fills a dug-down bank block beside it")
	# A half-height bank top the pond filled, on the stream's edge.
	var edge := Vector3i(-1, -1, -1)
	for c in (a.dams[pool]["cols"] as Dictionary) if pool >= 0 else {}:
		var cv: Vector2i = c
		if edge.x >= 0 or w.base_water_surface(cv.x, cv.y) >= 0 or not w.gen.gen_is_half(cv.x, top, cv.y):
			continue
		for sd in Dams.SIDES:
			var q: Vector2i = cv + sd
			var qs := w.base_water_surface(q.x, q.y)
			if qs >= 0 and qs < top:
				edge = Vector3i(cv.x, top, cv.y)
	t.check(edge.x >= 0 and WaterFlow._wet(w, edge), "the pond fills a half-height bank top on its edge")
	# Pull the dam apart in the channel: the pond drains.
	var saved := {}
	for b in s0["blocks"]:
		var v: Vector3i = b
		if v.x == x and v.z == z:
			saved[v] = w.get_block_raw(v.x, v.y, v.z)
			w.set_block(v.x, v.y, v.z, VoxelDefs.AIR)
	# Only the dams step here (water flow from other tests' holes is left alone).
	var held: Array = a.world.dam_seeds.duplicate()
	a.world.dam_seeds.clear()
	for i in 120:
		t.clock.hours += 2.0 / 60.0
		Dams.note(a, w.take_edits())
		Dams.step(a)
	t.check(not a.dams.has(pool) and w.get_block(seed.x, top, seed.y) != VoxelDefs.WATER, "a breached beaver dam drains its pond")
	# Its water goes from the bank too (Block, 2026-12-23: it stood as raised
	# slabs of water along both banks of the drained pond).
	var bank_dry := bank.x >= 0
	if bank.x >= 0:
		for ci in 4:
			bank_dry = bank_dry and w.get_micro(bank.x * 2 + (ci & 1), bank.y * 2 + 1, bank.z * 2 + (ci >> 1)) == VoxelDefs.AIR
	t.check(bank_dry and (edge.x < 0 or not WaterFlow._wet(w, edge)), "and takes the water it let into the bank beside it")
	if bank.x >= 0:
		w.set_block(bank.x, bank.y, bank.z, bank_raw)
		w.take_edits()
	# A world played before that left a slab on the bank's half-height top:
	# loading it clears the slab and leaves the stream's own water.
	var slab_gone := false
	if edge.x >= 0:
		var edge_raw := w.get_block_raw(edge.x, edge.y, edge.z)
		for ci in 4:
			w.set_micro(edge.x * 2 + (ci & 1), edge.y * 2 + 1, edge.z * 2 + (ci >> 1), VoxelDefs.WATER)
		var cc := Vector3i(edge.x >> 4, edge.y >> 4, edge.z >> 4)
		var n := WaterFlow.drain_stranded(w, [cc, cc + Vector3i(0, 1, 0), cc - Vector3i(0, 1, 0)])
		slab_gone = n >= 1 and w.get_micro(edge.x * 2, edge.y * 2 + 1, edge.z * 2) == VoxelDefs.AIR
		w.set_block(edge.x, edge.y, edge.z, edge_raw)
		w.take_edits()
	t.check(slab_gone and w.get_block(seed.x, level, seed.y) == VoxelDefs.WATER,
		"a slab of water an old drained pond left on the bank is cleared when the world loads; the stream stays")
	# The stream runs through the gap again (Block, 2026-12-23: the water stood
	# as a wall either side of it): the blocks the dam stood in that were the
	# stream's water fill from the water beside them, the one above stays open.
	# Filled here block by block (WaterFlow.step would also fill other tests' holes).
	var gap: Array[Vector3i] = []
	for v in saved:
		if (v as Vector3i).y <= level:
			gap.append(v)
	var fed := not gap.is_empty()
	for v in gap:
		fed = fed and WaterFlow.feeds(w, v)
	t.check(fed and not WaterFlow.feeds(w, Vector3i(x, top, z)),
		"the stream's water flows back into a breached beaver dam's gap, up to the stream's level only")
	for i in gap.size():
		for v in gap:
			WaterFlow.fill(w, v)
	var wet := not gap.is_empty()
	for v in gap:
		wet = wet and w.get_block(v.x, v.y, v.z) == VoxelDefs.WATER
	t.check(wet and w.get_block(x, top, z) == VoxelDefs.AIR, "and stands there at the stream's level")
	for v in saved:
		w.set_block(v.x, v.y, v.z, int(saved[v]))
	w.take_edits()
	a.dam_checks.clear()
	w.dam_seeds.append_array(held)
	# Ponds of newly laid dams fill a step a frame against a budget (Block's F10
	# run, 2026-12-20: several at once held a frame 3.3 s) and end the same as
	# filled at once.
	var seeds_now: Array = w.dam_seeds.duplicate()
	w.dam_seeds.clear()
	w.dam_seeds.append(seed)
	var frames := 0
	Dams.step(a, 0)
	var after_one: Array = a.get_meta(Dams.SETTLE_META) if a.has_meta(Dams.SETTLE_META) else []
	var pending := not after_one.is_empty()
	while frames < 200 and (not w.dam_seeds.is_empty() or not (a.get_meta(Dams.SETTLE_META, []) as Array).is_empty()):
		Dams.step(a, 0)
		frames += 1
	var pool2 := -1
	for id in a.dams:
		if (a.dams[id]["seed"] as Vector2i) == seed:
			pool2 = int(id)
	t.check(pending and frames > 0 and pool2 >= 0 and int(a.dams[pool2]["level"]) == top and not (a.dams[pool2]["spill"] as Array).is_empty(),
		"a new beaver pond fills a step a frame and stands at the dam's top as when filled at once (%d frames)" % frames)
	w.dam_seeds.append_array(seeds_now)


## A beaver pond standing a layer over its stream fills the open upper half
## of the bank's half blocks at its edge (WaterFlow, as a fresh world does in
## its first game minutes). Loading a save must keep that water: the pond
## feeds it. Before, `WaterFlow.drain_stranded` cut some of those blocks off
## from the pond and took them at every load, so a save never loaded back as
## it was (code review, 2026-12-23, question 3410).
static func _pond_edges_kept(t, a: GameAuthority, w: VoxelWorld) -> void:
	var filled: Array[Vector3i] = []
	var wet: Array[Vector3i] = []
	var chunks := {}
	for id in a.dams:
		var d: Dictionary = a.dams[id]
		var y := int(d["level"])
		var cols: Dictionary = d["cols"]
		var near: Array[Vector3i] = []
		for c in cols:
			var cv: Vector2i = c
			for dx in range(-6, 7):
				for dz in range(-6, 7):
					var b := Vector3i(cv.x + dx, y, cv.y + dz)
					# A half block, or one the pond already filled the open half of.
					if not near.has(b) and w.filled.has(Vector2i(b.x >> 4, b.z >> 4)) \
							and (w.is_half_block(b.x, b.y, b.z) or w.get_block(b.x, b.y, b.z) == VoxelDefs.SUBDIV):
						near.append(b)
		# A few passes, so water runs along a row of half blocks as it does in play.
		for i in 12:
			var any := false
			for b in near:
				var before := WaterFlow._wet(w, b)
				if WaterFlow.fill(w, b) and not before:
					filled.append(b)
					any = true
			if not any:
				break
		# Wet already (an earlier step's water flow filled it) counts too.
		for b in near:
			if WaterFlow._wet(w, b):
				wet.append(b)
				chunks[Vector3i(b.x >> 4, b.y >> 4, b.z >> 4)] = true
	var n := WaterFlow.drain_stranded(w, chunks.keys())
	t.check(not wet.is_empty() and n == 0,
		"water a beaver pond lets into the bank's half blocks stays when the world loads (%d blocks wet, %d taken)" % [wet.size(), n])
	for b in filled:
		for ci in 8:
			var mx := b.x * 2 + (ci & 1)
			var my := b.y * 2 + (ci >> 2)
			var mz := b.z * 2 + ((ci >> 1) & 1)
			if w.get_micro(mx, my, mz) == VoxelDefs.WATER:
				w.set_micro(mx, my, mz, VoxelDefs.AIR)
	w.take_edits()


## The pond is held by its dam all the way to the banks (Block, 2026-12-28:
## "beaver dams make the water spread"). A half-height bank top at the dam's
## height let the pond's water into its open upper half (WaterFlow) and on
## along the bank, round the end of the dam, where it stood as raised slabs
## a layer over the stream below. Now the dam is packed into such a bank,
## and the pond counts the open half of a half block as open water.
static func _held_at_ends(t, a: GameAuthority, w: VoxelWorld, sites: Array) -> void:
	var packed := 0
	for s in sites:
		for b in s["blocks"]:
			var v: Vector3i = b
			if v.y == int(s["top"]) and w.gen_height(v.x, v.z) == v.y and w.gen.gen_is_half(v.x, v.y, v.z):
				packed += 1
	t.check(packed > 0, "a beaver dam reaching a half-height bank top is packed into it (%d blocks)" % packed)
	var filled: Array[Vector3i] = []
	var past: Array[Vector3i] = []
	for s in sites:
		var top := int(s["top"])
		var o := Vector2i(int(s["x"]), int(s["z"]))
		var up := Vector2(s["seed"] - o)
		var pool := -1
		for id in a.dams:
			if a.dams[id]["seed"] == s["seed"] or (a.dams[id]["cols"] as Dictionary).has(s["seed"]):
				pool = int(id)
		if pool < 0 or int(a.dams[pool]["level"]) != top:
			continue
		# Let water run along the banks as it does in play: every open block
		# at the pond's height near the dam, a few passes.
		var near: Array[Vector3i] = []
		for dx in range(-10, 11):
			for dz in range(-10, 11):
				var b := Vector3i(o.x + dx, top, o.y + dz)
				if w.filled.has(Vector2i(b.x >> 4, b.z >> 4)) and w.get_block(b.x, b.y, b.z) in [VoxelDefs.AIR, VoxelDefs.SUBDIV]:
					near.append(b)
		for i in 16:
			var any := false
			for b in near:
				var before := WaterFlow._wet(w, b)
				if WaterFlow.fill(w, b) and not before:
					filled.append(b)
					any = true
			if not any:
				break
		for b in near:
			if Vector2(Vector2i(b.x, b.z) - o).dot(up) < 0.0 and WaterFlow._wet(w, b):
				past.append(b)
	t.check(past.is_empty(), "a beaver pond's water stays behind its dam: none stands at its height below the dam (%s)" % [past.slice(0, 6)])
	for b in filled:
		for ci in 8:
			var mx := b.x * 2 + (ci & 1)
			var my := b.y * 2 + (ci >> 2)
			var mz := b.z * 2 + ((ci >> 1) & 1)
			if w.get_micro(mx, my, mz) == VoxelDefs.WATER:
				w.set_micro(mx, my, mz, VoxelDefs.AIR)
	w.take_edits()
