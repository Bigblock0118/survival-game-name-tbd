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
	for piece in Camps.lean_to_blocks(first):
		var b: Vector3i = piece[0]
		var tn := BlockRegistry.type_name(w.get_block(b.x, b.y, b.z))
		var kept: Array = w.get_block_data(b, Shapes.DATA_KEY)
		if kept.is_empty() or str(kept[0]["item"]) != str(piece[1]):
			blocks_ok = false
			print("  lean-to block ", b, " ", tn)
	t.check(blocks_ok, "the half-built lean-to stands: two posts and a wattle panel, each keeping its item")
	# A regenerated column (quickload) gets its lean-to back.
	var b0: Vector3i = Camps.lean_to_blocks(first)[0][0]
	var cols := [Vector2i(b0.x / VoxelDefs.CHUNK, b0.z / VoxelDefs.CHUNK)]
	# Regenerating resets every chunk's edited flag (the erratics pass), so keep
	# the other tests' edits marked.
	var was := []
	for ch in w.chunks:
		was.append(ch.modified)
	w.regenerate_columns(cols)
	var ch0 := w.chunk_at(Vector3i(b0.x >> 4, b0.y >> 4, b0.z >> 4))
	t.check(BlockRegistry.type_name(w.get_block(b0.x, b0.y, b0.z)) == "post" and not ch0.modified
		and not w.get_block_data(b0, Shapes.DATA_KEY).is_empty(),
		"after columns are regenerated (a quickload), the camp's post is back as generator output")
	var cc0 := Vector2i(b0.x >> 4, b0.z >> 4)
	for i in w.chunks.size():
		if Vector2i(w.chunks[i].coord.x, w.chunks[i].coord.z) != cc0:
			w.chunks[i].modified = was[i]
