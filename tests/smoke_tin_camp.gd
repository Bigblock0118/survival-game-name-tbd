extends RefCounted
## Smoke checks for the old tinners' camp on a granite moor (Block, 2026-12-28;
## TinCamps), its washing trough (TinTroughs) and the elder who tells where the
## moor is (TinWord). A found step; run from smoke_test.gd with `t` = the smoke
## test. The camp itself is checked by `in_world` on the moor world
## tests/smoke_moor.gd makes, so that world is made once.


static func run(t) -> void:
	print("-- The old tin camp: its trough and the elder's word")
	_trough(t)
	_word(t)


## The trough from choked to working, in the test world.
static func _trough(t) -> void:
	var a: GameAuthority = t.authority
	var was: Vector3 = a.players[1]["pos"]
	t._clear_inv()
	var at := was + Vector3(1.0, 0.0, 0.0)
	var e0 := TinTroughs.make({"pos": at, "dir": Vector2(0.6, 0.8), "bed": Vector2i(floori(at.x), floori(at.z)), "bed_y": at.y - 0.8})
	var id := a.entities.add(e0, true)
	var e := a.entities.get_entity(id)
	var c := TinTroughs.cfg()
	var said: Array[String] = []
	var hear := func(_pid: int, text: String) -> void: said.append(text)
	a.feedback.connect(hear)
	t.check(is_equal_approx(float(e["legs"]), 0.8) and not TinTroughs.mended(e), "the trough is found choked and broken, on posts down to the bed")
	t.check(bytes_to_var(var_to_bytes(e)) == e, "the trough is saved as it is")
	# Nothing goes in while it is choked, and planks only once it is clear.
	a.give(1, "plank", 6)
	a.give(1, "gravel", 3)
	t._select("plank")
	var target := {"kind": "entity", "id": id, "point": at}
	t.check(not bool(a.request_place(1, "", target).get("ok", true)) and a.count_item(1, "plank") == 6, "planks don't go in under the gravel")
	var silt := int(e["silt"])
	var gravel := a.count_item(1, "gravel")
	for i in silt:
		t.check(str(a.request_interact(1, target).get("action", "")) == "clear_trough", "E digs load %d out" % (i + 1))
	t.check(int(e["silt"]) == 0 and a.count_item(1, "gravel") == gravel + silt, "each load of gravel dug out is one gravel")
	t.check(a.count_item(1, "tin_sand") == int(c["silt_tin"]), "black tin sand lay under it")
	t.check(not bool(a.request_interact(1, target).get("ok", true)) and a.count_item(1, "tin_sand") == int(c["silt_tin"]), "a clear trough with gaps gives nothing more")
	t._select("gravel")
	t.check(not bool(a.request_place(1, "", target).get("ok", true)) and a.count_item(1, "gravel") == gravel + silt, "gravel doesn't go in while boards are missing")
	t._select("plank")
	var gaps := int(e["gaps"])
	for i in gaps:
		a.request_place(1, "", target)
	t.check(TinTroughs.mended(e) and a.count_item(1, "plank") == 6 - gaps, "%d planks mend it" % gaps)
	t.check(Journal.has(a, 1, TinCamps.MENDED), "mending it is noted in the journal")
	a.request_place(1, "", target)
	t.check(a.count_item(1, "plank") == 6 - gaps, "a sound trough takes no more planks")
	# It washes as the sluice does, with its own numbers.
	t._select("gravel")
	var before := a.count_item(1, "gravel")
	a.request_place(1, "", target)
	t.check(Sluices.waiting(e) == 1 and a.count_item(1, "gravel") == before - 1, "gravel goes in to wash")
	t.check(int(c["max_loads"]) > int(Sluices.cfg()["max_loads"]) and float(c["loads_per_hour"]) > float(Sluices.cfg()["loads_per_hour"]),
		"it holds more and washes faster than a plank sluice")
	e["loads"] = 0
	e["ore_loads"] = 6
	TinTroughs.step(a, id, e, 10.0)
	t.check(Sluices.waiting(e) == 0 and int(e["grains"]) >= 6, "it washes a heap of crushed ore in its time (%d grains)" % int(e["grains"]))
	e["tin"] = 3
	var sand := a.count_item(1, "tin_sand")
	t.check(str(a.request_interact(1, target).get("action", "")) == "take_catch" and a.count_item(1, "tin_sand") == sand + 3 and not e.has("tin"), "E takes the catch")
	t.check(not bool(a.request_interact(1, target).get("ok", true)) and not a.entities.get_entity(id).is_empty(), "an empty trough stays where it stands")
	t.check(TinTroughs.aabb_of(e).size.x > TinTroughs.LENGTH * 0.55 and TinTroughs.aabb_of(e).has_point(at + Vector3(0, 0.1, 0)), "its box covers its length")
	a.feedback.disconnect(hear)
	var bare := false
	for s in said:
		bare = bare or s.contains("%")
	t.check(not said.is_empty() and not bare, "every line it says is whole")
	a.entities.remove(id)
	t._clear_inv()
	a.players[1]["journal"] = (a.players[1].get("journal", []) as Array).filter(func(en: Dictionary) -> bool: return not str(en["k"]).begins_with("tin_camp"))


## An elder tells a liked caster of copper, once.
static func _word(t) -> void:
	var a: GameAuthority = t.authority
	var p: Dictionary = a.players[1]
	var kept: Array = (p.get("journal", []) as Array).duplicate(true)
	p["journal"] = []
	var rec := {"sid": "x", "name": "Asha's band", "goodwill": {"1": 20.0}}
	var elder := {"type": Settlements.TYPE, "name": "Asha", "role": "elder", "pos": Vector3(100.0, 64.0, 100.0)}
	t.check(not TinWord.hear(a, 1, elder, rec) and not TinWord.told(a, 1), "no word of tin before a first casting")
	Journal.note(a, 1, "casting")
	var hunter := elder.duplicate()
	hunter["role"] = "hunter"
	t.check(not TinWord.hear(a, 1, hunter, rec), "only the elder knows")
	rec["goodwill"] = {"1": 0.0}
	t.check(not TinWord.hear(a, 1, elder, rec) and not TinWord.told(a, 1), "a stranger is not told")
	rec["goodwill"] = {"1": 20.0}
	t.check(TinWord.hear(a, 1, elder, rec) and TinWord.told(a, 1), "a friend who casts copper is told where the tin is")
	t.check(not TinWord.hear(a, 1, elder, rec), "it is told once")
	var line := Journal.line((p["journal"] as Array)[-1])
	var at := Geology.nearest_dome(a.world.world_seed, Vector2(100.0, 100.0))
	var way := TinWord.compass(at - Vector2(100.0, 100.0))
	t.check(line.contains("Asha's band") and line.contains("to the %s," % way) and line.contains("walk") and not line.contains("%") and not line.contains("|"),
		"the journal keeps it: %s" % line)
	t.check(TinWord.compass(Vector2(1, 0)) == "east" and TinWord.compass(Vector2(0, 1)) == "south" and TinWord.compass(Vector2(-1, -1)) == "north-west", "the compass words are the right way round")
	t.check((Settlements.cfg("band").get("roles", []) as Array).has("elder"), "bands have an elder")
	p["journal"] = kept


## The camp on the moor world of tests/smoke_moor.gd: `r` the dome's region.
static func in_world(t, w: VoxelWorld, r: Vector2i, made: Array) -> void:
	var mine: Array = []
	for s in TinCamps.sites_of(w):
		var p: Vector3 = s["pos"]
		if Vector2i(floori(p.x / WorldGenerator.REGION), floori(p.z / WorldGenerator.REGION)) == r:
			mine.append(s)
	t.check(mine.size() == 1, "one old tin camp stands on the moor (%d)" % mine.size())
	t.check(TinCamps.find_begin(w.gen, Vector2i.ZERO).is_empty(), "the first map has none to look for")
	if mine.size() != 1:
		return
	var s: Dictionary = mine[0]
	var g: Vector3 = s["pos"]
	# Looking a little at a time (as while playing) finds the same place.
	var st := TinCamps.find_begin(w.gen, r)
	var trees: Array = made.filter(func(e: Dictionary) -> bool: return str(e["type"]) == "tree")
	var frames := 1
	while not TinCamps.find_some(w.gen, st, trees, 0.5) and frames < 20000:
		frames += 1
	t.check(frames > 1 and (st["best"] as Dictionary)["pos"] == g, "the search spread over %d frames finds the same place" % frames)
	w.prefill(w.columns_near(g, 24.0))
	var y0: int = s["y0"]
	var fwd: Vector3i = s["fwd"]
	var foot := BlockRegistry.id(str(TinCamps.cfg()["footing"]))
	var walls := 0
	var turf := 0
	var level := true
	for v in range(-3, 3):
		for u in range(-3, 4):
			var q := TinCamps._at(floori(g.x), floori(g.z), fwd, u, v)
			var edge := absi(u) == 3 or v == -3 or v == 2
			if edge and not (u == 0 and v == 2):
				walls += 1 if w.get_block(q.x, y0, q.y) == foot else 0
				turf += 1 if w.get_block(q.x, y0 + 1, q.y) != VoxelDefs.AIR else 0
			elif w.get_block(q.x, y0 - 1, q.y) == VoxelDefs.AIR or w.is_half_block(q.x, y0 - 1, q.y) or w.get_block(q.x, y0 + 1, q.y) != VoxelDefs.AIR:
				level = false
	t.check(walls == 21, "the hut's stone footing stands all round but for its door (%d)" % walls)
	t.check(turf >= 8 and turf < 21, "some of the turf over it has slumped away (%d of 21 left)" % turf)
	t.check(level, "its floor is level and open to the sky")
	var bed: Vector3i = s["bed"]
	t.check(w.get_block(bed.x, bed.y, bed.z) != VoxelDefs.AIR, "the old bed lies inside")
	var dug := 0
	for pair in s["blocks"]:
		var b: Vector3i = pair[0]
		dug += 1 if w.ground_block(b.x, b.y, b.z) == BlockRegistry.id("gravel") or w.ground_block(b.x, b.y - 1, b.z) == BlockRegistry.id("gravel") else 0
	t.check(dug >= 9, "the diggings show bare gravel (%d)" % dug)
	# The trough stands in running water that carries tin, its floor under it.
	var tr: Dictionary = s["trough"]
	var tb: Vector2i = tr["bed"]
	var flow := WaterPower.sample(w, tb.x, tb.y)
	t.check(str(flow["kind"]) == "running" and float(s["tin"]) >= float(TinCamps.cfg()["min_tin"]), "the trough stands in running water with tin in its bed (%.2f)" % float(s["tin"]))
	t.check((tr["pos"] as Vector3).y > float(tr["bed_y"]) and (tr["pos"] as Vector3).y < float(int(flow["surface_y"]) + 1), "its floor lies under the water, over the bed")
	var near := {}
	var inside := 0
	for e in made:
		var p: Vector3 = e["pos"]
		if Vector2(p.x - g.x, p.z - g.z).length() > 24.0:
			continue
		near[str(e.get("item", e["type"]))] = true
		if str(e["type"]) == "plant" and absf(p.x - g.x) < 2.0 and absf(p.z - g.z) < 2.0:
			inside += 1
	t.check(near.has(TinTroughs.TYPE) and near.has("fire") and near.has("pole") and near.has("tin_sand") and near.has("antler_pick"), "the trough, a cold hearth and the tinners' leavings lie there (%s)" % str(near.keys()))
	t.check(inside == 0, "no heather grows through its floor")
	_finding(t, w, s)


static func _finding(t, w: VoxelWorld, s: Dictionary) -> void:
	var a := GameAuthority.new()
	var em := EntityManager.new()
	var clock := GameClock.new()
	a.setup(w, em, clock)
	a.add_player(1, (s["pos"] as Vector3) + Vector3(60.0, 0.0, 0.0))
	TinCamps.step(a, 1)
	t.check(not Journal.has(a, 1, TinCamps.FOUND), "the camp isn't noted from far off")
	a.players[1]["pos"] = (s["pos"] as Vector3) + Vector3(4.0, 0.0, 0.0)
	TinCamps.step(a, 1)
	TinCamps.step(a, 1)
	var n := 0
	for en in Journal.entries(a, 1):
		if str(en["k"]) == TinCamps.FOUND:
			n += 1
			t.check(Journal.line(en).contains("day 1") and not Journal.line(en).begins_with("tin_camp"), "the journal reads it as words")
	t.check(n == 1, "walking up to the camp notes it once")
	a.free()
	em.free()
	clock.free()
