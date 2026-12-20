extends RefCounted
## Smoke checks for Block's 2026-12-20 water answers: the outermost ring of
## every river, stream, pond and lake is 0.5 m deep, a half block on the bed
## with water over it (question 920), and a waterfall over a slanting lip is
## drawn as one smooth slanted sheet (question 921). Own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test.


static func run(t) -> void:
	print("-- shallow water edges (Q920) and smooth slanted falls (Q921)")
	var w: VoxelWorld = t.world
	_ring(t, w)
	_ring_readers(t, w)
	_sheet_corners(t)
	_sheet_mesh(t, w)


## Water columns beside dry land stand on a half block of bed, the water in
## its upper half: half a metre deep.
static func _ring(t, w: VoxelWorld) -> void:
	var edges := 0
	var shallow := 0
	var kinds := {}
	for z in range(8, w.size_blocks.z - 8, 2):
		for x in range(8, w.size_blocks.x - 8, 2):
			var s := w.water_surface(x, z)
			if s < 0:
				continue
			var dry := false
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if w.water_surface(x + d.x, z + d.y) < 0 and w.gen_height(x + d.x, z + d.y) >= s:
					dry = true
			if not dry:
				continue
			edges += 1
			if w.gen_height(x, z) == s and w.is_wet_half(x, s, z):
				shallow += 1
				kinds["moving" if w.flow_at(x, z).length() > 0.01 else "still"] = true
	t.check(edges > 80 and shallow * 10 >= edges * 9,
		"the water's outermost ring is 0.5 m deep on a half block of bed (%d of %d edge columns)" % [shallow, edges])
	t.check(kinds.has("moving") and kinds.has("still"), "rivers and streams have the shallow ring, and so do ponds (%s)" % str(kinds.keys()))
	# The second ring in is a full block deep or more, as before.
	var deeper := 0
	var inner := 0
	for z in range(8, w.size_blocks.z - 8, 2):
		for x in range(8, w.size_blocks.x - 8, 2):
			var s := w.water_surface(x, z)
			if s < 0 or w.gen_height(x, z) == s:
				continue
			inner += 1
			if s - w.gen_height(x, z) >= 1:
				deeper += 1
	t.check(inner > 50 and deeper == inner, "inside the ring the water is still at least 1 m deep (%d of %d)" % [deeper, inner])


## Everything that reads water by its column or its cells finds the ring wet.
static func _ring_readers(t, w: VoxelWorld) -> void:
	var at := Vector3i(-1, -1, -1)
	for z in range(20, w.size_blocks.z - 20, 2):
		for x in range(20, w.size_blocks.x - 20, 2):
			var s := w.water_surface(x, z)
			if s >= 0 and w.gen_height(x, z) == s and w.is_wet_half(x, s, z) and w.flow_at(x, z) == Vector2.ZERO:
				at = Vector3i(x, s, z)
				break
		if at.x >= 0:
			break
	t.check(at.x >= 0, "found a still shallow ring column %s" % at)
	if at.x < 0:
		return
	t.check(w.base_water_surface(at.x, at.z) == at.y, "the generator's own water surface reads the ring too")
	t.check(w.get_micro(at.x * 2, at.y * 2 + 1, at.z * 2) == VoxelDefs.WATER and VoxelDefs.solid(w.get_micro(at.x * 2, at.y * 2, at.z * 2)),
		"the ring's bed half block is ground below and water above")
	var feet := Vector3(at.x + 0.5, at.y + 0.5, at.z + 0.5)
	t.check(is_equal_approx(Swimming.surface_at(w, feet), float(at.y) + 1.0), "wading in the ring the water's surface is half a metre up")
	var top := PlantSpread._top(w, at.x, at.z)
	t.check(not top.is_empty() and bool(top["wet"]), "water plants can spread into the ring's shallows")
	t.check(GenPlacement._shallow_bed(t.world.gen, at.x, at.z) != Vector3.INF, "and marsh plants are placed in it")


## FallSheet: corners of a slanted curtain all go onto one line across the
## river; a fall square to the grid is left alone.
static func _sheet_corners(t) -> void:
	var mid := Vector2(100.3, 200.7)
	var dir := Vector2(1.0, 0.55).normalized()
	var cs := FallSheet.corners(mid, dir, 5.0)
	t.check(cs.size() >= 8, "a fall over a slanting lip has stair corners to smooth (%d)" % cs.size())
	var s0 := INF
	var flat := true
	var moved := 0.0
	for c in cs:
		var to: Vector2 = cs[c]
		var s := (to - mid).dot(dir)
		if s0 == INF:
			s0 = s
		flat = flat and absf(s - s0) < 0.001
		moved = maxf(moved, (to - Vector2(c)).length())
		flat = flat and absf((to - Vector2(c)).dot(Vector2(-dir.y, dir.x))) < 0.001
	t.check(flat, "every stair corner goes onto one straight line across the river, moved only along it")
	t.check(moved < 1.0, "no corner moves as much as a block (%.2f m)" % moved)
	t.check(FallSheet.corners(mid, Vector2(0.0, 1.0), 5.0).is_empty(), "a fall square to the grid is a flat sheet already")


## The mesher: a staircase of water standing over air, with the sheet's
## corners noted, is drawn with all its outward side faces on one plane.
static func _sheet_mesh(t, w: VoxelWorld) -> void:
	var o := Vector3i(40, w.size_blocks.y - 12, 40)   # high in the air over the test map
	var cc := Vector3i(o.x >> 4, o.y >> 4, o.z >> 4)
	var base := Vector2i(cc.x * 16, cc.z * 16)
	var mid := Vector2(base.x + 6.3, base.y + 7.6)
	var dir := Vector2(1.0, 0.6).normalized()
	var keep := {}
	var placed := 0
	for dz in range(1, 15):
		for dx in range(1, 15):
			var c := Vector2(base.x + dx + 0.5, base.y + dz + 0.5)
			if absf((c - mid).dot(Vector2(-dir.y, dir.x))) > 3.0 or (c - mid).dot(dir) > FallSheet.CURTAIN_M \
					or (c - mid).dot(dir) < -3.0:
				continue
			var b := Vector3i(base.x + dx, o.y, base.y + dz)
			keep[b] = w.get_block_raw(b.x, b.y, b.z)
			w.set_block(b.x, b.y, b.z, VoxelDefs.WATER)
			placed += 1
	var saved := w.fall_sheet.duplicate()
	FallSheet.note(w, mid, dir, 3.5)
	var res := ChunkMesher.build(w.snapshot_for_mesh(cc))
	var water: Array = res["water"]
	var vv: PackedVector3Array = water[Mesh.ARRAY_VERTEX] if not water.is_empty() else PackedVector3Array()
	var nn: PackedVector3Array = water[Mesh.ARRAY_NORMAL] if not water.is_empty() else PackedVector3Array()
	var front := 0
	var on_plane := 0
	var s0 := INF
	for k in vv.size():
		var n := nn[k]
		if absf(n.y) > 0.5 or Vector2(n.x, n.z).dot(dir) < 0.9:
			continue
		var p := Vector2(vv[k].x + cc.x * 16, vv[k].z + cc.z * 16)
		if absf((p - mid).dot(Vector2(-dir.y, dir.x))) > 2.0:
			continue   # near the ends the sheet meets the (absent) banks
		front += 1
		var s := (p - mid).dot(dir)
		if s0 == INF:
			s0 = s
		if absf(s - s0) < 0.01:
			on_plane += 1
	t.check(placed > 10 and front >= 8 and on_plane == front,
		"the stepped face of water over a slanting lip is drawn as one flat slanted sheet (%d of %d vertices)" % [on_plane, front])
	w.fall_sheet = saved
	for b in keep:
		w.set_block(b.x, b.y, b.z, int(keep[b]))
	w.take_edits()
