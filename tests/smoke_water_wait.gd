extends RefCounted
## Smoke checks for water flow and dam ponds waiting for land not filled yet
## (the Low walk check's 600 ms frame, 2026-12-22: a beaver dam laid in new
## land ahead woke water flow and its pond, which filled the columns round
## it on the main thread). Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- water flow and dam ponds wait for land not filled yet")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	w.prefill_poll(true)
	var cols := _unfilled_columns(w, 2)
	if cols.size() < 2:
		t.check(false, "the test map has untouched chunk columns to put back to not filled (found %d)" % cols.size())
		return
	var cc: Vector2i = cols[0]
	var x := cc.x * VoxelDefs.CHUNK + 5
	var z := cc.y * VoxelDefs.CHUNK + 5
	var b := Vector3i(x, w.gen_height(x, z), z)
	var held: Dictionary = a.flow.duplicate()
	a.flow.clear()
	w.take_edits()
	# Water flow: the look is left to when the block is due.
	WaterFlow._consider(a, b, a.clock.hours)
	t.check(a.flow.has(b) and not w.filled.has(cc),
		"a block beside land not filled yet is queued for water without filling that land")
	WaterFlow.step(a)
	t.check(a.flow.has(b) and not w.filled.has(cc),
		"when it is due it waits: the land isn't filled on this thread")
	w.prefill_poll(true)
	t.check(w.filled.has(cc), "the land is filled on the worker threads meanwhile")
	var was := w.get_block(b.x, b.y, b.z)
	WaterFlow.step(a)
	t.check(not a.flow.has(b) and w.get_block(b.x, b.y, b.z) == was,
		"then the block is looked at as before (solid ground: nothing flows in)")
	a.flow = held
	# Dam ponds: a flood that reaches land not filled yet stops and names it.
	var cc2: Vector2i = cols[1]
	var seed := Vector2i(cc2.x * VoxelDefs.CHUNK + 5, cc2.y * VoxelDefs.CHUNK + 5)
	var need := {}
	var f := Dams.flood(a, seed, w.gen_height(seed.x, seed.y) + 1, {}, need)
	t.check(f.has("need") and need.has(cc2) and not w.filled.has(cc2),
		"a dam pond's flood into land not filled yet waits for it instead of filling it")
	var whole := Dams.flood(a, seed, w.gen_height(seed.x, seed.y) + 1, {})
	t.check(not whole.has("need") and w.filled.has(cc2), "without a wait list it reads the land as before")


## `n` chunk columns with generator data, in a made region and not being
## filled, put back to "not filled yet" (as `unload_far` drops untouched land
## far from every player): columns no one changed, with no changed
## neighbour, so filling them again from the generator gives the same land.
static func _unfilled_columns(w: VoxelWorld, n: int) -> Array:
	var out: Array = []
	for f in w.filled.keys():
		var cc: Vector2i = f
		if not w.region_ready(cc) or w.column(cc) == null or not _untouched(w, cc):
			continue
		var near_out := false
		for o in out:
			if absi((o as Vector2i).x - cc.x) <= 2 and absi((o as Vector2i).y - cc.y) <= 2:
				near_out = true
		if near_out:
			continue
		out.append(cc)
		if out.size() >= n:
			break
	for cc in out:
		w._reset_column(cc)
	return out


static func _untouched(w: VoxelWorld, cc: Vector2i) -> bool:
	for d: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var c2 := cc + d
		if not w.filled.has(c2):
			return false
		for cy in w.size_chunks.y:
			var ch := w.chunk_at(Vector3i(c2.x, cy, c2.y))
			if ch == null or ch.modified:
				return false
	return true
