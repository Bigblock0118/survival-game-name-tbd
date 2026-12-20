extends RefCounted
## Smoke checks for filling terrain on demand (world generation phase 2,
## endless map groundwork): the generator makes per-column data and the
## entities; a chunk column's blocks are filled from that data when first
## touched (or in bulk with `prefill`), and untouched columns far from every
## player are dropped again (`unload_far`). Own file so parallel branches
## don't collide in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- world generation phase 2: terrain filled on demand")
	var w: VoxelWorld = t.world
	# gen_block (what placement reads) agrees with the filled blocks.
	var camps: Array = Camps.sites_of(w)
	var bad := 0
	var tried := 0
	for k in 600:
		var x := int(WorldGenerator.hash3(k, 1, 0, 7) * (w.size_blocks.x - 2)) + 1
		var z := int(WorldGenerator.hash3(k, 2, 0, 7) * (w.size_blocks.z - 2)) + 1
		var near_camp := false
		for s in camps:
			if Vector2((s["pos"] as Vector3).x, (s["pos"] as Vector3).z).distance_to(Vector2(x, z)) < 10.0:
				near_camp = true
		var c := w.chunk_at(Vector3i(x >> 4, 0, z >> 4))
		if near_camp or c == null:
			continue
		var h := w.gen_height(x, z)
		for y in range(maxi(0, h - 4), h + 4):
			if w.chunk_at(Vector3i(x >> 4, y >> 4, z >> 4)).modified:
				continue
			tried += 1
			var gb := w.gen.gen_block(x, y, z)
			var fb := w.get_block_raw(x, y, z)
			# Game trails wear the ground to trail earth without marking the chunk edited.
			var trail := (fb == Trails.trail_earth() and (gb == VoxelDefs.GRASS or gb == VoxelDefs.DIRT)) \
				or (fb == BlockRegistry.id("trail_earth_half") and (gb == BlockRegistry.id("grass_half") or gb == BlockRegistry.id("dirt_half")))
			if gb != fb and not trail:
				bad += 1
	t.check(tried > 3000 and bad == 0, "the generator's gen_block matches the filled blocks, game trails aside (%d of %d differ)" % [bad, tried])

	# Unload: far untouched columns go back to waiting; an edited one stays.
	var keep := w.keep_m
	var far := Vector3i(1000, 0, 1000)
	var fy := w.gen_height(far.x, far.z) + 6
	var before := w.get_block(far.x, fy, far.z)
	w.set_block(far.x, fy, far.z, VoxelDefs.GRANITE)
	var probe := Vector2i(900, 40)   # untouched, far from the start
	var py := w.gen_height(probe.x, probe.y)
	var probe_block := w.get_block(probe.x, py, probe.y)
	var probe_col := Vector2i(probe.x >> 4, probe.y >> 4)
	w.keep_m = 96.0
	var dropped := w.unload_far([Vector3(100, 30, 100)])
	t.check(dropped > 0, "unload_far drops untouched columns far from every player (%d)" % dropped)
	t.check(w._chunk_raw(Vector3i(probe_col.x, 0, probe_col.y)).pending, "a dropped column waits to be filled again")
	t.check(not w._chunk_raw(Vector3i(far.x >> 4, fy >> 4, far.z >> 4)).pending
		and w.get_block(far.x, fy, far.z) == VoxelDefs.GRANITE, "an edited column is kept with its edit")
	t.check(w.get_block(probe.x, py, probe.y) == probe_block, "a dropped column fills again exactly as generated")
	t.check(not w._chunk_raw(Vector3i(probe_col.x, 0, probe_col.y)).pending, "touching a waiting column fills it")
	# Bulk (threaded) and one-at-a-time filling make the same blocks.
	var lazy: Array = []
	for cy in w.size_chunks.y:
		lazy.append(w.chunk_at(Vector3i(probe_col.x, cy, probe_col.y)).blocks.duplicate())
	w.unload_far([Vector3(100, 30, 100)])
	w.prefill([probe_col])
	var same := true
	for cy in w.size_chunks.y:
		if w._chunk_raw(Vector3i(probe_col.x, cy, probe_col.y)).blocks != lazy[cy]:
			same = false
	t.check(same, "prefill on worker threads fills a column the same as filling on touch")
	w.keep_m = keep
	w.set_block(far.x, fy, far.z, before)
