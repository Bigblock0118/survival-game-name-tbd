extends RefCounted
## Smoke checks for chunk streaming (world generation phase 2, step 2):
## chunk meshes and entity drawing tiles only around the focus (the player),
## and the curing pass stepping only the active area near players, with
## cells that were out of range catching up on the hours they missed. Own
## file so parallel branches don't collide in smoke_test.gd; run from there
## with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- chunk streaming: meshes, drawing tiles and the active area around players")
	_meshes(t, site)
	_tiles(t, site)
	_active_area(t, site)


static func _meshes(t, site: Vector3i) -> void:
	var w: VoxelWorld = t.world
	var focus := Node3D.new()
	t.root.add_child(focus)
	focus.global_position = Vector3(site) + Vector3(0.5, 1.0, 0.5)
	var r := ChunkRenderer.new(w)
	t.root.add_child(r)
	r.set_view_distance(64.0)
	r.focus_node = focus
	r.build_all_now()
	var far := 0
	for cc in r._instances:
		if ChunkRenderer._col_dist(cc, focus.global_position) > r.stream_radius() + ChunkRenderer.UNLOAD_MARGIN:
			far += 1
	var near_count := r.chunk_mesh_count()
	t.check(near_count > 0 and far == 0 and near_count < w.chunks.size() / 8,
		"only chunks around the player are meshed (%d of %d, %d out of range)" % [near_count, w.chunks.size(), far])
	# Walk 300 m away: the old meshes go, new ones come.
	var old_cc: Vector3i = r._instances.keys()[0]
	focus.global_position += Vector3(300, 0, 0) if site.x < 600 else Vector3(-300, 0, 0)
	r.stream_around(focus.global_position)
	# The queue is nearest first, each chunk once (a packed sort since the
	# walk test's slow frames, 2026-12-22).
	var in_order := not r._pending.is_empty()
	var seen := {}
	var last := -1.0
	for cc in r._pending:
		var d := ChunkRenderer._col_dist(cc, focus.global_position)
		if d < last or seen.has(cc):
			in_order = false
		last = d
		seen[cc] = true
	var ties := ChunkRenderer.nearest_first([Vector3i(3, 0, 0), Vector3i(1, 0, 0), Vector3i(2, 0, 0), Vector3i(0, 0, 0)],
		PackedFloat32Array([5.0, 0.0, 5.0, 2.5]))
	t.check(in_order and ties == [Vector3i(1, 0, 0), Vector3i(0, 0, 0), Vector3i(3, 0, 0), Vector3i(2, 0, 0)],
		"walking on queues new chunks nearest first, each once (%d queued)" % r._pending.size())
	r.flush()
	var stale := 0
	for cc in r._instances:
		if ChunkRenderer._col_dist(cc, focus.global_position) > r.stream_radius() + ChunkRenderer.UNLOAD_MARGIN:
			stale += 1
	t.check(not r._instances.has(old_cc) and stale == 0 and r.chunk_mesh_count() > 0,
		"walking away frees the old meshes and meshes the new ground (%d meshes)" % r.chunk_mesh_count())
	# An edit out of range doesn't mesh until the player comes back.
	var back := Vector3(site) + Vector3(0.5, 1.0, 0.5)
	w.set_block(site.x, site.y + 3, site.z, VoxelDefs.DIRT)
	r._collect_dirty()
	var queued_far := false
	for cc in r._pending:
		if ChunkRenderer._col_dist(cc, back) < 1.0:
			queued_far = true
	focus.global_position = back
	r.stream_around(back)
	r.flush()
	var cc_edit := Vector3i(site.x >> 4, (site.y + 3) >> 4, site.z >> 4)
	t.check(not queued_far and r._instances.has(cc_edit), "an edit far away is meshed only once the player is back")
	w.set_block(site.x, site.y + 3, site.z, VoxelDefs.AIR)
	r.queue_free()
	focus.queue_free()


static func _tiles(t, site: Vector3i) -> void:
	var em: EntityManager = t.entities
	var focus := Node3D.new()
	t.root.add_child(focus)
	focus.global_position = Vector3(site)
	var ev := EntityViews.new(em)
	t.root.add_child(ev)
	ev.set_view_distance(96.0)
	ev.focus_node = focus
	ev._on_reset()
	ev.build_near_now()
	var built := ev._tiles.size()
	var with_entities := ev._tile_ids.size()
	var far := 0
	for k in ev._tiles:
		if EntityViews._tile_dist(k, focus.global_position) > ev.view_distance + EntityViews.TILE * 1.5:
			far += 1
	t.check(built > 0 and far == 0 and built < with_entities,
		"trees and plants are drawn only in tiles around the player (%d of %d tiles)" % [built, with_entities])
	# A tree felled near the player redraws only its own tile.
	var trees := em.within_xz(Vector3(site), 60.0, ["tree"])
	if not trees.is_empty():
		var tree: Dictionary = trees[0]
		var k := EntityViews.tile_of(tree["pos"])
		ev._dirty_tiles.clear()
		em.changed(int(tree["id"]))
		t.check(ev._dirty_tiles.size() == 1 and ev._dirty_tiles.has(k), "a change to a tree marks only its own tile for redrawing")
	focus.global_position += Vector3(400, 0, 0) if site.x < 600 else Vector3(-400, 0, 0)
	ev._process(0.0)
	var stale := 0
	for k in ev._tiles:
		if EntityViews._tile_dist(k, focus.global_position) > ev.view_distance + EntityViews.TILE * 1.5:
			stale += 1
	t.check(stale == 0, "tiles left far behind are freed")
	ev.queue_free()
	focus.queue_free()


static func _active_area(t, site: Vector3i) -> void:
	var a: GameAuthority = t.authority
	var em: EntityManager = t.entities
	var saved_pos: Vector3 = a.players[1]["pos"]
	var here := Vector3(site) + Vector3(0.5, 1.0, 0.5)
	var away := here + (Vector3(500, 0, 0) if site.x < 500 else Vector3(-500, 0, 0))
	a.players[1]["pos"] = here
	a.cure_now()   # starts the curing clock when no earlier check has (a smoke shard run alone)
	var near_id := em.add(Gathering.stack_of("nettle_stalks", "nettle", "fresh", 2).merged({"type": "item", "pos": here + Vector3(1, 0, 0)}))
	var far_pos := away + Vector3(0, 0, 0)
	var far_id := em.add(Gathering.stack_of("nettle_stalks", "nettle", "fresh", 2).merged({"type": "item", "pos": far_pos}))
	t.check(ActiveArea.is_active(a, here) and not ActiveArea.is_active(a, far_pos), "ground near the player is active, 500 m off isn't")
	# The player was over there when the far stalks were laid, then left.
	a.players[1]["pos"] = far_pos
	t.clock.hours += 0.01
	a.cure_now()
	a.players[1]["pos"] = here
	t.clock.hours += 0.01
	a.cure_now()
	var t0: float = t.clock.hours
	t.clock.hours += 30.0
	a.cure_now()
	var near_cond: String = em.get_entity(near_id)["state"]["parts"][0]["condition"]
	var far_cond: String = em.get_entity(far_id)["state"]["parts"][0]["condition"]
	t.check(near_cond == "retted" and far_cond == "fresh", "only the active area is stepped (near: %s, far: %s)" % [near_cond, far_cond])
	# The player walks over: the far cell catches up on the hours it missed.
	a.players[1]["pos"] = away
	t.clock.hours += 0.1
	a.cure_now()
	far_cond = em.get_entity(far_id)["state"]["parts"][0]["condition"]
	t.check(far_cond == "retted", "a cell the player comes back to catches up on the hours it missed (%s after %.0f h)" % [far_cond, t.clock.hours - t0])
	var saved := a.to_save()
	t.check((saved.get("cell_cured", {}) as Dictionary).size() > 0, "the active area's catch-up times are saved")
	em.remove(near_id)
	em.remove(far_id)
	a.players[1]["pos"] = saved_pos
