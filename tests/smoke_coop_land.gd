extends RefCounted
## Smoke checks for a co-op client's land (the 2026-12-23 bug test, asked for
## by Kyle): a joined game makes the land ahead of its player in the
## background, a little each frame, as the host does (it used to make a
## region only when it first read a column of it, at once: a freeze of
## seconds), and a generated thing the host removed in land this client
## hasn't made yet doesn't appear when the land is made here. Own file so
## parallel branches don't collide in smoke_test.gd; run from there with
## `t` = the smoke test.


static func _client(t, seed: int) -> Array:
	var w := VoxelWorld.new()
	w.set_span(1, 1, 2, 2)
	w.generate(seed, true, [Vector3(100, 0, 100)])
	var ents := EntityManager.new()
	t.get_root().add_child(ents)
	GeneratedEntities.spawn_all(w, ents)
	w.region_built.connect(func(_r: Vector2i, list: Array) -> void:
		GeneratedEntities.add_region(w, ents, list, w.region_in_background))
	var a := ReplicaAuthority.new()
	t.get_root().add_child(a)
	a.setup(w, ents, t.clock)
	a.add_player(1, Vector3(100, 40, 100))
	return [w, ents, a]


static func run(t) -> void:
	print("-- Co-op: a joined game makes the land ahead in the background")
	var seed: int = t.world.world_seed
	var r := Vector2i(1, 0)
	# What the region holds, from a world that makes it at once.
	var ref := VoxelWorld.new()
	ref.set_span(1, 1, 2, 2)
	ref.generate(seed, true, [Vector3(100, 0, 100)])
	var before := ref.generated_entities.size()
	ref.ensure_regions_near([Vector3(700, 0, 100)], 10.0)
	var made: Array = ref.generated_entities.slice(before)
	var gone := -1   # a thing in the region the host will have removed
	var kept := -1
	for e in made:
		var p: Vector3 = e["pos"]
		if p.x > 560.0 and p.x < 980.0 and p.z > 40.0 and p.z < 470.0:
			if gone < 0:
				gone = int(e["id"])
			elif kept < 0 and int(e["id"]) != gone:
				kept = int(e["id"])
				break
	var c := _client(t, seed)
	var w: VoxelWorld = c[0]
	var ents: EntityManager = c[1]
	var a: ReplicaAuthority = c[2]
	t.check(gone >= 0 and kept >= 0 and not w.gen.is_built(r) and not ents.entities.has(gone), "the test region isn't made on the client at the start")
	# Before joining (the throwaway first world) nothing is made ahead.
	a.update_player_position(1, Vector3(700, 40, 100))
	a._land_accum = GameAuthority.UNLOAD_INTERVAL
	a.tick(0.1)
	t.check(not a.land_ahead and w._region_queue.is_empty() and w.gen.job_region() == null, "a game that hasn't joined yet makes no land ahead")
	# The host removed a thing there: its removal goes to every client at once.
	NetSync.apply({"del": [gone]}, w, ents, a, 1)
	var some_near := -1
	for id in ents.entities:
		if GeneratedEntities.is_generated_id(int(id)):
			some_near = int(id)
			break
	NetSync.apply({"del": [some_near]}, w, ents, a, 1)
	var pend: Dictionary = (w.get_meta(GeneratedEntities.PENDING) as Dictionary)["removed"]
	t.check(pend.has(gone) and not pend.has(some_near) and not ents.entities.has(some_near),
		"a removal in land not made here yet is remembered; one in land that is made just takes the thing out")
	# Joined: the land ahead is queued and made over many frames.
	a.land_ahead = true
	a._land_accum = GameAuthority.UNLOAD_INTERVAL
	a.tick(0.1)
	t.check(w.gen.is_building(r) or w._region_queue.has(r), "a joined game queues the land ahead of its player")
	var frames := 0
	while (w.gen.job_region() != null or not w._region_queue.is_empty() or not w._carve_todo.is_empty() or GeneratedEntities.joining(w) > 0) and frames < 60000:
		a.tick(0.016)
		OS.delay_msec(1)
		frames += 1
	t.check(w.gen.is_built(r) and not w.gen.is_building(r) and frames > 20, "and makes it over many frames (%d), not at once" % frames)
	var same := w.gen_height(700, 200) == ref.gen_height(700, 200)
	t.check(same and ents.entities.has(kept) and str(ents.entities[kept]) == str(ref.generated_entities.filter(func(e): return int(e["id"]) == kept)[0]),
		"the land and its things come out as the host's seed makes them")
	t.check(not ents.entities.has(gone) and not ((w.get_meta(GeneratedEntities.PENDING) as Dictionary)["removed"] as Dictionary).has(gone),
		"the thing the host removed doesn't appear when the land is made here")
	a.queue_free()
	ents.queue_free()
	w.free()
	ref.free()
