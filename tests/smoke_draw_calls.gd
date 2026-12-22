extends RefCounted
## Smoke checks for the draw call pass (2026-12-21, from Block's F10 report:
## the engine's draw step took 20 of a 26 ms frame). EntityViews' tiles are
## drawn a block of tiles at a time (TileBatches), each tile's part still
## shown only within its own range of the camera; animal parts share their
## meshes so the renderer instances them; tiles marked while out of range
## wait apart. Own file so parallel branches don't collide in smoke_test.gd;
## run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- draw calls: tile batches, shared animal meshes")
	var root := Node3D.new()
	t.get_root().add_child(root)
	var b := TileBatches.new(root)
	var quad := QuadMesh.new()
	quad.custom_aabb = AABB(Vector3(-1, 0, -1), Vector3(2, 4, 2))
	b.looks["imp.test"] = {"mesh": quad, "material": StandardMaterial3D.new(), "stride": 12,
		"shadow": GeometryInstance3D.SHADOW_CASTING_SETTING_ON}
	# Two tiles of one block, one of the next block.
	b.set_part(Vector2i(0, 0), "imp.test", _xfs([Vector3(10, 0, 10), Vector3(20, 0, 30)]))
	b.set_part(Vector2i(1, 0), "imp.test", _xfs([Vector3(70, 0, 10)]))
	b.set_part(Vector2i(TileBatches.BLOCK, 0), "imp.test", _xfs([Vector3(TileBatches.BLOCK * 64 + 5, 0, 5)]))
	b.update(null)
	t.check(b.node_count() == 2 and _count(b, "imp.test|0,0") == 3 and _count(b, "imp.test|1,0") == 1,
		"a block of tiles draws its tiles' far views as one batch (%d batches)" % b.node_count())
	var mid := b._bounds("imp.test", _xfs([Vector3(10, 0, 10), Vector3(20, 0, 30)])).get_center()
	t.check(mid.is_equal_approx(Vector3(15, 2, 20)), "a part's range is measured to the middle of its instances' bounds, as the engine does (%s)" % mid)
	# The camera's range: the first tile's middle (15, 2, 20) is 100 m from
	# a camera at (115, 2, 20); a range of 99 m leaves it out, 101 m keeps it.
	b.set_range(99.0)
	b.update(Vector3(115, 2, 20))
	t.check(_count(b, "imp.test|0,0") == 1, "a tile part beyond its range is left out of the batch")
	b.set_range(101.0)
	b.update(Vector3(115, 2, 20))
	t.check(_count(b, "imp.test|0,0") == 3, "and joins again once it is in range")
	b.update(Vector3(116.5, 2, 20))
	t.check(_count(b, "imp.test|0,0") == 1, "moving the camera away leaves it out again")
	b.set_part(Vector2i(1, 0), "imp.test", PackedFloat32Array())
	b.set_part(Vector2i(0, 0), "imp.test", PackedFloat32Array())
	b.update(Vector3(116.5, 2, 20))
	t.check(not b._nodes.has("imp.test|0,0"), "a block with nothing left frees its batch")
	b.clear()
	root.queue_free()
	# Animal parts: two animals of a species draw their parts from the same
	# meshes (and materials), so the renderer draws each part once for both.
	var a1 := AnimalModels.build({"type": "animal", "species": "red_deer", "id": 11})
	var a2 := AnimalModels.build({"type": "animal", "species": "red_deer", "id": 12})
	var m1 := _meshes(a1)
	var m2 := _meshes(a2)
	var shared := 0
	for i in mini(m1.size(), m2.size()):
		if m1[i] == m2[i]:
			shared += 1
	t.check(m1.size() > 5 and shared == m1.size() and m1.size() == m2.size(),
		"two red deer share every part's mesh (%d of %d)" % [shared, m1.size()])
	a1.free()
	a2.free()
	# Tiles marked out of range wait apart, and are built once the focus
	# comes near.
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	var focus := Node3D.new()
	t.get_root().add_child(focus)
	views.set_view_distance(96.0)
	views.focus_node = focus
	ents.add(Gathering.make_plant("yarrow", Vector3(2, 0, 2)), false)
	ents.add(Gathering.make_plant("yarrow", Vector3(1002, 0, 2)), false)
	views._process(0.0)
	var far_k := EntityViews.tile_of(Vector3(1002, 0, 2))
	t.check(views._tiles.has(EntityViews.tile_of(Vector3(2, 0, 2))) and not views._tiles.has(far_k)
		and views._waiting_tiles.has(far_k) and not views._dirty_tiles.has(far_k),
		"a tile marked out of range waits apart instead of being looked at every frame")
	focus.position = Vector3(1000, 0, 0)
	for i in 3:
		views._process(0.0)
	t.check(views._tiles.has(far_k) and not views._waiting_tiles.has(far_k), "and is built once the player comes near")
	views.queue_free()
	ents.queue_free()
	focus.queue_free()


static func _xfs(at: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for p: Vector3 in at:
		out.append_array(PackedFloat32Array([1, 0, 0, p.x, 0, 1, 0, p.y, 0, 0, 1, p.z]))
	return out


static func _count(b: TileBatches, nk: String) -> int:
	var mi: MultiMeshInstance3D = b._nodes.get(nk)
	return mi.multimesh.instance_count if mi != null else 0


static func _meshes(n: Node) -> Array:
	var out: Array = []
	var stack: Array = [n]
	while not stack.is_empty():
		var x: Node = stack.pop_front()
		if x is MeshInstance3D:
			out.append((x as MeshInstance3D).mesh)
		stack.append_array(x.get_children())
	return out
