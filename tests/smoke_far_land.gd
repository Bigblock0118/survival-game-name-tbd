extends RefCounted
## Smoke checks for far regions stowed whole (question 91008, memory flat on
## long trips; FarLand): a region far from every player has its let-go
## entities' seed copies, packed column data and placement caches written to
## its file, a save is the same with it stowed, reading any of it brings the
## region back exactly, a little each frame gives the same as all at once,
## turning round part way puts back what went, land near any player stays,
## and a load leaves far regions let go unless the save changes them.


static func run(t) -> void:
	print("-- far regions stowed whole")
	var seed: int = t.world.world_seed
	var here := Vector3(100, 0, 100)
	var w := VoxelWorld.new()
	w.generate(seed, true, [here])
	w.keep_m = 100.0
	var em := EntityManager.new()
	GeneratedEntities.spawn_all(w, em)
	var r0 := Vector2i.ZERO
	var per := WorldGenerator.REGION / VoxelDefs.CHUNK
	# One tree changed, one plant removed (a player was here).
	var tree_id := -1
	var plant_id := -1
	for e in w.generated_entities:
		if FarEntities.region_of_id(int(e["id"])) != r0:
			continue
		if e["type"] == "tree" and tree_id < 0:
			tree_id = int(e["id"])
		elif e["type"] == "plant" and plant_id < 0:
			plant_id = int(e["id"])
	em.entities[tree_id]["test_mark"] = 1
	em.changed(tree_id)
	em.remove(plant_id)
	var snapshot := em.entities.duplicate(true)
	var full := GeneratedEntities.to_save(w, em).duplicate(true)   # as written to a file: not the live dictionaries
	var a := GameAuthority.new()
	for cz in 8:
		for cx in 8:
			a.cell_cured[Vector2i(cx, cz)] = 0.0
	var quick := GeneratedEntities.to_save(w, em, a).duplicate(true)
	var far := [Vector3(100, 0, 2600)]
	# Let the far land go as the game does: entities, then packed columns.
	FarEntities.check(w, em, far)
	FarEntities.step(w, em, -1)
	var n := FarEntities.let_go(w)
	w.pack_far(far, -1)
	# What r0 holds before stowing, to compare with after it comes back.
	var gen_copy := w.generated_entities.duplicate(true)
	var cols := {}
	var trees := {}
	var clumps := {}
	for dz in per:
		for dx in per:
			var cc := Vector2i(r0.x * per + dx, r0.y * per + dz)
			if w.columns.get(cc) is PackedByteArray:
				cols[cc] = (w.columns[cc] as PackedByteArray).duplicate()
			if w.gen._tree_cache.has(cc):
				trees[cc] = (w.gen._tree_cache[cc] as Array).duplicate(true)
			if w.gen._clump_cache.has(cc):
				clumps[cc] = (w.gen._clump_cache[cc] as Dictionary).duplicate(true)
	t.check(n > 1000 and cols.size() > 100, "r0's entities are let go and its columns packed first (%d, %d)" % [n, cols.size()])

	# Land near any player is never stowed (co-op: the host goes by every player).
	FarLand.check(w, [far[0], here])
	t.check(not FarLand.busy(w) or FarLand._state(w)["job"]["r"] != r0, "a region near any player stays")
	FarLand.take_all_back(w)
	FarLand.clear(w)

	# All at once.
	_stow_all(w, far, -1)
	t.check(FarLand.is_stowed(w, r0), "a far region is stowed (%s)" % [FarLand.regions(w)])
	var stowed_ents := 0
	for e in w.generated_entities:
		if e is int:
			stowed_ents += 1
	t.check(stowed_ents >= n, "its let-go entities' seed copies leave memory (%d of %d let go)" % [stowed_ents, n])
	t.check(w.stowed_columns >= cols.size() and w.columns.get(cols.keys()[0]) is int, "its packed columns leave memory (%d)" % w.stowed_columns)
	var dir: String = FarLand._state(w)["dir"]
	t.check(dir != "" and FileAccess.file_exists(FarLand._path(dir, r0)), "into a file of its own in the user folder")
	t.check(_same_save(GeneratedEntities.to_save(w, em), full), "a save is the same with it stowed")
	t.check(_same_save(GeneratedEntities.to_save(w, em, a), quick), "and a quick save")
	t.check(em.entities.has(tree_id) and em.entities[tree_id].has("test_mark") and not em.entities.has(plant_id), "the changed tree stays, the removed plant stays removed")

	# Reading a stowed column brings its region back exactly.
	var cc0: Vector2i = cols.keys()[0]
	var col = w.column(cc0)
	t.check(col is Array and not FarLand.is_stowed(w, r0), "reading a stowed column takes its region back")
	w.columns[cc0] = VoxelWorld._pack(col)   # packed again, as it was
	t.check(_same_region(w, r0, per, gen_copy, cols, trees, clumps), "everything comes back exactly as it went")
	t.check(not FileAccess.file_exists(FarLand._path(dir, r0)), "and its file is gone")

	# A little each frame: the same as all at once.
	var frames := _stow_all(w, far, 50)
	var ints := 0
	for e in w.generated_entities:
		if e is int:
			ints += 1
	t.check(FarLand.is_stowed(w, r0) and frames > 1 and ints == stowed_ents, "stowing a little each frame gives the same (%d frames)" % frames)
	# A cached tree list read for a region still to be made brings it back.
	if not trees.is_empty():
		var tc: Vector2i = trees.keys()[0]
		var got = FarLand.cached(w.gen, w.gen._tree_cache, tc)
		t.check(got == trees[tc] and not FarLand.is_stowed(w, r0), "a placement cache read takes its region back, exactly")
	else:
		FarLand.take_back(w, r0)
	t.check(_same_region(w, r0, per, gen_copy, cols, trees, clumps), "and it is all as it was")

	# Turning round part way puts back what went.
	FarLand.check(w, far)
	var guard := 0
	while FarLand.busy(w) and FarLand._state(w)["job"]["r"] != r0 and guard < 100:
		FarLand.step(w, -1)
		FarLand.check(w, far)
		guard += 1
	FarLand.step(w, 30)
	t.check(FarLand.busy(w), "part way through stowing")
	FarLand.check(w, [Vector3(100, 0, 512 + 100.0 + 300.0)])   # within keep_m + BACK_M of r0
	t.check(not FarLand.busy(w) and not FarLand.is_stowed(w, r0) and _same_region(w, r0, per, gen_copy, cols, trees, clumps),
		"turning round part way puts back what went")

	# Coming near: the land at once, its entities' copies a little each frame.
	_stow_all(w, far, -1)
	var near_r0 := [Vector3(100, 0, 512 + 100.0 + 300.0)]   # within keep_m + BACK_M, not yet RELOAD_M
	FarLand.check(w, near_r0)
	t.check(FarLand.coming_back(w) and w.stowed_columns == 0, "coming near puts its land back at once, its entities' copies to follow")
	var steps := 0
	while FarLand.coming_back(w) and steps < 10000:
		FarLand.step(w, 30)
		steps += 1
	t.check(steps > 1 and not FarLand.is_stowed(w, r0) and _same_region(w, r0, per, gen_copy, cols, trees, clumps),
		"over a few frames, all as it went (%d steps)" % steps)
	_stow_all(w, far, -1)
	FarLand.check(w, near_r0)
	FarEntities.check(w, em, [here])
	FarLand.check(w, [here])
	GeneratedEntities.join_all(w, em)
	t.check(em.entities == snapshot and not FarLand.is_stowed(w, r0) and FarEntities.let_go(w) == 0, "coming back near, every entity is as it was")
	t.check(_same_region(w, r0, per, gen_copy, cols, trees, clumps), "and so is the land's data")

	# A load leaves far regions let go and stowed unless the save changes them.
	FarEntities.check(w, em, far)
	FarEntities.step(w, em, -1)
	_stow_all(w, far, -1)
	var none := {"removed": PackedInt64Array(), "list": [], "next_id": full["next_id"]}
	t.check(GeneratedEntities.from_save(w, em, none) and FarLand.is_stowed(w, r0) and FarEntities.let_go(w) == n,
		"a load with no change in a far region leaves it away")
	t.check(not em.entities.has(tree_id) or not em.entities[tree_id].has("test_mark"), "and gives the saved world elsewhere (the tree as the seed made it)")
	var ok_load := GeneratedEntities.from_save(w, em, full)
	t.check(ok_load and em.entities == snapshot and not FarLand.is_stowed(w, r0),
		"a load whose changes reach it takes it back and gives the saved world")

	FarLand.clear(w)
	t.check(not DirAccess.dir_exists_absolute(dir), "clearing deletes the files")
	a.free()
	w.free()


## Stow every region far from `far` (`budget_us` a step). Returns the steps.
static func _stow_all(w: VoxelWorld, far: Array, budget_us: int) -> int:
	var frames := 0
	FarLand.check(w, far)
	while FarLand.busy(w) and frames < 100000:
		FarLand.step(w, budget_us)
		frames += 1
		if not FarLand.busy(w):
			FarLand.check(w, far)
	return frames


## Region r's seed copies, packed columns and caches as they were.
static func _same_region(w: VoxelWorld, r: Vector2i, per: int, gen_copy: Array, cols: Dictionary, trees: Dictionary, clumps: Dictionary) -> bool:
	for k in gen_copy.size():
		var e = w.generated_entities[k]
		if FarEntities.region_of_id(int(gen_copy[k]["id"])) == r and e != gen_copy[k]:
			return false
	for cc in cols:
		var c = w.columns.get(cc)
		if c is PackedByteArray:
			if c != cols[cc]:
				return false
		elif not (c is Array and c == VoxelWorld._unpack(cols[cc])):
			return false
	for cc in trees:
		if FarLand.cached(w.gen, w.gen._tree_cache, cc) != trees[cc]:
			return false
	for cc in clumps:
		if FarLand.cached(w.gen, w.gen._clump_cache, cc) != clumps[cc]:
			return false
	return true


## Two saves of generated entities alike (removed ids in any order).
static func _same_save(x: Dictionary, y: Dictionary) -> bool:
	var rx: Array = Array(x["removed"])
	var ry: Array = Array(y["removed"])
	rx.sort()
	ry.sort()
	return rx == ry and x["list"] == y["list"] and x["next_id"] == y["next_id"]
