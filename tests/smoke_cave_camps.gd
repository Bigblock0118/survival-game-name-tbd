extends RefCounted
## Smoke checks for cave camps (asked for by Kyle, 2026-12-23: rare camps in
## the caves, with cave paintings; CaveCamps). Run from smoke_test.gd with
## `t` = the smoke test. The test world's first 1024 m has one, under a rock
## shelter cut for it.


static func run(t) -> void:
	print("-- cave camps: a hearth, a bed and paintings under the rock")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var sites := CaveCamps.sites_of(w)
	var regions := (w.gen.cave_passages as Dictionary).size()
	t.check(sites.size() >= 1 and sites.size() <= regions, "cave camps are rare: %d in the test world's %d regions" % [sites.size(), regions])
	if sites.is_empty():
		return
	var s: Dictionary = sites[0]
	var g: Vector3 = s["pos"]
	var gb := Vector3i(floori(g.x), floori(g.y), floori(g.z))
	# Under the rock: open where the hearth is, roofed above it.
	var roofed := false
	for dy in range(2, 6):
		if w.get_block(gb.x, gb.y + dy, gb.z) != VoxelDefs.AIR:
			roofed = true
	t.check(w.get_block(gb.x, gb.y, gb.z) == VoxelDefs.AIR and w.get_block(gb.x, gb.y - 1, gb.z) != VoxelDefs.AIR and roofed,
		"the camp's hearth sits on the floor of a %s, under rock" % str(s["kind"]))
	# Its entities: a cold hearth with charcoal in the ashes, the loot round it.
	var pit := {}
	var loot := {}
	for e in w.generated_entities:
		var p: Vector3 = e["pos"]
		if p.distance_to(g) > 8.0:
			continue
		if str(e["type"]) == "fire" and p.distance_to(g) < 0.1:
			pit = e
		elif str(e["type"]) == "item":
			loot[str(e["item"])] = true
	t.check(not pit.is_empty() and str(pit["stage"]) == "out" and float(pit.get("char", 0.0)) >= 1.0,
		"a cold hearth with charcoal in its ashes (%s kg)" % str(pit.get("char", 0)))
	t.check(loot.has("red_ochre") and loot.has("bone"), "red ochre and old bones lie round it (%s)" % [loot.keys()])
	var left := {}
	for d in (CaveCamps.cfg().get("loot", []) as Array) + (CaveCamps.cfg().get("loot_deep", []) as Array):
		left[str(d["item"])] = true
	var off := []
	for e in w.generated_entities:
		var p: Vector3 = e["pos"]
		if str(e["type"]) == "item" and left.has(str(e["item"])) and p.distance_to(g) <= 8.0:
			var b := Vector3i(floori(p.x), floori(p.y), floori(p.z))
			if w.get_block(b.x, b.y, b.z) != VoxelDefs.AIR or w.get_block(b.x, b.y - 1, b.z) == VoxelDefs.AIR:
				off.append("%s at %s (%d, %d)" % [e["item"], p, w.get_block(b.x, b.y, b.z), w.get_block(b.x, b.y - 1, b.z)])
	t.check(off.is_empty(), "what was left lies on the cave floor, not in the rock or in the air %s" % [off])
	# The leaf bed, laid as the column filled.
	if s.has("bed"):
		var bb: Vector3i = s["bed"]
		var bd := w.get_block_data(bb, Shapes.DATA_KEY)
		t.check(not bd.is_empty() and str((bd[0] as Dictionary).get("item", "")) == str(CaveCamps.cfg().get("bed", "")),
			"an old leaf bed lies under the rock")
	# The paintings: cave-style drawings on rock faces near the hearth.
	var faces: Array = []
	for c in Carvings.sites_of(w):
		if str(c.get("style", "")) == "cave" and Carvings.centre(c).distance_to(g) < 16.0:
			faces.append(c)
	t.check(faces.size() == int(s["paintings"]) and faces.size() >= 1, "the camp's paintings are on the rock (%d)" % faces.size())
	var good := true
	for c in faces:
		if not Carvings.intact(w, c) or not Carvings._open_front(w, c) or not ResourceLoader.exists(Carvings.decal_path(c)):
			good = false
		var m := Carvings.motif(str(c["motif"]))
		if m.is_empty() or not ResourceLoader.exists(Carvings.sketch_path(str(c["motif"]))) or not GuideBook.exists(str(m["page"])):
			good = false
	t.check(good, "each painting is on whole rock with open air in front, and has its decal, sketch and guide page")
	if faces.is_empty():
		return
	# Walking in notes the camp; standing in front of a painting copies it.
	var p1: Dictionary = a.players[1]
	var saved_j = p1.get("journal", null)
	var saved_pos: Vector3 = p1["pos"]
	p1["journal"] = []
	t.check(Paint.next_mark("sun", a, 1) == "hand", "no cave painting is offered before it is learned")
	var c0: Dictionary = faces[0]
	p1["pos"] = Carvings.centre(c0) + Vector3(c0["dir"]) * 2.5 - Vector3(0, 1.0, 0)
	var msgs := []
	var cb := func(pid, text) -> void:
		if pid == 1:
			msgs.append(text)
	a.feedback.connect(cb)
	Journal.step(a, 1)
	a.feedback.disconnect(cb)
	t.check(Journal.has(a, 1, "carving:" + str(c0["motif"])) and msgs.size() == 1 and str(msgs[0]).contains("cave"),
		"standing in front of a painting copies it into the journal (%s)" % [msgs])
	var motif_id := str(c0["motif"])
	t.check(Paint.next_mark("sun", a, 1) == motif_id, "C offers the copied painting after the ordinary marks")
	var normal: Vector3i = c0["dir"]
	var right := Vector3i(normal.z, 0, -normal.x)
	var origin: Vector3i = c0["base"]
	if right != c0["right"]:
		origin += Vector3i(c0["right"])
	var aim := {"kind": "voxel", "micro": origin * 2, "normal": normal, "mark": motif_id}
	var learned = p1["journal"]
	p1["journal"] = []
	t._clear_inv()
	a.give(1, "red_paint", 1)
	t._select("red_paint")
	var denied := a.request_place(1, "", aim)
	t.check(not denied.get("ok", true) and a.count_item(1, "red_paint") == 1, "an unlearned motif cannot be forced through a placement request")
	p1["journal"] = learned
	var daub := a.request_place(1, "", aim)
	var painted: bool = daub.get("action", "") == "paint" and a.count_item(1, "red_paint") == 0
	var tiles := Carvings.blocks({"base": origin, "right": right})
	for i in tiles.size():
		var tile: Vector3i = tiles[i]
		var mark: Array = Paint.marks_at(a, tile).get(Paint.face_of(normal), [])
		painted = painted and not mark.is_empty() and mark[0] == "%s/%d" % [motif_id, i]
		w.set_block_data(tile, "paint", {}, a.clock.hours)
	t.check(painted, "one daub paints the four quarters of a copied scene (%s)" % daub.get("reason", ""))
	t._clear_inv()
	p1["pos"] = g
	Journal.step(a, 1)
	t.check(Journal.has(a, 1, "cave_camp"), "walking into the cave camp is noted in the journal")
	t.check(Journal.page_text(a, 1).contains(Carvings.sketch_path(str(c0["motif"]))), "the journal shows the painting's sketch")
	# Digging a painted block away spoils the painting.
	var b0: Vector3i = Carvings.blocks(c0)[0]
	var was := w.get_block(b0.x, b0.y, b0.z)
	var ch := w.chunk_at(Vector3i(b0.x >> 4, b0.y >> 4, b0.z >> 4))
	var mod := ch.modified
	w.set_block(b0.x, b0.y, b0.z, VoxelDefs.AIR)
	t.check(not Carvings.intact(w, c0), "a painting whose rock is dug away is gone")
	w.set_block(b0.x, b0.y, b0.z, was)
	ch.modified = mod
	if saved_j == null:
		p1.erase("journal")
	else:
		p1["journal"] = saved_j
	p1["pos"] = saved_pos
	# The outcrops' carvings never pick a cave painting, and vice versa.
	var mixed := false
	for c in Carvings.sites_of(w):
		var cave_motif := str(c["motif"]).begins_with("cave_")
		if cave_motif != (str(c.get("style", "")) == "cave"):
			mixed = true
	t.check(not mixed, "outcrop carvings and cave paintings keep their own drawings")
	# All 8 cave painting motifs are listed, selectable, and have valid art and guide pages.
	var motifs: Array = CaveCamps.cfg().get("motifs", [])
	t.check(motifs.size() == 8, "all 8 cave painting motifs are defined (%d)" % motifs.size())
	var picked := {}
	for k in 200:
		var mk := int(WorldGenerator.hash3(k, 5, 0, w.world_seed + CaveCamps.SALT) * maxf(1.0, motifs.size()))
		picked[str((motifs[mk % motifs.size()] as Dictionary)["id"])] = true
	t.check(picked.size() == motifs.size(), "every cave painting motif can be selected (%d of %d)" % [picked.size(), motifs.size()])
	var all_ok := true
	var bad: Array = []
	for m in motifs:
		var mid := str(m["id"])
		var cm := Carvings.motif(mid)
		var decal := Carvings.decal_path({"motif": mid, "style": "cave"})
		var sketch := Carvings.sketch_path(mid)
		var page := str(m.get("page", ""))
		if cm.is_empty() or not ResourceLoader.exists(decal) or not ResourceLoader.exists(sketch) or not GuideBook.exists(page) or not Paint.cave_mark(mid):
			all_ok = false
			bad.append(mid)
	t.check(all_ok, "every cave painting motif has decal, sketch, guide page, and paint mark %s" % [bad])
