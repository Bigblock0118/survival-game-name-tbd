extends RefCounted
## Smoke checks for the 384-block-tall world (Block, 2026-12-26, question
## 3830: "Raise the ceiling to 384"; it was 320 from 2026-12-23 and 128
## before). Most of a column is sky, so `VoxelWorld.levels` says
## how many of its chunks can hold anything and loops over a column stop
## there; `levels_ahead` guesses it from the generator data before a column
## is filled. Own file so parallel branches don't collide in smoke_test.gd;
## run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- world height 384: levels of a column")
	var w: VoxelWorld = t.world
	t.check(w.size_blocks.y == 384 and w.size_chunks.y == 24, "the world is 384 blocks (24 chunks) tall (%d)" % w.size_blocks.y)
	# A filled column: every chunk from its levels up is untouched sky, the
	# one under it holds something.
	# Away from the test sites: the column is made again from the seed below.
	var col := Vector2i((t.main_site.x >> 4) + 20, (t.main_site.z >> 4) + 20)
	w.chunk_at(Vector3i(col.x, 0, col.y))
	var lv := w.levels(col.x, col.y)
	var sky_ok := lv > 0 and lv < w.size_chunks.y
	for cy in range(lv, w.size_chunks.y):
		var c := w.chunk_at(Vector3i(col.x, cy, col.y))
		if c.non_air > 0 or c.modified or not c.data.is_empty():
			sky_ok = false
	var under := w.chunk_at(Vector3i(col.x, lv - 1, col.y))
	t.check(sky_ok and (under.non_air > 0 or under.modified), "a filled column's chunks above its levels (%d) are untouched sky" % lv)
	t.check(w.top_block_y(col.x * 16 + 3, col.y * 16 + 5) == lv * 16, "top_block_y is the column's levels in blocks")
	t.check(w.levels(9999, 9999) == w.size_chunks.y, "a column not filled answers the whole height")
	# The guess from generator data, before filling, holds what the fill makes.
	var tried := 0
	var low := 0
	# Columns away from the test sites put back to not filled (their data kept).
	for dz in 6:
		for dx in 4:
			var cc := col + Vector2i(dx * 3 - 4, dz * 3 - 9)
			w.chunk_at(Vector3i(cc.x, 0, cc.y))
			w._reset_column(cc)
			if not (w.columns.get(cc) is Array):
				continue
			var guess := w.levels_ahead(cc.x, cc.y)
			w.chunk_at(Vector3i(cc.x, 0, cc.y))
			tried += 1
			if w.levels(cc.x, cc.y) > guess:
				low += 1
	t.check(tried > 0 and low == 0, "levels_ahead from the generator data is never under the filled column's levels (%d of %d under)" % [low, tried])
	# The ground under a point from the top of the world finds the surface.
	var x := col.x * 16 + 7
	var z := col.y * 16 + 9
	var sy := w.surface_block_y(x, z)
	t.check(sy > 0 and sy < lv * 16, "the surface is found under the column's top (%d)" % sy)
	var gh := w.ground_height_at(x + 0.5, z + 0.5, float(w.size_blocks.y) - 1.0)
	t.check(gh > float(sy) and gh <= float(sy) + 1.0, "ground_height_at from the top of the world lands on the surface (%.1f over block %d)" % [gh, sy])
	# A block put high in the sky raises the column's levels, is found as its
	# surface and covers the ground under it; the column comes back as made.
	var hy := w.size_blocks.y - 6
	w.set_block(x, hy, z, VoxelDefs.GRANITE)
	t.check(w.levels(col.x, col.y) == (hy >> 4) + 1, "a block set at %d raises the column's levels to %d (%d)" % [hy, (hy >> 4) + 1, w.levels(col.x, col.y)])
	t.check(w.surface_block_y(x, z) == hy, "a block high in the sky is the column's surface")
	t.check(not Weather.exposed(w, Vector3(x + 0.5, sy + 1.0, z + 0.5)), "a block high in the sky keeps the rain off the ground under it")
	t.check(w._dirty.has(Vector3i(col.x, hy >> 4, col.y)), "the chunk the block went into is marked for meshing")
	w.regenerate_columns([col])
	w.chunk_at(Vector3i(col.x, 0, col.y))
	t.check(w.levels(col.x, col.y) == lv and w.surface_block_y(x, z) == sy, "the column made again has its levels (%d) and surface back" % w.levels(col.x, col.y))
	t.check(Weather.exposed(w, Vector3(x + 0.5, w.size_blocks.y - 2.0, z + 0.5)), "the top of the world is open sky")
	# Columns made again together are each finished once, also when finishing
	# the first reads the second (a camp piece across the border did, loading
	# a world: the second was finished twice and its palettes reset under the
	# pieces just stamped, "Out of bounds get index", 2026-12-24).
	var col2 := col + Vector2i(1, 0)
	w.chunk_at(Vector3i(col2.x, 0, col2.y))
	var finished := {}
	var was_cb: Callable = w.on_filled
	w.on_filled = func(cc: Vector2i) -> void:
		finished[cc] = int(finished.get(cc, 0)) + 1
		if cc == col:
			w.get_block(col2.x * 16 + 1, sy, col2.y * 16 + 1)   # reads the neighbour not finished yet
	w.regenerate_columns([col, col2])
	w.on_filled = was_cb
	t.check(int(finished.get(col, 0)) == 1 and int(finished.get(col2, 0)) == 1,
		"columns made again together are each finished once, also when one reads the other first (%s)" % [finished.values()])
