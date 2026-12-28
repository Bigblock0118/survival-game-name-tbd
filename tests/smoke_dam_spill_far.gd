extends RefCounted
## Smoke checks for restoring a dam pool's spill far from every player
## (2026-12-28, the co-op join freezes): reading how far its water falls made
## the land under the spill on the spot, its region and all, 4 to 7 s a pool,
## for every far pool a loaded save or a co-op client's mirror restored
## (about 24 s of joining Block's world). The head is now read only where the
## land is filled, and elsewhere when something first asks
## (`VoxelWorld.spill_info`). Own file, found by the step finder; `t` = the
## smoke test.


static func run(t) -> void:
	print("-- Dams: a far pool's spill comes back without making the land under it")
	var seed: int = t.world.world_seed
	var here := Vector3(100, 40, 100)
	var w := VoxelWorld.new()
	w.set_span(1, 1, 2, 2)
	w.generate(seed, true, [here])
	w.keep_m = 100.0
	var a := GameAuthority.new()
	a.world = w
	var near_c := Vector2i(int(here.x) + 3, int(here.z) + 3)
	w.prefill(w.columns_near(here, 24.0))
	var far_c := Vector2i(700, 700)   # in a region south-east of the ones made, still in the map
	var rf := WorldGenerator.region_of_column(Vector2i(far_c.x >> 4, far_c.y >> 4))
	t.check(w.gen.region_in_map(rf) and not w.gen.is_built(rf) and w.filled.has(Vector2i(near_c.x >> 4, near_c.y >> 4)),
		"the test land: a far region not made yet, filled land at the near spill")
	var level := VoxelWorld.ceiling_y() - 8   # high over any ground: the water falls a long way
	var saved := {
		"1": {"seed": var_to_str(far_c - Vector2i(2, 2)), "base": level - 3, "level": level, "q": 0.5, "due": -1.0,
			"cols": {}, "spill": [var_to_str(far_c)]},
		"2": {"seed": var_to_str(near_c - Vector2i(2, 2)), "base": level - 3, "level": level, "q": 0.5, "due": -1.0,
			"cols": {}, "spill": [var_to_str(near_c)]},
	}
	var t0 := Time.get_ticks_msec()
	Dams.from_save(a, saved)
	var took := Time.get_ticks_msec() - t0
	t.check(a.dams.size() == 2 and (a.dams[1]["spill"] as Array).has(far_c) and w.spill_at(far_c.x, far_c.y) > 0.0,
		"a far pool's spill is restored and shows as white water")
	t.check(not w.gen.is_built(rf) and not w.filled.has(Vector2i(far_c.x >> 4, far_c.y >> 4)),
		"restoring it made none of the land under the far spill (%d ms)" % took)
	var near_head: float = (w.spills[near_c] as Vector3).y
	t.check(near_head == Dams.head_at(w, near_c, level) and near_head >= 1.0,
		"a spill on filled land has its head of fall read at once (%.0f m)" % near_head)
	var far := w.spill_info(far_c.x, far_c.y)
	t.check(far.y >= 1.0 and far.y == Dams.head_at(w, far_c, level) and (w.spills[far_c] as Vector3).y == far.y,
		"the far spill's head is read when first asked, and kept (%.0f m)" % far.y)
	t.check(Dams.head_near(w, far_c.x + 1, far_c.y) == far, "a wheel beside it reads the same head")
	# A co-op client mirrors the host's pools again whenever one changes: the
	# far spill comes back unread once its land is let go.
	Dams.mirror(a, saved)
	t.check(a.dams.size() == 2 and w.spill_info(far_c.x, far_c.y).y == far.y, "a mirrored pool's spill reads the same head")
	Dams.clear_pools(a)
	t.check(not w.spills.has(far_c) and not w.spills.has(near_c), "clearing the pools takes their spills away")
	if w.gen.job_region() != null:
		w.gen.step_job(-1.0)
	w.prefill_poll(true)
	a.free()
	w.free()
