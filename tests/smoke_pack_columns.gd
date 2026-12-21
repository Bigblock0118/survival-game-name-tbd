extends RefCounted
## Smoke checks for column data packed far from every player (question 1602,
## memory given back as players explore; VoxelWorld.pack_far): the generator
## data of columns not filled and far away is compressed, reads the same
## through every reader, comes back exactly when read again, and the land
## filled from it is the same. Own file so parallel branches don't collide
## in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- column data packed far from every player")
	var seed: int = t.world.world_seed
	var here := Vector3(100, 0, 100)
	var w := VoxelWorld.new()
	w.generate(seed, true, [here])
	var plain := VoxelWorld.new()
	plain.generate(seed, true, [here])
	w.keep_m = 100.0   # so part of the start region counts as far
	var far_cc := Vector2i(27, 27)   # about 480 m from `here`
	var near_cc := Vector2i(6, 6)
	t.check(w.columns.has(far_cc) and w.columns.has(near_cc), "the test columns have generator data")
	w.get_block(near_cc.x * 16 + 3, 20, near_cc.y * 16 + 3)   # filled near the player
	var before: Array = (w.columns[far_cc] as Array).duplicate(true)
	var probe := Vector2i(far_cc.x * 16 + 5, far_cc.y * 16 + 9)
	var h0 := w.gen_height(probe.x, probe.y)
	var wd0 := w.wdist(probe.x, probe.y)
	var soil0 := w.soil_at(probe.x, probe.y)
	var top0 := w.water_surface(probe.x, probe.y)
	var n := w.pack_far([here], -1)
	t.check(n > 0 and w.packed_columns == n and w.columns[far_cc] is PackedByteArray,
		"columns far from every player are packed (%d)" % n)
	t.check(w.columns[near_cc] is Array and w.filled.has(near_cc), "a filled column near the player is left as it is")
	t.check(not w.chunks.has(Vector3i(far_cc.x, 0, far_cc.y)), "the far column's empty chunk objects are let go")
	t.check(w.columns[Vector2i(31, 20)] is Array, "a far column beside a region not made yet stays unpacked (its placement reads it)")
	t.check(w.pack_far([here], -1) == 0, "nothing more is looked at while the player stands still")
	t.check(w.gen_height(probe.x, probe.y) == h0 and w.wdist(probe.x, probe.y) == wd0 and w.soil_at(probe.x, probe.y) == soil0
		and w.water_surface(probe.x, probe.y) == top0, "a packed column reads the same as before")
	t.check(w.columns[far_cc] is Array and w.columns[far_cc] == before and w.packed_columns == n - 1,
		"and reading it brings it back exactly")
	# A dam's pool over a packed column (written while it is packed).
	var spare: Array = []   # other packed columns, for the checks below
	for cc in w.columns:
		if w.columns[cc] is PackedByteArray and spare.size() < 2:
			spare.append(cc)
	t.check(spare.size() == 2, "other far columns are still packed")
	var third: Vector2i = spare[0]
	var bx := third.x * 16 + 1
	var bz := third.y * 16 + 1
	var base := plain.water_surface(bx, bz)
	w.set_water_over(bx, bz, plain.gen_height(bx, bz) + 2, Vector2.ZERO)
	t.check(w.water_surface(bx, bz) == plain.gen_height(bx, bz) + 2 and w.base_water_surface(bx, bz) == base,
		"a pool raised over a packed column keeps the generator's water beside it")
	# Land filled from a column that was packed is the same.
	var other: Vector2i = spare[1]
	t.check(w.columns[other] is PackedByteArray, "a second far column is still packed")
	var same := true
	for y in range(1, 60):
		if w.get_block_raw(other.x * 16 + 7, y, other.y * 16 + 2) != plain.get_block_raw(other.x * 16 + 7, y, other.y * 16 + 2):
			same = false
	t.check(same and w.filled.has(other) and w.columns[other] is Array, "a packed column fills with the same blocks as one never packed")
	w.free()
	plain.free()
