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
	# The next region made is the one nearest the players now, not the first
	# queued: a player who has walked on since is nearer to a later one (the
	# 2026-12-23 bug test: land ahead was made late, at once, a freeze of seconds).
	var e := _world(seed)
	e.queue_regions_near([Vector3(100, 0, 700)], 600.0)   # queued round a player to the south
	var south: Vector2i = e._region_queue[0]
	e.step_regions(2.0, [Vector3(700, 0, 100)])   # who is in the east by the time a region is begun
	t.check(south == Vector2i(0, 1) and e.gen.is_building(r) and e._region_queue.has(south),
		"the background builder takes the queued region nearest the players now (%s first queued, %s begun)" % [south, e.gen.job_region()])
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


## Metres from `v` to the nearest point of region `r`.
static func _region_m(r: Vector2i, v: Vector3) -> float:
	var size := float(WorldGenerator.REGION)
	var dx := maxf(0.0, maxf(r.x * size - v.x, v.x - (r.x + 1) * size))
	var dz := maxf(0.0, maxf(r.y * size - v.z, v.z - (r.y + 1) * size))
	return sqrt(dx * dx + dz * dz)
