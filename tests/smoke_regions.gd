extends RefCounted
## Smoke checks for regions made on demand (world generation phase 2, step
## 3): a new world makes only the 512 m regions around the start; the rest
## are made as players come near or when a column of theirs is touched, and
## come out the same whichever order they are made in. Own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test.


static func _sig(list: Array) -> Dictionary:
	var out := {}
	for e in list:
		out[int(e["id"])] = str(e["type"]) + str(e.get("species", "")) + str(e.get("item", "")) + str(e["pos"])
	return out


static func _region_of(e: Dictionary) -> Vector2i:
	var p: Vector3 = e["pos"]
	return Vector2i(floori(p.x / WorldGenerator.REGION), floori(p.z / WorldGenerator.REGION))


static func _of_region(list: Array, r: Vector2i) -> Dictionary:
	var sel: Array = []
	for e in list:
		if _region_of(e) == r:
			sel.append(e)
	return _sig(sel)


static func run(t) -> void:
	print("-- world generation phase 2: regions made on demand")
	var full: VoxelWorld = t.world
	var seed := full.world_seed
	var w := VoxelWorld.new()
	w.generate(seed, true, [Vector3(100, 0, 100)])
	t.check(w.gen.is_built(Vector2i(0, 0)) and not w.gen.is_built(Vector2i(1, 0)) and not w.gen.is_built(Vector2i(0, 1))
		and not w.gen.is_built(Vector2i(1, 1)),
		"a new world makes only the regions around the start")
	var all_in := true
	for e in w.generated_entities:
		if _region_of(e) != Vector2i.ZERO:
			all_in = false
	t.check(all_in and w.generated_entities.size() > 1000, "its generated entities are all in that region (%d)" % w.generated_entities.size())
	t.check(_of_region(w.generated_entities, Vector2i.ZERO) == _of_region(full.generated_entities, Vector2i.ZERO),
		"the start region's entities match a world made all at once")
	var heard: Array = []
	w.region_built.connect(func(r: Vector2i, list: Array) -> void: heard.append([r, list.size()]))
	var made := w.ensure_regions_near([Vector3(600, 0, 100)], 40.0)
	t.check(made == 1 and w.gen.is_built(Vector2i(1, 0)) and heard.size() == 1 and heard[0][0] == Vector2i(1, 0),
		"a player coming near makes the next region and announces it")
	t.check(_of_region(w.generated_entities, Vector2i(1, 0)) == _of_region(full.generated_entities, Vector2i(1, 0)),
		"a region made later matches a world made all at once")
	# Touching a column of a region not made yet makes it first.
	var b := w.get_block(300, 20, 700)
	t.check(w.gen.is_built(Vector2i(0, 1)) and b == full.get_block(300, 20, 700),
		"touching a column of a region not made yet makes that region first")
	# Order doesn't matter: (1, 1) first, then (0, 1)'s neighbour (1, 0).
	var w2 := VoxelWorld.new()
	w2.generate(seed, true, [Vector3(1000, 0, 1000)])
	w2.ensure_regions_near([Vector3(600, 0, 100)], 40.0)
	t.check(_of_region(w2.generated_entities, Vector2i(1, 1)) == _of_region(full.generated_entities, Vector2i(1, 1))
		and _of_region(w2.generated_entities, Vector2i(1, 0)) == _of_region(full.generated_entities, Vector2i(1, 0)),
		"regions come out the same whatever order they are made in")
	var same_blocks := true
	for p in [Vector3i(520, 0, 40), Vector3i(1000, 0, 1000), Vector3i(515, 0, 600)]:
		var h := full.gen_height(p.x, p.z)
		for y in range(maxi(1, h - 12), h + 3):
			if w2.get_block_raw(p.x, y, p.z) != full.get_block_raw(p.x, y, p.z) and not full.chunk_at(Vector3i(p.x >> 4, y >> 4, p.z >> 4)).modified:
				same_blocks = false
	t.check(same_blocks, "their blocks match a world made all at once")
	var er_same := true
	for k in full.erratics:
		var r := Vector2i(k.x / WorldGenerator.REGION, k.y / WorldGenerator.REGION)
		if w2.gen.is_built(r) and w2.erratics.get(k) != full.erratics[k]:
			er_same = false
	t.check(er_same, "erratic boulders match too")
	# The generator's placement caches keep only what a region still to be
	# made can read (question 1602): none once every region is made.
	t.check(full.gen._tree_cache.is_empty() and full.gen._clump_cache.is_empty() and full.gen._cache_cols.is_empty(),
		"a world with every region made keeps no cached trees or clumps")
	GenPlacement.drop_some(w2.gen, -1)   # done a little each frame while playing (step_regions)
	var only_open := not w2.gen._tree_cache.is_empty()
	for cc in w2.gen._tree_cache:
		if GenPlacement._settled(w2.gen, cc):
			only_open = false
	for cc in w2.gen._clump_cache:
		if GenPlacement._settled(w2.gen, cc):
			only_open = false
	t.check(only_open, "a world part made keeps them only beside regions not made yet (%d columns)" % w2.gen._tree_cache.size())
	# Saved changes to a region not made yet wait for it.
	var em := EntityManager.new()
	GeneratedEntities.spawn_all(w, em)
	var target: Dictionary = {}
	var moved: Dictionary = {}
	for e in full.generated_entities:
		if _region_of(e) == Vector2i(1, 1):
			if target.is_empty():
				target = e
			elif moved.is_empty() and e["type"] == "item":
				moved = (e as Dictionary).duplicate(true)
				moved["pos"] = (moved["pos"] as Vector3) + Vector3(0.25, 0, 0)
	var data := {"removed": PackedInt64Array([int(target["id"])]), "list": [moved], "next_id": em.next_id}
	GeneratedEntities.from_save(w, em, data)
	w.region_built.connect(func(_r: Vector2i, list: Array) -> void: GeneratedEntities.add_region(w, em, list))
	w.ensure_regions_near([Vector3(1000, 0, 1000)], 10.0)
	var got: Dictionary = em.get_entity(int(moved.get("id", -1)))
	t.check(w.gen.is_built(Vector2i(1, 1)) and not em.entities.has(int(target["id"])) and not got.is_empty()
		and (got["pos"] as Vector3).is_equal_approx(moved["pos"]),
		"a save's changes to a region not made yet apply when it is made (one removed, one moved)")
	var saved := GeneratedEntities.to_save(w, em)
	t.check((saved["removed"] as PackedInt64Array).has(int(target["id"])), "and they are still in the next save")
	em.free()
	w.free()
	w2.free()
