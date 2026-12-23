extends RefCounted
## Smoke checks for old work sites that teach a technique (decided by Block,
## question 2212; OldSites). Run from smoke_test.gd with `t` = the smoke test.
## The test world's first 1024 m holds at least one site of each kind.


static func run(t) -> void:
	print("-- old work sites: a mound, an adit, a heap and a kiln ring teach their steps")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var sites := OldSites.sites_of(w)
	var by_kind := {}
	for s in sites:
		if not by_kind.has(str(s["kind"])):
			by_kind[str(s["kind"])] = []
		(by_kind[str(s["kind"])] as Array).append(s)
	for kind in OldSites.KINDS:
		t.check(by_kind.has(kind), "the test world has an old %s site" % kind)
	# Far enough apart within a region (a region comes out the same whichever
	# regions were made before it, so only its own sites count).
	var near := false
	var reg := func(s: Dictionary) -> Vector2i:
		return Vector2i(floori((s["pos"] as Vector3).x / WorldGenerator.REGION), floori((s["pos"] as Vector3).z / WorldGenerator.REGION))
	for i in sites.size():
		for j in range(i + 1, sites.size()):
			if reg.call(sites[i]) == reg.call(sites[j]) and (sites[i]["pos"] as Vector3).distance_to(sites[j]["pos"]) < float(OldSites.cfg().get("spacing_m", 70.0)):
				near = true
	t.check(not near, "old work sites in a region keep their distance from each other")
	# What stands: every block of a site is laid, whichever kind it is.
	var laid := true
	var why := ""
	for s in sites:
		for pair in s["blocks"]:
			var b: Vector3i = pair[0]
			var cur := w.get_block(b.x, b.y, b.z)
			var want := VoxelDefs.AIR if str(pair[1]) == "air" else BlockRegistry.state_of(str(pair[1]))
			if cur != want:
				laid = false
				why = "%s at %s is %d, not %s" % [s["kind"], b, cur, pair[1]]
	t.check(laid, "each site's blocks are laid as generated (%s)" % why)
	# What lies about stands on open floor, not inside rock or in the air.
	var off := []
	var items_by_kind := {}
	for e in w.generated_entities:
		var p: Vector3 = e["pos"]
		for s in sites:
			if Vector2(p.x - (s["pos"] as Vector3).x, p.z - (s["pos"] as Vector3).z).length() > 6.5 or absf(p.y - (s["pos"] as Vector3).y) > 3.0:
				continue
			var kind := str(s["kind"])
			if not items_by_kind.has(kind):
				items_by_kind[kind] = {}
			(items_by_kind[kind] as Dictionary)[str(e["item"] if e["type"] == "item" else e["type"])] = e
			if str(e["type"]) != "item":
				continue
			var left := {}
			for d in OldSites.kind_cfg(kind).get("loot", []):
				left[str(d["item"])] = true
			if not left.has(str(e["item"])):
				continue   # the world's own scatter
			var b := Vector3i(floori(p.x), floori(p.y + 0.01), floori(p.z))
			# On the ground: open air, over a solid block or a half-height one.
			var half := w.is_half_block(b.x, b.y, b.z) and absf(p.y - (float(b.y) + 0.5)) < 0.02
			if not half and (w.get_block(b.x, b.y, b.z) != VoxelDefs.AIR or w.get_block(b.x, b.y - 1, b.z) == VoxelDefs.AIR):
				off.append("%s %s at %s" % [kind, e["item"], p])
	t.check(off.is_empty(), "what was left lies on open floor %s" % [off])
	# The charcoal mound: a ring of earth, charcoal and ash in it.
	var m: Array = by_kind.get("charcoal_mound", [])
	if not m.is_empty():
		var it: Dictionary = items_by_kind.get("charcoal_mound", {})
		t.check(it.has("charcoal") and it.has("wood_ash") and (m[0]["blocks"] as Array).size() >= 4,
			"a fallen-in charcoal mound: a ring of earth with charcoal and ash (%s)" % [it.keys()])
	# The adit: a tunnel two blocks high into rock, a worn-out antler pick inside.
	var ad: Array = by_kind.get("adit", [])
	for s in ad:
		var g: Vector3 = s["pos"]
		var f: Vector3i = s["fwd"]
		var gb := Vector3i(floori(g.x), int(s["y0"]), floori(g.z))
		var good := int(s["depth"]) >= 3 and w.get_block(gb.x, gb.y, gb.z) == VoxelDefs.AIR
		for k in range(1, int(s["depth"]) + 1):
			var c := gb + f * k
			good = good and w.get_block(c.x, c.y, c.z) == VoxelDefs.AIR and w.get_block(c.x, c.y + 1, c.z) == VoxelDefs.AIR \
				and w.get_block(c.x, c.y + 2, c.z) != VoxelDefs.AIR and w.get_block(c.x, c.y - 1, c.z) != VoxelDefs.AIR
		t.check(good, "the fire-set adit is a clear tunnel with a roof and a floor, %d deep" % int(s["depth"]))
	var pick_ok := false
	var pit_ok := false
	for e in w.generated_entities:
		for s in ad:
			var p: Vector3 = e["pos"]
			if p.distance_to(s["pos"]) > 8.0:
				continue
			if str(e["type"]) == "item" and str(e["item"]) == "antler_pick":
				var full := float(GameData.item("antler_pick")["durability"])
				pick_ok = pick_ok or float(e.get("dur", full)) < 0.2 * full
			if str(e["type"]) == "fire" and str(e["stage"]) == "out":
				pit_ok = true
	if not ad.is_empty():
		t.check(pick_ok, "a worn-out antler pick lies in the adit")
		t.check(pit_ok, "a cold fire lies at the adit's mouth")
	# The slag heap: dark rubble, a hearth, sherds.
	var sl: Array = by_kind.get("slag_heap", [])
	if not sl.is_empty():
		var it2: Dictionary = items_by_kind.get("slag_heap", {})
		t.check(it2.has("potsherd") and it2.has("fire") and (sl[0]["blocks"] as Array).size() >= 6,
			"a slag heap: dark rubble by an old hearth with potsherds (%s)" % [it2.keys()])
	# The kiln ring: a firebox of laid bricks on the pit, fallen bricks, sherds.
	var kr: Array = by_kind.get("kiln_ring", [])
	if not kr.is_empty():
		var it3: Dictionary = items_by_kind.get("kiln_ring", {})
		var pit: Dictionary = it3.get("fire", {})
		t.check(not pit.is_empty() and Kiln.built(pit) and Kiln.stage(pit) == 1 and not Kiln.walls_done(pit) and str(pit["stage"]) == "out",
			"a ruined kiln: the firebox walls stand on a cold pit")
		t.check(it3.has("fireclay_brick") and it3.has("potsherd"), "fallen bricks and broken pots lie round it (%s)" % [it3.keys()])
	# Walking up to a site writes it in the journal, with its guide page.
	var p1: Dictionary = a.players[1]
	var saved_j = p1.get("journal", null)
	var saved_pos: Vector3 = p1["pos"]
	p1["journal"] = []
	var msgs := []
	var cb := func(pid, text) -> void:
		if pid == 1:
			msgs.append(text)
	a.feedback.connect(cb)
	for kind in by_kind.keys():
		var s: Dictionary = by_kind[kind][0]
		p1["pos"] = s["pos"]
		Journal.step(a, 1)
		Journal.step(a, 1)   # once only
		t.check(Journal.has(a, 1, "old_site:" + kind), "walking up to an old %s notes it in the journal" % kind)
		var kc := OldSites.kind_cfg(kind)
		t.check(GuideBook.exists(str(kc["page"])) and Journal.line({"k": "old_site:" + kind, "h": 0.0}).contains(str(kc["note"]))
			and Journal.line({"k": "old_site:" + kind, "h": 0.0}).contains(str(kc["page"])), "its journal line names the work and links the guide page")
	t.check(msgs.size() == by_kind.size(), "each site says what was done there once (%d of %d)" % [msgs.size(), by_kind.size()])
	a.feedback.disconnect(cb)
	if saved_j == null:
		p1.erase("journal")
	else:
		p1["journal"] = saved_j
	p1["pos"] = saved_pos
