extends RefCounted
## Smoke checks for the edge runner mill (automation step 3, slice 4; Block,
## questions 100807, 101910 and 101911, and 2026-12-28 "Crushed bark steeps
## faster"; docs/design/edge-runner.md): the recipe and items; an edge runner
## set down at the end of a walked treadwheel's shaft; oak bark crushed, and the
## crushed bark steeping a jar of tan liquor in a quarter of the time; oil seeds
## pressed into its catch pot, running on into a jar at its spout, stopping
## while the pot is full and scooped out with a pot; clay waiting for grog, then
## mixed with it into fireclay at the hand recipe's measure; a chute's grog
## going into its own side; not taken up while oil is in its pot; and its drawn
## parts. smoke_build_machines puts it up piece by piece with the other
## machines. Found by itself.


static func run(t) -> void:
	print("-- Edge runner: bark, oil seeds and fireclay (Block, 2026-12-28)")
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	_data(t)
	var site: Vector3i = t._find_flat_site(660, 380)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the edge runner")
	if site != Vector3i(-1, -1, -1):
		_works(t, a, site)
	_views(t)
	t._clear_inv()
	t._stand(saved_pos)


static func _data(t) -> void:
	var r := GameData.recipe("edge_runner")
	t.check(str(r.get("output", "")) == "edge_runner" and str(r.get("kind", "")) == "steps" and Crafting.stages(r).size() == 5,
		"the edge runner is put up in five steps")
	t.check(BuildParts.craft("edge_runner").get("site", {}).get("as", {}).get("kind", "") == EdgeRunners.KIND, "it is put up piece by piece where it will stand")
	t.check(Machines.ITEMS.get("edge_runner", "") == EdgeRunners.KIND, "the edge runner is a machine")
	t.check(float(Machines.cfg(EdgeRunners.KIND)["max_w"]) <= float(DriveTrain.cfg()["tiers"]["wood"]["watts"]),
		"its greatest draw fits a wooden run")
	var bark := EdgeRunners.entry("oak_bark")
	t.check(str(bark.get("item", "")) == "crushed_bark" and int(bark["takes"]) == 1 and int(bark["count"]) == 1, "it crushes one oak bark into one crushed bark")
	var clay := EdgeRunners.entry("clay")
	var hand := GameData.recipe("fireclay")
	t.check(str(clay.get("item", "")) == "fireclay" and int(clay["takes"]) == 2 and int(clay["grog"]) == 1 and int(clay["count"]) == int(hand["count"]),
		"it mixes 2 clay with 1 grog into fireclay, as the hand recipe does")
	var seed := EdgeRunners.entry("flax_seed")
	var si: Dictionary = GameData.item("flax_seed")["strains_into"]
	t.check(str(seed.get("oil", "")) == str(si["liquid"]) and str(seed.get("item", "")) == str(si["pulp"])
		and absf(float(seed["l"]) - JuicePress.litres_of("flax_seed") * float(Machines.cfg(EdgeRunners.KIND)["oil_share"])) < 0.00001,
		"it presses flax seed into more linseed oil than the screw press, leaving the cake")
	t.check(EdgeRunners.accepts("grog") and not EdgeRunners.accepts("einkorn_grain") and not EdgeRunners.accepts("clay_pot"),
		"it takes grog in its other side, and nothing it can't work")
	t.check(GameData.item("crushed_bark").get("weight", 9.0) <= GameData.item("oak_bark").get("weight", 0.0),
		"crushed bark weighs no more than the bark it came from")
	t.check(SoakingJars.is_bark("crushed_bark") and SoakingJars.is_bark("oak_bark"), "a soaking jar takes crushed bark as well as whole")


## Turns the walked treadwheel and steps the edge runner until it has nothing it
## can do, at most `most` steps.
static func _run(a: GameAuthority, wid: int, we: Dictionary, rid: int, re: Dictionary, most: int) -> int:
	var n := 0
	while n < most and not Machines.batch(re).is_empty():
		Treadwheels.step(a, wid, we, a.clock.hours)
		Machines.step(a, rid, re, 0.02)
		n += 1
	Machines.step(a, rid, re, 0.02)   # and pour on what it pressed last
	return n


static func _made(e: Dictionary, item: String) -> int:
	var n := 0
	for d in e.get("done", []):
		if str(d["item"]) == item:
			n += int(d["count"])
	return n


static func _take_all(t, a: GameAuthority, rid: int, e: Dictionary) -> void:
	t._clear_inv()
	while not (e["done"] as Array).is_empty():
		if not bool(a.request_interact(1, {"kind": "entity", "id": rid}).get("ok", false)):
			break
	t._clear_inv()


static func _works(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var y := site.y
	var made := []
	t._stand(Vector3(site.x + 3.5, y + 1, site.z + 1.5))
	a.give(1, "treadwheel", 1)
	a.give(1, "line_shaft", 1)
	a.give(1, "edge_runner", 1)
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
	t._select("edge_runner")
	var g := a.request_place(1, "", t._top_target(Vector3i(site.x + 3, y, site.z)))
	t.check(bool(g.get("ok", false)), "an edge runner is set down at the end of the shaft (%s)" % g.get("reason", ""))
	if not bool(g.get("ok", false)):
		_clear(a, made)
		return
	var rid := int(g["id"])
	made.append(rid)
	var re := a.entities.get_entity(rid)
	t.check(EdgeRunners.is_runner(re), "it stands as an edge runner")
	var net := DriveTrain.net_for(a, rid)
	t.check(not net.is_empty() and (net["consumers"] as Array).has(rid) and net["sources"] == [wid], "it is on the treadwheel's drive")
	var we := a.entities.get_entity(wid)
	we["walker"] = 1
	a.players[1]["tread"] = wid
	var target := {"kind": "entity", "id": rid}
	# Oak bark: crushed, and the crushed bark steeps a jar fast.
	a.give(1, "oak_bark", 10)
	t._select("oak_bark")
	var r := a.request_place(1, t._addr_of("oak_bark"), target)
	t.check(bool(r.get("ok", false)) and Machines.loaded(re) == 10, "oak bark goes onto its bed (%s)" % r.get("reason", ""))
	t.check(EdgeRunners.look(re) == "bark", "the bed is drawn with bark on it")
	var steps := _run(a, wid, we, rid, re, 400)
	t.check(Machines.loaded(re) == 0 and _made(re, "crushed_bark") == 10, "the walked wheel turns the stone and it crushes all the bark (%d steps)" % steps)
	_take_all(t, a, rid, re)
	var jar := _jar(a, Vector3(site.x + 0.5, y + 1, site.z + 3.5), 40.0)
	var jv := a.entities.get_entity(jar)
	a.give(1, "crushed_bark", 10)
	t._select("crushed_bark")
	t._stand(Vector3(site.x + 1.5, y + 1, site.z + 3.5))
	r = a.request_place(1, t._addr_of("crushed_bark"), {"kind": "entity", "id": jar})
	var c := SoakingJars.cfg()
	t.check(r.get("action", "") == "make_tan_liquor" and SoakingJars.holds_liquor(jv) and not SoakingJars.steeped(jv), "crushed bark stirred into a jar of water starts tan liquor (%s)" % r.get("reason", ""))
	var left := float(c["steep_h"]) - float(jv["stack"].get(SoakingJars.KEY_STEEP, 0.0))
	t.check(absf(left - float(c["steep_h"]) * float(c["crushed_share"])) < 0.001, "it is ready in a quarter of whole bark's time (%.1f h of %.1f h)" % [left, float(c["steep_h"])])
	a.entities.remove(jar)
	t._stand(Vector3(site.x + 3.5, y + 1, site.z + 1.5))
	# Oil seeds: the oil runs into its catch pot, then on into a jar at its spout.
	t._clear_inv()
	var en := EdgeRunners.entry("flax_seed")
	var per := int(en["takes"]) * (int(Machines.cfg(EdgeRunners.KIND)["hopper"]) / int(en["takes"]))
	for i in 8:   # a hopperful at a time until the pot is full
		t._clear_inv()
		a.give(1, "flax_seed", per - Machines.loaded(re))
		t._select("flax_seed")
		r = a.request_place(1, t._addr_of("flax_seed"), target)
		if i == 0:
			t.check(bool(r.get("ok", false)), "flax seed goes onto its bed (%s)" % r.get("reason", ""))
		steps = _run(a, wid, we, rid, re, 2000)
		if Machines.loaded(re) >= int(en["takes"]):
			break
	var pot: Dictionary = re.get("pan", {})
	t.check(Liquids.kind(pot) == str(en["oil"]) and Liquids.amount(pot) <= EdgeRunners.pan_l() + 0.0001 and Liquids.amount(pot) > EdgeRunners.pan_l() - float(en["l"]) - 0.0001,
		"pressed oil fills its catch pot (%s)" % Units.volume(Liquids.amount(pot)))
	t.check(Machines.loaded(re) > 0 and Machines.batch(re).is_empty(), "with its catch pot full it stops pressing, seed still waiting")
	t.check(EdgeRunners.look(re) == "seed+oil", "the bed shows seed and the pot shows oil")
	t.check(Array(Machines.describe(re)).any(func(l: String) -> bool: return l.contains("catch pot is full")), "the target box says the catch pot is full")
	var held_back := {}
	for i in 8:   # the seed cake, then the seed still waiting, then the machine itself
		t._clear_inv()
		held_back = a.request_interact(1, target)
		if not bool(held_back.get("ok", false)):
			break
	t.check(not a.entities.get_entity(rid).is_empty() and Machines.loaded(re) == 0 and str(held_back.get("reason", "")).contains("catch pot"),
		"it isn't taken up while oil stands in its catch pot (%s)" % held_back.get("reason", ""))
	t._clear_inv()
	# Scoop it with a clay pot.
	a.give_stack(1, Quality.make_stack("clay_pot"))
	t._select("clay_pot")
	var before := Liquids.amount(re["pan"])
	r = a.request_place(1, t._addr_of("clay_pot"), target)
	var held = Inventory.held(a.inventory(1))
	t.check(str(r.get("action", "")) == "draw_edge_runner" and held != null and Liquids.kind(held) == str(en["oil"]) and absf(Liquids.amount(held) - before) < 0.0001,
		"a clay pot scoops the oil out of the catch pot (%s)" % r.get("reason", ""))
	t._clear_inv()
	# A pot that already holds some of the oil tops up from the catch pot
	# instead of greasing the machine with it.
	a.give(1, "flax_seed", int(en["takes"]) * 2)
	t._select("flax_seed")
	a.request_place(1, t._addr_of("flax_seed"), target)
	_run(a, wid, we, rid, re, 400)
	t._clear_inv()
	var part := Quality.make_stack("clay_pot")
	part["water_l"] = 0.5
	part["liquid"] = str(en["oil"])
	a.give_stack(1, part)
	t._select("clay_pot")
	var in_pot := Liquids.amount(re["pan"])
	t.check(EdgeRunners.scoops(re, Inventory.held(a.inventory(1))) and in_pot > 0.0, "a pot already holding linseed oil would scoop the catch pot")
	r = a.request_place(1, t._addr_of("clay_pot"), target)
	held = Inventory.held(a.inventory(1))
	t.check(str(r.get("action", "")) == "draw_edge_runner" and absf(Liquids.amount(held) - 0.5 - in_pot) < 0.0001 and float(re.get("greased_until", -1.0)) < 0.0,
		"it tops up with the catch pot's oil instead of greasing the machine (%s)" % r.get("action", r.get("reason", "")))
	_take_all(t, a, rid, re)
	# More seed, a jar at the spout: the oil runs on into it.
	var d := EdgeRunners.spout_dir(re)
	var rp: Vector3 = re["pos"]
	var sj := _jar(a, Vector3(floorf(rp.x) + d.x + 0.5, rp.y, floorf(rp.z) + d.y + 0.5) - Vector3(0.8, 0.0, 0.0), 0.0)
	t.check(EdgeRunners.vessel_at_spout(a, re).get("id", -1) == sj, "a jar set down in front of its spout is found")
	t._clear_inv()
	a.give(1, "flax_seed", int(en["takes"]) * 2)
	t._select("flax_seed")
	a.request_place(1, t._addr_of("flax_seed"), target)
	steps = _run(a, wid, we, rid, re, 2000)
	var sv := a.entities.get_entity(sj)
	t.check(Machines.loaded(re) == 0 and Liquids.kind(sv["stack"]) == str(en["oil"]) and absf(Liquids.amount(sv["stack"]) - float(en["l"]) * 2.0) < 0.0001,
		"with a jar at the spout it presses on, the oil running into the jar (%s)" % Units.volume(Liquids.amount(sv["stack"])))
	t.check(Liquids.amount(re.get("pan", {})) <= 0.0001, "its catch pot runs dry into the jar")
	a.entities.remove(sj)
	_take_all(t, a, rid, re)
	# Clay waits for grog, then mixes into fireclay.
	a.give(1, "clay", 4)
	t._select("clay")
	r = a.request_place(1, t._addr_of("clay"), target)
	t.check(bool(r.get("ok", false)) and Machines.loaded(re) == 4, "clay goes onto its bed (%s)" % r.get("reason", ""))
	t.check(Machines.batch(re).is_empty() and DriveTrain.demand(re) == [0.0, 0.0], "without grog the clay waits and asks nothing of the drive")
	t.check(Array(Machines.describe(re)).any(func(l: String) -> bool: return l.contains("waiting for grog")), "the target box says it waits for grog")
	t._clear_inv()
	a.give(1, "grog", 1)
	t._select("grog")
	r = a.request_place(1, t._addr_of("grog"), target)
	t.check(str(r.get("action", "")) == "fill_grog" and EdgeRunners.grog_count(re) == 1 and Machines.loaded(re) == 4, "grog goes into its own side, beside the clay (%s)" % r.get("reason", ""))
	# A chute's grog goes into that side too.
	var piece := Quality.make_stack("grog", 1)
	t.check(Chutes.room_for(a, re, piece) == EdgeRunners.grog_room(re), "a chute sees room in its grog side")
	Chutes.put_into(a, rid, re, piece)
	t.check(EdgeRunners.grog_count(re) == 2 and Machines.loaded(re) == 4, "a chute's grog goes into its grog side, not onto the clay")
	steps = _run(a, wid, we, rid, re, 2000)
	t.check(Machines.loaded(re) == 0 and EdgeRunners.grog_count(re) == 0 and _made(re, "fireclay") == 4, "it kneads 4 clay with 2 grog into 4 fireclay (%d steps)" % steps)
	_take_all(t, a, rid, re)
	a.players[1].erase("tread")
	we.erase("walker")
	r = a.request_interact(1, target)
	t.check(bool(r.get("ok", false)) and a.count_item(1, "edge_runner") == 1, "once empty, E takes the edge runner back up (%s)" % r.get("reason", ""))
	t._clear_inv()
	_clear(a, made)


static func _jar(a: GameAuthority, at: Vector3, litres: float) -> int:
	var st := Quality.make_stack("soaking_jar")
	if litres > 0.0:
		st["water_l"] = litres
	return a.entities.add({"type": "vessel", "pos": at + Vector3(0.8, 0.0, 0.0), "stack": st, "heat": 0.0, "boil_h": 0.0, "food": [], "stones": []}, true)


static func _clear(a: GameAuthority, ids: Array) -> void:
	for id in ids:
		if int(id) >= 0 and not a.entities.get_entity(int(id)).is_empty():
			a.entities.remove(int(id))


static func _views(t) -> void:
	DriveViews.prewarm()
	for key in ["edge.frame", "edge.arm", "edge.shaft", "edge.oil", "edge.load.bark", "edge.load.seed", "edge.load.clay"]:
		var mm := DriveViews.part_mesh(key)
		t.check(mm != null and mm.get_surface_count() == 1, "the edge runner part %s is one voxel mesh" % key)
	var dv := DriveViews.new()
	var e := {"id": 9401, "type": "machine", "kind": "edge_runner", "pos": Vector3(0, 10, 0), "yaw": 0.0, "axis": "x", "w": 120.0,
		"load": Quality.make_stack("flax_seed", 6), "done": [], "stack": Quality.make_stack("edge_runner"), "pan": {"item": "edge_runner", "water_l": 0.5, "liquid": "linseed_oil"}}
	var root := Node3D.new()
	dv.build(e, root)
	t.check(root.find_child("edge_arm", true, false) != null and root.find_child("edge_shaft", true, false) != null, "it is drawn with its arm and shaft turning parts")
	t.check(root.find_child("edge_load_seed", true, false) != null and root.find_child("edge_oil", true, false) != null, "seed on the bed and oil in the pot are drawn")
	t.check(dv.update(e), "it needs no redraw while nothing changes")
	e["pan"] = {"item": "edge_runner"}
	t.check(not dv.update(e), "it is drawn again once the pot is scooped out")
	root.free()
