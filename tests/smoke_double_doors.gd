extends RefCounted
## Smoke checks for double doors and paired shutters (Doors; asked for by
## Block, 2026-12-20): the hinge property and its mirrored open shape, two
## doors or shutters placed side by side pairing with their hinges on the
## outer sides, E on either leaf swinging both, a third leaf or a crossing
## one staying alone, pairing when a leaf is shut beside a lone one, taking
## one leaf down leaving the other alone, saves keeping the hinge, and the
## right leaf drawn from the mirrored model. Kept in its own file so
## parallel branches don't collide in smoke_test.gd; run from there with
## `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- double doors and paired shutters (Doors)")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var changed: Array = []
	var put := func(b: Vector3i, s: int) -> void:
		changed.append([b, w.get_block(b.x, b.y, b.z)])
		w.set_block(b.x, b.y, b.z, s)
	for dx in range(-1, 6):
		for dz in range(-1, 3):
			put.call(site + Vector3i(dx, 0, dz), VoxelDefs.GRASS)
			for dy in range(1, 4):
				put.call(site + Vector3i(dx, dy, dz), VoxelDefs.AIR)
	t._clear_inv()

	# The hinge: left (the old doors, and saves from before it) or right,
	# which swings open on the other side of the block.
	var shut := BlockRegistry.state_of("plank_door", {"facing": "north", "half": "lower"})
	var ol := BlockRegistry.state_of("plank_door", {"facing": "north", "half": "lower", "open": "true"})
	var orr := BlockRegistry.state_of("plank_door", {"facing": "north", "half": "lower", "open": "true", "hinge": "right"})
	var lb := VoxelDefs.shape_boxes(ol)[0]
	var rb := VoxelDefs.shape_boxes(orr)[0]
	t.check(BlockRegistry.states_of_type("plank_door").size() == 64 and BlockRegistry.states_of_type("plank_shutter").size() == 32
		and BlockRegistry.property(shut, "hinge") == "left" and lb.position.x < 0.01 and absf(rb.end.x - 1.0) < 0.01
		and is_equal_approx(lb.size.x, rb.size.x) and is_equal_approx(lb.size.z, rb.size.z),
		"a door hinged on the right swings open on the other side of its block (%s, %s)" % [str(lb), str(rb)])
	var oe := BlockRegistry.state_of("plank_shutter", {"facing": "east", "open": "true", "hinge": "right"})
	var oel := BlockRegistry.state_of("plank_shutter", {"facing": "east", "open": "true"})
	t.check(absf(VoxelDefs.shape_boxes(oel)[0].position.z) < 0.01 and absf(VoxelDefs.shape_boxes(oe)[0].end.z - 1.0) < 0.01,
		"facing east, the hinges are at the north and south ends")
	t.check(BlockRegistry.id_of_saved("plank_door[facing=north,half=lower,open=false,inset=middle]") == shut
		and BlockRegistry.property(Shapes.partner_state(BlockRegistry.state_of("plank_door", {"half": "lower", "hinge": "right"})), "hinge") == "right"
		and BlockRegistry.property(Doors.swung(orr, false), "hinge") == "right",
		"a door saved before it had a hinge loads hinged on the left; its upper half and swinging keep the hinge")

	# Two doors placed side by side pair up, hinged on their outer sides.
	var d1 := site + Vector3i(1, 1, 0)
	var d2 := site + Vector3i(2, 1, 0)
	t._stand(Vector3(d1.x + 1.0, d1.y, d1.z + 2.5))
	a.give(1, "plank_door", 2)
	var r := a.request_place(1, t._addr_of("plank_door"), t._top_target(d1 - Vector3i(0, 1, 0)))
	t.check(r.get("ok", false) and Doors.pair_of(w, d1, w.get_block(d1.x, d1.y, d1.z)) == d1, "a lone door hangs alone")
	r = a.request_place(1, t._addr_of("plank_door"), t._top_target(d2 - Vector3i(0, 1, 0)))
	var s1 := w.get_block(d1.x, d1.y, d1.z)
	var s2 := w.get_block(d2.x, d2.y, d2.z)
	var u1 := d1 + Vector3i.UP
	var u2 := d2 + Vector3i.UP
	t.check(r.get("ok", false) and BlockRegistry.property(s1, "hinge") == "left" and BlockRegistry.property(s2, "hinge") == "right"
		and BlockRegistry.property(w.get_block(u1.x, u1.y, u1.z), "hinge") == "left"
		and BlockRegistry.property(w.get_block(u2.x, u2.y, u2.z), "hinge") == "right"
		and Doors.pair_of(w, d1, s1) == d2 and Doors.pair_of(w, d2, s2) == d1
		and Doors.pair_of(w, u2, w.get_block(u2.x, u2.y, u2.z)) == u1,
		"a second door placed beside it makes double doors, hinged on the outer sides (%s)" % str(r.get("reason", "")))
	t.check(not w.get_block_data(d1, Shapes.DATA_KEY).is_empty() and not w.get_block_data(d2, Shapes.DATA_KEY).is_empty(),
		"rehinging keeps each door's item")

	# E on either leaf swings both; the doorway is two blocks wide.
	var mover := VoxelMover.new(w, t.entities)
	t.tick(1000)
	r = a.request_interact(1, {"kind": "voxel", "micro": u2 * 2, "normal": Vector3i(0, 0, 1)})
	var all_open := true
	for k in [d1, u1, d2, u2]:
		all_open = all_open and Doors.is_open(w.get_block(k.x, k.y, k.z))
	t.check(r.get("ok", false) and r.get("pair", u2) == u1 and all_open
		and not mover.collides(Vector3(d1.x + 0.9, d1.y, d1.z + 0.5)) and not mover.collides(Vector3(d2.x + 0.1, d2.y, d2.z + 0.5))
		and mover.collides(Vector3(d1.x + 0.06, d1.y + 0.5, d1.z + 0.5)) and mover.collides(Vector3(d2.x + 0.94, d2.y + 0.5, d2.z + 0.5)),
		"E on one leaf opens both, swinging apart from the middle")
	# Shutting won't close either leaf on someone in the doorway.
	t._stand(Vector3(d1.x + 0.5, d1.y, d1.z + 0.5))
	r = a.request_interact(1, {"kind": "voxel", "micro": d2 * 2, "normal": Vector3i(0, 0, 1)})
	t.check(not r.get("ok", false) and Doors.is_open(w.get_block(d1.x, d1.y, d1.z)) and Doors.is_open(w.get_block(d2.x, d2.y, d2.z)),
		"double doors won't shut on someone standing in either leaf (%s)" % str(r.get("reason", "")))
	t._stand(Vector3(d1.x + 1.0, d1.y, d1.z + 2.5))
	r = a.request_interact(1, {"kind": "voxel", "micro": d1 * 2, "normal": Vector3i(0, 0, 1)})
	t.check(r.get("ok", false) and not Doors.is_open(w.get_block(d1.x, d1.y, d1.z)) and not Doors.is_open(w.get_block(u2.x, u2.y, u2.z))
		and VoxelDefs.seals(w.get_block(d2.x, d2.y, d2.z)), "E shuts both again")

	# A third door beside the pair stays alone.
	var d3 := site + Vector3i(3, 1, 0)
	a.give(1, "plank_door", 1)
	r = a.request_place(1, t._addr_of("plank_door"), t._top_target(d3 - Vector3i(0, 1, 0)))
	t.tick(1000)
	var r3 := a.request_interact(1, {"kind": "voxel", "micro": d3 * 2, "normal": Vector3i(0, 0, 1)})
	t.check(r.get("ok", false) and Doors.pair_of(w, d3, w.get_block(d3.x, d3.y, d3.z)) == d3
		and Doors.pair_of(w, d2, w.get_block(d2.x, d2.y, d2.z)) == d1 and r3.get("ok", false)
		and Doors.is_open(w.get_block(d3.x, d3.y, d3.z)) and not Doors.is_open(w.get_block(d2.x, d2.y, d2.z)),
		"a third door beside double doors hangs alone and opens alone")
	# Taking one leaf down leaves the other a lone door.
	t._hold(ToolDefs.HAND)
	t.tick(5000)
	r = a.request_swing(1, {"kind": "voxel", "micro": u2 * 2, "normal": Vector3i(0, 0, 1)})
	t.check(r.get("ok", false) and w.get_block(d2.x, d2.y, d2.z) == VoxelDefs.AIR
		and Doors.pair_of(w, d1, w.get_block(d1.x, d1.y, d1.z)) == d1, "taking one leaf down leaves the other alone")
	t.tick(1000)
	r = a.request_interact(1, {"kind": "voxel", "micro": d1 * 2, "normal": Vector3i(0, 0, 1)})
	t.check(r.get("ok", false) and Doors.is_open(w.get_block(d1.x, d1.y, d1.z)) and r.get("pair", Vector3i.ZERO) == d1,
		"the door left behind opens on its own")
	# An open lone door doesn't pair as a door is placed beside it; shut, it does.
	a.give(1, "plank_door", 1)
	r = a.request_place(1, t._addr_of("plank_door"), t._top_target(d2 - Vector3i(0, 1, 0)))
	s2 = w.get_block(d2.x, d2.y, d2.z)
	var lone_beside_open: bool = r.get("ok", false) and Doors.pair_of(w, d2, s2) == d2
	t.tick(1000)
	r = a.request_interact(1, {"kind": "voxel", "micro": d1 * 2, "normal": Vector3i(0, 0, 1)})
	s1 = w.get_block(d1.x, d1.y, d1.z)
	t.check(lone_beside_open and r.get("ok", false) and not Doors.is_open(s1) and Doors.pair_of(w, d1, s1) == d2
		and BlockRegistry.property(s1, "hinge") == "left" and BlockRegistry.property(w.get_block(d2.x, d2.y, d2.z), "hinge") == "right",
		"shutting a lone door beside a lone shut door pairs them")
	# Saves keep the hinges by name.
	var c := w.chunk_at(Vector3i(d2.x >> 4, d2.y >> 4, d2.z >> 4))
	var back := ChunkData.new(c.coord)
	back.from_save(c.to_save())
	t.check(back.state_at((d2.x & 15) + (d2.z & 15) * 16 + (d2.y & 15) * 256) == w.get_block(d2.x, d2.y, d2.z),
		"a save keeps a right-hinged door")

	# The right leaf is drawn from the mirrored model, standing where the
	# left one would stand mirrored across the block.
	var path := PieceModels.path_of(s1)
	var mesh := ModelMeshes.mesh(path)
	var mm := ModelMeshes.mesh(path + ModelMeshes.MIRROR)
	t.check(mesh != null and mm != null and mm.get_surface_count() > 0
		and absf(mm.get_aabb().position.x + mesh.get_aabb().end.x) < 0.001 and is_equal_approx(mm.get_aabb().size.y, mesh.get_aabb().size.y),
		"the mirrored door model is the model flipped across its width")
	var pieces := PackedInt32Array()
	pieces.resize(PieceModels.STRIDE)
	pieces.fill(0xFFFF)
	pieces[3] = orr
	var parts := BuildingJoins.parts(pieces, 0)
	var pl := PackedInt32Array(pieces)
	pl[3] = ol
	var lparts := BuildingJoins.parts(pl, 0)
	var ok: bool = not parts.is_empty() and not lparts.is_empty() and str(parts[0][0]).ends_with(ModelMeshes.MIRROR)
	if ok:
		var rbox: AABB = (parts[0][1] as Transform3D) * mm.get_aabb()
		var lbox: AABB = (lparts[0][1] as Transform3D) * mesh.get_aabb()
		ok = (parts[0][1] as Transform3D).basis.determinant() > 0.0 and absf(rbox.end.x - (1.0 - lbox.position.x)) < 0.01 \
			and absf(rbox.size.x - lbox.size.x) < 0.01 and absf(rbox.size.z - lbox.size.z) < 0.01
	t.check(ok, "an open right-hinged door is drawn mirrored on the far side of its block")
	# On a half-height step (HalfSteps) a door keeps its 2 m over its
	# threshold while wall strips beside it reach down: the mirrored right
	# leaf counts as the door's own model, not a strip.
	var wpath := PieceModels.path_of(BlockRegistry.state_of("wattle_wall", {"facing": "north"}))
	t.check(PieceModels.is_own(str(parts[0][0]), orr) and PieceModels.is_own(path, orr) and not PieceModels.is_own(wpath, orr),
		"a right-hinged door on a half step keeps its height like the left one")

	# Shutters pair the same way; a door and a shutter never pair.
	var w1 := site + Vector3i(1, 1, 2)
	var w2 := site + Vector3i(1, 1, 1)
	t._stand(Vector3(w1.x - 1.5, w1.y, w1.z))
	a.give(1, "plank_shutter", 2)
	r = a.request_place(1, t._addr_of("plank_shutter"), t._top_target(w1 - Vector3i(0, 1, 0)))
	var r2 := a.request_place(1, t._addr_of("plank_shutter"), t._top_target(w2 - Vector3i(0, 1, 0)))
	var ws1 := w.get_block(w1.x, w1.y, w1.z)
	var ws2 := w.get_block(w2.x, w2.y, w2.z)
	t.check(r.get("ok", false) and r2.get("ok", false) and BlockRegistry.property(ws1, "facing") == "east"
		and Doors.pair_of(w, w1, ws1) == w2 and BlockRegistry.property(ws2, "hinge") == "left" and BlockRegistry.property(ws1, "hinge") == "right",
		"two shutters side by side pair up (%s %s)" % [str(r.get("reason", "")), str(r2.get("reason", ""))])
	t.tick(1000)
	r = a.request_interact(1, {"kind": "voxel", "micro": w1 * 2, "normal": Vector3i(-1, 0, 0)})
	t.check(r.get("ok", false) and Doors.is_open(w.get_block(w1.x, w1.y, w1.z)) and Doors.is_open(w.get_block(w2.x, w2.y, w2.z)),
		"E on one shutter opens both")
	t.check(not Doors._matches(shut, BlockRegistry.state_of("plank_shutter", {"facing": "north"}))
		and not Doors._matches(shut, BlockRegistry.state_of("plank_door", {"facing": "east", "half": "lower"}))
		and not Doors._matches(shut, BlockRegistry.state_of("plank_door", {"half": "lower", "inset": "flush"}))
		and Doors._matches(shut, BlockRegistry.state_of("hurdle_door", {"half": "lower"})),
		"a door pairs with a door facing the same way and set the same (any material), never a shutter")

	for i in range(changed.size() - 1, -1, -1):
		var e: Array = changed[i]
		w.set_block(e[0].x, e[0].y, e[0].z, e[1])
	for id in t.entities.items_near(Vector3(site) + Vector3(2.5, 1.0, 0.5), 6.0):
		t.entities.remove(id)
	t._clear_inv()
