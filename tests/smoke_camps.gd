extends RefCounted
## Smoke checks for the abandoned camps (Block's progression aid 2,
## 2026-12-17; Camps, data/discovery.json "camps"). Run from smoke_test.gd
## with `t` = the smoke test.


static func run(t) -> void:
	print("-- progression aids: abandoned camps")
	var w: VoxelWorld = t.world
	var a: GameAuthority = t.authority
	var c := Camps.cfg()
	var sites := Camps.sites_of(w)
	t.check(sites.size() == Camps.target_count(w), "world generation placed %d camps (%d)" % [Camps.target_count(w), sites.size()])
	if sites.is_empty():
		return
	var first: Dictionary = sites[0]
	var near := Vector2(float(c["first_near"][0]), float(c["first_near"][1]))
	var d := Vector2(first["pos"].x, first["pos"].z).distance_to(near)
	t.check(d >= float(c["first_m"][0]) - 1.0 and d <= float(c["first_m"][1]) + 1.0,
		"the first camp lies within reach of the spawn (%.0f m)" % d)
	t.check((first["parts"] as Array).size() == 4, "the first camp has every part: fire, lean-to, knapping spot, snare")
	var spacing_ok := true
	for i in sites.size():
		for j in range(i + 1, sites.size()):
			if (sites[i]["pos"] as Vector3).distance_to(sites[j]["pos"]) < float(c["spacing_m"]):
				spacing_ok = false
	t.check(spacing_ok, "camps keep their spacing")
	# Stamping a column looks up only the camps reaching into it (the column
	# index, Block's F10 run 2026-12-20): every lean-to block's and bed's
	# column finds its camp there.
	var found_all := true
	var checked := 0
	for s in sites:
		if not (s["parts"] as Array).has("lean_to"):
			continue
		var bb: Array = [Camps.bed_block(s)]
		for piece in Camps.lean_to_blocks(s):
			bb.append(piece[0])
		for b in bb:
			var v: Vector3i = b
			for dx in [-1, 0, 1]:   # the bed's other block lies one along
				var col := Vector2i((v.x + dx) >> 4, (v.z) >> 4)
				var col2 := Vector2i((v.x) >> 4, (v.z + dx) >> 4)
				for cc in [col, col2]:
					checked += 1
					if not Camps._sites_near(w, [cc]).has(s):
						found_all = false
	t.check(found_all and checked > 0, "stamping a column finds every camp whose lean-to or bed reaches into it (%d looked up)" % checked)
	var far_col := Vector2i(-50, -50)
	t.check(Camps._sites_near(w, [far_col]).is_empty() and Camps._sites_near(w, []).size() == sites.size(),
		"a column no camp reaches finds none; no columns means every camp")
	var g: Vector3 = first["pos"]
	var pits := 0
	for e in a.entities.near(g, 1.0, "fire"):
		if str(e.get("stage", "")) == "out":
			pits += 1
	t.check(pits == 1, "a cold fire pit marks the first camp")
	var items := {}
	for e in a.entities.near(g, 6.0, "item"):
		items[str(e["item"])] = true
	t.check(items.has("fire_drill") and items.has("chert_flake") and items.has("stone_axe_head") and items.has("pole") and items.has("cordage"),
		"a drill, flakes, a botched axe head, poles and cord lie about the camp (%s)" % [items.keys()])
	var snare := false
	for e in a.entities.of_type("trap"):
		if str(e.get("kind", "")) == "snare" and (e["pos"] as Vector3).distance_to(g) <= 14.0:
			snare = true
	t.check(snare, "a snare is set near the camp, toward water")
	var head := {}
	for e in a.entities.near(g, 6.0, "item"):
		if str(e["item"]) == "stone_axe_head":
			head = e
	t.check(not head.is_empty() and Durability.fraction(head) < 0.5, "the axe head is worn, a starter part rather than a finished tool")
	var blocks_ok := true
	var kinds := {}
	for piece in Camps.lean_to_blocks(first):
		var b: Vector3i = piece[0]
		var st := w.get_block(b.x, b.y, b.z)
		var kept: Array = w.get_block_data(b, Shapes.DATA_KEY)
		var want: String = c["lean_to_pieces"][piece[1]]["item"]
		kinds[piece[1]] = int(kinds.get(piece[1], 0)) + 1
		if st != int(piece[2]) or kept.is_empty() or str(kept[0]["item"]) != want:
			blocks_ok = false
			print("  lean-to block ", b, " ", BlockRegistry.type_name(st))
	t.check(blocks_ok and kinds == {"post": 4, "wall": 2, "beam": 3, "roof": 6},
		"the lean-to stands: four posts, a beam, six thatched pieces and two wattle walls, each keeping its item (%s)" % [kinds])
	# Its leaf bed is two blocks long (Block, 2026-12-20): the foot in the
	# open front, the head under the roof, the item kept on the foot.
	var bf := Camps.bed_block(first)
	var bh := bf + (first["fwd"] as Vector3i)
	var bfs := w.get_block(bf.x, bf.y, bf.z)
	var bhs := w.get_block(bh.x, bh.y, bh.z)
	var bkept: Array = w.get_block_data(bf, Shapes.DATA_KEY)
	t.check(BlockRegistry.type_name(bfs) == "leaf_bed" and BlockRegistry.property(bfs, "end") == "foot"
		and BlockRegistry.type_name(bhs) == "leaf_bed" and BlockRegistry.property(bhs, "end") == "head"
		and Shapes.partner_block(w, bh, bhs) == bf and not bkept.is_empty() and str(bkept[0]["item"]) == "leaf_litter",
		"a two-block leaf bed lies in the lean-to, its head under the roof (%s, %s)" % [BlockRegistry.state_name(bfs), BlockRegistry.state_name(bhs)])
	# Its shape: open at the front, the roof climbing from the ground at the
	# back to the beam over the front, the bed under it.
	var f: Vector3i = first["fwd"]
	var base := Vector3i(floori(g.x), floori(g.y + 0.5), floori(g.z))
	var front := base + f * Camps.LEAN_FRONT
	var shape_ok := Shapes.is_bedding(w.get_block(front.x, front.y, front.z)) and w.get_block(front.x, front.y + 1, front.z) == VoxelDefs.AIR
	var back := front + f * 2
	shape_ok = shape_ok and BlockRegistry.type_name(w.get_block(back.x, back.y, back.z)).ends_with("_roof") \
		and BlockRegistry.property(w.get_block(back.x, back.y, back.z), "facing") == Beams._facing_of(-f) \
		and BlockRegistry.type_name(w.get_block(front.x, front.y + 2, front.z)) == "beam"
	t.check(shape_ok, "the lean-to opens toward the fire, its roof rising from the ground at the back to the beam")
	var under := front + f
	t.check(Shapes.supported(w, under + Vector3i.UP + Vector3i(-f.z, 0, f.x)),
		"each side's upper rafter rests on its wattle wall")
	# Its pieces are real placed pieces: each comes down as its items, and
	# nothing else falls when one is taken off.
	var r := Vector3i(-f.z, 0, f.x)
	var mid_roof := under + Vector3i.UP
	var got := Beams.lone_stacks(w, mid_roof + r)
	var names := []
	for st2 in got:
		names.append(str(st2["item"]))
	t.check(names.has("rafter") and names.has(str(c["lean_to_pieces"]["roof"]["item"])),
		"a thatched rafter piece gives back its rafter and its thatch (%s)" % [names])
	var beam_mid := front + Vector3i.UP * 2
	t.check(not Beams.settle(a, beam_mid), "the beam's middle, past the posts, holds while the beam beside it rests on a post")
	t.check(not Roofs.settle(a, mid_roof), "the middle row of thatch is held by the rafters beside it")
	# A regenerated column (quickload) gets its lean-to back.
	var b0: Vector3i = Camps.lean_to_blocks(first)[0][0]
	var cols := [Vector2i(b0.x / VoxelDefs.CHUNK, b0.z / VoxelDefs.CHUNK)]
	# Regenerating resets every chunk's edited flag (the erratics pass), so keep
	# the other tests' edits marked.
	var was := {}
	for k in w.chunks:
		was[k] = w.chunks[k].modified
	w.regenerate_columns(cols)
	var ch0 := w.chunk_at(Vector3i(b0.x >> 4, b0.y >> 4, b0.z >> 4))
	t.check(BlockRegistry.type_name(w.get_block(b0.x, b0.y, b0.z)) == "post" and not ch0.modified
		and not w.get_block_data(b0, Shapes.DATA_KEY).is_empty(),
		"after columns are regenerated (a quickload), the camp's post is back as generator output")
	var cc0 := Vector2i(b0.x >> 4, b0.z >> 4)
	for k in was:
		if Vector2i(k.x, k.z) != cc0:
			w.chunks[k].modified = was[k]
