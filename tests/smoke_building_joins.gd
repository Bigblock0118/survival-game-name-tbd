extends RefCounted
## Smoke checks for building pieces joining their neighbours (Block asked
## that building pieces join seamlessly, 2026-12-18): models fitted to their
## block, the mesher passing each piece's neighbours, panels reaching posts
## and crossing walls, outside corners cut back, wall copies under roofs and
## ridge caps closed against the roof (BuildingJoins, PieceModels,
## ChunkMesher._ridge_saddle). Run from smoke_test.gd with `t` = the smoke test.

const AT := Vector3i(36, 112 + Basins.LIFT, 36)   # high in the air, inside one chunk


static func run(t) -> void:
	print("-- building pieces join their neighbours")
	var w: VoxelWorld = t.world
	var wn := BlockRegistry.state_of("wattle_wall", {"facing": "north"})
	var we := BlockRegistry.state_of("wattle_wall", {"facing": "east"})
	var post := BlockRegistry.state_of("post")
	var door := BlockRegistry.state_of("plank_door", {"facing": "north", "half": "lower"})
	var mesh := ModelMeshes.mesh(PieceModels.path_of(wn))
	# Fitted by its body (the boards, not just the corner posts; Block, 2026-12-20).
	var box := PieceModels.xform(wn, mesh.get_aabb()) * PieceModels.body(wn, mesh.get_aabb())
	t.check(absf(box.position.x) < 0.002 and absf(box.end.x - 1.0) < 0.002 and absf(box.position.y) < 0.002 and absf(box.end.y - 1.0) < 0.002,
		"a wall panel's model fills its block edge to edge and floor to top (%s)" % str(box))
	var dm := ModelMeshes.mesh(PieceModels.path_of(door))
	var db := PieceModels.xform(door, dm.get_aabb()) * PieceModels.body(door, dm.get_aabb())
	t.check(absf(db.end.y - 2.0) < 0.002 and absf(db.size.x - 1.0) < 0.002, "a door's model fills both its blocks (%s)" % str(db))
	# Every panel, door and shutter is fitted by its boards, which Block's
	# models stop a few centimetres short of their posts, so stacked and
	# side-by-side pieces close up; the post tips are trimmed at the edge.
	var whole := true
	for tn in ["wattle_wall", "bark_wall", "plank_door", "hurdle_door", "plank_shutter"]:
		var ps := BlockRegistry.state_of(tn, {"facing": "north", "half": "lower"})
		var pm := ModelMeshes.mesh(PieceModels.path_of(ps))
		var pa := pm.get_aabb()
		var bb := PieceModels.xform(ps, pa) * PieceModels.body(ps, pa)
		var top := 2.0 if tn.ends_with("door") else 1.0
		var bc := PieceModels.body_cut(ps, pa)
		var trimmed := bc.b < pa.end.y or bc.g < pa.end.x
		if not (absf(bb.position.x) < 0.002 and absf(bb.end.x - 1.0) < 0.002 and absf(bb.end.y - top) < 0.002 and trimmed):
			print("  not whole: ", tn, " ", bb, " ", bc, " ", pa)
		whole = whole and absf(bb.position.x) < 0.002 and absf(bb.end.x - 1.0) < 0.002 and absf(bb.end.y - top) < 0.002 and trimmed
	t.check(whole, "wall panels, doors and shutters fill their blocks with their boards, post tips trimmed (Block, 2026-12-20)")
	var fence := BlockRegistry.state_of("drive_fence")
	var fm := ModelMeshes.mesh(PieceModels.path_of(fence))
	var fb := PieceModels.xform(fence, fm.get_aabb()) * fm.get_aabb()
	t.check(absf(fb.size.x - 1.0) < 0.002 and fb.size.y > 1.3, "a drive fence is a full block wide and keeps its own height")

	# A post, a wall in line with it, an L corner without a post, and a roof.
	var spots := [
		[Vector3i(0, 0, 0), post], [Vector3i(1, 0, 0), wn], [Vector3i(2, 0, 0), wn],
		[Vector3i(2, 0, 1), we],
		[Vector3i(1, 1, 0), BlockRegistry.state_of("thatch_roof", {"facing": "south", "pitch": "1_1", "part": "low", "frame": "none"})],
	]
	for s in spots:
		var b: Vector3i = AT + s[0]
		w.set_block(b.x, b.y, b.z, s[1])
	var cc := Vector3i(AT.x >> 4, AT.y >> 4, AT.z >> 4)
	var res := ChunkMesher.build(w.snapshot_for_mesh(cc))
	var pieces: PackedInt32Array = res.get("pieces", PackedInt32Array())
	var at := {}
	for i in range(0, pieces.size(), PieceModels.STRIDE):
		at[Vector3i(pieces[i], pieces[i + 1], pieces[i + 2]) + cc * 16 - AT] = i
	t.check(pieces.size() == 3 * PieceModels.STRIDE, "the mesher lists each piece with its neighbours (%d ints)" % pieces.size())
	var i1: int = at.get(Vector3i(1, 0, 0), -1)
	t.check(i1 >= 0 and pieces[i1 + 5] == post and pieces[i1 + 4] == wn,
		"a piece carries the states beside it (-x a post, +x the next wall)")
	var reach := false
	var filled := false
	if i1 >= 0:
		var ps := BuildingJoins.parts(pieces, i1)
		for k in ps.size():
			var p: Array = ps[k]
			var cut: Color = p[2]
			var xf: Transform3D = p[1]
			if k > 0 and cut.b < 50.0:   # the first part is the piece itself, trimmed to its body
				# Over the post too, to its middle, so the post's top is closed.
				var fill_box := xf * mesh.get_aabb()
				filled = xf.origin.y > 0.9 and absf(fill_box.position.x + 0.5) < 0.02
			else:
				var bb := _kept(p, mesh)
				reach = absf(bb.position.x + 0.395) < 0.01 and absf(bb.end.x - 1.0) < 0.01
	t.check(reach, "a wall is stretched on to the post beside it, its frame meeting the post")
	t.check(filled, "a wall under a roof covering gets a copy filling up to the roof's underside, on over the post's top")
	var i2: int = at.get(Vector3i(2, 0, 0), -1)
	var i3: int = at.get(Vector3i(2, 0, 1), -1)
	var cut_back := false
	if i2 >= 0:
		for p in BuildingJoins.parts(pieces, i2):
			# Narrowed to end at the crossing wall's far face.
			var kb := _kept(p, mesh)
			cut_back = absf(kb.position.x) < 0.01 and kb.end.x < 0.6 and kb.end.x > 0.5
	t.check(cut_back, "at an outside corner the wall is narrowed back to the crossing wall, no stub sticking out")
	var closes := false
	if i3 >= 0:
		for p in BuildingJoins.parts(pieces, i3):
			var bb := _kept(p, mesh)
			closes = closes or (absf(bb.position.z + 0.5) < 0.01 and absf(bb.end.z - 1.0) < 0.01)
	t.check(closes, "the crossing wall is stretched across to the corner wall's middle")
	var node := PieceModels.build(pieces)
	var shown := 0
	var uses_cut := true
	if node != null:
		for c in node.get_children():
			var mmi := c as MultiMeshInstance3D
			shown += mmi.multimesh.instance_count
			uses_cut = uses_cut and mmi.multimesh.use_custom_data and mmi.material_override is ShaderMaterial
		node.free()
	t.check(shown == 4 and uses_cut, "each piece is one instance, plus the fill under the roof, drawn with the cutting material (%d)" % shown)
	for s in spots:
		var b: Vector3i = AT + s[0]
		w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)

	# A gable wall with the eave's covering in line beside its end: a copy of
	# the wall carries on under the covering out to the post below it; with
	# nothing under the covering (the roof hangs out) there is none.
	var eave := BlockRegistry.state_of("thatch_roof", {"facing": "south", "pitch": "1_1", "part": "low", "frame": "none"})
	var gable := [[Vector3i(0, 1, 1), we], [Vector3i(0, 1, 0), eave], [Vector3i(0, 0, 0), post]]
	t.check(_under_eave(w, cc, gable, we, mesh) >= 1, "a gable wall carries on under the eave's covering beside it, out to the post below")
	t.check(_under_eave(w, cc, gable.slice(0, 2), we, mesh) == 0, "with nothing under the eave's covering the gable wall stops at its own block")

	# A wall under a low ridge cap: filled up to the cap's covering slab, past
	# its beam, so the slot under the cap's end is closed.
	var low_cap := BlockRegistry.state_of("bark_cap", {"axis": "z", "level": "low"})
	var capped := [[Vector3i(0, 0, 1), we], [Vector3i(0, 1, 1), low_cap]]
	for s in capped:
		var b: Vector3i = AT + s[0]
		w.set_block(b.x, b.y, b.z, s[1])
	var cp: PackedInt32Array = ChunkMesher.build(w.snapshot_for_mesh(cc)).get("pieces", PackedInt32Array())
	var under_cap := false
	for i in range(0, cp.size(), PieceModels.STRIDE):
		if cp[i + 3] == we:
			for p in BuildingJoins.parts(cp, i):
				var cut: Color = p[2]
				var gb := (p[1] as Transform3D) * mesh.get_aabb()
				under_cap = under_cap or (cut.b < 50.0 and gb.position.y > 0.9)
	t.check(under_cap, "a wall under a low ridge cap is filled up to the cap's slab, closing the slot at its end")
	for s in capped:
		var b: Vector3i = AT + s[0]
		w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)

	# Question 580 (Block): a door beside a post gets a strip of wall panel
	# across to the post's face, the door's full height.
	var dl := BlockRegistry.state_of("plank_door", {"facing": "north", "half": "lower"})
	var du := BlockRegistry.state_of("plank_door", {"facing": "north", "half": "upper"})
	var dparts := _parts_at(w, cc, [[Vector3i(0, 0, 0), dl], [Vector3i(0, 1, 0), du],
		[Vector3i(-1, 0, 0), post], [Vector3i(-1, 1, 0), post]], Vector3i(0, 0, 0))
	var strips := 0
	for p in dparts:
		if p[0] == PieceModels.path_of(wn):
			var sb := (p[1] as Transform3D) * mesh.get_aabb()
			if absf(sb.position.x + 0.395) < 0.02 and absf(sb.end.x) < 0.02:
				strips += 1
	t.check(strips == 2, "a door beside a post gets a wall strip across to the post, both blocks high (%d)" % strips)

	# Question 581 (Block): a wall under a hip corner is filled following both
	# halves of its fold, each kept to its own stretch of the wall.
	var hip := BlockRegistry.state_of("thatch_roof", {"facing": "south", "pitch": "1_1", "part": "low", "corner": "outer"})
	var hparts := _parts_at(w, cc, [[Vector3i(0, 0, 0), wn], [Vector3i(0, 1, 0), hip]], Vector3i(0, 0, 0))
	var halves := 0
	var left_end := false
	var right_end := false
	for k in range(1, hparts.size()):
		var cut: Color = hparts[k][2]
		if cut.b < 50.0:
			halves += 1
			left_end = left_end or cut.r < -8.0
			right_end = right_end or cut.g > 8.0
	t.check(halves == 2 and left_end and right_end, "a wall under a hip corner is filled under both halves of the fold (%d)" % halves)

	# Question 582 (Block): under a steep 2:1 roof the fill is stacked a block
	# higher where the roof rises more than a block over the wall.
	var steep := BlockRegistry.state_of("thatch_roof", {"facing": "south", "pitch": "2_1", "part": "low"})
	var sparts := _parts_at(w, cc, [[Vector3i(0, 0, 0), we], [Vector3i(0, 1, 0), steep]], Vector3i(0, 0, 0))
	var stacked := false
	for p in sparts:
		var cut: Color = p[2]
		stacked = stacked or (cut.b < 50.0 and (p[1] as Transform3D).origin.y > 1.9)
	t.check(stacked, "under a steep roof the fill is stacked a block higher")

	# A ridge cap set beside the tops of two rafter rows: the roof is carried
	# on over it; a cap one block up and low meets the roof by itself.
	var south := BlockRegistry.state_of("thatch_roof", {"facing": "south", "pitch": "1_1", "part": "low", "frame": "none"})
	var north := BlockRegistry.state_of("thatch_roof", {"facing": "north", "pitch": "1_1", "part": "low", "frame": "none"})
	var cap_high := BlockRegistry.state_of("thatch_cap", {"axis": "x", "level": "high"})
	var cap_low := BlockRegistry.state_of("thatch_cap", {"axis": "x", "level": "low"})
	var base := _tris(w, cc, [])
	var roof := [[Vector3i(0, 0, 0), south], [Vector3i(0, 0, 2), north]]
	var roof_tris := _tris(w, cc, roof) - base
	var cap_tris := _tris(w, cc, [[Vector3i(0, 0, 1), cap_high]]) - base
	var both := _tris(w, cc, roof + [[Vector3i(0, 0, 1), cap_high]]) - base
	t.check(both == roof_tris + cap_tris + 24 + 12, "a ridge cap below the roof edges gets a saddle of two slabs, closed at both ends (%d vs %d + %d)" % [both, roof_tris, cap_tris])
	var low_tris := _tris(w, cc, [[Vector3i(0, 1, 1), cap_low]]) - base
	var flush := _tris(w, cc, roof + [[Vector3i(0, 1, 1), cap_low]]) - base
	t.check(flush == roof_tris + low_tris, "a cap that already meets the roof edges gets none")
	_bare_ridge(t, w, cc)


## The roof runs on up to a bare ridge beam (Kyle, 2026-12-21): its covering
## stopped at its own block's edge, short of the beam in the next block.
static func _bare_ridge(t, w: VoxelWorld, cc: Vector3i) -> void:
	var south := BlockRegistry.state_of("thatch_roof", {"facing": "south", "pitch": "1_1", "part": "low", "frame": "none"})
	var north := BlockRegistry.state_of("thatch_roof", {"facing": "north", "pitch": "1_1", "part": "low", "frame": "none"})
	var low := BlockRegistry.state_of("beam", {"axis": "x", "level": "low"})
	var high := BlockRegistry.state_of("beam", {"axis": "x", "level": "high"})
	var base := _tris(w, cc, [])
	var beam_tris := _tris(w, cc, [[Vector3i(0, 1, 1), low]]) - base
	var one_tris := _tris(w, cc, [[Vector3i(0, 0, 0), south]]) - base
	# On the lower row's top, a block up: the usual place for a ridge beam.
	var lone := _tris(w, cc, [[Vector3i(0, 0, 0), south], [Vector3i(0, 1, 1), low]]) - base
	t.check(lone == one_tris + beam_tris + 12, "a lone roof row runs on over a bare ridge beam a block up (%d vs %d + %d)" % [lone, one_tris, beam_tris])
	var level := _tris(w, cc, [[Vector3i(0, 0, 0), south], [Vector3i(0, 0, 1), high]]) - base
	t.check(level == one_tris + beam_tris + 12, "and over one level with its top piece (%d)" % level)
	var both := [[Vector3i(0, 0, 0), south], [Vector3i(0, 0, 2), north], [Vector3i(0, 1, 1), low]]
	var met := _tris(w, cc, both) - base
	t.check(met == one_tris * 2 + beam_tris + 24 + 12, "two rows meet over it, the gable ends closed (%d)" % met)
	var across := _tris(w, cc, [[Vector3i(0, 0, 0), south], [Vector3i(0, 1, 1), BlockRegistry.state_of("beam", {"axis": "z", "level": "low"})]]) - base
	t.check(across == one_tris + beam_tris, "a beam running the other way gets none")
	# A beam under a roof that climbs on over it is left alone.
	var on_over := [[Vector3i(0, 0, 0), south], [Vector3i(0, 1, 1), south]]
	var t0 := _tris(w, cc, on_over) - base
	var t1 := _tris(w, cc, on_over + [[Vector3i(0, 0, 1), high]]) - base
	t.check(t1 == t0 + beam_tris, "a beam under a roof that climbs on over it gets none (%d vs %d)" % [t1, t0])
	# Every pitch, level and side: the slab meets the covering's own edge and
	# comes at least to the beam's side.
	var tb := BlockRegistry.tables()
	var fine := true
	for pitch in [["1_1", "low"], ["1_2", "low"], ["1_2", "high"], ["2_1", "high"]]:
		for lv in Beams.LEVELS:
			for ax in ["x", "z"]:
				var f: Array = ["south", "north"] if ax == "x" else ["east", "west"]
				var a := BlockRegistry.state_of("bark_roof", {"facing": f[0], "pitch": pitch[0], "part": pitch[1], "frame": "rafter"})
				var b := BlockRegistry.state_of("bark_roof", {"facing": f[1], "pitch": pitch[0], "part": pitch[1], "frame": "rafter"})
				var c := ChunkMesher.ridge_carry(BlockRegistry.state_of("beam", {"axis": ax, "level": lv}), PackedInt32Array([a, b, 0, 0]), 0,
					tb["roof_kind"], tb["boxes"], tb["box_first"], tb["box_count"], tb["slopes"], tb["slope_first"], tb["slope_count"])
				var ok := c.size() == 14 and c[0] >= 0.375 and is_equal_approx(c[0], c[6]) and is_equal_approx(c[1], c[7]) and c[13] > 0.5
				if not ok:
					print("  ", pitch, " ", lv, " ", ax, " ", c)
				fine = fine and ok
	t.check(fine, "at every pitch and beam level both rows reach the beam and close the ridge")
	# Drawn closed, it is closed: it seals and keeps rain off like a cap.
	for s in both:
		w.set_block(AT.x + s[0].x, AT.y + s[0].y, AT.z + s[0].z, s[1])
	var rb := AT + Vector3i(0, 1, 1)
	t.check(Shelters.roofed(w, rb + Vector3i(0, -2, 0), 4) and Roofs.ridge_closed(w, rb, low)
		and is_equal_approx(Shelters.block_insulation(w, rb), Shelters.block_insulation(w, AT)), "a bare ridge the roof closes over keeps rain off and heat in like the roof")
	w.set_block(AT.x, AT.y, AT.z + 2, VoxelDefs.AIR)
	t.check(not Shelters.roofed(w, rb + Vector3i(0, -2, 0), 4), "with one side open it doesn't")
	for s in both:
		w.set_block(AT.x + s[0].x, AT.y + s[0].y, AT.z + s[0].z, VoxelDefs.AIR)


## The parts BuildingJoins draws for the piece at `at` with `spots` set
## ([offset from AT, state]), cleared after.
static func _parts_at(w: VoxelWorld, cc: Vector3i, spots: Array, at: Vector3i) -> Array:
	for s in spots:
		var b: Vector3i = AT + s[0]
		w.set_block(b.x, b.y, b.z, s[1])
	var ps: PackedInt32Array = ChunkMesher.build(w.snapshot_for_mesh(cc)).get("pieces", PackedInt32Array())
	var out := []
	for i in range(0, ps.size(), PieceModels.STRIDE):
		if Vector3i(ps[i], ps[i + 1], ps[i + 2]) + cc * 16 - AT == at:
			out = BuildingJoins.parts(ps, i)
	for s in spots:
		var b: Vector3i = AT + s[0]
		w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	return out


## How many parts of the wall `we` reach under a covering at -z, out to a
## post's far face, with `spots` set (cleared after).
static func _under_eave(w: VoxelWorld, cc: Vector3i, spots: Array, we: int, mesh: Mesh) -> int:
	for s in spots:
		var b: Vector3i = AT + s[0]
		w.set_block(b.x, b.y, b.z, s[1])
	var gp: PackedInt32Array = ChunkMesher.build(w.snapshot_for_mesh(cc)).get("pieces", PackedInt32Array())
	var n := 0
	for i in range(0, gp.size(), PieceModels.STRIDE):
		if gp[i + 3] != we:
			continue
		for p in BuildingJoins.parts(gp, i):
			var cut: Color = p[2]
			var gb := (p[1] as Transform3D) * PieceModels.body(we, mesh.get_aabb())   # its boards, not its post tips
			if cut.b < 50.0 and gb.position.z < -0.6 and gb.position.z > -0.65 and gb.end.z < 0.01:
				n += 1
	for s in spots:
		var b: Vector3i = AT + s[0]
		w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	return n


## The block-local box of what a part keeps of its model (its cut's x range).
static func _kept(part: Array, mesh: Mesh) -> AABB:
	var a := mesh.get_aabb()
	var cut: Color = part[2]
	var x0 := maxf(a.position.x, cut.r)
	var x1 := minf(a.end.x, cut.g)
	return (part[1] as Transform3D) * AABB(Vector3(x0, a.position.y, a.position.z), Vector3(x1 - x0, a.size.y, a.size.z))


## Triangles in chunk cc with `spots` ([offset from AT, state]) set, cleared after.
static func _tris(w: VoxelWorld, cc: Vector3i, spots: Array) -> int:
	for s in spots:
		var b: Vector3i = AT + s[0]
		w.set_block(b.x, b.y, b.z, s[1])
	var n := int(ChunkMesher.build(w.snapshot_for_mesh(cc))["tris"])
	for s in spots:
		var b: Vector3i = AT + s[0]
		w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	return n
