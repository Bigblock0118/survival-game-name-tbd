extends RefCounted
## The world generator writes any block state, not only the first 64 (the
## identity palette): a state past it gets a byte of its chunk's own short
## list (ChunkData.gen_extra), on the fill workers and on the main thread
## alike, and the chunk comes out the same as the column data says, unchanged
## by a player, with its counts right. Block, 2026-12-27 ("build the fix").
## Found and run by the smoke test with `t` = the smoke test.


static func run(t) -> void:
	print("-- Generator writes any block state (no 64-state limit)")
	var w: VoxelWorld = t.world
	var a: GameAuthority = t.authority
	var p: Vector3 = a.players[1]["pos"]
	var far := BlockRegistry.id("cut_peat")      # solid states far past the identity palette
	var far2 := BlockRegistry.id("packed_gravel")
	t.check(far >= 256 and far2 >= 256 and far != far2,
		"the test blocks are past the identity palette and past a byte (%d, %d)" % [far, far2])
	# A column away from the test sites, filled once so its data exists.
	var cc := Vector2i((floori(p.x) - 64) >> 4, (floori(p.z) + 64) >> 4)
	w.chunk_at(Vector3i(cc.x, 0, cc.y))
	var got: Variant = w.column(cc)
	t.check(got != null, "the test column has generator data")
	if got == null:
		return
	var col: Array = got
	var gr: PackedInt32Array = col[3]
	var hv: PackedInt32Array = col[5]
	var hs: PackedInt32Array = col[0]
	var keep_gr := gr.duplicate()
	var keep_hv := hv.duplicate()
	# Every soil cell's top soil becomes `far`; every other one with a half
	# block on top gets `far2` there instead, so one chunk holds both.
	var cells: Array[int] = []
	for ci in 256:
		if gr[ci * 3 + 1] >= 2:
			gr[ci * 3] = far
			hv[ci] = far2 if ci % 2 == 1 else 0
			cells.append(ci)
	col[3] = gr
	col[5] = hv
	t.check(cells.size() > 20, "the test column has soil to change (%d cells)" % cells.size())

	for how: String in ["main thread", "fill workers"]:
		w._reset_column(cc)
		if how == "fill workers":
			w.prefill([cc])
		var right := 0
		var wrong := []
		for ci in cells:
			var x := cc.x * 16 + (ci & 15)
			var z := cc.y * 16 + (ci >> 4)
			var h := hs[ci]
			var top := far2 if ci % 2 == 1 else far
			var ok := w.get_block(x, h, z) == top and w.get_block(x, h - 1, z) == far \
				and w.get_block(x, h, z) == w.gen.gen_block(x, h, z)
			if ok:
				right += 1
			elif wrong.size() < 4:
				wrong.append([x, h, z, w.get_block(x, h, z), w.get_block(x, h - 1, z)])
		t.check(right == cells.size(), "%s: every changed cell holds the state the column data gives (%d of %d, %s)" % [how, right, cells.size(), str(wrong)])
		var counts_ok := true
		var unchanged := true
		var listed := true
		var meshed := true
		for cy in w.size_chunks.y:
			var ch := w.chunk_at(Vector3i(cc.x, cy, cc.y))
			if ch.modified:
				unchanged = false
			if not ch.gen_extra.is_empty():
				listed = false   # handed to the palette when the fill finished
			var na := ch.non_air
			var op := ch.opaque_full
			ch.recount()
			if na != ch.non_air or op != ch.opaque_full:
				counts_ok = false
			if ch.non_air > 0 and ch.palette.has(far):
				var m: Dictionary = ChunkMesher.build(w.snapshot_for_mesh(Vector3i(cc.x, cy, cc.y)))
				if int(m["tris"]) <= 0:
					meshed = false
		t.check(counts_ok and unchanged and listed, "%s: the chunks' block counts match, none counts as changed, the short lists became palettes" % how)
		t.check(meshed, "%s: a chunk with generated states past the identity palette meshes" % how)

	# Put the column back as the seed makes it.
	col[3] = keep_gr
	col[5] = keep_hv
	w._reset_column(cc)
	var ci0: int = cells[0]
	var x0 := cc.x * 16 + (ci0 & 15)
	var z0 := cc.y * 16 + (ci0 >> 4)
	t.check(w.get_block(x0, hs[ci0], z0) != far and w.get_block(x0, hs[ci0], z0) != far2, "the test column is back to its own ground")
