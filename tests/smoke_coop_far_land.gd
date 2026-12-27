extends RefCounted
## Smoke checks for a co-op client giving back far land (question 93001 (b),
## Block, 2026-12-27: the land's data first): a joined game drops filled
## columns no player changed far from every player it knows of, packs far
## column data and stows far regions' land in a file (FarLand), as the host
## does, keeps a chunk the host changed, keeps its generated entities, takes a
## host change in land that is away when the land comes back, and the land
## comes back exactly as it was when a player comes near. Own file, found by
## the step finder; `t` = the smoke test.


static func run(t) -> void:
	print("-- Co-op: a joined game gives back far land")
	var seed: int = t.world.world_seed
	var here := Vector3(100, 40, 100)
	var far := Vector3(100, 40, 2600)   # south of the map: nothing to make there
	var w := VoxelWorld.new()
	w.set_span(1, 1, 2, 2)
	w.generate(seed, true, [here])
	w.keep_m = 100.0
	var ents := EntityManager.new()
	t.get_root().add_child(ents)
	GeneratedEntities.spawn_all(w, ents)
	w.region_built.connect(func(_r: Vector2i, list: Array) -> void:
		GeneratedEntities.add_region(w, ents, list, w.region_in_background))
	var a := ReplicaAuthority.new()
	t.get_root().add_child(a)
	a.setup(w, ents, t.clock)
	a.add_player(1, here)
	a.update_player_position(1, here)
	a.land_ahead = true
	var r0 := Vector2i.ZERO
	w.prefill(w.columns_near(here, 48.0))
	var n_filled := w.filled.size()
	# A chunk the host changed (sent as the host has it), and one it will
	# change while this player is far away, in a column filled then let go.
	var cc := Vector2i(6, 6)
	var cc2 := Vector2i(8, 6)
	var bx := cc.x * 16 + 5
	var bz := cc.y * 16 + 5
	var by := w.surface_block_y(bx, bz)
	var bx2 := cc2.x * 16 + 5
	var bz2 := cc2.y * 16 + 5
	var by2 := w.surface_block_y(bx2, bz2)
	var cd := Vector3i(cc.x, by >> 4, cc.y)
	var cd2 := Vector3i(cc2.x, by2 >> 4, cc2.y)
	var was2 := w.get_block(bx2, by2, bz2)
	w.set_block(bx, by, bz, VoxelDefs.CLAY)
	w.set_block(bx2, by2, bz2, VoxelDefs.CLAY)
	var saved := w.chunk_at(cd).to_save()
	var saved2 := w.chunk_at(cd2).to_save()
	w._reset_column(cc)   # filled again from the seed, then the host's copy written over it
	w._reset_column(cc2)
	w.chunk_at(cd)
	w.net_take_chunk(cd, saved)
	t.check(n_filled > 30 and w.filled.has(cc) and w.chunk_at(cd).modified and w.get_block(bx, by, bz) == VoxelDefs.CLAY
		and not w.filled.has(cc2) and w.get_block(bx2, by2, bz2) == was2,
		"the client holds filled land round its player and a chunk the host changed (%d columns)" % n_filled)
	var heights := {}
	for p in [Vector2i(300, 40), Vector2i(20, 470), Vector2i(500, 500), Vector2i(-200, 300)]:
		heights[p] = w.gen_height(p.x, p.y)
	var n_ents := ents.entities.size()
	var ent_copy := str(ents.entities)

	# The player goes far away: the land round where it was is given back.
	a.update_player_position(1, far)
	var frames := 0
	while frames < 20000:
		a.tick(GameAuthority.UNLOAD_INTERVAL)
		frames += 1
		if FarLand.is_stowed(w, r0) and not FarLand.busy(w) and w.filled.size() <= 1:
			break
	t.check(w.filled.size() == 1 and w.filled.has(cc) and w.chunk_at(cd).modified,
		"far columns no player changed are dropped (%d filled left), the one the host changed is kept" % w.filled.size())
	var dir: String = FarLand._state(w)["dir"]
	t.check(FarLand.is_stowed(w, r0) and w.stowed_columns > 0 and dir != "" and FileAccess.file_exists(FarLand._path(dir, r0)),
		"far regions' land is stowed in a file (%d columns, regions %s, %d frames)" % [w.stowed_columns, FarLand.regions(w), frames])
	var guard := 0
	while w._pack_i < w._pack_size and guard < 20000:
		a.tick(0.016)
		guard += 1
	var away := 0
	var left := 0
	for c in w.columns:
		if WorldGenerator.region_of_column(c) == r0:
			if w.columns[c] is Array:
				left += 1
			else:
				away += 1
	# Columns beside a region not made yet stay as arrays (`GenPlacement._settled`), as on the host.
	t.check(away > 800, "and the rest of its column data is packed (%d packed or stowed, %d beside land not made)" % [away, left])
	var ints := 0
	for e in w.generated_entities:
		if e is int:
			ints += 1
	t.check(ints == 0 and ents.entities.size() == n_ents and str(ents.entities) == ent_copy,
		"the generated things stay as they were: only the land's data goes (%d)" % n_ents)
	# The host changes a chunk in land that is away: kept until it is filled here.
	w.net_take_chunk(cd2, saved2)
	t.check(w.net_late.has(cd2) and not w.filled.has(cc2), "a host change in land given back waits for it")

	# Back near: the land comes back as it was, with the host's changes.
	a.update_player_position(1, here)
	frames = 0
	while (FarLand.is_stowed(w, r0) or FarLand.coming_back(w)) and frames < 2000:
		a.tick(GameAuthority.UNLOAD_INTERVAL)
		frames += 1
	t.check(not FarLand.is_stowed(w, r0) and w.stowed_columns == 0, "coming back near takes the land back (%d frames)" % frames)
	var same := true
	for p in heights:
		same = same and w.gen_height(p.x, p.y) == heights[p]
	t.check(same and w.get_block(bx, by, bz) == VoxelDefs.CLAY and w.get_block(bx2, by2, bz2) == VoxelDefs.CLAY and not w.net_late.has(cd2),
		"the seed's land is as it was, and both of the host's changes are there")
	# A game with it off (and one not joined) keeps everything, as before.
	a.far_land = false
	w.prefill(w.columns_near(here, 48.0))
	var kept := w.filled.size()
	a.update_player_position(1, far)
	for i in 5:
		a.tick(GameAuthority.UNLOAD_INTERVAL)
	t.check(w.filled.size() == kept and not FarLand.busy(w) and FarLand.regions(w).is_empty(), "with it off nothing is given back")
	if w.gen.job_region() != null:
		w.gen.step_job(-1.0)   # a region started round `here`: its workers finish before the world goes
	w.prefill_poll(true)
	a.queue_free()
	ents.queue_free()
	FarLand.clear(w)
	w.free()
