extends RefCounted
## Smoke checks for mechanical power (DriveTrain, Machines, DriveViews; asked
## for by Block, 2026-12-21, questions 1520-1523): the recipes, laying a run
## of shafts from a mill round a gear box to a machine, the network and its
## friction, sharing the power between the millstones and the machines,
## a rope belt between two pulleys, taking pieces back, the machines' work,
## and the drawn parts. Own file so parallel branches don't collide in
## smoke_test.gd; sets up what it needs, so it passes alone
## (`--only=smoke_power`).


static func run(t, site: Vector3i) -> void:
	print("-- mechanical power: shafts, gears, belts and machines")
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	_numbers(t)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for a drive")
	if site != Vector3i(-1, -1, -1):
		var ids := _drive(t, a, site)
		if not ids.is_empty():
			_sharing(t, a, ids)
			_machines(t, a, ids)
			_belt(t, a, site, ids)
			_take_back(t, a, ids)
		_rope_walk(t, a, site)
		_thresher(t, a, site)
		_saw(t, a, site)
		_bellows(t, a, site)
		_trip_hammer(t, a, site)
		_clutch(t, a, site)
	_views(t)
	t._clear_inv()
	t._stand(saved_pos)


static func _numbers(t) -> void:
	for rid in ["line_shaft", "gear_box", "belt_pulley", "drive_clutch", "stamp_mill", "saw_mill", "mill_bellows", "trip_hammer", "threshing_drum", "rope_walk_jack", "copper_shaft", "copper_gear_box", "copper_clutch", "copper_belt_pulley"]:
		var r := GameData.recipe(rid)
		t.check(not r.is_empty() and str(r["output"]) == rid, "%s has a recipe" % rid)
		if r.is_empty():
			continue
		var first: Dictionary = Crafting.stages(r)[0]
		if rid.begins_with("copper_"):
			t.check(Crafting.stages(r).any(func(sg: Dictionary) -> bool: return (sg.get("uses", {}) as Dictionary).has("copper_cake")), "%s is cast from copper ingots" % rid)
		elif DriveTrain.is_drive_item(rid):
			# Block, question 1524: wooden shafts and gears now, with stone tools.
			t.check(Crafting.tool_ok(first, "hafted_stone_adze"), "%s: hewn with a stone adze" % rid)
		else:
			# Like the mills (Block, question 1470), the machines are hewn with copper.
			t.check(Crafting.tool_ok(first, "copper_adze") and not Crafting.tool_ok(first, "hafted_stone_adze"),
				"%s: its first step needs a copper edge" % rid)
	t.check(DriveTrain.is_drive_item("line_shaft") and DriveTrain.is_drive_item("gear_box") and DriveTrain.is_drive_item("belt_pulley")
		and DriveTrain.is_drive_item("drive_clutch") and not DriveTrain.is_drive_item("stamp_mill"), "shafts, gear boxes, pulleys and clutches are drive pieces")
	t.check(Machines.is_machine_item("stamp_mill") and Machines.is_machine_item("threshing_drum") and Machines.is_machine_item("rope_walk_jack")
		and Machines.is_machine_item("saw_mill") and Machines.is_machine_item("mill_bellows") and Machines.is_machine_item("trip_hammer"), "the stamp mill, threshing drum, rope-making frame, saw mill, bellows and trip hammer are machines")
	# Block, question 1733 (b): metal shafts and gears sooner, in cast copper.
	var cs := {"type": DriveTrain.TYPE, "kind": DriveTrain.kind_of_item("copper_shaft"), "stack": Quality.make_stack("copper_shaft")}
	var cg := {"type": DriveTrain.TYPE, "kind": DriveTrain.kind_of_item("copper_gear_box"), "stack": Quality.make_stack("copper_gear_box")}
	var ws := {"type": DriveTrain.TYPE, "kind": "shaft", "stack": Quality.make_stack("line_shaft")}
	t.check(DriveTrain.is_drive_item("copper_shaft") and DriveTrain.is_drive_item("copper_gear_box") and str(cs["kind"]) == "shaft" and str(cg["kind"]) == "gear",
		"copper shafts and gear boxes are drive pieces")
	t.check(DriveTrain.carries_w(cs) >= 4.0 * DriveTrain.carries_w(ws) and DriveTrain.carries_w(cg) == DriveTrain.carries_w(cs),
		"cast copper shafts and gears carry far more than wooden ones (%.0f W against %.0f W)" % [DriveTrain.carries_w(cs), DriveTrain.carries_w(ws)])
	t.check(DriveViews._metal(cs) == ".copper" and DriveViews._metal(cg) == ".copper" and DriveViews._metal(ws) == "", "copper pieces draw their copper parts")
	# Block, question 1737 (d): copper clutches and pulleys too, so a whole run carries 15 kW.
	var cc := {"type": DriveTrain.TYPE, "kind": DriveTrain.kind_of_item("copper_clutch"), "stack": Quality.make_stack("copper_clutch")}
	var cp := {"type": DriveTrain.TYPE, "kind": DriveTrain.kind_of_item("copper_belt_pulley"), "stack": Quality.make_stack("copper_belt_pulley")}
	t.check(DriveTrain.is_drive_item("copper_clutch") and DriveTrain.is_drive_item("copper_belt_pulley") and str(cc["kind"]) == "clutch" and str(cp["kind"]) == "pulley"
		and DriveTrain.carries_w(cc) == DriveTrain.carries_w(cs) and DriveTrain.carries_w(cp) == DriveTrain.carries_w(cs), "copper clutches and pulleys carry as much as copper shafts")
	t.check(DriveViews._metal(cc) == ".copper" and DriveViews._metal(cp) == ".copper", "copper clutches and pulleys draw their copper parts")
	t.check(Machines.lays_at_once(4.0) == 1 and Machines.lays_at_once(12.0) == 3 and Machines.lays_at_once(13.9) == 3,
		"a rope walk lays one rope for every 4 m of walk")


## A mill at the site, three shafts east, a gear box, a shaft turning south,
## and a stamp mill at its end. Returns the ids by name, or {}.
static func _drive(t, a: GameAuthority, site: Vector3i) -> Dictionary:
	t._clear_inv()
	var y := site.y
	var mill := {"type": Mills.TYPE, "kind": "wind", "pos": Vector3(site.x + 0.5, y + 1, site.z + 0.5), "yaw": 0.0, "load": {}, "work": 0.0,
		"done": [], "w": 0.0, "w_h": -INF, "stack": Quality.make_stack(Mills.WIND_ITEM)}
	var mid := a.entities.add(mill)
	t._stand(Vector3(site.x + 2.5, y + 1, site.z + 2.5))
	a.give(1, "line_shaft", 4)
	a.give(1, "gear_box", 1)
	a.give(1, "stamp_mill", 1)
	var ids := {"mill": mid}
	t._select("line_shaft")
	for k in 3:
		var r := a.request_place(1, "", t._top_target(Vector3i(site.x + 1 + k, y, site.z)))
		t.check(bool(r.get("ok", false)) and bool(r.get("linked", false)), "shaft %d is laid and joined to the mill (%s)" % [k + 1, r.get("reason", "")])
		ids["s%d" % k] = int(r.get("id", -1))
	t.check(str(a.entities.get_entity(ids["s0"]).get("axis", "")) == "x", "a shaft laid beside a mill lies toward it")
	var again := a.request_place(1, "", t._top_target(Vector3i(site.x + 2, y, site.z)))
	t.check(not bool(again.get("ok", true)), "a second piece can't go where one is")
	t._select("gear_box")
	var g := a.request_place(1, "", t._top_target(Vector3i(site.x + 4, y, site.z)))
	t.check(bool(g.get("ok", false)) and bool(g.get("linked", false)), "a gear box joins the end of the run")
	ids["gear"] = int(g.get("id", -1))
	t._select("line_shaft")
	var s := a.request_place(1, "", t._top_target(Vector3i(site.x + 4, y, site.z + 1)))
	t.check(bool(s.get("ok", false)) and str(a.entities.get_entity(int(s.get("id", -1))).get("axis", "")) == "z",
		"a shaft off the gear box's side turns the corner")
	ids["s3"] = int(s.get("id", -1))
	t._select("stamp_mill")
	var m := a.request_place(1, "", t._top_target(Vector3i(site.x + 4, y, site.z + 2)))
	t.check(bool(m.get("ok", false)) and bool(m.get("linked", false)) and str(m.get("kind", "")) == "stamp_mill",
		"a stamp mill at the end of the shaft is in gear with the mill (%s)" % m.get("reason", ""))
	if not bool(m.get("ok", false)):
		return {}
	ids["machine"] = int(m["id"])
	var n := DriveTrain.nets(a.entities, a.drive_nets)
	var net := DriveTrain.net_for(a, ids["machine"])
	t.check(not net.is_empty() and net["sources"] == [mid] and (net["consumers"] as Array).has(ids["machine"]) and int(net["pieces"]) == 5,
		"the mill, five pieces and the stamp mill make one drive network")
	var c := DriveTrain.cfg()
	var expect := pow(1.0 - float(c["loss_shaft"]), 4) * (1.0 - float(c["loss_gear"]))
	t.check(absf(float(net["eta"][ids["machine"]]) - expect) < 1e-4, "four shafts and a gear box lose a little on the way (%.3f reaches it)" % float(net["eta"][ids["machine"]]))
	# The networks are worked out once and kept until something comes or goes.
	var t0 := Time.get_ticks_usec()
	for i in 100:
		DriveTrain.nets(a.entities, a.drive_nets)
	var cached_us := float(Time.get_ticks_usec() - t0) / 100.0
	var t1 := Time.get_ticks_usec()
	DriveTrain.nets(a.entities, {})
	var built_us := float(Time.get_ticks_usec() - t1)
	print("  power: networks built in %.0f us, cached look %.1f us" % [built_us, cached_us])
	t.check(cached_us < 20.0 and built_us < 5000.0, "finding a piece's network costs little (built %.0f us, kept %.1f us)" % [built_us, cached_us])
	t.check(n == a.drive_nets, "the host keeps its networks on the authority")
	t.check(is_equal_approx(float(net.get("cap_w", 0.0)), float(GameData.item("line_shaft")["carries_w"])) and DriveTrain.carries_w(a.entities.get_entity(ids["gear"])) <= float(DriveTrain.cfg()["metal_carries_w"]),
		"a network of wooden shafts carries no more than its weakest piece (question 1524)")
	return ids


## A grinding mill keeps all its power for its own stones (Block, question
## 1473); with an empty hopper it feeds the shafts.
static func _sharing(t, a: GameAuthority, ids: Dictionary) -> void:
	var mill := a.entities.get_entity(ids["mill"])
	var net := DriveTrain.net_for(a, ids["mill"])
	var sh := DriveTrain.shares(a.entities, net, 1000.0)
	t.check(sh.is_empty(), "with nothing to work, nothing takes power")
	mill["w"] = 500.0
	mill["w_h"] = a.clock.hours
	t.check(DriveTrain.feeds(a.entities, net, ids["mill"]) and is_equal_approx(DriveTrain.power_now(a.entities, net), 500.0),
		"a mill with an empty hopper sends its power down the shafts")
	mill["load"] = Quality.make_stack("einkorn_grain", 50)
	t.check(not DriveTrain.feeds(a.entities, net, ids["mill"]) and DriveTrain.power_now(a.entities, net) == 0.0,
		"a grinding mill keeps all its power for its stones: none goes down the shafts")
	mill["w"] = 200.0
	mill["w_h"] = a.clock.hours
	Mills.step(a, ids["mill"], mill, 0.1)
	var flour := 0
	for d in mill["done"]:
		flour += int(d["count"])
	t.check(flour == 30, "a mill joined to shafts still grinds as fast as before when no machine works (%d)" % flour)
	mill["load"] = {}
	mill["done"] = []


## Machines doing their work, as far as the items they work exist: a stamp
## mill crushes what the crushing stone does, a threshing drum gives clean
## grain, a rope walk lays rope.
static func _machines(t, a: GameAuthority, ids: Dictionary) -> void:
	var me := a.entities.get_entity(ids["machine"])
	var mill := a.entities.get_entity(ids["mill"])
	var crushable := ""
	for it in ["copper_ore", "bone", "granite_rubble"]:
		if Machines.accepts("stamp_mill", it):
			crushable = it
			break
	if crushable == "":
		print("  power: no item crushes yet (the crushing stone's items aren't merged): stamp mill work not checked")
		return
	t._clear_inv()
	var en := Machines.entry("stamp_mill", crushable)
	var takes := maxi(1, int(en.get("takes", 1)))
	a.give(1, crushable, takes * 4)
	t._select(crushable)
	var r := a.request_place(1, "", {"kind": "entity", "id": ids["machine"]})
	t.check(bool(r.get("ok", false)) and Machines.loaded(me) == takes * 4, "%s goes into the stamp mill" % crushable)
	var dm := DriveTrain.demand(me)
	t.check(float(dm[1]) == float(Machines.cfg("stamp_mill")["max_w"]), "a stamp mill with work asks for its max_w")
	# While the mill grinds, its stones take everything and the stamps stand
	# (Block, question 1473: a clutch is needed to send the power on).
	mill["load"] = Quality.make_stack("einkorn_grain", 50)
	mill["w"] = 800.0
	mill["w_h"] = a.clock.hours
	t.check(DriveTrain.energy_j(a, ids["machine"], 0.1) == 0.0, "while the mill grinds, no power reaches the stamps")
	mill["load"] = {}
	var net := DriveTrain.net_for(a, ids["machine"])
	var sh := DriveTrain.shares(a.entities, net, 1000.0)
	t.check(absf(float(sh.get(ids["machine"], 0.0)) - 800.0 * float(net["eta"][ids["machine"]])) < 0.5,
		"with the hopper empty the stamps take what they ask, less the shafts' friction")
	var weak := net.duplicate()
	weak["cap_w"] = 300.0
	sh = DriveTrain.shares(a.entities, weak, 1000.0)
	t.check(absf(float(sh.get(ids["machine"], 0.0)) - 300.0 * float(net["eta"][ids["machine"]])) < 0.5,
		"no more than the weakest piece carries goes through the shafts")
	sh = DriveTrain.shares(a.entities, net, 10.0)
	t.check(not sh.has(ids["machine"]), "too little power stalls the stamps")
	# 800 W at the mill for an hour crushes the lot.
	mill["w"] = 800.0
	mill["w_h"] = a.clock.hours
	var need := float(Machines.batch(me)["joules"]) * 4.0
	var got := DriveTrain.energy_j(a, ids["machine"], 0.1)
	t.check(got > 0.0, "power reaches the stamps through the shafts (%.0f kJ in six minutes)" % (got / 1000.0))
	for i in ceili(need / maxf(1.0, got)) + 2:   # in short steps: the tests' air is still, a catch-up would read no wind
		mill["w"] = 800.0
		mill["w_h"] = a.clock.hours
		Machines.step(a, ids["machine"], me, 0.1)
	var made := 0
	for d in me["done"]:
		if str(d["item"]) == str(en["item"]):
			made += int(d["count"])
	t.check(Machines.loaded(me) == 0 and made == int(en.get("count", 1)) * 4,
		"the stamps crush it all into %s (%d)" % [str(en["item"]), made])
	var lines := Machines.describe(me)
	t.check(lines[0] == "Stamp mill" and lines.size() >= 3, "the target box names the stamp mill and what it made")
	t._clear_inv()
	while not (me["done"] as Array).is_empty():
		var rr := a.request_interact(1, {"kind": "entity", "id": ids["machine"]})
		if not bool(rr.get("ok", false)):
			break
	t.check((me["done"] as Array).is_empty() and a.count_item(1, str(en["item"])) == made, "E takes what the stamps crushed")
	mill["w"] = 0.0


## A rope belt between two pulleys carries the power across a gap.
static func _belt(t, a: GameAuthority, site: Vector3i, ids: Dictionary) -> void:
	var y := site.y
	t._clear_inv()
	# Take the corner shaft up: the stamp mill drops out of the drive.
	var r := a.request_interact(1, {"kind": "entity", "id": ids["s3"]})
	t.check(str(r.get("action", "")) == "take_drive" and a.count_item(1, "line_shaft") == 1, "E takes a shaft back up")
	var net := DriveTrain.net_for(a, ids["machine"])
	t.check(net.is_empty() or (net["sources"] as Array).is_empty(), "with the shaft gone the stamp mill is out of the drive")
	a.give(1, "belt_pulley", 2)
	t._select("belt_pulley")
	var p1 := a.request_place(1, "", t._top_target(Vector3i(site.x + 5, y, site.z)))
	var p2 := a.request_place(1, "", t._top_target(Vector3i(site.x + 5, y, site.z + 2)))
	t.check(bool(p1.get("ok", false)) and bool(p2.get("ok", false)), "two pulleys are laid, one off the gear box, one beside the stamp mill")
	if not bool(p1.get("ok", false)) or not bool(p2.get("ok", false)):
		return
	var e1 := a.entities.get_entity(int(p1["id"]))
	var e2 := a.entities.get_entity(int(p2["id"]))
	t.check(str(e1.get("axis", "")) == "x" and str(e2.get("axis", "")) == "x", "both pulleys lie toward what they're joined to")
	var belt_item := "rope" if GameData.has_item("rope") and DriveTrain.is_belt_item("rope") else "cordage"
	a.give(1, belt_item, 4)
	t._select(belt_item)
	r = a.request_place(1, "", {"kind": "entity", "id": int(p1["id"])})
	t.check(str(r.get("action", "")) == "belt_start", "the rope's end is tied round the first pulley")
	r = a.request_place(1, "", {"kind": "entity", "id": int(p2["id"])})
	t.check(str(r.get("action", "")) == "belt" and DriveTrain.belt_other(a.entities, e1) == int(p2["id"]) and a.count_item(1, belt_item) < 4,
		"tied round the second pulley it makes a belt (%s)" % r.get("reason", ""))
	net = DriveTrain.net_for(a, ids["machine"])
	t.check(not net.is_empty() and net["sources"] == [ids["mill"]] and int(net["belts"]) == 1, "the belt carries the mill's drive to the stamp mill")
	if not net.is_empty():
		var c := DriveTrain.cfg()
		var expect := pow(1.0 - float(c["loss_shaft"]), 3) * (1.0 - float(c["loss_gear"])) * pow(1.0 - float(c["loss_pulley"]), 2) * (1.0 - float(c["belt"]["loss"]))
		t.check(absf(float(net["eta"].get(ids["machine"], 0.0)) - expect) < 1e-4, "a belt loses a little more than a shaft (%.3f reaches the stamps)" % float(net["eta"].get(ids["machine"], 0.0)))
	var lines := DriveTrain.describe(a, e1)
	t.check(lines[0] == "Belt pulley" and lines.has("belted"), "the target box says the pulley is belted")
	r = a.request_interact(1, {"kind": "entity", "id": int(p2["id"])})
	t.check(str(r.get("action", "")) == "take_belt" and a.count_item(1, belt_item) == 4 and DriveTrain.belt_other(a.entities, e1) == 0,
		"E on a belted pulley takes the belt off, rope and all")
	ids["p1"] = int(p1["id"])
	ids["p2"] = int(p2["id"])


## Hold E takes the pieces up whole; a machine with nothing in it too.
static func _take_back(t, a: GameAuthority, ids: Dictionary) -> void:
	t._clear_inv()
	var recovery = load("res://tests/smoke_no_free_items.gd")
	var prior: Dictionary = recovery.snapshot(a)
	for k in ["s0", "s1", "s2", "gear", "p1", "p2", "machine"]:
		if ids.has(k) and not a.entities.get_entity(ids[k]).is_empty():
			TakeUp.route(a, 1, {"kind": "entity", "id": ids[k]})
	recovery.returned(t, a, prior, {"line_shaft": 3, "gear_box": 1, "belt_pulley": 2, "stamp_mill": 1}, "power")
	t.check(a.count_item(1, "line_shaft") == 3 and a.count_item(1, "gear_box") == 1 and a.count_item(1, "stamp_mill") == 1,
		"hold E picks the shafts, the gear box and the stamp mill back up")
	a.entities.remove(ids["mill"])


## A mill and a machine beside it, the machine set down from where the
## player stands (so a rope walk's walk runs away from them). Returns
## [mill id, machine id], or [] when it wasn't placed.
static func _beside_mill(t, a: GameAuthority, site: Vector3i, item: String, stand: Vector3) -> Array:
	var y := site.y
	var mill := {"type": Mills.TYPE, "kind": "wind", "pos": Vector3(site.x + 0.5, y + 1, site.z + 0.5), "yaw": 0.0, "load": {}, "work": 0.0,
		"done": [], "w": 400.0, "w_h": a.clock.hours, "stack": Quality.make_stack(Mills.WIND_ITEM)}
	var mid := a.entities.add(mill)
	t._clear_inv()
	t._stand(stand)
	a.give(1, item, 1)
	t._select(item)
	var r := a.request_place(1, "", t._top_target(Vector3i(site.x, y, site.z + 1)))
	t.check(bool(r.get("ok", false)) and bool(r.get("linked", false)), "the %s is set down beside a mill, in gear (%s)" % [item, r.get("reason", "")])
	if not bool(r.get("ok", false)):
		a.entities.remove(mid)
		return []
	return [mid, int(r["id"])]


## Step machine ids[1] for `hours` in short steps with its mill held at 400 W
## (the tests' air is still, so a long catch-up would read no wind).
static func _run(a: GameAuthority, ids: Array, e: Dictionary, hours: float) -> void:
	var mill := a.entities.get_entity(ids[0])
	for i in ceili(hours / 0.1):
		mill["w"] = 400.0
		mill["w_h"] = a.clock.hours
		Machines.step(a, ids[1], e, 0.1)


static func _clear_beside(t, a: GameAuthority, ids: Array) -> void:
	t._clear_inv()
	TakeUp.route(a, 1, {"kind": "entity", "id": ids[1]})
	a.entities.remove(ids[0])


## The rope walk lays cordage into rope, as many at once as its walk allows,
## keeping the fibre.
static func _rope_walk(t, a: GameAuthority, site: Vector3i) -> void:
	if not GameData.has_item("rope"):
		print("  power: no rope item yet (the spinning wheel's items aren't merged): rope walk work not checked")
		return
	var ids := _beside_mill(t, a, site, "rope_walk_jack", Vector3(site.x - 1.5, site.y + 1, site.z + 1.5))
	if ids.is_empty():
		return
	var e := a.entities.get_entity(ids[1])
	var walk := float(e.get("walk", 0.0))
	t.check(walk >= 4.0 and Machines.walk_dir(e) == Vector2i(1, 0), "the jack's walk runs away from the player over clear ground (%s)" % Units.length(walk, 0))
	t.check(not DriveTrain.ports(e).has(Vector2i(1, 0)) and DriveTrain.ports(e).has(Vector2i(0, -1)), "the jack takes its drive from the side, not from its walk")
	var fibre := "nettle"
	a.give_stack(1, Quality.make_stack("cordage", 6, [{"material": fibre, "condition": "retted"}]))
	t._select("cordage")
	var r := a.request_place(1, "", {"kind": "entity", "id": ids[1]})
	t.check(bool(r.get("ok", false)) and Machines.loaded(e) == 6, "cordage goes onto the jack's hooks")
	var b := Machines.batch(e)
	t.check(int(b.get("sets", 0)) == mini(Machines.lays_at_once(walk), 2), "a walk of %s lays %d at a time" % [Units.length(walk, 0), int(b.get("sets", 0))])
	_run(a, ids, e, 2.0)
	var ropes := 0
	var kept := true
	for d in e["done"]:
		if str(d["item"]) == "rope":
			ropes += int(d["count"])
			kept = kept and Machines._fibre(d) == fibre
	t.check(ropes == 2 and Machines.loaded(e) == 0, "two hours at the jack lay six cordage into two ropes (%d)" % ropes)
	t.check(kept, "the rope keeps the fibre it was laid from")
	_clear_beside(t, a, ids)


## The threshing drum and its fan give clean grain, straw and chaff.
static func _thresher(t, a: GameAuthority, site: Vector3i) -> void:
	if not Machines.accepts("thresher", "einkorn_ears"):
		print("  power: ears don't thresh yet (the threshing items aren't merged): threshing drum work not checked")
		return
	var ids := _beside_mill(t, a, site, "threshing_drum", Vector3(site.x - 1.5, site.y + 1, site.z + 1.5))
	if ids.is_empty():
		return
	var e := a.entities.get_entity(ids[1])
	a.give(1, "einkorn_ears", 32)
	t._select("einkorn_ears")
	a.request_place(1, "", {"kind": "entity", "id": ids[1]})
	t.check(Machines.loaded(e) == 32, "ears go into the threshing drum")
	_run(a, ids, e, 2.0)
	var got := {}
	for d in e["done"]:
		got[str(d["item"])] = int(got.get(str(d["item"]), 0)) + int(d["count"])
	var th: Dictionary = GameData.item("einkorn_ears")["threshes_into"]
	var grain := str((GameData.item(str(th["item"])).get("winnows_into", {}) as Dictionary).get("item", ""))
	t.check(Machines.loaded(e) == 0 and int(got.get(grain, 0)) > 0, "the drum threshes and the fan tosses: clean %s comes out (%s)" % [grain, str(got)])
	t.check(got.has("straw") and got.has("chaff"), "straw and chaff come out too")
	_clear_beside(t, a, ids)


## The saw mill beside a mill (Block, question 1473: a water-powered saw for
## planks): raw timber goes in and comes out as planks of the same wood,
## more of them than splitting gives.
static func _saw(t, a: GameAuthority, site: Vector3i) -> void:
	var ids := _beside_mill(t, a, site, "saw_mill", Vector3(site.x - 1.5, site.y + 1, site.z + 1.5))
	if ids.is_empty():
		return
	var e := a.entities.get_entity(ids[1])
	t.check(str(e.get("kind", "")) == "saw" and not Machines.accepts("saw", "plank") and Machines.accepts("saw", "billet"), "the saw takes raw timber, not planks")
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("billet", 3, [{"material": "birch", "condition": "seasoned"}]))
	t._select("billet")
	a.request_place(1, "", {"kind": "entity", "id": ids[1]})
	t.check(Machines.loaded(e) == 3, "raw timber goes onto the saw's carriage")
	_run(a, ids, e, 2.0)
	var planks := 0
	var wood := ""
	for d in e["done"]:
		if str(d["item"]) == "plank":
			planks += int(d["count"])
			var parts: Array = (d.get("state", {}) as Dictionary).get("parts", [])
			wood = str((parts[0] as Dictionary).get("material", "")) if not parts.is_empty() else ""
	var each := int((GameData.item("billet")["saws_into"] as Dictionary)["count"])
	t.check(Machines.loaded(e) == 0 and planks == 3 * each and wood == "birch", "the saw cuts each piece of birch into %d birch planks (%d, %s)" % [each, planks, wood])
	t.check(each > int(GameData.recipe("plank")["count"]), "sawing gives more planks than splitting with wedges")
	t.check(Machines.describe(e)[0] == "Saw mill", "the target box names the saw mill")
	_clear_beside(t, a, ids)


## The trip hammer beside a mill (Block, question 1473; Block, 2026-12-22:
## both crushing ore and hammering copper): ore comes out crushed as on the
## crushing stone, and a worn copper tool comes back re-edged and hammered
## harder, as the hand re-edge does.
static func _trip_hammer(t, a: GameAuthority, site: Vector3i) -> void:
	var ids := _beside_mill(t, a, site, "trip_hammer", Vector3(site.x - 1.5, site.y + 1, site.z + 1.5))
	if ids.is_empty():
		return
	var e := a.entities.get_entity(ids[1])
	t.check(Machines.accepts("trip_hammer", "copper_ore") and Machines.accepts("trip_hammer", "copper_axe") and not Machines.accepts("trip_hammer", "billet")
		and not Machines.accepts("trip_hammer", "plank"), "the trip hammer takes ore and copper tools, not timber or stone tools")
	t._clear_inv()
	a.give(1, "copper_ore", 8)
	t._select("copper_ore")
	a.request_place(1, "", {"kind": "entity", "id": ids[1]})
	t.check(Machines.loaded(e) == 8, "ore goes onto the trip hammer's anvil")
	_run(a, ids, e, 2.0)
	var got := {}
	for d in e["done"]:
		got[str(d["item"])] = int(got.get(str(d["item"]), 0)) + int(d["count"])
	var cr: Dictionary = GameData.item("copper_ore")["crushes_into"]
	t.check(Machines.loaded(e) == 0 and int(got.get(str(cr["item"]), 0)) == 2 * int(cr["count"]), "the trip hammer crushes ore as the crushing stone does (%s)" % str(got))
	t._clear_inv()
	for _i in 20:
		if (e["done"] as Array).is_empty():
			break
		a.request_interact(1, {"kind": "entity", "id": ids[1]})
		t._clear_inv()
	var axe := Quality.make_stack("copper_axe", 1, [{"material": "copper", "condition": "annealed"}])
	var full := int(axe["dur"])
	axe["dur"] = 20
	a.give_stack(1, axe)
	t._select("copper_axe")
	a.request_place(1, "", {"kind": "entity", "id": ids[1]})
	t.check(Machines.loaded(e) == 1, "a worn copper axe goes on the anvil")
	_run(a, ids, e, 0.5)
	var back: Dictionary = (e["done"] as Array)[0] if not (e["done"] as Array).is_empty() else {}
	t.check(str(back.get("item", "")) == "copper_axe" and int(back.get("dur", 0)) == full and int(back.get("work", 0)) == 3
		and str(ColdWork.metal_part(back).get("condition", "")) == "work_hardened", "the trip hammer re-edges the axe and hammers its copper hard (%s)" % str(back.get("dur", "")))
	_draws(t, a, ids, e)
	_hammer_steps(t, a, ids, e)
	t.check(Machines.describe(e)[0] == "Trip hammer", "the target box names the trip hammer")
	_clear_beside(t, a, ids)


## Block, question 1901 (c): a cast copper head on the trip hammer comes
## back with its recipe's hammer stage done, and finishing it by hand starts
## past that stage, with the blows counted as by hand.
static func _hammer_steps(t, a: GameAuthority, ids: Array, e: Dictionary) -> void:
	for _i in 20:
		if (e["done"] as Array).is_empty():
			break
		a.request_interact(1, {"kind": "entity", "id": ids[1]})
		t._clear_inv()
	t.check(Machines.hammer_recipe("cast_axe_head") == "copper_axe" and Machines.accepts("trip_hammer", "cast_knife_blade") and Machines.hammer_recipe("native_copper") == ""
		and Machines.hammer_recipe("billet") == "", "the trip hammer takes cast copper heads, not native copper (four things to make) or timber")
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("cast_axe_head", 1))
	t._select("cast_axe_head")
	a.request_place(1, "", {"kind": "entity", "id": ids[1]})
	t.check(Machines.loaded(e) == 1, "a cast axe head goes on the anvil")
	_run(a, ids, e, 0.5)
	var back: Dictionary = (e["done"] as Array)[0] if not (e["done"] as Array).is_empty() else {}
	var blows := int(Machines.hammer_stages("copper_axe")[1])
	t.check(str(back.get("hammered", "")) == "copper_axe" and int(back.get("work", 0)) == blows and blows > 0 and ItemDefs.stack_name(back).ends_with("(edge hammered)"),
		"the trip hammer hammers the cast head's edge (%s, %d blows)" % [ItemDefs.stack_name(back), int(back.get("work", 0))])
	t.check(not Inventory.same_kind(back, Quality.make_stack("cast_axe_head", 1)), "a hammered head doesn't stack with a plain cast one")
	if back.is_empty():
		return
	var wp := Crafting.make_workpiece(back, Vector3.ZERO, "stone")
	var why := Crafting.choose(wp, "copper_axe")
	t.check(why == "" and int(wp["stage"]) == int(Machines.hammer_stages("copper_axe")[0]) and int(wp.get("work", 0)) == blows and (wp["stage_tq"] as Array).size() == int(wp["stage"]),
		"finishing a hammered head by hand starts past the hammer stage (%s, stage %d)" % [why, int(wp["stage"])])
	var plain := Crafting.make_workpiece(Quality.make_stack("cast_axe_head", 1), Vector3.ZERO, "stone")
	Crafting.choose(plain, "copper_axe")
	t.check(int(plain["stage"]) == 0, "a plain cast head starts at the hammer stage")
	a.request_interact(1, {"kind": "entity", "id": ids[1]})
	t._clear_inv()


## Block, question 1901 (b), and on a card: an ingot under the trip hammer is
## drawn into a bar, a bar put back is beaten into sheet, the copper keeping
## its quality, work-hardened; both melt down again like an ingot.
static func _draws(t, a: GameAuthority, ids: Array, e: Dictionary) -> void:
	for _i in 20:
		if (e["done"] as Array).is_empty():
			break
		a.request_interact(1, {"kind": "entity", "id": ids[1]})
		t._clear_inv()
	t.check(Machines.accepts("trip_hammer", "copper_cake") and Machines.accepts("trip_hammer", "copper_bar") and not Machines.accepts("trip_hammer", "copper_sheet"),
		"the trip hammer takes ingots and bars, and sheet no further")
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("copper_cake", 2, [{"material": "copper", "condition": "cast", "q": 55.0}]))
	t._select("copper_cake")
	a.request_place(1, "", {"kind": "entity", "id": ids[1]})
	t.check(Machines.loaded(e) == 2, "copper ingots go on the anvil")
	t.check(is_equal_approx(float(Machines.batch(e).get("joules", 0.0)), float(Machines.cfg("trip_hammer").get("draw_kj", 0.0)) * 1000.0), "drawing an ingot takes draw_kj")
	_run(a, ids, e, 0.5)
	var bar: Dictionary = (e["done"] as Array)[0] if not (e["done"] as Array).is_empty() else {}
	t.check(Machines.loaded(e) == 0 and str(bar.get("item", "")) == "copper_bar" and int(bar.get("count", 0)) == 2, "the trip hammer draws ingots into bars (%s)" % str(bar.get("item", "")))
	t.check(absf(float(bar.get("q", 0.0)) - 55.0) < 0.6 and str(ColdWork.metal_part(bar).get("condition", "")) == "work_hardened", "a drawn bar keeps the ingot's quality, work-hardened (%s)" % str(bar.get("q", "")))
	var bar_q := float(bar.get("q", 0.0))
	a.request_interact(1, {"kind": "entity", "id": ids[1]})
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("copper_bar", 2, [{"material": "copper", "condition": "work_hardened", "q": bar_q}]))
	t._select("copper_bar")
	a.request_place(1, "", {"kind": "entity", "id": ids[1]})
	_run(a, ids, e, 0.5)
	var sh: Dictionary = (e["done"] as Array)[0] if not (e["done"] as Array).is_empty() else {}
	t.check(str(sh.get("item", "")) == "copper_sheet" and int(sh.get("count", 0)) == 2 and absf(float(sh.get("q", 0.0)) - 55.0) < 0.6, "a bar put back is beaten into sheet (%s)" % str(sh.get("item", "")))
	var ch: Dictionary = Smelting.cfg().get("charge", {})
	t.check(is_equal_approx(float(ch.get("copper_bar", 0.0)), 0.5) and is_equal_approx(float(ch.get("copper_sheet", 0.0)), 0.5), "copper bar and sheet melt down again like an ingot")
	a.request_interact(1, {"kind": "entity", "id": ids[1]})
	t._clear_inv()


## Mill bellows beside a mill (Block, question 1473: bellows for furnaces):
## they need a fire in front of their nozzles to be set down, ask for power
## only while it burns, and keep its blast up while they turn.
static func _bellows(t, a: GameAuthority, site: Vector3i) -> void:
	var y := site.y
	var mill := {"type": Mills.TYPE, "kind": "wind", "pos": Vector3(site.x + 0.5, y + 1, site.z + 0.5), "yaw": 0.0, "load": {}, "work": 0.0,
		"done": [], "w": 400.0, "w_h": a.clock.hours, "stack": Quality.make_stack(Mills.WIND_ITEM)}
	var mid := a.entities.add(mill)
	t._clear_inv()
	t._stand(Vector3(site.x - 1.5, y + 1, site.z + 1.5))
	a.give(1, "mill_bellows", 1)
	t._select("mill_bellows")
	var at: Dictionary = t._top_target(Vector3i(site.x, y, site.z + 1))
	var r := a.request_place(1, "", at)
	t.check(not bool(r.get("ok", false)), "mill bellows need a fire in front of them to be set down")
	var fire := Fires.make_fire(Vector3(site.x + 1.5, y + 1, site.z + 1.5))
	fire["stage"] = "fuel"
	var fid := a.entities.add(fire)
	r = a.request_place(1, "", at)
	t.check(bool(r.get("ok", false)) and bool(r.get("linked", false)), "the bellows are set down beside the fire and a mill, in gear (%s)" % r.get("reason", ""))
	if not bool(r.get("ok", false)):
		a.entities.remove(fid)
		a.entities.remove(mid)
		return
	var ids := [mid, int(r["id"])]
	var e := a.entities.get_entity(ids[1])
	t.check(str(e.get("kind", "")) == "bellows" and Machines.walk_dir(e) == Vector2i(1, 0) and Machines.fire_in_front(a, e).get("id", -1) == fid,
		"the bellows' nozzles face the fire")
	t.check(DriveTrain.ports(e).has(Vector2i(0, -1)) and not DriveTrain.ports(e).has(Vector2i(1, 0)) and not DriveTrain.ports(e).has(Vector2i(-1, 0)),
		"the bellows take their drive at the ends of the cam shaft, across the way they blow")
	a.give(1, "billet", 1)
	t._select("billet")
	t.check(not bool(a.request_place(1, "", {"kind": "entity", "id": ids[1]}).get("ok", false)), "the bellows take nothing in")
	fire["blast_until"] = 0.0
	_run(a, ids, e, 0.5)
	t.check(bool(e.get("lit", false)) and float(e.get("w", 0.0)) > 0.0 and Smelting.blasting(a, fire), "turning, the bellows keep the fire blasting (%s)" % Units.power(float(e.get("w", 0.0))))
	t.check(float(fire["blast_until"]) <= a.clock.hours + float(Machines.cfg("bellows")["keep_h"]) + 0.001, "no further ahead than four pumps by hand")
	t.check(Machines.describe(e)[0] == "Mill bellows" and Machines.describe(e)[1].begins_with("blowing"), "the target box names the bellows and says they blow")
	fire["stage"] = "out"
	fire["blast_until"] = 0.0
	_run(a, ids, e, 0.2)
	t.check(not bool(e.get("lit", false)) and float(e.get("w", 0.0)) == 0.0 and float(Machines.demand(e)[1]) == 0.0, "with the fire out the bellows stand and take no power")
	a.entities.remove(fid)
	_clear_beside(t, a, ids)
	t.check(a.entities.get_entity(ids[1]).is_empty() and Inventory.count_item(a.inventory(1), "mill_bellows") == 1, "the bellows are picked up again")


## A clutch beside a mill (Block, question 1473): thrown in, it lifts the
## millstones out of gear and sends the power on to a stamp mill; thrown
## out, the stones grind and the run beyond stands. Hold E picks it up.
static func _clutch(t, a: GameAuthority, site: Vector3i) -> void:
	var y := site.y
	var mill := {"type": Mills.TYPE, "kind": "wind", "pos": Vector3(site.x + 0.5, y + 1, site.z + 0.5), "yaw": 0.0, "load": {}, "work": 0.0,
		"done": [], "w": 400.0, "w_h": a.clock.hours, "stack": Quality.make_stack(Mills.WIND_ITEM)}
	var mid := a.entities.add(mill)
	t._clear_inv()
	t._stand(Vector3(site.x + 1.5, y + 1, site.z + 2.5))
	a.give(1, "drive_clutch", 1)
	a.give(1, "stamp_mill", 1)
	t._select("drive_clutch")
	var r := a.request_place(1, "", t._top_target(Vector3i(site.x + 1, y, site.z)))
	t.check(bool(r.get("ok", false)) and str(r.get("kind", "")) == "clutch" and bool(r.get("linked", false)),
		"a clutch is laid beside the mill and joins its drive (%s)" % r.get("reason", ""))
	if not bool(r.get("ok", false)):
		a.entities.remove(mid)
		return
	var cid := int(r["id"])
	var ce := a.entities.get_entity(cid)
	t.check(str(ce.get("axis", "")) == "x" and DriveTrain.engaged(ce), "it lies toward the mill, thrown in")
	t._select("stamp_mill")
	var m := a.request_place(1, "", t._top_target(Vector3i(site.x + 2, y, site.z)))
	t.check(bool(m.get("ok", false)) and bool(m.get("linked", false)), "a stamp mill beyond the clutch is in gear (%s)" % m.get("reason", ""))
	if not bool(m.get("ok", false)):
		_clear_clutch(t, a, mid, cid, -1)
		return
	var sid := int(m["id"])
	var me := a.entities.get_entity(sid)
	t.check(DriveTrain.mill_beside(a, ce) == mid and DriveTrain.clutched(a, mid), "thrown in beside the mill, the clutch lifts its millstones out of gear")
	var crushable := ""
	for it in ["copper_ore", "bone", "granite_rubble"]:
		if Machines.accepts("stamp_mill", it):
			crushable = it
			break
	if crushable != "":
		me["load"] = Quality.make_stack(crushable, 4)
	mill["load"] = Quality.make_stack("einkorn_grain", 20)
	mill["w"] = 400.0
	mill["w_h"] = a.clock.hours
	if crushable != "":
		t.check(DriveTrain.energy_j(a, sid, 0.1) > 0.0, "with grain in the hopper, the clutch still sends the mill's power to the stamps")
	Mills.step(a, mid, mill, 0.1)
	t.check((mill["done"] as Array).is_empty() and Mills.loaded(mill) == 20, "the millstones out of gear grind nothing")
	var lines := Mills.describe(mill, true)
	t.check("".join(lines).contains("out of gear"), "the mill's target box says its stones are out of gear")
	t.check(DriveTrain.describe(a, ce)[0] == "Clutch", "the target box names the clutch")
	# E throws it out: the stones grind, the run beyond is parted.
	r = a.request_interact(1, {"kind": "entity", "id": cid})
	t.check(str(r.get("action", "")) == "clutch_out" and not DriveTrain.engaged(ce) and not DriveTrain.clutched(a, mid),
		"E throws the clutch out and the millstones drop back into gear")
	var net := DriveTrain.net_for(a, sid)
	t.check(net.is_empty() or (net["sources"] as Array).is_empty(), "thrown out, the clutch parts the run: the stamp mill is out of the drive")
	t.check(DriveTrain.energy_j(a, sid, 0.1) == 0.0, "no power reaches the stamps past a clutch thrown out")
	mill["w"] = 400.0
	mill["w_h"] = a.clock.hours
	Mills.step(a, mid, mill, 0.1)
	t.check(not (mill["done"] as Array).is_empty(), "the millstones in gear grind again")
	# Drawn thrown out: the half against the mill turns with its wheel, the
	# driven shaft and sliding half stand (Block: "connect and disconnect clearly").
	mill["w"] = 400.0
	var dv := DriveViews.new()
	var root := Node3D.new()
	dv.build(ce, root)
	dv.process(DriveViews.RATE_S, a.entities, Vector3.ZERO, false)
	var sides: Array = dv._pieces[cid]["sides"]
	t.check(float(sides[0]["rate"]) > 0.0 and is_zero_approx(float(sides[1]["rate"])),
		"thrown out, the clutch's half against the mill turns and the far half stands (%.2f, %.2f)" % [float(sides[0]["rate"]), float(sides[1]["rate"])])
	root.free()
	r = a.request_interact(1, {"kind": "entity", "id": cid})
	t.check(str(r.get("action", "")) == "clutch_in" and DriveTrain.engaged(ce) and DriveTrain.clutched(a, mid), "E throws it back in")
	_clear_clutch(t, a, mid, cid, sid)


static func _clear_clutch(t, a: GameAuthority, mid: int, cid: int, sid: int) -> void:
	t._clear_inv()
	var r := TakeUp.route(a, 1, {"kind": "entity", "id": cid})
	t.check(bool(r.get("ok", false)) and a.entities.get_entity(cid).is_empty() and a.count_item(1, "drive_clutch") == 1,
		"hold E picks the clutch up (its E only throws the lever)")
	if sid > 0:
		a.entities.remove(sid)
	a.entities.remove(mid)
	t._clear_inv()


static func _views(t) -> void:
	DriveViews.prewarm()
	for key in ["bearings", "shaft", "gear.frame", "gear.cog", "pulley.wheel", "rope", "stamp.frame", "stamp.cams", "stamp.stem",
			"shaft.copper", "gear.cog.copper", "pulley.wheel.copper", "clutch.rod.copper", "clutch.shaft.copper", "clutch.collar.copper", "thresher.case", "thresher.drum", "jack.frame", "jack.whirls", "walk.top", "saw.frame", "saw.crank", "saw.sash", "saw.log", "bellows.frame", "bellows.cams", "bellows.top", "trip.frame", "trip.cams", "trip.helve", "clutch.frame", "clutch.rod", "clutch.shaft", "clutch.collar", "clutch.lever"]:
		var m := DriveViews.part_mesh(key)
		t.check(m != null and m.get_surface_count() == 1, "the power part %s is one voxel mesh" % key)
	var shaft := DriveViews.part_mesh("shaft")
	t.check(shaft != null and is_same(DriveViews.part_mesh("shaft"), shaft), "power parts are built once and shared")
	var dv := DriveViews.new()
	var se := {"id": 9101, "type": "machine", "kind": "stamp_mill", "pos": Vector3(0, 10, 0), "axis": "x", "w": 400.0, "load": {}}
	var root := Node3D.new()
	dv.build(se, root)
	var cams: Node3D = root.get_node("frame/stamp_cams")
	var stem: Node3D = root.get_node("frame/stamp_stem")
	var mi: MeshInstance3D = cams.get_child(0)
	t.check(mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "the turning cams cast no shadow")
	# The graphics card turns the cams and lifts the stamps from their speed (SpinParts).
	var parts: Array = dv._pieces[9101]["parts"]
	var cam_s: Dictionary = parts[0]
	var stem_s: Dictionary = parts[1]
	dv.process(0.3, null, Vector3.ZERO, false)
	var lo := INF
	var hi := -INF
	for k in 24:
		var l := SpinParts.stamp_lift(stem_s, TAU * float(k) / 24.0)
		lo = minf(lo, l)
		hi = maxf(hi, l)
	t.check(not is_equal_approx(SpinParts.angle(cam_s, SpinParts.now() + 0.3), SpinParts.angle(cam_s))
		and (mi.get_instance_shader_parameter("spin") as Vector4).w > 0.0
		and is_zero_approx(lo) and hi > 0.1 and parts.size() == 4 and is_equal_approx(stem.position.y, DriveViews.pivot("stamp.stem").y),
		"the cams turn and lift the stamps (%.2f to %.2f m)" % [lo, hi])
	se["w"] = 0.0
	t.check(dv.update(se), "a machine's power change keeps its node")
	dv.process(0.3, null, Vector3.ZERO, false)
	t.check(is_equal_approx(SpinParts.angle(cam_s, SpinParts.now() + 0.3), SpinParts.angle(cam_s)), "with no power the cams stand still")
	var pe := {"id": 9102, "type": "drive", "kind": "pulley", "axis": "z", "pos": Vector3(0, 10, 0), "belt": 9103, "belt_stack": {"item": "cordage", "count": 1},
		"belt_to": Vector3(0, 12.0, 3.0)}
	var root2 := Node3D.new()
	dv.build(pe, root2)
	var ropes := 0
	for ch in root2.get_children():
		if ch is MeshInstance3D and (ch as MeshInstance3D).mesh == DriveViews.part_mesh("rope"):
			ropes += 1
	t.check(ropes == 2, "a belted pulley draws the belt's two strands to the other wheel")
	# The saw: its crank works the sash up and down (a stroke, not a turn),
	# and timber on the carriage is drawn while it has some.
	var we := {"id": 9105, "type": "machine", "kind": "saw", "pos": Vector3(0, 10, 0), "axis": "x", "w": 400.0, "load": {}}
	var root5 := Node3D.new()
	dv.build(we, root5)
	var sash_s: Dictionary = (dv._pieces[9105]["parts"] as Array)[1]
	t.check(is_equal_approx(SpinParts.stroke_at(sash_s, 0.0), DriveViews.SAW_STROKE * 0.5) and is_equal_approx(SpinParts.stroke_at(sash_s, PI), -DriveViews.SAW_STROKE * 0.5)
		and root5.get_node_or_null("frame/saw_log") == null, "the saw's sash strokes up and down with its crank, and an empty saw has no timber")
	we["load"] = Quality.make_stack("billet", 1)
	t.check(not dv.update(we), "timber put on the saw draws it again")
	var root6 := Node3D.new()
	dv.build(we, root6)
	t.check(root6.get_node_or_null("frame/saw_log") != null, "timber on the saw lies on its carriage")
	we["w"] = 0.0
	t.check(dv.update(we), "a loaded saw's power change keeps its node")
	root5.free()
	root6.free()
	# The bellows: the cams lift each top board in turn, half a turn apart.
	var be := {"id": 9106, "type": "machine", "kind": "bellows", "pos": Vector3(0, 10, 0), "axis": "z", "yaw": PI * 0.5, "w": 100.0, "load": {}}
	var root7 := Node3D.new()
	dv.build(be, root7)
	var bp: Array = dv._pieces[9106]["parts"]
	t.check(bp.size() == 3 and is_equal_approx(SpinParts.stroke_at(bp[1], 0.0), -SpinParts.stroke_at(bp[2], 0.0)) and absf(SpinParts.stroke_at(bp[1], 0.0)) > 0.05
		and is_equal_approx((root7.get_node("frame") as Node3D).rotation.y, PI * 0.5), "the bellows' boards rise and fall in turn, and the bellows face the way they blow")
	root7.free()
	# The trip hammer: its helve rocks on its axle and drops back, twice a turn.
	var te := {"id": 9107, "type": "machine", "kind": "trip_hammer", "pos": Vector3(0, 10, 0), "axis": "x", "w": 100.0, "load": {}}
	var root8 := Node3D.new()
	dv.build(te, root8)
	var hp: Dictionary = (dv._pieces[9107]["parts"] as Array)[1]
	t.check(absf(SpinParts.rock_at(hp, 0.0)) < 0.001 and absf(SpinParts.rock_at(hp, PI * 0.79) - DriveViews.TRIP_ROCK) < 0.01 and SpinParts.rock_at(hp, PI * 0.85) == 0.0,
		"the trip hammer's helve rocks up as a cam presses it and drops back")
	root8.free()
	var ce := {"id": 9104, "type": "drive", "kind": "clutch", "axis": "x", "pos": Vector3(0, 10, 0), "engaged": true}
	var root3 := Node3D.new()
	dv.build(ce, root3)
	var lever_in: float = (root3.get_node("frame/lever") as Node3D).rotation.z
	var collar_in: float = (root3.get_node("frame/clutch_collar") as Node3D).position.x
	ce["engaged"] = false
	var root4 := Node3D.new()
	dv.build(ce, root4)
	t.check(not is_equal_approx(lever_in, (root4.get_node("frame/lever") as Node3D).rotation.z)
		and collar_in < (root4.get_node("frame/clutch_collar") as Node3D).position.x, "a clutch thrown out draws its lever back and its sliding half off the dogs")
	t.check(root3.get_node_or_null("frame/clutch_shaft") != null and (dv._pieces[9104]["sides"] as Array).size() == 2,
		"a clutch draws its driving half and its driven shaft as two sides that can turn apart")
	# Block, 2026-12-21: "make it connect and disconnect clearly": a throw
	# slides the half across over DriveViews.THROW_S instead of jumping.
	ce["engaged"] = true
	t.check(dv.update(ce), "throwing a clutch keeps its node and slides it over")
	var col4: Node3D = root4.get_node("frame/clutch_collar")
	var out_x := col4.position.x
	dv.process(DriveViews.THROW_S * 0.5, null, Vector3.ZERO, false)
	var mid_t := dv.throw_of(9104)
	t.check(mid_t > 0.2 and mid_t < 0.8 and col4.position.x < out_x and col4.position.x > collar_in, "halfway through a throw the half is halfway along (%.2f)" % mid_t)
	dv.process(DriveViews.THROW_S, null, Vector3.ZERO, false)
	t.check(is_zero_approx(dv.throw_of(9104)) and is_equal_approx(col4.position.x, collar_in), "the throw ends with the dogs meshed")
	root.free()
	root2.free()
	root3.free()
	root4.free()
