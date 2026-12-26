extends RefCounted
## Smoke checks for faster region building (asked for by Block): regions are
## made in the background, a little each frame (`VoxelWorld.queue_regions_near`,
## `step_regions`), and come out exactly as when made at once; a player or a
## fill that needs a region still being made gets it finished at once. Own
## file so parallel branches don't collide in smoke_test.gd; run from there
## with `t` = the smoke test.


static func _world(seed: int) -> VoxelWorld:
	var w := VoxelWorld.new()
	w.set_span(1, 1, 2, 2)
	w.generate(seed, true, [Vector3(100, 0, 100)])
	return w


static func run(t) -> void:
	print("-- world generation phase 2: regions made in the background")
	var seed: int = t.world.world_seed
	var r := Vector2i(1, 0)
	var a := _world(seed)
	var b := _world(seed)
	t.check(not a.gen.is_built(r) and not b.gen.is_built(r), "the test region isn't made at the start")
	a.ensure_regions_near([Vector3(700, 0, 100)], 10.0)
	# In the background: nearest first, one region at a time.
	var got: Array = []
	b.region_built.connect(func(rr: Vector2i, _list: Array) -> void: got.append(rr))
	var queued := b.queue_regions_near([Vector3(700, 0, 100)], 600.0)
	t.check(queued >= 2 and b._region_queue[0] == r, "regions are queued nearest first (%d queued, first %s)" % [queued, b._region_queue[0] if queued > 0 else "-"])
	b.step_regions(2.0)
	t.check(b.gen.is_building(r) and got.is_empty(), "the first step starts the nearest region without stopping the game")
	var frames := 0
	while got.is_empty() and frames < 20000:
		b.step_regions(2.0)
		OS.delay_msec(1)
		frames += 1
	t.check(got.size() == 1 and got[0] == r and frames > 20, "the region is made over many frames (%d) and announced once" % frames)
	while not b._carve_todo.is_empty():
		b.step_regions(2.0)
	var same := a.generated_entities.size() == b.generated_entities.size()
	if same:
		for i in a.generated_entities.size():
			if str(a.generated_entities[i]) != str(b.generated_entities[i]):
				same = false
				break
	var h := a.gen_height(700, 200)
	t.check(same and h == b.gen_height(700, 200) and a.get_block(700, h, 200) == b.get_block(700, h, 200)
		and str(Carvings.sites_of(a)) == str(Carvings.sites_of(b)),
		"made in the background, the region is the same as made at once (%d things, carvings and ground)" % a.generated_entities.size())
	t.check(str(a.gen.cave_springs) == str(b.gen.cave_springs) and a.springs == b.springs
		and str(a.gen.cave_passages) == str(b.gen.cave_passages),
		"and so are its caves and their springs, carved and traced a little each frame (%d springs)" % a.springs.size())
	# A region still being made is finished at once when a player gets close
	# or a column of it is touched.
	var c := _world(seed)
	c.queue_regions_near([Vector3(700, 0, 100)], 10.0)
	c.step_regions(2.0)
	c.step_regions(2.0)
	t.check(c.gen.is_building(r), "a region is being made in the background")
	c.ensure_regions_near([Vector3(700, 0, 100)], 10.0)
	t.check(c.gen.is_built(r) and not c.gen.is_building(r) and c.generated_entities.size() == a.generated_entities.size(),
		"a player coming close finishes it at once")
	var d := _world(seed)
	d.queue_regions_near([Vector3(700, 0, 100)], 10.0)
	d.step_regions(2.0)
	var top := d.surface_block_y(700, 200)
	t.check(not d.gen.is_building(r) and d.gen.is_built(r) and top == a.surface_block_y(700, 200),
		"touching a column of a region being made finishes it first")
	# The queue follows the players: after a jump across the map the regions
	# round the new place come first, and those queued round the old place
	# that no one is near any more leave it (they were made first before, and
	# the land ahead then had to be made at once).
	var e := _world(seed)
	e.queue_regions_near([Vector3(700, 0, 100)], 600.0)
	var old_first: Vector2i = e._region_queue[0]
	var there := Vector3(100, 0, 900)
	var joined := e.queue_regions_near([there], 300.0)
	var in_order := not e._region_queue.is_empty()
	var last := -1.0
	for q in e._region_queue:
		var dist := _region_m(q, there)
		if dist > 300.0 or dist < last:
			in_order = false
		last = dist
	t.check(in_order and joined >= 0 and not e._region_queue.has(old_first),
		"after a jump the queue holds the regions round the new place, nearest first (%s), and drops those left behind (%s)" % [str(e._region_queue), str(old_first)])
	e.queue_regions_near([there, Vector3(700, 0, 100)], 600.0)
	t.check(e._region_queue.has(old_first) and e._region_queue.find(old_first) == e._region_queue.rfind(old_first),
		"a region two players are near is queued once, by the nearer of them")

	# Land ahead of a moving player (Kyle, 2026-12-23: flying outran the
	# land being made): the region their way leads into joins the queue
	# before they are near it, ahead of regions that are nearer but off
	# their way.
	var f := _world(seed)
	var here := Vector3(100, 0, 100)
	f.queue_regions_near([here], 300.0)
	var standing: Array = f._region_queue.duplicate()
	f.queue_regions_near([here], 300.0, [Vector3(868, 0, 100)])
	t.check(not standing.has(r) and f._region_queue[0] == r
		and f._region_queue.size() > standing.size(),
		"a player heading east has the region ahead queued first (%s), which standing there doesn't queue (%s)" % [str(f._region_queue), str(standing)])
	f.queue_regions_near([here], 300.0, [here])
	t.check(str(f._region_queue) == str(standing), "standing still again, the queue is the one round the player")
	# Late land is waited for, not made in one frame (Kyle, 2026-12-23): the
	# chunk mesher asks whether a column's region is on its way.
	var per: int = WorldGenerator.REGION / VoxelDefs.CHUNK
	var col_r := Vector2i(r.x * per + 3, r.y * per + 3)
	var g := _world(seed)
	t.check(not g.regions_coming([col_r]), "a region no one has queued isn't on its way (the mesher makes it)")
	g.queue_regions_near([Vector3(700, 0, 100)], 10.0)
	t.check(g.regions_coming([col_r]) and not g.region_ready(col_r), "a queued region is on its way")
	g.step_regions(2.0)
	t.check(g.gen.is_building(r) and g.regions_coming([col_r, Vector2i(3, 3)]), "and so is one being made, beside columns of a region that is ready")
	var filled_before := g.filled.size()
	var pv := PaintViews.new()
	pv.setup(g)
	pv.scan(Vector3(700, 40, 100))
	t.check(g.gen.is_building(r) and g.filled.size() == filled_before, "the paint scan leaves land no one has filled alone (it finished the region in one frame)")
	pv.free()
	# A lookup of the water network that misses its cache on the main thread
	# while the region's column workers run waits for them before adding its
	# key: adding to a table workers read can move it under them and crash
	# the game (the generator crash hunt, 2026-12-24; .claude/rules/frame-time.md).
	var far_r := Vector2i(40, 40)
	t.check(g.gen._job.has("gid") and not g.gen._net_chan.has(far_r), "the region's column workers are still out (for the next check)")
	g.gen._chans_of(far_r)
	t.check(g.gen._net_chan.has(far_r) and not g.gen._job.has("gid") and g.gen.is_building(r),
		"a network lookup of far land while they run waits for them first, and the region stays in progress")
	g.ensure_regions_near([Vector3(700, 0, 100)], 10.0)
	t.check(g.gen.is_built(r) and not g.gen.is_building(r) and g.generated_entities.size() == a.generated_entities.size(),
		"and the region is then finished from their data as usual")
	g.gen.wait_workers()
	# The authority works out where a player is heading from how far they
	# moved since its last look; a jump across the map isn't a heading.
	var au: GameAuthority = t.authority
	var pid: int = au.players.keys()[0]
	var saved_pos: Vector3 = au.players[pid]["pos"]
	var saved_was = au._region_was.get(pid)
	var saved_ahead = au._region_ahead.get(pid)
	au.players[pid]["pos"] = Vector3(100, 40, 100)
	au.region_ahead(pid, 1.0)
	au.players[pid]["pos"] = Vector3(114, 45, 100)
	var to: Vector3 = au.region_ahead(pid, 1.0)
	t.check(to.is_equal_approx(Vector3(114.0 + 14.0 * GameAuthority.REGION_LOOK_S, 45, 100)),
		"flying east at 14 m/s, land is begun %d s ahead (%s)" % [int(GameAuthority.REGION_LOOK_S), str(to)])
	au.players[pid]["pos"] = Vector3(149, 45, 100)
	to = au.region_ahead(pid, 1.0)
	t.check(is_equal_approx(to.x, 149.0 + GameAuthority.REGION_LOOK_MAX_M), "and never further ahead than %d m" % int(GameAuthority.REGION_LOOK_MAX_M))
	to = au.region_ahead(pid, 1.0)
	t.check(to == Vector3(149, 45, 100), "a player standing still has no way ahead")
	au.players[pid]["pos"] = Vector3(900, 45, 900)
	to = au.region_ahead(pid, 1.0)
	t.check(to == Vector3(900, 45, 900), "a jump across the map isn't taken for a heading")
	au.players[pid]["pos"] = saved_pos
	for pair in [[au._region_was, saved_was], [au._region_ahead, saved_ahead]]:
		var d2: Dictionary = pair[0]
		if pair[1] == null:
			d2.erase(pid)
		else:
			d2[pid] = pair[1]


## Metres from `v` to the nearest point of region `r`.
static func _region_m(r: Vector2i, v: Vector3) -> float:
	var size := float(WorldGenerator.REGION)
	var dx := maxf(0.0, maxf(r.x * size - v.x, v.x - (r.x + 1) * size))
	var dz := maxf(0.0, maxf(r.y * size - v.z, v.z - (r.y + 1) * size))
	return sqrt(dx * dx + dz * dz)
