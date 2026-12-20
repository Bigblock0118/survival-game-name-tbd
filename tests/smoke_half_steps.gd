extends RefCounted
## Smoke checks for building on half-height steps (Block, 2026-12-20: "all
## blocks and building pieces should be placeable on half blocks where it
## logically makes sense"; he chose "pieces reach down, blocks set in", and
## doors keep their 2 m over a threshold). A piece aimed at a step goes in
## the block above it: a post or wall reaches 0.5 m down to the step, a bed
## or mat lies on it, a door stands on a threshold filling it; a whole block
## is set into the step. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


## A 5 x 5 patch of the same generated half-height grass block, open for
## three blocks above. Vector3i(-1, -1, -1) if none.
static func _site(w: VoxelWorld) -> Vector3i:
	for z in range(640, 900):
		for x in range(640, 900):
			var y := w.surface_block_y(x, z)
			if not w.is_half_block(x, y, z) or w.ground_block(x, y, z) != VoxelDefs.GRASS:
				continue
			var ok := true
			for dz in range(-2, 3):
				for dx in range(-2, 3):
					if w.get_block_raw(x + dx, y, z + dz) != w.get_block_raw(x, y, z):
						ok = false
					for dy in range(1, 4):
						if w.get_block(x + dx, y + dy, z + dz) != VoxelDefs.AIR:
							ok = false
			if ok:
				return Vector3i(x, y, z)
	return Vector3i(-1, -1, -1)


static func _top(b: Vector3i) -> Dictionary:
	# The top of a half-height block: its lower cell, struck from above.
	return {"kind": "voxel", "micro": Vector3i(b.x * 2, b.y * 2, b.z * 2), "normal": Vector3i(0, 1, 0)}


static func _clear(a: GameAuthority, snap: Dictionary) -> void:
	var w := a.world
	for b in snap:
		var raw: int = snap[b]
		if w.get_block_raw(b.x, b.y, b.z) != raw:
			w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
			w.set_block(b.x, b.y, b.z, raw)
	var c := Vector3(snap.keys()[0])
	for id in a.entities.entities.keys():
		var e: Dictionary = a.entities.entities[id]
		if e["type"] == "item" and (e["pos"] as Vector3).distance_to(c) < 6.0:
			a.entities.remove(int(id))


static func run(t) -> void:
	print("-- building on half-height steps (Block, 2026-12-20)")
	var w: VoxelWorld = t.world
	var a: GameAuthority = t.authority
	var step: PackedByteArray = BlockRegistry.tables()["step"]
	var mode := func(state: String, props := {}) -> int: return step[BlockRegistry.state_of(state, props)]
	t.check(mode.call("post") == BlockRegistry.STEP_REACH and mode.call("wattle_wall", {"facing": "north"}) == BlockRegistry.STEP_REACH
		and mode.call("pen_hurdle", {"facing": "north"}) == BlockRegistry.STEP_REACH and mode.call("chimney") == BlockRegistry.STEP_REACH,
		"posts, wall panels, hurdles and chimneys reach down to a step")
	t.check(mode.call("leaf_bedding") == BlockRegistry.STEP_LIE and mode.call("sandstone_slab") == BlockRegistry.STEP_LIE
		and mode.call("down_bedroll") == BlockRegistry.STEP_LIE and mode.call("shale_paving") == BlockRegistry.STEP_LIE,
		"bedding, slabs and paving lie on a step")
	t.check(mode.call("plank_door", {"facing": "north", "half": "lower"}) == BlockRegistry.STEP_SILL,
		"a door keeps its 2 m over a threshold on a step")
	t.check(mode.call("beam", {"axis": "x", "level": "low"}) == BlockRegistry.STEP_NONE
		and mode.call("thatch_roof", {"facing": "north", "pitch": "1_1", "part": "low"}) == BlockRegistry.STEP_NONE,
		"beams and roofs rest on their frames, not on a step")

	var s := _site(w)
	t.check(s != Vector3i(-1, -1, -1), "found a patch of half-height grass to build on")
	if s == Vector3i(-1, -1, -1):
		return
	var snap := {}
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			for dy in range(-1, 4):
				var b := s + Vector3i(dx, dy, dz)
				snap[b] = w.get_block_raw(b.x, b.y, b.z)
	var frozen := a.survival_frozen
	a.survival_frozen = true
	var saved_pos: Vector3 = a.players[1]["pos"]
	t._clear_inv()
	t._stand(Vector3(s.x + 0.5, s.y + 0.5, s.z + 2.5))
	var up := s + Vector3i.UP

	# 1. A post aimed at the step's top goes above it and reaches down to it.
	var r: Dictionary = t._place("wooden_post", _top(s))
	var post := w.get_block(up.x, up.y, up.z)
	t.check(r.get("ok", false) and r.get("block", Vector3i.ZERO) == up and BlockRegistry.type_name(post) == "post",
		"a post set on a half-height step stands in the block above it (%s)" % str(r.get("reason", r.get("block", ""))))
	t.check(w.is_half_block(s.x, s.y, s.z) and w.is_step(s.x, s.y, s.z), "the step under it is left as it was")
	t.check(w.step_drop(up.x, up.y, up.z, post) == 0.5 and Shapes.supported(w, up), "the post stands on the step, 0.5 m down")
	var low := 1.0
	for bx in w.piece_boxes(up.x, up.y, up.z, post):
		low = minf(low, bx.position.y)
	t.check(is_equal_approx(low, -0.5), "its foot reaches down to the step (box from %.2f)" % low)
	# Collision and aiming follow the foot into the step's open upper half.
	var foot := AABB(Vector3(up) + Vector3(0.5, -0.3, 0.5), Vector3(0.02, 0.02, 0.02))
	var far := AABB(Vector3(up) + Vector3(0.05, -0.3, 0.05), Vector3(0.02, 0.02, 0.02))
	t.check(w.cell_blocks_box(s.x * 2 + 1, s.y * 2 + 1, s.z * 2 + 1, foot) and not w.cell_blocks_box(s.x * 2, s.y * 2 + 1, s.z * 2, far),
		"its foot blocks movement in the step's upper half, the open ground beside it doesn't")
	var hit := VoxelRaycast.cast(w, Vector3(up) + Vector3(0.5, -0.25, 1.9), Vector3(0, 0, -1), 3.0)
	t.check(hit.get("hit", false) and bool(hit.get("shape", false)) and GameAuthority.block_of(hit["micro"]) == up,
		"aiming at its foot aims at the post (%s)" % str(hit.get("micro", "")))
	# The mesher draws the foot down to the step.
	var cc := Vector3i(up.x >> 4, up.y >> 4, up.z >> 4)
	var res := ChunkMesher.build(w.snapshot_for_mesh(cc))
	var verts: PackedVector3Array = (res["opaque"] as Array)[Mesh.ARRAY_VERTEX] if not (res["opaque"] as Array).is_empty() else PackedVector3Array()
	var lp := Vector3(up - cc * 16)
	var down_v := 0
	for v in verts:
		var fx := v.x - lp.x
		var fz := v.z - lp.z
		if fx > 0.05 and fx < 0.95 and fz > 0.05 and fz < 0.95 and absf(v.y - (lp.y - 0.5)) < 0.001:
			down_v += 1
	t.check(down_v >= 4, "the post is drawn down to the step (%d vertices at its foot)" % down_v)

	# 2. Filling the step up leaves it on whole ground; digging it out drops it.
	for ci in 4:
		w.set_micro(s.x * 2 + (ci & 1), s.y * 2 + 1, s.z * 2 + (ci >> 1), VoxelDefs.LOOSE_DIRT)
	t.check(w.step_drop(up.x, up.y, up.z, post) == 0.0 and Shapes.supported(w, up), "fill the step up and the post stands on whole ground")
	for ci in 8:
		w.set_micro(s.x * 2 + (ci & 1), s.y * 2 + (ci >> 2), s.z * 2 + ((ci >> 1) & 1), VoxelDefs.AIR)
	t.check(Shapes.settle(a, up * 2) and w.get_block(up.x, up.y, up.z) == VoxelDefs.AIR, "dig the step out from under it and the post falls")
	_clear(a, snap)

	# 3. A wall panel (a model piece) is stretched down from its top.
	t._stand(Vector3(s.x + 0.5, s.y + 0.5, s.z + 2.5))
	r = t._place("wattle_panel", _top(s))
	var wall := w.get_block(up.x, up.y, up.z)
	t.check(r.get("ok", false) and BlockRegistry.type_name(wall) == "wattle_wall", "a wattle panel goes up on a step (%s)" % str(r.get("reason", "")))
	res = ChunkMesher.build(w.snapshot_for_mesh(cc))
	var ps: PackedInt32Array = res["pieces"]
	var wm := -1
	for i in range(0, ps.size(), PieceModels.STRIDE):
		if Vector3i(ps[i], ps[i + 1], ps[i + 2]) + cc * 16 == up:
			wm = ps[i + 13]
	var xf := PieceModels.on_step(wall, wm)
	t.check(wm == BlockRegistry.STEP_REACH and is_equal_approx((xf * Vector3(0, 0, 0)).y, -0.5) and is_equal_approx((xf * Vector3(0, 1, 0)).y, 1.0),
		"the mesher marks it over a step and it is drawn from the step up to its block's top (mode %d)" % wm)
	_clear(a, snap)

	# 4. Aiming into the step's upper half from the side works the same.
	var side := {"kind": "voxel", "micro": Vector3i(s.x * 2 + 2, s.y * 2 + 1, s.z * 2), "normal": Vector3i(-1, 0, 0)}
	t.check(HalfSteps.piece_block(w, side) == up, "aiming into a step's open half from the side builds above it too")

	# 5. Bedding lies on the step; a sleeper on it is on bedding.
	t._stand(Vector3(s.x + 0.5, s.y + 0.5, s.z + 2.5))
	r = t._place("leaf_litter", _top(s))
	var bed := w.get_block(up.x, up.y, up.z)
	t.check(r.get("ok", false) and Shapes.is_bedding(bed), "leaf litter is laid on a step (%s)" % str(r.get("reason", "")))
	var lie := Shapes.lie_point(w, up)
	t.check(lie.y < float(up.y) and lie.y > float(s.y) + 0.5, "it lies on the step, 0.5 m lower (sleeper at %.2f over the step at %.1f)" % [lie.y, s.y + 0.5])
	t.check(Shapes.on_bedding(a, lie) and HalfSteps.piece_at_feet(w, lie) == up, "a sleeper lying there is on the bedding")
	var walk := AABB(Vector3(up) + Vector3(0.4, -0.45, 0.4), Vector3(0.2, 0.05, 0.2))
	t.check(w.cell_blocks_box(s.x * 2, s.y * 2 + 1, s.z * 2, walk) or w.cell_blocks_box(s.x * 2 + 1, s.y * 2 + 1, s.z * 2 + 1, walk),
		"you stand on the bedding where it lies, not on air above it")
	_clear(a, snap)

	# 6. A two-block bed with one end over the step and one on whole ground is refused.
	var head := s + Vector3i(0, 0, -1)
	w.set_block(head.x, head.y, head.z, VoxelDefs.GRASS)
	t._stand(Vector3(s.x + 0.5, s.y + 0.5, s.z + 2.5))
	r = t._place("woven_mat", _top(s))
	t.check(not r.get("ok", false) and str(r.get("reason", "")).contains("level ground"), "a mat across a step is refused (%s)" % str(r.get("reason", "")))
	_clear(a, snap)
	t._clear_inv()
	t._stand(Vector3(s.x + 0.5, s.y + 0.5, s.z + 2.5))
	r = t._place("woven_mat", _top(s))
	t.check(r.get("ok", false), "a mat with both ends on the step lies there (%s)" % str(r.get("reason", "")))
	_clear(a, snap)

	# 7. A door keeps its 2 m on the grid over a threshold you step over.
	t._clear_inv()
	t._stand(Vector3(s.x + 0.5, s.y + 0.5, s.z + 2.5))
	r = t._place("plank_door", _top(s))
	var door := w.get_block(up.x, up.y, up.z)
	var sill := false
	var top := 0.0
	for bx in w.piece_boxes(up.x, up.y, up.z, door):
		if is_equal_approx(bx.position.y, -0.5) and is_equal_approx(bx.end.y, 0.0) and bx.size.x >= 0.29 and bx.size.z >= 0.29:
			sill = true
		else:
			top = maxf(top, bx.end.y)
	t.check(r.get("ok", false) and sill and BlockRegistry.type_name(w.get_block(up.x, up.y + 1, up.z)) == "plank_door",
		"a door goes up on a step over a threshold (%s)" % str(r.get("reason", "")))
	t.check(PieceModels.on_step(door, BlockRegistry.STEP_SILL) == Transform3D.IDENTITY, "the door itself keeps its 2 m, not stretched")
	var sb := w.sill_box(door)
	t.check(sb.size.y <= VoxelMover.STEP_HEIGHT + 0.001 and top <= 1.0 and (sb.size.x < 0.99 or sb.size.z < 0.99),
		"the threshold sits under the door leaf, no higher than the step you climb without jumping, so you walk over it (%s)" % str(sb))
	_clear(a, snap)

	# 8. A whole block aimed at a half step is set into it.
	t._clear_inv()
	t._stand(Vector3(s.x + 0.5, s.y + 0.5, s.z + 2.5))
	r = t._place("sod_block", _top(s))
	t.check(r.get("ok", false) and bool(r.get("set_in", false)) and r.get("block", Vector3i.ZERO) == s
		and not w.is_half_block(s.x, s.y, s.z) and VoxelDefs.solid(w.get_block(s.x, s.y, s.z)),
		"a cut sod block is set into the step, level with the whole ground beside it (%s)" % str(r.get("reason", "")))
	_clear(a, snap)

	t._clear_inv()
	t._stand(saved_pos)
	a.survival_frozen = frozen
