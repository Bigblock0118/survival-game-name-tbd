extends RefCounted
## Smoke checks for rock carvings and world clues (Block's progression aids
## 3 and 5, 2026-12-17; Carvings, WorldClues, PlaceClues). Run from
## smoke_test.gd with `t` = the smoke test.


static func run(t) -> void:
	print("-- progression aids: rock carvings and world clues")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var p: Dictionary = a.players[1]
	var saved_j = p.get("journal", null)
	var saved_pos: Vector3 = p["pos"]
	p["journal"] = []
	# --- carvings ---
	var sites := Carvings.sites_of(w)
	t.check(sites.size() >= 3, "world generation finds bare limestone faces for rock carvings (%d)" % sites.size())
	var ok_faces := true
	var motifs := {}
	for s in sites:
		motifs[str(s["motif"])] = true
		if not Carvings.intact(w, s) or not Carvings._open_front(w, s):
			ok_faces = false
		if not ResourceLoader.exists(Carvings.decal_path(s)):
			ok_faces = false
	t.check(ok_faces, "each carving sits on four limestone blocks with open air in front, and its drawing exists")
	t.check(motifs.size() >= 3, "the first region's outcrops show different drawings (%s)" % [motifs.keys()])
	var sketches := true
	for m in Carvings.motifs():
		if not ResourceLoader.exists(Carvings.sketch_path(str(m["id"]))) or not GuideBook.exists(str(m["page"])):
			sketches = false
	t.check(sketches, "every drawing has its guide sketch and a guide page it points to")
	# A carving with no other drawing (a cave camp's painting) or cave camp
	# near it, so the journal steps below copy only this one.
	var lone := -1
	for i in sites.size():
		var alone := true
		for j in sites.size():
			if j != i and Carvings.centre(sites[j]).distance_to(Carvings.centre(sites[i])) < 16.0:
				alone = false
		for cs in CaveCamps.sites_of(w):
			if (cs["pos"] as Vector3).distance_to(Carvings.centre(sites[i])) < 16.0:
				alone = false
		if alone:
			lone = i
			break
	if lone >= 0:
		var s: Dictionary = sites[lone]
		var tr := WorldClues.decal_transform(s)
		t.check(tr.basis.z.is_equal_approx(Vector3(s["dir"])) and tr.origin.distance_to(Carvings.centre(s)) < 0.05,
			"the drawing is laid on the rock face, facing out")
		# Walking up in front of it copies it into the journal, once.
		p["pos"] = Carvings.centre(s) + Vector3(s["dir"]) * 3.0 - Vector3(0, 1.0, 0)
		var msgs := []
		var cb := func(pid, text): if pid == 1: msgs.append(text)
		a.feedback.connect(cb)
		Journal.step(a, 1)
		Journal.step(a, 1)
		a.feedback.disconnect(cb)
		var key := "carving:" + str(s["motif"])
		t.check(Journal.has(a, 1, key) and msgs.size() == 1, "standing in front of a carving copies it into the journal, once (%d messages)" % msgs.size())
		var page := Journal.page_text(a, 1)
		t.check(page.contains(Carvings.sketch_path(str(s["motif"]))) and page.contains("url=" + str(Carvings.motif(str(s["motif"]))["page"])),
			"the journal shows the copied sketch and links the page it hints at")
		t.check(Journal.line(Journal.entries(a, 1)[0]).begins_with("Copied a rock drawing"), "the journal line names the drawing")
		p["journal"] = []
		p["pos"] = Carvings.centre(s) - Vector3(s["dir"]) * 3.0
		Journal.step(a, 1)
		t.check(not Journal.has(a, 1, key), "it can't be copied from behind the rock")
		# Digging one of its blocks away spoils it.
		var b: Vector3i = Carvings.blocks(s)[0]
		var was := w.get_block(b.x, b.y, b.z)
		var mod := w.chunk_at(Vector3i(b.x >> 4, b.y >> 4, b.z >> 4)).modified
		w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
		t.check(not Carvings.intact(w, s), "a carving whose rock is dug away is gone")
		w.set_block(b.x, b.y, b.z, was)
		w.chunk_at(Vector3i(b.x >> 4, b.y >> 4, b.z >> 4)).modified = mod
	p["pos"] = saved_pos
	# --- chert glints on wet gravel ---
	var wet := -1
	var dry := -1
	var spot_wet := Vector3.ZERO
	var spot_dry := Vector3.ZERO
	var sx := w.size_blocks.x
	for i in range(0, sx * w.size_blocks.z, 97):
		var x := i % sx
		var wd := w.wdist(x, i / sx)
		var z := i / sx
		var g := Vector3(x + 0.5, float(w.surface_block_y(x, z) + 1), z + 0.5)
		if wet < 0 and wd > 0.5 and wd <= 2.0:
			wet = i
			spot_wet = g
		elif dry < 0 and wd > 30.0:
			dry = i
			spot_dry = g
		if wet >= 0 and dry >= 0:
			break
	var id_wet := a.entities.add(WorldGenerator._item(Quality.make_stack("chert_nodule"), spot_wet), true)
	var id_dry := a.entities.add(WorldGenerator._item(Quality.make_stack("chert_nodule"), spot_dry), true)
	var near_wet := WorldClues.glint_spots(w, a.entities, spot_wet, 4.0, 3.0, 24)
	var near_dry := WorldClues.glint_spots(w, a.entities, spot_dry, 4.0, 3.0, 24)
	var has_wet := false
	for sp in near_wet:
		if int(sp[1]) == id_wet:
			has_wet = true
	var has_dry := false
	for sp in near_dry:
		if int(sp[1]) == id_dry:
			has_dry = true
	t.check(has_wet and not has_dry, "chert glints by the water, not far from it")
	var lo := 1.0
	var hi := 0.0
	for k in 800:   # 4 s in 5 ms steps: past the longest period, fine enough for the short peak
		var v := WorldClues.twinkle(k * 0.005, id_wet)
		lo = minf(lo, v)
		hi = maxf(hi, v)
	t.check(lo == 0.0 and hi > 0.8, "a glint twinkles rather than shining steadily")
	a.entities.remove(id_wet)
	a.entities.remove(id_dry)
	# --- stump and log marks ---
	t.check(WorldClues.stump_marks({"radius": 0.3, "height": 0.4}) == null, "a stump with no felling record has no marks")
	var sm := WorldClues.stump_marks({"radius": 0.3, "height": 0.4, "fall": Vector3(1, 0, 0), "cut": "clean"})
	var um := WorldClues.stump_marks({"radius": 0.3, "height": 0.4, "fall": Vector3(1, 0, 0), "cut": "uncontrolled"})
	t.check(sm != null and um != null and sm.surface_get_array_len(0) > um.surface_get_array_len(0),
		"a notched stump shows its notch and back cut; one felled without a notch only its torn hinge")
	var lm := WorldClues.log_marks({"id": 5, "radius": 0.25, "length": 6.0, "condition": "seasoned"})
	t.check(lm != null and lm.surface_get_array_len(0) == 24, "a felled log shows split lines across both ends")
	# Felling records how the stump was cut.
	var fell_ok := true
	for e in a.entities.of_type("stump"):
		if e.has("fall") and not (e["fall"] is Vector3):
			fell_ok = false
	t.check(fell_ok, "stumps keep the direction they were felled in")
	# --- the place outline before you can afford a piece ---
	t._clear_inv()
	t.check(PlaceClues.pieces_for("withies").has("wattle_panel"), "willow rods go into a wattle panel")
	t.check(PlaceClues.pieces_for("wattle_panel").is_empty(), "a piece itself shows no outline (it is placed as it is)")
	var inv := a.inventory(1)
	Inventory.add(inv, Quality.make_stack("withies", 4))
	var pl := PlaceClues.plan(inv, "withies")
	var need := PlaceClues.needs(str(pl.get("rid", "wattle_panel")))
	t.check(not pl.is_empty() and int(pl["missing"].get("withies", 0)) == int(need["withies"]) - 4,
		"holding some willow rods, the outline shows the nearest piece and how many more it needs (%s)" % str(pl.get("text", "")))
	t.check(str(pl.get("text", "")).contains("Still to find"), "the outline says what is still missing")
	for k in need:
		Inventory.add(inv, Quality.make_stack(k, int(need[k])))
	t.check(PlaceClues.plan(inv, "withies").is_empty(), "with everything a piece takes carried there is no outline: make it")
	t._clear_inv()
	if saved_j == null:
		p.erase("journal")
	else:
		p["journal"] = saved_j
