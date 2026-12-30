extends RefCounted
## Smoke check that land is filled once only (from Gemini's review, 2026-12-28):
## making a new region reads the land round it, which fills some of the very
## columns a bulk fill has just listed. Those used to be filled a second time
## by a worker, under neighbours that had already read them. Found by itself
## (`static func run(t)`).


static func run(t) -> void:
	print("-- new land is filled once only (from Gemini's review)")
	var w := VoxelWorld.new()
	w.set_span(2, 2, 6, 6)
	var at := Vector3(256.0, 0.0, 256.0)
	w.generate(20261215, true, [at])
	var r := Vector2i(1, 1)
	for n in 4:   # the start makes a few regions round it: take the next one out that waits
		if w.gen.is_built(r):
			r.x += 1
	t.check(not w.gen.is_built(r), "a region beside the made ones isn't made yet (%s)" % r)
	var per := WorldGenerator.REGION / VoxelDefs.CHUNK
	var cols: Array[Vector2i] = []
	for x in per:
		for z in per:
			cols.append(Vector2i(r.x * per + x, r.y * per + z))
	var times := {}   # how often each column of the region was finished
	w.on_filled = func(cc: Vector2i) -> void: times[cc] = int(times.get(cc, 0)) + 1
	var left := w._make_ready(cols)
	var by_itself := cols.size() - left.size()
	var bad := 0
	for cc in cols:
		if w._chunk_raw(Vector3i(cc.x, 0, cc.y)).pending != left.has(cc):
			bad += 1
	t.check(by_itself > 0, "making the region filled some of its own columns (%d of %d)" % [by_itself, cols.size()])
	t.check(bad == 0, "only columns still waiting go on to the fill workers (%d wrong)" % bad)
	# A bulk fill over a few of each: every one is filled, none twice.
	var some: Array = left.slice(0, 6)
	for cc in cols:
		if not left.has(cc) and some.size() < 12:
			some.append(cc)
	var before := times.duplicate()
	w.prefill(some)
	var twice := 0
	var empty := 0
	for cc in some:
		if int(before.get(cc, 0)) > 0 and int(times.get(cc, 0)) > int(before[cc]):
			twice += 1
		if w._chunk_raw(Vector3i(cc.x, 0, cc.y)).pending:
			empty += 1
	t.check(twice == 0 and empty == 0, "a bulk fill fills each column once (%d twice, %d left empty)" % [twice, empty])
	w.free()
