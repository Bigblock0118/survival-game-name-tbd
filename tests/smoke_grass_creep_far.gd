extends RefCounted
## Smoke check for grass creeping back (the bug hunt, 2026-12-24): a column
## on the watch list whose land no one has filled is left alone until it is
## filled again. Reading it filled the column on the main thread, a hitch of
## 40 to 180 ms at every check while new regions were made (their rock
## carvings put far columns on the list). Own file so parallel branches don't
## collide in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- grass creeping back leaves unfilled land alone")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var k := Vector2i.ZERO
	var found := false
	var at: Vector3 = a.players[1]["pos"]
	w.prefill_poll(true)
	for i in range(3, 200):
		var cand := Vector2i(floori(at.x) - i * 16, floori(at.z) - i * 16)
		var cc := Vector2i(cand.x >> 4, cand.y >> 4)
		if not w.in_bounds_block(cand.x, 0, cand.y):
			continue
		if w.filled.has(cc):
			var touched := false
			for cy in w.size_chunks.y:
				if w.chunk_at(Vector3i(cc.x, cy, cc.y)).modified:
					touched = true
			if touched:
				continue
			w._reset_column(cc)   # as unload_far drops it
		k = cand
		found = true
		break
	t.check(found, "found a column of land no one has filled")
	if not found:
		return
	var bare: Dictionary = a.grass["bare"]
	var had := bare.has(k)
	bare[k] = a.clock.hours
	var fills := w.filled.size()
	PlantSpread.creep_grass(a, 24.0)
	t.check(w.filled.size() == fills and not w.filled.has(Vector2i(k.x >> 4, k.y >> 4)),
		"grass creeping back fills no land to look at a far column")
	t.check(bare.has(k), "the far column stays on the list for when its land is filled again")
	if not had:
		bare.erase(k)
