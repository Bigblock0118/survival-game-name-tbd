extends RefCounted
## Smoke checks for the lathes (automation slice 5; Block, questions 100807,
## 101906 and 101912, and the card of 2026-12-30 "Build it as planned";
## docs/design/lathes.md): the turned recipes against the hand ones; a pole
## lathe set down, a billet laid between its centres offered only turned
## crafts, turned with a copper chisel into a bowl, its treadle counted down
## each stroke, and not taken up while work is on it; a powered lathe on a
## walked treadwheel's shaft, its pattern peg set by a bowl, standing without
## a chisel, turning billets into bowls from its rack, its chisel worn and the
## lathe stopped once it is blunt, the extra a drive shaft takes in its own
## slot from a chute; and both drawn. smoke_build_machines puts both up piece
## by piece with the other machines. Found by itself.


static func run(t) -> void:
	print("-- Lathes: the pole lathe and the powered lathe (Block, 2026-12-30)")
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	_data(t)
	var site: Vector3i = t._find_flat_site(700, 420)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the lathes")
	if site != Vector3i(-1, -1, -1):
		_pole(t, a, site)
	var site2: Vector3i = t._find_flat_site(660, 380)
	t.check(site2 != Vector3i(-1, -1, -1), "found a flat site for the powered lathe")
	if site2 != Vector3i(-1, -1, -1):
		_powered(t, a, site2)
	_views(t)
	t._clear_inv()
	t._stand(saved_pos)


static func _hits(rid: String) -> int:
	var n := 0
	for sg: Dictionary in Crafting.stages(GameData.recipe(rid)):
		n += int(sg.get("hits", 1))
	return n


static func _data(t) -> void:
	var pairs := {"turned_bowl": "wooden_bowl", "turned_haft": "haft", "turned_mallet": "wooden_mallet", "turned_spindle": "drop_spindle",
		"turned_line_shaft": "line_shaft", "turned_upright_shaft": "upright_shaft", "turned_belt_pulley": "belt_pulley"}
	var lathe_n := 0
	var hand_n := 0
	for rid: String in pairs:
		var r := GameData.recipe(rid)
		var hand := GameData.recipe(str(pairs[rid]))
		t.check(str(r.get("output", "")) == str(hand.get("output", "")) and str(r["input"]) == str(hand["input"]) and int(r.get("count", 1)) == int(hand.get("count", 1)),
			"%s makes what %s makes, from the same stock" % [rid, pairs[rid]])
		var surf: Dictionary = r.get("surfaces", {})
		t.check(surf.has(PoleLathes.SURFACE) and surf.has(Lathes.SURFACE) and surf.size() == 2, "%s is made only on a lathe" % rid)
		t.check(float(surf[PoleLathes.SURFACE]) <= 1.1 and float(surf[PoleLathes.SURFACE]) > float(hand["surfaces"].values().max()) - 0.0001,
			"%s comes out a little better on the pole lathe, inside the process limit" % rid)
		if Crafting.is_steps(hand) and _hits(str(pairs[rid])) > 0:   # a carved outline by hand has no strokes to count
			t.check(_hits(rid) < _hits(str(pairs[rid])), "%s takes fewer strokes than by hand (%d against %d)" % [rid, _hits(rid), _hits(str(pairs[rid]))])
			lathe_n += _hits(rid)
			hand_n += _hits(str(pairs[rid]))
		t.check(HandMoves.applies({"recipe": rid, "type": "workpiece"}) or not HandMoves.craft(rid).is_empty(), "%s is worked mark by mark" % rid)
	t.check(hand_n > 0 and lathe_n <= ceili(hand_n * 0.65), "together they take about 60%% of the strokes by hand (%d against %d)" % [lathe_n, hand_n])
	for rid in Lathes.turns():
		t.check(pairs.has(rid), "the powered lathe turns %s, a turned recipe" % rid)
		t.check(Lathes.pattern_for(str(GameData.recipe(rid)["output"])) == rid, "a %s on its pattern peg sets it to %s" % [GameData.recipe(rid)["output"], rid])
	t.check(BuildParts.craft("pole_lathe").get("site", {}).get("as", {}).get("type", "") == PoleLathes.TYPE, "the pole lathe is put up piece by piece where it will stand")
	t.check(BuildParts.craft("power_lathe").get("site", {}).get("as", {}).get("kind", "") == Lathes.KIND, "the powered lathe is put up piece by piece where it will stand")
	t.check(Machines.ITEMS.get("power_lathe", "") == Lathes.KIND, "the powered lathe is a machine")
	t.check(float(Machines.cfg(Lathes.KIND)["max_w"]) <= float(DriveTrain.cfg()["tiers"]["wood"]["watts"]), "its greatest draw fits a wooden run")
	var cc := Quality.make_stack("copper_chisel")
	var bronze := Quality.make_stack("copper_chisel", 1, [{"material": "bronze"}])
	t.check(Lathes.is_chisel(cc) and Lathes.is_chisel(bronze) and not Lathes.is_chisel(Quality.make_stack("incisor_chisel")),
		"a copper or bronze chisel fits its slide rest, a beaver incisor doesn't")


static func _pole(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var y := site.y
	t._stand(Vector3(site.x + 0.5, y + 1, site.z + 2.5))
	a.give(1, "pole_lathe", 1)
	t._select("pole_lathe")
	var g := a.request_place(1, t._addr_of("pole_lathe"), t._top_target(Vector3i(site.x, y, site.z)))
	t.check(bool(g.get("ok", false)), "a pole lathe is set down (%s)" % g.get("reason", ""))
	if not bool(g.get("ok", false)):
		return
	var lid := int(g["id"])
	var le := a.entities.get_entity(lid)
	t.check(PoleLathes.is_lathe(le) and absf(PoleLathes.axis(le).z) < 0.01, "it stands across the way the player looks, its front to them")
	var target := {"kind": "entity", "id": lid}
	a.give(1, "pebble", 1)
	t._select("pebble")
	var r := a.request_place(1, t._addr_of("pebble"), target)
	t.check(not bool(r.get("ok", false)), "a pebble isn't laid on the lathe")
	t._clear_inv()
	a.give(1, "billet", 1)
	t._select("billet")
	r = a.request_place(1, t._addr_of("billet"), target)
	t.check(bool(r.get("ok", false)) and str(r.get("action", "")) == "workpiece", "a billet is laid between its centres (%s)" % r.get("reason", ""))
	var wp := PoleLathes.work_on(a, lid)
	t.check(not wp.is_empty() and str(wp["surface"]) == PoleLathes.SURFACE and int(wp.get("lathe", -1)) == lid, "the billet lies on the lathe as work")
	if wp.is_empty():
		a.entities.remove(lid)
		return
	var wid := int(wp["id"])
	t.check(is_equal_approx(HandMoveModels.turn_of(wp), float(le["yaw"])), "it is drawn along the lathe's axis")
	var ok_rows := CraftInWorld.rows(wp).filter(func(x: Dictionary) -> bool: return bool(x["ok"]) and str(x["id"]) != CraftInWorld.TAKE)
	var ids := ok_rows.map(func(x: Dictionary) -> String: return str(x["id"]))
	t.check(ids.size() >= 2 and ids.all(func(x: String) -> bool: return x.begins_with("turned_")), "only turned crafts can be chosen on it (%s)" % ", ".join(ids))
	r = a.request_place(1, "", target)
	t.check(not bool(r.get("ok", false)), "a second piece isn't laid on it while the first is there")
	r = a.request_craft_choose(1, wid, "turned_bowl")
	t.check(bool(r.get("ok", false)), "the turned bowl is chosen (%s)" % r.get("reason", ""))
	var lines: Array = Crafting.mod_lines(a.entities.get_entity(wid), "copper_chisel", 50.0)
	t.check(lines.any(func(l: Array) -> bool: return str(l[0]).contains("pole lathe") and is_equal_approx(float(l[1]), 1.08)), "the quality preview names the pole lathe's ×1.08")
	r = a.request_take_up(1, target)
	t.check(not bool(r.get("ok", false)), "the lathe isn't picked up while work lies on it")
	var before := int(le.get("strokes", 0))
	t._clear_inv()
	r = t._work_with(wid, {"carve": "copper_chisel", "": "copper_chisel"})
	t.check(bool(r.get("completed", false)), "the bowl is turned with a copper chisel (%s)" % r.get("reason", ""))
	t.check(int(le.get("strokes", 0)) - before >= 2, "each stroke works the lathe's treadle (%d strokes)" % (int(le.get("strokes", 0)) - before))
	t.check(a.count_item(1, "wooden_bowl") == 1, "the turned bowl is a wooden bowl")
	t.check(PoleLathes.work_on(a, lid).is_empty(), "the lathe is bare again")
	t._clear_inv()
	r = a.request_interact(1, target)
	t.check(bool(r.get("ok", false)) and str(r.get("action", "")) == "inspect", "E on a bare lathe says what it is for")
	r = a.request_take_up(1, target)
	t.check(bool(r.get("ok", false)) and a.count_item(1, "pole_lathe") == 1, "hold E takes the bare lathe up whole (%s)" % r.get("reason", ""))
	t._clear_inv()


## Turns the walked treadwheel and steps the lathe until it has nothing it can do.
static func _run(a: GameAuthority, wid: int, we: Dictionary, lid: int, le: Dictionary, most: int) -> int:
	var n := 0
	while n < most and not Machines.batch(le).is_empty():
		Treadwheels.step(a, wid, we, a.clock.hours)
		Machines.step(a, lid, le, 0.02)
		n += 1
	return n


static func _made(e: Dictionary, item: String) -> int:
	var n := 0
	for d in e.get("done", []):
		if str(d["item"]) == item:
			n += int(d["count"])
	return n


static func _powered(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var y := site.y
	var made := []
	t._stand(Vector3(site.x + 3.5, y + 1, site.z + 1.5))
	a.give(1, "treadwheel", 1)
	a.give(1, "line_shaft", 1)
	a.give(1, "power_lathe", 1)
	t._select("treadwheel")
	var w := a.request_place(1, "", t._top_target(Vector3i(site.x + 1, y, site.z)))
	t.check(bool(w.get("ok", false)), "a treadwheel stands beside the site (%s)" % w.get("reason", ""))
	if not bool(w.get("ok", false)):
		return
	var wid := int(w["id"])
	made.append(wid)
	t._select("line_shaft")
	var s := a.request_place(1, "", t._top_target(Vector3i(site.x + 2, y, site.z)))
	made.append(int(s.get("id", -1)))
	t._select("power_lathe")
	var g := a.request_place(1, "", t._top_target(Vector3i(site.x + 3, y, site.z)))
	t.check(bool(g.get("ok", false)), "a powered lathe is set down at the end of the shaft (%s)" % g.get("reason", ""))
	if not bool(g.get("ok", false)):
		_clear(a, made)
		return
	var lid := int(g["id"])
	made.append(lid)
	var le := a.entities.get_entity(lid)
	t.check(Lathes.is_lathe(le), "it stands as a powered lathe")
	var net := DriveTrain.net_for(a, lid)
	t.check(not net.is_empty() and (net["consumers"] as Array).has(lid) and net["sources"] == [wid], "it is on the treadwheel's drive")
	var we := a.entities.get_entity(wid)
	we["walker"] = 1
	a.players[1]["tread"] = wid
	var target := {"kind": "entity", "id": lid}
	# Without a pattern it takes no blanks.
	a.give(1, "billet", 4)
	t._select("billet")
	var r := a.request_place(1, t._addr_of("billet"), target)
	t.check(not bool(r.get("ok", false)) and Machines.loaded(le) == 0, "with its pattern peg empty it takes no billets")
	# A bowl on the pattern peg.
	t._clear_inv()
	a.give(1, "wooden_bowl", 1)
	t._select("wooden_bowl")
	r = a.request_place(1, t._addr_of("wooden_bowl"), target)
	t.check(str(r.get("action", "")) == "set_pattern" and Lathes.pattern(le) == "turned_bowl", "a wooden bowl on its pattern peg sets it to turn bowls (%s)" % r.get("reason", ""))
	t.check(a.count_item(1, "wooden_bowl") == 1, "the bowl stays with the player: the peg only shows what to make")
	t._clear_inv()
	a.give(1, "billet", 4)
	t._select("billet")
	r = a.request_place(1, t._addr_of("billet"), target)
	t.check(bool(r.get("ok", false)) and Machines.loaded(le) == 4, "billets go into its rack (%s)" % r.get("reason", ""))
	t.check(Machines.batch(le).is_empty() and DriveTrain.demand(le) == [0.0, 0.0], "without a chisel it stands and asks nothing of the drive")
	t.check(Array(Machines.describe(le)).any(func(l: String) -> bool: return l.contains("no chisel")), "the target box says it has no chisel")
	t._clear_inv()
	t._hold("copper_chisel")
	var chisel_st: Dictionary = a.inventory(1)["hotbar"][0]
	var chisel_q := float(chisel_st["q"])
	r = a.request_place(1, "hotbar:0", target)
	t.check(str(r.get("action", "")) == "fill_machine" and not Lathes.chisel(le).is_empty(), "a copper chisel is clamped in its slide rest (%s)" % r.get("reason", ""))
	var full := float(Lathes.chisel(le)["dur"])
	var steps := _run(a, wid, we, lid, le, 4000)
	t.check(Machines.loaded(le) == 0 and _made(le, "wooden_bowl") == 4, "it turns the four billets into four bowls by itself (%d steps)" % steps)
	var bowl: Dictionary = (le["done"] as Array)[0] if not (le["done"] as Array).is_empty() else {}
	t.check(not bowl.is_empty() and float(bowl.get("q", 0.0)) <= chisel_q + 20.0 + 0.001, "the bowls are held under the chisel's quality (%.1f)" % float(bowl.get("q", 0.0)))
	var worn := full - float(Lathes.chisel(le)["dur"])
	t.check(absf(worn - floorf(Lathes.wear_for("turned_bowl") * 4.0 + 0.0001)) <= 1.0, "each bowl wears the chisel (%.1f taken)" % worn)
	# A blunt chisel stops it, and says why.
	Lathes.chisel(le)["dur"] = 1
	a.give(1, "billet", 2)
	t._select("billet")
	a.request_place(1, t._addr_of("billet"), target)
	t.check(Machines.batch(le).is_empty() and Array(Machines.describe(le)).any(func(l: String) -> bool: return l.contains("blunt")), "a blunt chisel stops it and the target box says so")
	# E takes the made bowls, then the billets, then the chisel back.
	t._clear_inv()
	_empty_out(a, target, le)
	t.check(a.count_item(1, "wooden_bowl") == 4 and a.count_item(1, "billet") == 2 and a.count_item(1, "copper_chisel") == 1 and Lathes.chisel(le).is_empty(),
		"E takes out the bowls, the billets and the chisel")
	# A drive shaft's stakes go into its own slot, from a chute too.
	t._clear_inv()
	a.give(1, "line_shaft", 1)
	t._select("line_shaft")
	r = a.request_place(1, t._addr_of("line_shaft"), target)
	t.check(Lathes.pattern(le) == "turned_line_shaft", "a drive shaft on the peg sets it to turn drive shafts (%s)" % r.get("reason", ""))
	var stakes := Quality.make_stack("stake", 4)
	t.check(Chutes.room_for(a, le, stakes) == int(Machines.cfg(Lathes.KIND)["extra_slot"]), "a chute sees room for stakes in its own slot")
	Chutes.put_into(a, lid, le, stakes)
	t.check(int(Lathes.extra(le).get("count", 0)) == 4 and Machines.loaded(le) == 0, "a chute's stakes go into its extra slot, not the rack")
	t.check(Chutes.room_for(a, le, Quality.make_stack("billet", 1)) == 0, "a chute's billets aren't taken while it turns drive shafts")
	var poles := Quality.make_stack("pole", 2)
	Chutes.put_into(a, lid, le, poles)
	t._clear_inv()
	t._hold("copper_chisel")
	a.request_place(1, "hotbar:0", target)
	steps = _run(a, wid, we, lid, le, 4000)
	t.check(_made(le, "line_shaft") == 2 and Lathes.extra(le).is_empty(), "it turns two poles into two drive shafts, two stakes each (%d steps)" % steps)
	t._clear_inv()
	_empty_out(a, target, le)
	a.players[1].erase("tread")
	we.erase("walker")
	t._clear_inv()
	r = a.request_interact(1, target)
	t.check(bool(r.get("ok", false)) and a.count_item(1, "power_lathe") == 1, "once empty, E takes the lathe back up (%s)" % r.get("reason", ""))
	t._clear_inv()
	_clear(a, made)


## E until the lathe holds nothing more (one more E would take it up).
static func _empty_out(a: GameAuthority, target: Dictionary, e: Dictionary) -> void:
	for _i in 12:
		var held := not (e["done"] as Array).is_empty()
		for k in ["mid", "load", "grog", "extra", "chisel"]:
			held = held or not (e.get(k, {}) as Dictionary).is_empty()
		if not held or not bool(a.request_interact(1, target).get("ok", false)):
			return


static func _clear(a: GameAuthority, ids: Array) -> void:
	for id in ids:
		if int(id) >= 0 and not a.entities.get_entity(int(id)).is_empty():
			a.entities.remove(int(id))


static func _views(t) -> void:
	DriveViews.prewarm()
	for key in ["plathe.frame", "plathe.pole", "plathe.treadle", "lathe.frame", "lathe.carriage", "lathe.shaft", "lathe.spindle", "lathe.work", "lathe.chisel", "lathe.blanks", "lathe.made"]:
		var mm := DriveViews.part_mesh(key)
		t.check(mm != null and mm.get_surface_count() == 1, "the lathe part %s is one voxel mesh" % key)
	var dv := DriveViews.new()
	var e := {"id": 9411, "type": "machine", "kind": Lathes.KIND, "pos": Vector3(0, 10, 0), "yaw": 0.0, "axis": "x", "w": 120.0, "pattern": "turned_bowl",
		"load": Quality.make_stack("billet", 3), "done": [], "stack": Quality.make_stack("power_lathe"), "chisel": Quality.make_stack("copper_chisel")}
	var root := Node3D.new()
	dv.build(e, root)
	t.check(root.find_child("lathe_spindle", true, false) != null and root.find_child("lathe_shaft", true, false) != null and root.find_child("lathe_work", true, false) != null,
		"the powered lathe is drawn with its shaft, spindle and work turning")
	t.check(root.find_child("lathe_chisel", true, false) != null and root.find_child("lathe_blanks", true, false) != null, "its chisel and the blanks in its rack are drawn")
	t.check(dv.update(e), "it needs no redraw while nothing changes")
	e["turned"] = 1
	t.check(dv.update(e), "a new piece needs no redraw: its blank rolls down")
	e["chisel"] = {}
	t.check(not dv.update(e), "it is drawn again once the chisel is taken out")
	root.free()
	var pv := PoleLatheViews.new()
	t.check(PoleLatheViews.pressed(0.0) == 0.0 and is_equal_approx(PoleLatheViews.pressed(PoleLatheViews.DOWN_S), 1.0) and PoleLatheViews.pressed(PoleLatheViews.DOWN_S + PoleLatheViews.BACK_S) < 0.0,
		"the treadle goes down, comes back up and stops")
	pv.clear()
