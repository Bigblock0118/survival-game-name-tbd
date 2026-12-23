extends RefCounted
## Smoke checks for the stutter pass (asked for by Block, 2026-12-19): work
## that new land brings is spread over frames, and each piece comes out the
## same as when done at once. The background region as a whole is compared
## in smoke_region_jobs.gd. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- stutter pass: new land's work spread over frames, same results")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = a.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the stutter tests")
	_springs(t, w, site)
	_carving_search(t, w)
	_entities_join(t, w)
	_animals(t, a, site)
	_column_fills(t, w, site)
	_small(t)
	_slot_redraws(t)


## A cave spring's search for water, stopped and picked up again, finds the
## same path as in one go.
static func _springs(t, w: VoxelWorld, site: Vector3i) -> void:
	var r := Vector2i(floori(float(site.x) / WorldGenerator.REGION), floori(float(site.z) / WorldGenerator.REGION))
	var lo := r * WorldGenerator.REGION + Vector2i(16, 16)
	var hi := (r + Vector2i.ONE) * WorldGenerator.REGION - Vector2i(17, 17)
	var same := 0
	var tried := 0
	var pauses := 0
	var found := 0
	for i in 8:
		var start := Vector2i(clampi(site.x - 90 + i * 27, lo.x, hi.x), clampi(site.z + 70 - i * 19, lo.y, hi.y))
		if w.gen_height(start.x, start.y) < 0 or w.water_surface(start.x, start.y) >= 0:
			continue
		tried += 1
		var whole := Caves._spring_path(w, start, lo, hi, 160, 8000)
		var ps := {}
		var got = null
		var calls := 0
		while got == null and calls < 1000:
			got = Caves._spring_path_some(w, start, lo, hi, 160, 8000, ps, 0)   # the clock is always past 0
			calls += 1
		pauses += calls - 1
		if got != null and str(got) == str(whole):
			same += 1
		if whole.size() >= 3:
			found += 1
	t.check(tried >= 4 and same == tried and pauses > tried,
		"a spring's search for water in steps finds the same path (%d of %d, %d stops, %d reached water)" % [same, tried, pauses, found])


## The search for a rock face to carve, in steps.
static func _carving_search(t, w: VoxelWorld) -> void:
	var same := 0
	var tried := 0
	var stops := 0
	for i in mini(3, w.outcrops.size()):
		var oc: Vector2 = w.outcrops[i]
		if not w.regions_ready(w._carve_columns(oc)):
			continue
		tried += 1
		var whole := Carvings.find_face(w, oc, Carvings.search_m())
		var st := {}
		var got = null
		var calls := 0
		while got == null and calls < 100000:
			got = Carvings.find_face_some(w, oc, Carvings.search_m(), st, 0)
			calls += 1
		stops += calls - 1
		if got != null and str(got) == str(whole):
			same += 1
	t.check(tried > 0 and same == tried and stops > 0, "the search for a rock face in steps finds the same face (%d of %d, %d stops)" % [same, tried, stops])
	# An outcrop whose search reaches a region not made yet waits for it.
	var waiting_ok := true
	for item in w._carve_wait:
		if w._carve_ready(item):
			waiting_ok = false
	t.check(waiting_ok and w._carve_todo.is_empty(), "outcrops beside land not made yet wait for it (%d waiting)" % w._carve_wait.size())
	# The clue marks leave ground nobody has looked at alone.
	var far_site := {"base": Vector3i(-100000, 10, -100000), "right": Vector3i(1, 0, 0)}
	t.check(Carvings.untouched(w, far_site), "a carving whose ground is not filled yet counts as untouched without filling it")


## A background region's entities join over frames, in order, and a region
## made at once or a save takes in whatever is still joining first.
static func _entities_join(t, w: VoxelWorld) -> void:
	var src: Array = w.generated_entities
	if src.size() < 400:
		t.check(false, "the world has generated entities to test joining with")
		return
	var w2 := VoxelWorld.new()
	var em := EntityManager.new()
	GeneratedEntities.spawn_all(w2, em)
	var first: Array = src.slice(0, 300)
	var second: Array = src.slice(300, 400)
	var gone := int((first[5] as Dictionary)["id"])
	(w2.get_meta(GeneratedEntities.PENDING)["removed"] as Dictionary)[gone] = true
	var signals: Array = []
	em.generated_added.connect(func(ids: Array) -> void: signals.append(ids.size()))
	GeneratedEntities.add_region(w2, em, first, true)
	t.check(em.entities.is_empty() and GeneratedEntities.joining(w2) == 300, "a background region's entities wait to join")
	GeneratedEntities.join_some(w2, em, 0)
	var after_one := em.entities.size()
	t.check(after_one > 0 and after_one <= 64 and GeneratedEntities.joining(w2) == 300 - 64,
		"each frame takes some of them in (%d in, %d to go)" % [after_one, GeneratedEntities.joining(w2)])
	# Its own copies: changing a joined entity leaves the pristine one alone.
	var some_id := int((first[0] as Dictionary)["id"])
	t.check(not is_same(em.get_entity(some_id), first[0]), "a joined entity is a copy of the generated one")
	# A region made at once goes in after everything still joining.
	GeneratedEntities.add_region(w2, em, second)
	t.check(GeneratedEntities.joining(w2) == 0 and em.entities.size() == 399 and not em.entities.has(gone),
		"a region made at once takes the waiting ones in first, minus what a save removed (%d)" % em.entities.size())
	t.check(signals.size() >= 3, "each batch is announced to the views (%d batches)" % signals.size())
	# A save leaves the queue joining over frames, and its waiting entities
	# aren't saved removed (the efficiency audit, 2026-12-21: a save used to
	# take them all in at once, ~75 ms).
	var w3 := VoxelWorld.new()
	var em3 := EntityManager.new()
	GeneratedEntities.spawn_all(w3, em3)
	w3.generated_entities = first.duplicate()
	GeneratedEntities.add_region(w3, em3, first, true)
	var saved := GeneratedEntities.to_save(w3, em3)
	t.check(GeneratedEntities.joining(w3) == 300 and (saved["removed"] as PackedInt64Array).is_empty() and em3.entities.is_empty(),
		"a save leaves waiting entities to join, and none reads as removed")
	em.free()
	em3.free()
	w2.free()
	w3.free()


## Spawning one species for one player a frame brings the same animals as
## trying them all at once.
static func _animals(t, a: GameAuthority, site: Vector3i) -> void:
	var saved_hours := a.clock.hours
	var saved_pos: Vector3 = a.players[1]["pos"]
	var frozen := a.survival_frozen
	a.survival_frozen = true
	for e in a.entities.typed("animal").duplicate():
		a.entities.remove(int(e["id"]))
	a.players[1]["pos"] = Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	a.clock.hours = 48.0 + 12.05
	Animals.keep_population(a)
	var at_once := _census(a)
	for e in a.entities.typed("animal").duplicate():
		a.entities.remove(int(e["id"]))
	Animals.queue_population(a)
	var q: Array = a.get_meta(Animals.SPAWN_META)
	var pairs := q.size()
	t.check(pairs == a.players.size() * (Animals.cfg("species") as Dictionary).size() and a.entities.typed("animal").is_empty(),
		"the spawn check queues every species for every player (%d)" % pairs)
	Animals.spawn_queued(a)
	t.check(q.size() == pairs - 1, "one species is tried a frame")
	var frames := 1
	while not (a.get_meta(Animals.SPAWN_META) as Array).is_empty() and frames < 1000:
		Animals.spawn_queued(a)
		frames += 1
	Animals.spawn_queued(a)   # an empty queue does nothing
	var spread := _census(a)
	t.check(not at_once.is_empty() and str(spread) == str(at_once),
		"spread over %d frames, the same animals spawn as all at once (%s)" % [frames, str(spread)])
	for e in a.entities.typed("animal").duplicate():
		a.entities.remove(int(e["id"]))
	a.clock.hours = saved_hours
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = frozen


## How many wild adults of each species there are, sorted.
static func _census(a: GameAuthority) -> Array:
	var n := {}
	for e in a.entities.typed("animal"):
		if not Husbandry.is_young(e):
			n[e["species"]] = int(n.get(e["species"], 0)) + 1
	var out: Array = []
	for sp in n:
		out.append("%s %d" % [sp, n[sp]])
	out.sort()
	return out


## What the chunk mesher asks before it draws a chunk ahead of the player:
## which columns still need filling (to fill them on the worker threads).
static func _column_fills(t, w: VoxelWorld, site: Vector3i) -> void:
	# The smoke world is filled whole: put one untouched column far from the
	# test site back to "not filled yet", as `unload_far` does behind a player.
	var cc := Vector3i(-1, -1, -1)
	var c0 := Vector2i(site.x >> 4, site.z >> 4)
	for ring in range(12, 30):
		for d in [Vector2i(ring, 0), Vector2i(-ring, 0), Vector2i(0, ring), Vector2i(0, -ring)]:
			var k: Vector2i = c0 + d
			if cc.x != -1 or not w.in_map_column(k.x - 1, k.y - 1) or not w.in_map_column(k.x + 1, k.y + 1) or not w.region_ready(k) or not w.filled.has(k):
				continue
			var touched := false
			for cy in w.size_chunks.y:
				if w._chunk_raw(Vector3i(k.x, cy, k.y)).modified:
					touched = true
			if not touched:
				cc = Vector3i(k.x, 0, k.y)
	if cc.x == -1:
		t.check(false, "found an untouched chunk column far from the test site")
		return
	var before := w.get_block(cc.x * 16 + 5, w.surface_block_y(cc.x * 16 + 5, cc.z * 16 + 5), cc.z * 16 + 5)
	w._reset_column(Vector2i(cc.x, cc.z))
	var need := w.mesh_columns_unfilled(cc)
	t.check(need.has(Vector2i(cc.x, cc.z)) and w.regions_ready(need) and w.mesh_columns_made(cc),
		"a chunk ahead lists the columns its mesh still needs (%d)" % need.size())
	var started := w.prefill_start(need)
	t.check(started == need.size(), "they start filling on the worker threads (%d)" % started)
	w.prefill_poll(true)
	t.check(w.mesh_columns_unfilled(cc).is_empty() and w.columns_to_fill(cc) == 0 and w.filled.has(Vector2i(cc.x, cc.z)),
		"once the fills are in, the chunk can be drawn without filling on the main thread")
	t.check(w.get_block(cc.x * 16 + 5, w.surface_block_y(cc.x * 16 + 5, cc.z * 16 + 5), cc.z * 16 + 5) == before,
		"and the column filled that way is the same ground as before")


static func _small(t) -> void:
	# A test can hold the game to a smaller machine (the CI walk check on Low, question 1617).
	WorkerThreads.limit_processors(2)
	t.check(WorkerThreads.processors() <= 2 and WorkerThreads.count() <= 2 and WorkerThreads.background_count() == 1,
		"limit_processors(2) makes the game count 2 threads (%d, %d, %d)" % [WorkerThreads.processors(), WorkerThreads.count(), WorkerThreads.background_count()])
	WorkerThreads.limit_processors(0)
	t.check(WorkerThreads.processors() == OS.get_processor_count(), "limit_processors(0) lifts the limit")
	var bg := WorkerThreads.background_count()
	t.check(bg >= 1 and bg <= WorkerThreads.count() and (OS.get_processor_count() < 4 or bg <= OS.get_processor_count() - 2),
		"background region work leaves threads free for chunk fills (%d of %d)" % [bg, WorkerThreads.count()])
	# Every trunk thickness of a pack tree is known ahead (built behind the
	# loading screen), and the one a tree picks is among them.
	var m := BlockTextures.model("tree.birch")
	if m.is_empty() or (m.get("girth", []) as Array).size() < 2:
		t.check(true, "no pack birch with trunk thicknesses to check")
	else:
		var base := str((m["near"] as Array)[0])
		var all := TreeGirth.all_paths(base, m["girth"])
		var ok := all.size() == TreeGirth.STEPS.size() - 1
		for radius in [0.1, 0.2, 0.3, 0.45, 0.7]:
			var p := TreeGirth.path_for(base, base, m["girth"], radius, 1.0)
			if p != base and not all.has(p):
				ok = false
		t.check(ok, "every trunk thickness of a tree model is listed for loading ahead (%d)" % all.size())
	# The snow series of the next latitude band, run ahead a little at a
	# time, gives the same depth as worked out when asked.
	var was_fixed := Climate.is_fixed()
	Climate.set_fixed(false)
	var hours := 24.0 * 200.0 + 7.0
	var lat := 51.4
	var next := float(roundi(lat) + 1)
	Snow.reset()
	var plain := [Snow.value(hours, next, "snow"), Snow.value(hours, next, "water"), Snow.value(hours, next, "ice"), Snow.value(hours, next, "deep_ice")]
	Snow.reset()
	var calls := 0
	var bands: Dictionary = {}
	while calls < 2000:
		Snow.warm_near(hours, lat, 24)
		calls += 1
		bands = Snow._state()["b"]
		if bands.has(roundi(lat) + 1) and (bands[roundi(lat) + 1]["snow"] as PackedFloat32Array).size() >= floori(hours) - Snow.anchor_hour(hours) + 2:
			break
	var warmed := [Snow.value(hours, next, "snow"), Snow.value(hours, next, "water"), Snow.value(hours, next, "ice"), Snow.value(hours, next, "deep_ice")]
	t.check(calls > 3 and calls < 2000 and bands.has(roundi(lat) - 1) and str(plain) == str(warmed),
		"snow worked out ahead for the next latitude, a day's hours a frame, matches (%d frames, %s)" % [calls, str(warmed)])
	Snow.reset()
	Climate.set_fixed(was_fixed)


## A HUD slot shown the same stack again doesn't redraw; a changed count,
## selection or a stack changed in place does (the trim pass, 2026-12-20).
static func _slot_redraws(t) -> void:
	var slot := ItemSlot.new()
	var st := {"item": "stick", "count": 2}
	slot.show_stack(st, false)
	var k0 := slot._drawn_key
	slot.show_stack(st, false)
	var same := slot._drawn_key == k0
	st["count"] = 3   # changed in place, as inventories are
	slot.show_stack(st, false)
	var k1 := slot._drawn_key
	slot.show_stack(st, true)
	var k2 := slot._drawn_key
	slot.show_stack(null, true)
	t.check(same and k1 != k0 and k2 != k1 and slot._drawn_key != k2,
		"a HUD slot redraws only when its stack, count or selection changes")
	slot.free()
