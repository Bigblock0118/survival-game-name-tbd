extends RefCounted
## Smoke checks for the land loading pass (asked for by Kyle, 2026-12-28:
## "making chunk of land load faster"): the short cuts in filling a chunk
## column give the same blocks as the long way round, filled columns finished
## a few a frame end up as those finished at once, and the trails' index of
## worn columns stays in step. Run from smoke_test.gd with `t` = the smoke test.


static func run(t) -> void:
	print("-- land loading (the land loading pass)")
	_granite_top(t)
	_filled_columns(t)
	_finish_some(t)
	_trail_index(t)
	_queue_order(t)


## The plain granite fill_column writes without a call per block is granite
## by Geology.rock, block by block, and stops where rock would stop.
static func _granite_top(t) -> void:
	var ids := Geology.ids()
	var wrong := 0
	var short := 0
	var looked := 0
	for k in 600:
		var base := 60.0 + WorldGenerator.hash3(k, 1, 0, 77) * 40.0
		if k % 5 == 0:
			base = floorf(base)   # a whole number: the edge case of "below the beds"
		var vol := 0.0
		if k % 3 == 1:
			vol = -WorldGenerator.hash3(k, 2, 0, 77)   # a granite dome
		elif k % 3 == 2:
			vol = WorldGenerator.hash3(k, 3, 0, 77)   # a volcanic field
		var col := Vector4(base, 0.0, vol, float(k % 8))
		var h := 70 + int(WorldGenerator.hash3(k, 4, 0, 77) * 120.0)
		var g := WorldGenerator._granite_top(col, h)
		looked += 1
		for y in range(1, mini(g, h) + 1):
			if Geology.rock(k, y, 3, 12345, col, ids, h) != VoxelDefs.GRANITE:
				wrong += 1
		# One block higher is no longer below the beds (or is within reach of a field's basalt).
		if g + 1 <= h and vol <= 0.0 and WorldGenerator._granite_at(g + 1, col.x, Geology.DOME_LIFT * smoothstep(0.0, Geology.DOME_LIFT_FULL, -vol) if vol < 0.0 else 0.0, vol):
			short += 1
	t.check(wrong == 0 and short == 0 and looked == 600,
		"the granite a column is filled with in one run is Geology.rock's granite, and all of it below the beds (%d wrong, %d short of %d columns)" % [wrong, short, looked])


## Chunk columns of a fresh world, filled on the workers: every block is the
## generator's (`gen_block`), from bedrock to the top, and each chunk's
## counts of solid blocks are right.
static func _filled_columns(t) -> void:
	var w := VoxelWorld.new()
	w.generate(12345, true, [Vector3(300, 0, 300)])
	var cols: Array = []
	for k in 6:
		cols.append(Vector2i(14 + k * 3, 16 + (k % 3) * 2))
	w.prefill(cols)
	var wrong := 0
	var blocks := 0
	var bad_counts := 0
	var whole := 0
	for cc in cols:
		for lz in 16:
			for lx in 16:
				var x: int = cc.x * 16 + lx
				var z: int = cc.y * 16 + lz
				if w.erratics.has(Vector2i(x, z)):
					continue
				for y in range(0, maxi(w.gen_height(x, z), w.water_surface(x, z)) + 1):
					blocks += 1
					if w.get_block_raw(x, y, z) != w.gen.gen_block(x, y, z):
						wrong += 1
		for cy in w.levels(cc.x, cc.y):
			var c: ChunkData = w.chunk_at(Vector3i(cc.x, cy, cc.y))
			var solid := 0
			var some := 0
			var solid_of: PackedByteArray = BlockRegistry.tables()["solid"]
			for i in VoxelDefs.CHUNK_VOLUME:
				var b: int = c.palette[c.blocks[i]] if c.blocks[i] != ChunkData.SUBDIV else -1
				if b != VoxelDefs.AIR:
					some += 1
				if c.blocks[i] != ChunkData.SUBDIV and solid_of[b] == 1:
					solid += 1
			if some != c.non_air or solid != c.opaque_full:
				bad_counts += 1
			if c.opaque_full == VoxelDefs.CHUNK_VOLUME:
				whole += 1
	t.check(wrong == 0 and blocks > 100000, "filled columns hold the generator's block at every place, bedrock to the top (%d of %d differ)" % [wrong, blocks])
	t.check(bad_counts == 0 and whole >= cols.size() * 3, "and each chunk's counts of blocks are right, the deep ones solid all through (%d wrong, %d solid)" % [bad_counts, whole])
	w.free()


## Fills started in the background and finished a few columns a call come
## out as columns finished at once, and a column touched before its turn is
## finished on the spot.
static func _finish_some(t) -> void:
	var w := VoxelWorld.new()
	w.generate(12345, true, [Vector3(300, 0, 300)])
	var cols: Array = []
	for k in 9:
		cols.append(Vector2i(20 + k % 3, 20 + k / 3))
	var started := w.prefill_start(cols)
	var calls := 0
	var most := 0
	var done := false
	while not done and calls < 2000:
		var before := w.filled.size()
		done = w.prefill_poll_some(0, 2)
		most = maxi(most, w.filled.size() - before)
		calls += 1
		if not done:
			OS.delay_msec(2)
	var all := true
	for cc in cols:
		if not w.filled.has(cc):
			all = false
	t.check(started == 9 and done and all and most <= 2 and calls >= 5 and w.prefill_poll(),
		"nine columns filled in the background are finished two a call (%d calls, at most %d a call), none left waiting" % [calls, most])
	w.prefill_start([Vector2i(26, 20), Vector2i(27, 20), Vector2i(28, 20)])
	var x := 28 * 16 + 3
	var z := 20 * 16 + 3
	var b := w.get_block_raw(x, w.gen_height(x, z), z)   # read before its turn
	t.check(w.filled.has(Vector2i(28, 20)) and b == w.gen.gen_block(x, w.gen_height(x, z), z) and w.prefill_poll(true) and w.filled.has(Vector2i(27, 20)),
		"a column read before its turn is finished on the spot, and waiting finishes the rest")
	w.free()


## The index `Trails.restamp` looks worn columns up in follows `put` and
## `drop` without being made again.
static func _trail_index(t) -> void:
	var a: GameAuthority = t.authority
	var saved: Dictionary = a.trails
	a.trails = Trails.new_state()
	Trails.put(a, "wear", Vector2i(100, 100), [0.01, 0.0])
	Trails.restamp(a, Vector2i(6, 6))   # makes the index
	var by_col: Dictionary = a.trails["_by_col"]
	Trails.put(a, "wear", Vector2i(101, 100), [0.01, 0.0])
	Trails.put(a, "wear", Vector2i(200, 40), [0.01, 0.0])
	Trails.put(a, "wear", Vector2i(101, 100), [0.02, 0.0])   # the same column again
	var same: bool = is_same(by_col, a.trails["_by_col"]) and int(a.trails["_by_col_n"]) == 3
	var in_6: Array = by_col.get(Vector2i(6, 6), [])
	var in_12: Array = by_col.get(Vector2i(12, 2), [])
	t.check(same and in_6.size() == 2 and in_6.has(Vector2i(101, 100)) and in_12 == [Vector2i(200, 40)],
		"new worn columns join the trails' index by chunk column as they are put, the index not made again")
	Trails.drop(a, "wear", Vector2i(100, 100))
	Trails.restamp(a, Vector2i(6, 6))
	in_6 = (a.trails["_by_col"] as Dictionary).get(Vector2i(6, 6), [])
	t.check(is_same(by_col, a.trails["_by_col"]) and in_6 == [Vector2i(101, 100)] and int(a.trails["_by_col_n"]) == 2,
		"and a dropped one leaves it")
	a.trails = saved


## New land queues ahead of chunks meshed again only for their arrays, and
## the mesh workers' share of the threads leaves the main thread one.
static func _queue_order(t) -> void:
	var r := ChunkRenderer.new(t.world)
	var near := Vector3i(40, 5, 40)
	var far := Vector3i(48, 5, 40)
	r._pending = [near, far]
	r._refetch[near] = true
	r.focus_node = null
	var kept: Array = []
	var dist := PackedFloat32Array()
	for cc in r._pending:
		kept.append(cc)
		dist.append(ChunkRenderer._col_dist(cc, Vector3(600, 0, 600)) + (ChunkRenderer.REFETCH_LATER_M if r._refetch.has(cc) else 0.0))
	var order := ChunkRenderer.nearest_first(kept, dist)
	t.check(order == [far, near], "land not drawn yet queues ahead of a nearer chunk meshed again for its ground group")
	# Half of the machine's threads, not of the pool's: the pool stops at 8
	# (WorkerThreads.MAX_THREADS), so from 12 machine threads on, land_count
	# is more than half of count() (6 to 8 of 8), as it is meant to be.
	var lanes := WorkerThreads.land_count()
	t.check(r.max_in_flight == r.max_lanes * ChunkRenderer.IN_FLIGHT_PER_LANE and r.fill_batch >= 12 and lanes >= 1
		and lanes <= maxi(1, WorkerThreads.processors() / 2) and lanes <= WorkerThreads.count(),
		"the mesh lanes and fill batches take half the machine's threads (%d of %d, %d lanes, %d in flight, %d columns a batch)" % [lanes, WorkerThreads.processors(), r.max_lanes, r.max_in_flight, r.fill_batch])
	# The lanes mesh what they are sent, each chunk once, and stop when none is left.
	var w: VoxelWorld = t.world
	var sent: Array = []
	for cy in w.levels(30, 30):
		var cc := Vector3i(30, cy, 30)
		if w.chunk_needs_mesh(cc):
			sent.append(cc)
			r._send(w.snapshot_for_mesh(cc))
	for task in r._tasks:
		WorkerThreadPool.wait_for_task_completion(task)
	r._tasks.clear()
	var got := {}
	for res in r._results:
		got[res["coord"]] = int(got.get(res["coord"], 0)) + 1
	var once := got.size() == sent.size()
	for cc in sent:
		if int(got.get(cc, 0)) != 1:
			once = false
	t.check(not sent.is_empty() and once and r._lanes == 0 and r._lane_queue.is_empty(),
		"the mesh lanes mesh each chunk sent once and end when none is left (%d chunks)" % sent.size())
	r.free()
