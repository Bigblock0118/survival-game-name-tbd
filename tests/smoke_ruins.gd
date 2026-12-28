extends RefCounted
## Smoke checks for the Stone Age ruins beyond the first map (Block, question
## 95506 (a); Ruins): standing stones lined up with a solstice sunrise, a burial
## mound over a stone cist with grave goods, and a hut ring with a midden.
## A found step; run from smoke_test.gd with `t` = the smoke test. The test
## world is its first map only, which has none, so the ruins are made in a
## world of their own a region east of it.

const REGION := Vector2i(2, 0)


static func run(t) -> void:
	print("-- Stone Age ruins: standing stones, a burial mound and a hut ring")
	_sunrise(t)
	_rolls(t)
	t.check(Ruins.place_region(t.world.gen, Vector2i(0, 0), []).is_empty() and Ruins.sites_of(t.world).is_empty(),
		"the first map has no ruins")
	var sd: int = t.world.world_seed
	var at := Vector3(REGION.x * WorldGenerator.REGION + 256.0, 0.0, REGION.y * WorldGenerator.REGION + 256.0)
	var w := VoxelWorld.new()
	w.set_span(1, 1, 4, 2)
	w.generate(sd, true, [at])
	var gen := w.gen
	gen.build_region(REGION, true)
	var by_kind := {}
	var ents := {}
	var mine: Array = []
	for s in Ruins.sites_of(w):
		if Vector2i(floori((s["pos"] as Vector3).x / WorldGenerator.REGION), floori((s["pos"] as Vector3).z / WorldGenerator.REGION)) == REGION:
			mine.append(s)
	for kind in Ruins.KINDS:
		var e := Ruins.try_kind(gen, REGION, [], mine, kind)
		t.check(not mine.is_empty() and str(mine[-1]["kind"]) == kind, "a %s fits in region %s" % [kind, str(REGION)])
		if not mine.is_empty() and str(mine[-1]["kind"]) == kind:
			by_kind[kind] = mine[-1]
			ents[kind] = e
	var near := false
	for i in mine.size():
		for j in range(i + 1, mine.size()):
			if (mine[i]["pos"] as Vector3).distance_to(mine[j]["pos"]) < float(Ruins.cfg().get("spacing_m", 80.0)):
				near = true
	t.check(not near, "ruins in a region keep their distance from each other")
	# Every block laid as generated once its column fills.
	var why := ""
	for kind in by_kind:
		var s: Dictionary = by_kind[kind]
		w.prefill(w.columns_near(s["pos"], 16.0))
		for pair in s["blocks"]:
			var b: Vector3i = pair[0]
			if str(pair[1]) == "hollow":
				continue   # a post hole: checked in _hut
			var want := VoxelDefs.AIR if str(pair[1]) == "air" else BlockRegistry.state_of(str(pair[1]))
			if w.get_block(b.x, b.y, b.z) != want:
				why = "%s at %s is %d, not %s" % [kind, b, w.get_block(b.x, b.y, b.z), pair[1]]
	t.check(why == "", "each ruin's blocks are laid as generated (%s)" % why)
	if by_kind.has("standing_stones"):
		_stones(t, w, by_kind["standing_stones"])
	if by_kind.has("burial_mound"):
		_mound(t, w, by_kind["burial_mound"], ents["burial_mound"])
	if by_kind.has("hut_ring"):
		_hut(t, w, by_kind["hut_ring"], ents["hut_ring"])
	_finding(t, w, by_kind)
	w.free()


## The sunrise the stones point at is where the drawn sun rises.
static func _sunrise(t) -> void:
	var summer := Ruins.rise_dir(false)
	var winter := Ruins.rise_dir(true)
	t.check(summer.x > 0.3 and summer.y < -0.3, "the midsummer sun rises in the north-east (%s)" % str(summer))
	t.check(winter.x > 0.3 and winter.y > 0.3, "the midwinter sun rises in the south-east (%s)" % str(winter))
	t.check(absf(summer.x - winter.x) < 0.001 and absf(summer.y + winter.y) < 0.001, "midsummer and midwinter rise as far either side of east")
	var lat := float(SkyLight.cfg()["sun"]["latitude_deg"])
	var best := INF
	var at := Vector2.ZERO
	for i in 2000:
		var ha := -PI + PI * float(i) / 2000.0
		var d := SkyLight.body_dir(ha, Ruins.SOLSTICE_DECL, lat)
		if absf(d.y) < best:
			best = absf(d.y)
			at = Vector2(d.x, d.z).normalized()
	t.check(rad_to_deg(at.angle_to(summer)) < 1.0, "the line matches the sky's own midsummer sunrise (%.2f degrees off)" % rad_to_deg(absf(at.angle_to(summer))))
	# Read from the stones, the morning sun tells the season.
	var morning := 7.0
	t.check(SkyReading.line(SkyLight.sun_dir(morning, Ruins.SOLSTICE_DECL), morning, 0.0, 0.0, 0.0, Ruins.SOLSTICE_DECL, true).contains("midsummer"),
		"once the stones are read, the morning sun at midsummer says so")
	t.check(SkyReading.line(SkyLight.sun_dir(9.0, 0.0), 9.0, 0.0, 0.0, 0.0, 0.0, true).contains("due east"),
		"at the equinox it says the sun rose due east")
	t.check(SkyReading.line(SkyLight.sun_dir(11.0, -Ruins.SOLSTICE_DECL), 11.0, 0.0, 0.0, 0.0, -Ruins.SOLSTICE_DECL, true).contains("midwinter"),
		"at midwinter it says so")
	t.check(SkyReading.line(SkyLight.sun_dir(morning, Ruins.SOLSTICE_DECL), morning, 0.0, 0.0, 0.0, Ruins.SOLSTICE_DECL, false).contains("climbs out of the east"),
		"before the stones are read, the morning sun says only east")


## Each kind rolls rarely, and never in the first map.
static func _rolls(t) -> void:
	var sd: int = t.world.world_seed
	for ki in Ruins.KINDS.size():
		var n := 0
		var tot := 0
		for rz in range(-30, 30):
			for rx in range(-30, 30):
				tot += 1
				if WorldGenerator.hash3(rx, rz, 70 + ki, sd + Ruins.SALT) < float(Ruins.kind_cfg(Ruins.KINDS[ki]).get("chance", 0.0)):
					n += 1
		var share := float(n) / float(tot)
		t.check(share > 0.03 and share < 0.15, "%s rolls in about one region in ten to twenty (%.3f)" % [Ruins.KINDS[ki], share])


static func _stones(t, w: VoxelWorld, s: Dictionary) -> void:
	var stones: Array = s["stones"]
	t.check(stones.size() >= (4 if str(s["form"]) == "row" else 8), "the standing stones stand (%d, a %s)" % [stones.size(), s["form"]])
	var g: Vector3 = s["pos"]
	var tip: Vector2i = stones[-1]
	var want := Ruins.rise_dir(bool(s["winter"]))
	var v := Vector2(tip.x + 0.5 - g.x, tip.y + 0.5 - g.z)
	t.check(rad_to_deg(absf(v.normalized().angle_to(want))) < 10.0,
		"the marking stone lies along the %s sunrise from the middle (%.1f degrees off)" % ["midwinter" if bool(s["winter"]) else "midsummer", rad_to_deg(absf(v.normalized().angle_to(want)))])
	var tall := 0
	for c: Vector2i in stones:
		var y0 := w.surface_block_y(c.x, c.y)
		if w.get_block(c.x, y0, c.y) != VoxelDefs.AIR and w.get_block(c.x, y0 - 1, c.y) == w.get_block(c.x, y0, c.y):
			tall += 1
	t.check(tall == stones.size(), "every stone stands at least two blocks high (%d of %d)" % [tall, stones.size()])
	t.check(not Ruins.stones_at(w, Vector3i(tip.x, w.surface_block_y(tip.x, tip.y), tip.y)).is_empty(), "a stone's block is known as part of the stones")
	t.check(Ruins.stones_thought(s) != "", "the stones have a thought to read")


static func _mound(t, w: VoxelWorld, s: Dictionary, ents: Array) -> void:
	var a: Vector3i = s["cist"]
	var b: Vector3i = s["cist2"]
	var slab := BlockRegistry.state_of(str(Ruins.kind_cfg("burial_mound").get("cist_rock", "sandstone")))
	t.check(w.get_block(a.x, a.y, a.z) == VoxelDefs.AIR and w.get_block(b.x, b.y, b.z) == VoxelDefs.AIR, "the cist is a hollow under the mound")
	t.check(w.get_block(a.x, a.y + 1, a.z) == slab and w.get_block(b.x, b.y + 1, b.z) == slab, "a capstone covers the cist")
	t.check(w.get_block(a.x, a.y - 1, a.z) != VoxelDefs.AIR and not w.is_half_block(a.x, a.y - 1, a.z), "the cist has a whole floor")
	var shut := true
	for c: Vector3i in [a, b]:
		for d in Ruins.DIRS:
			var q := c + d
			if q != a and q != b and w.get_block(q.x, q.y, q.z) == VoxelDefs.AIR:
				shut = false
	t.check(shut, "the cist is walled in: it is found by digging")
	var top := w.surface_block_y(a.x, a.z)
	t.check(top >= a.y + 2, "the mound rises over the cist (%d above it)" % (top - a.y))
	var goods := {}
	var off := 0
	for e in ents:
		goods[str(e["item"])] = true
		var p: Vector3 = e["pos"]
		var cell := Vector3i(floori(p.x), floori(p.y + 0.01), floori(p.z))
		if cell != a and cell != b:
			off += 1
	t.check(goods.has("bone") and goods.has("chert_flake") and off == 0, "grave goods lie in the cist (%s, %d outside)" % [str(goods.keys()), off])


static func _hut(t, w: VoxelWorld, s: Dictionary, ents: Array) -> void:
	var fire := 0
	var midden := {}
	for e in ents:
		if str(e["type"]) == "fire":
			fire += 1
		else:
			midden[str(e["item"])] = true
	t.check(fire == 1, "a hut ring has a cold hearth")
	var want: Array = (Ruins.kind_cfg("hut_ring").get("midden", {}) as Dictionary).get(str(s["midden"]), [])
	t.check(not want.is_empty() and midden.has(str(want[0]["item"])), "its midden holds what a %s midden does (%s)" % [s["midden"], str(midden.keys())])
	var wall := 0
	var door := Ruins.rise_dir(true)
	var in_door := 0
	var g: Vector3 = s["pos"]
	var holes := 0
	var sunk := 0
	var inside := true
	for pair in s["blocks"]:
		var b: Vector3i = pair[0]
		var d := Vector2(b.x + 0.5 - g.x, b.z + 0.5 - g.z)
		if str(pair[1]) == "hollow":
			holes += 1
			inside = inside and d.length() < float((Ruins.kind_cfg("hut_ring")["ring_m"] as Array)[0])
			if w.is_half_block(b.x, b.y, b.z) or (w.get_block(b.x, b.y, b.z) == VoxelDefs.AIR and w.get_block(b.x, b.y - 1, b.z) != VoxelDefs.AIR):
				sunk += 1
			continue
		wall += 1
		if d.normalized().dot(door) > 0.95:
			in_door += 1
	t.check(wall >= 10 and in_door == 0, "the wall footing rings the hearth with its door to the south-east (%d stones, %d in the door)" % [wall, in_door])
	t.check(holes >= 6 and inside, "a ring of post holes lies inside the wall (%d)" % holes)
	t.check(sunk >= holes - 1, "each post hole is a half-block hollow in the ground (%d of %d)" % [sunk, holes])


## Walking up notes each kind once, reaching into the cist notes the goods,
## I on a stone reads the line, and the journal shows them.
static func _finding(t, w: VoxelWorld, by_kind: Dictionary) -> void:
	var a := GameAuthority.new()
	var em := EntityManager.new()
	var clock := GameClock.new()
	a.setup(w, em, clock)
	a.add_player(1, Vector3.ZERO)
	var said: Array[String] = []
	a.feedback.connect(func(_pid: int, text: String) -> void: said.append(text))
	for kind in by_kind:
		var s: Dictionary = by_kind[kind]
		a.players[1]["pos"] = (s["pos"] as Vector3) + Vector3(3.0, 0.0, 0.0)
		Ruins.step(a, 1)
		t.check(Journal.has(a, 1, "ruin:" + kind), "walking up to the %s notes it in the journal" % kind)
	var n := said.size()
	Ruins.step(a, 1)
	t.check(said.size() == n, "a ruin is noted once")
	if by_kind.has("burial_mound"):
		var s: Dictionary = by_kind["burial_mound"]
		t.check(not Journal.has(a, 1, "ruin:grave_goods"), "walking by the mound is not opening it")
		var c: Vector3i = s["cist"]
		a.players[1]["pos"] = Vector3(c.x + 0.5, float(c.y), c.z + 0.5)
		Ruins.step(a, 1)
		t.check(Journal.has(a, 1, "ruin:grave_goods"), "reaching the cist notes the grave goods")
	if by_kind.has("standing_stones"):
		var s: Dictionary = by_kind["standing_stones"]
		var tip: Vector2i = (s["stones"] as Array)[-1]
		var b := Vector3i(tip.x, w.surface_block_y(tip.x, tip.y), tip.y)
		a.players[1]["pos"] = Vector3(tip.x + 30.5, (s["pos"] as Vector3).y, tip.y + 0.5)
		t.check(not bool(a.request_study_ruin(1, b).get("ok", false)), "the stones can't be read from far off")
		a.players[1]["pos"] = Vector3(tip.x + 2.5, (s["pos"] as Vector3).y, tip.y + 0.5)
		t.check(not Ruins.reads_sunrise(a, 1), "the sunrise is not read before the stones")
		var r := a.request_study_ruin(1, b)
		t.check(bool(r.get("ok", false)) and str(r.get("text", "")) != "" and Ruins.reads_sunrise(a, 1), "I on a standing stone reads its line to the sunrise")
		t.check(not bool(a.request_study_ruin(1, b + Vector3i(0, 9, 0)).get("ok", false)), "the air above a stone is not a stone")
		var target := {"kind": "voxel", "micro": Vector3i(b.x * 2, b.y * 2 + 1, b.z * 2)}
		t.check(not Ruins.stones_of_target(w, target).is_empty(), "the crosshair on a stone finds the stones")
	for en in Journal.entries(a, 1):
		if str(en["k"]).begins_with("ruin:"):
			t.check(Journal.line(en).contains("day 1") and not Journal.line(en).begins_with("ruin"), "the journal reads %s as words" % en["k"])
	t.check(ReplicaAuthority.FORWARDED.has("request_study_ruin"), "a joined player can read the stones too")
	a.free()
	em.free()
	clock.free()
