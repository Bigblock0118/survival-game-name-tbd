extends RefCounted
## Smoke checks for far regions' untouched generated entities let go and
## taken back (question 1602, memory given back as players explore;
## FarEntities): only ones as the seed made them go, a save is the same with
## them gone, they come back exactly, a load takes them back, and letting go
## a little each frame gives the same as all at once. Own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test.


static func run(t) -> void:
	print("-- far regions' untouched entities let go")
	var seed: int = t.world.world_seed
	var here := Vector3(100, 0, 100)
	var w := VoxelWorld.new()
	w.generate(seed, true, [here])
	w.keep_m = 100.0
	var em := EntityManager.new()
	GeneratedEntities.spawn_all(w, em)
	var r0 := Vector2i.ZERO
	t.check(w.gen.is_built(r0) and em.entities.size() > 1000, "the start region is made (%d entities; regions %s)" % [em.entities.size(), w.gen.built_regions()])
	# One tree changed, one plant removed, one fire left as it is.
	var tree_id := -1
	var plant_id := -1
	var other_id := -1
	for e in w.generated_entities:
		if FarEntities.region_of_id(int(e["id"])) != r0:
			continue
		if e["type"] == "tree" and tree_id < 0:
			tree_id = int(e["id"])
		elif e["type"] == "plant" and plant_id < 0:
			plant_id = int(e["id"])
		elif not FarEntities.TYPES.has(e["type"]) and other_id < 0:
			other_id = int(e["id"])
	em.entities[tree_id]["test_mark"] = 1
	em.changed(tree_id)
	em.remove(plant_id)
	var snapshot := em.entities.duplicate(true)
	var full := GeneratedEntities.to_save(w, em)
	var a := GameAuthority.new()
	for cz in 8:
		for cx in 8:
			a.cell_cured[Vector2i(cx, cz)] = 0.0   # every cell of the region, for a quick save
	var quick := GeneratedEntities.to_save(w, em, a)
	var touched := em.gen_touched.size()
	var unloaded: Array = []
	em.generated_unloaded.connect(func(ids: Array) -> void: unloaded.append_array(ids))
	var removed_signals := [0]
	em.entity_removed.connect(func(_id: int) -> void: removed_signals[0] += 1)

	# Near a player: nothing goes.
	FarEntities.check(w, em, [here])
	FarEntities.step(w, em, -1)
	t.check(FarEntities.let_go(w) == 0 and em.entities.size() == snapshot.size(), "a region near a player keeps its entities")
	# Far from every player: all at once.
	var far := [Vector3(100, 0, 2600)]
	FarEntities.check(w, em, far)
	FarEntities.step(w, em, -1)
	var n := FarEntities.let_go(w)
	t.check(n > 1000 and em.entities.size() == snapshot.size() - n and unloaded.size() == n,
		"a far region's untouched entities are let go (%d of %d)" % [n, snapshot.size()])
	t.check(removed_signals[0] == 0, "quietly: views drop them, but nothing counts them removed")
	t.check(em.entities.has(tree_id) and em.entities[tree_id].has("test_mark"), "a changed tree stays")
	t.check(other_id < 0 or em.entities.has(other_id), "a type something steps wherever it is (fire, storage, trap) stays")
	t.check(em.gen_touched.size() == touched, "letting go touches no column")
	t.check(_same_save(GeneratedEntities.to_save(w, em), full), "a save is the same with them let go")
	t.check(_same_save(GeneratedEntities.to_save(w, em, a), quick), "and a quick save")
	FarEntities.check(w, em, far)
	t.check(FarEntities.let_go(w) == n, "a region let go isn't looked at again")
	# Back near: they join again, exactly as they were.
	FarEntities.check(w, em, [Vector3(100, 0, 512 + 100.0 + 200.0)])   # within keep_m + RELOAD_M of the region
	t.check(FarEntities.let_go(w) == 0 and GeneratedEntities.joining(w) == n, "coming near queues them to join again")
	t.check(_same_save(GeneratedEntities.to_save(w, em), full), "a save while they join is the same")
	GeneratedEntities.join_all(w, em)
	t.check(em.entities == snapshot, "they are back exactly as they were (%d)" % em.entities.size())
	# Let go a little each frame: the same.
	unloaded.clear()
	FarEntities.check(w, em, far)
	var frames := 0
	while frames < 10000 and FarEntities.let_go(w) < n:
		FarEntities.step(w, em, 50)
		frames += 1
	t.check(FarEntities.let_go(w) == n and frames > 1 and unloaded.size() == n,
		"letting go a little each frame gives the same (%d frames)" % frames)
	# A player there already (respawned): back at once.
	FarEntities.check(w, em, [here])
	t.check(em.entities == snapshot and GeneratedEntities.joining(w) == 0, "a player inside the region takes them back at once")
	FarEntities.check(w, em, far)
	FarEntities.step(w, em, -1)
	FarEntities.arrive(w, em, here)
	t.check(em.entities == snapshot and FarEntities.let_go(w) == 0, "and so does waking there (a respawn), before the next check")
	# A load with them let go.
	FarEntities.check(w, em, far)
	FarEntities.step(w, em, -1)
	em.remove(tree_id)
	t.check(GeneratedEntities.from_save(w, em, full) and em.entities == snapshot and FarEntities.let_go(w) == 0,
		"a load whose changes reach a far region takes it back and gives the saved world")
	a.free()


## Two saves of generated entities alike (removed ids in any order).
static func _same_save(x: Dictionary, y: Dictionary) -> bool:
	var rx: Array = Array(x["removed"])
	var ry: Array = Array(y["removed"])
	rx.sort()
	ry.sort()
	return rx == ry and x["list"] == y["list"] and x["next_id"] == y["next_id"]
