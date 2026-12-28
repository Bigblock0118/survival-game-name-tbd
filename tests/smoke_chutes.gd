extends RefCounted
## Smoke checks for moving things, step 1 of automation (asked for by Block,
## 2026-12-28; questions 100801 to 100804; docs/roadmap/automation.md,
## docs/design/chutes.md): the recipes and their tools; setting a hopper
## down facing away from the player; a hopper letting a batch down a chute
## into a stamp mill's hopper; a chute behind the mill taking what it made
## into a basket; a sorting gate sending its item straight on and the rest
## out of its side; nothing going into a chute's low end; a chute stepping
## down onto a hopper a block lower; the belt conveyor and bucket elevator
## carrying under a mill's power and standing still without it; and taking
## the pieces back without giving more than went in. Found by itself.


static func run(t) -> void:
	print("-- Moving things: hoppers, chutes and the sorting gate (Block, 2026-12-28)")
	var site: Vector3i = t._find_flat_site(560, 340)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the chutes")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	_data(t)
	var made := []
	_set_down(t, a, site, made)
	_line(t, a, site, made)
	_gate(t, a, site, made)
	_low_end(t, a, site, made)
	_carriers(t, a, site, made)
	_take_back(t, a, site)
	for id in made:
		if not a.entities.get_entity(int(id)).is_empty():
			a.entities.remove(int(id))
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _top(site: Vector3i, dx: int, dz := 0) -> Vector3:
	return Vector3(site.x + dx + 0.5, site.y + 1, site.z + dz + 0.5)


## A piece put straight into the world, things leaving it toward `d`.
static func _piece(t, a: GameAuthority, item: String, pos: Vector3, d: Vector2i, made: Array) -> int:
	var kind: String = Chutes.ITEMS[item]
	var e := {"type": Chutes.TYPE, "kind": kind, "pos": pos, "yaw": atan2(float(d.x), float(d.y)), "stack": Quality.make_stack(item, 1), "by": 1}
	if kind == "hopper":
		var arr := []
		arr.resize(Chutes.slots())
		e["contents"] = arr
	if kind == "gate":
		e["sort"] = ""
	var id := int(a.entities.add(e, true))
	made.append(id)
	t.check(Chutes.dir_of(a.entities.get_entity(id)) == d, "a %s set toward %s sends things that way" % [kind, str(d)])
	return id


static func _data(t) -> void:
	for rid in ["belt_conveyor", "bucket_elevator"]:
		var rc := GameData.recipe(rid)
		t.check(not rc.is_empty() and Crafting.tool_ok(Crafting.stages(rc)[0], "copper_adze") and not Crafting.tool_ok(Crafting.stages(rc)[0], "hafted_stone_adze"),
			"%s: its first step needs a copper edge (question 100803 (a))" % rid)
		t.check(Machines.is_machine_item(rid) and Machines.accepts(Machines.ITEMS[rid], "granite_rubble") and not Machines.accepts(Machines.ITEMS[rid], "grass_basket"),
			"%s is a machine that carries anything but a container" % rid)
	for rid in ["plank_chute", "plank_hopper", "sorting_gate"]:
		var r := GameData.recipe(rid)
		t.check(not r.is_empty() and str(r.get("output", "")) == rid, "%s has a recipe" % rid)
		if r.is_empty():
			continue
		# Block, question 100803 (a): chutes and hoppers with stone tools.
		var ok := true
		for sg in Crafting.stages(r):
			if str(sg.get("tool", "")) != "" and not Crafting.tool_ok(sg, "stone_knife"):
				ok = false
		t.check(ok, "%s is made with a stone knife" % rid)
		t.check(Chutes.is_kit(rid) and not GameData.item(rid).is_empty(), "%s is an item and a placed piece" % rid)
	t.check(Systems.owns(Chutes.TYPE), "chutes are a registered system")
	t.check(Chutes.side_of(Vector2i(1, 0)) == Vector2i(0, -1) and Chutes.side_of(Vector2i(0, 1)) == Vector2i(1, 0),
		"a sorting gate turns the rest out to its right")


## Right-click a hopper onto the ground: it stands on the block, its spout
## away from the player.
static func _set_down(t, a: GameAuthority, site: Vector3i, made: Array) -> void:
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	a.give(1, "plank_hopper", 1)
	t._select("plank_hopper")
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	var r: Dictionary = a.request_place(1, "", t._top_target(site + Vector3i(0, 0, 4)))
	var id := int(r.get("id", -1))
	var e := a.entities.get_entity(id)
	t.check(r.get("action", "") == "set_chute" and str(e.get("kind", "")) == "hopper", "a hopper is set down on the ground (%s)" % r.get("reason", ""))
	if e.is_empty():
		return
	made.append(id)
	t.check(Chutes.dir_of(e) == Vector2i(0, 1), "its spout faces away from the player (%s)" % str(Chutes.dir_of(e)))
	t.check((e["contents"] as Array).size() == Chutes.slots(), "it holds %d stacks" % Chutes.slots())
	t.check(not Inventory.count_item(a.inventory(1), "plank_hopper") > 0, "the hopper left the hand")
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	a.give(1, "plank_chute", 1)
	t._select("plank_chute")
	r = a.request_place(1, "", t._top_target(site + Vector3i(0, 0, 4)))
	t.check(not bool(r.get("ok", false)), "nothing else is set down on the hopper's block")
	t._clear_inv()


## Hopper -> chute -> stamp mill; the mill's output -> chute -> basket.
static func _line(t, a: GameAuthority, site: Vector3i, made: Array) -> void:
	var east := Vector2i(1, 0)
	var hid := _piece(t, a, "plank_hopper", _top(site, 0), east, made)
	var cid := _piece(t, a, "plank_chute", _top(site, 1), east, made)
	var mid := int(a.entities.add({"type": Machines.TYPE, "kind": "stamp_mill", "pos": _top(site, 2), "yaw": 0.0, "load": {}, "mid": {}, "work": 0.0, "done": [], "w": 0.0,
		"stack": Quality.make_stack("stamp_mill", 1)}, true))
	made.append(mid)
	var oid := _piece(t, a, "plank_chute", _top(site, 3), east, made)
	var basket := Quality.make_stack("grass_basket")
	basket["contents"] = [null, null, null, null, null, null]
	var sid := int(a.entities.add({"type": "storage", "pos": _top(site, 4), "item": basket, "by": 1}, true))
	made.append(sid)
	t._stand(_top(site, 0) + Vector3(0, 0, 1.5))
	# Right-click rubble into the hopper.
	t._clear_inv()
	a.give(1, "granite_rubble", 20)
	t._select("granite_rubble")
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	var r: Dictionary = a.request_place(1, "", {"kind": "entity", "id": hid, "distance": 1.0, "position": _top(site, 0), "normal": Vector3i(0, 1, 0)})
	var he := a.entities.get_entity(hid)
	t.check(r.get("action", "") == "fill_hopper" and int(r.get("count", 0)) == 20, "right-clicking rubble fills the hopper (%s)" % r.get("reason", ""))
	t.check(not Inventory.count_item(a.inventory(1), "granite_rubble") > 0, "the rubble left the hand")
	t.check(Chutes.thing_at(a, Vector3i(site.x + 2, site.y + 1, site.z)).get("id", -1) == mid, "the chute's foot finds the stamp mill")
	var path := Chutes.route(a, Vector3i(site.x, site.y + 1, site.z), east, "granite_rubble")
	t.check(int(path.get("e", {}).get("id", -1)) == mid and (path.get("path", []) as Array) == [cid], "the hopper's spout runs down the chute to the mill (%s)" % str(path.get("path", [])))
	Chutes.step(a, hid, he, 0.1)
	var me := a.entities.get_entity(mid)
	t.check(Machines.loaded(me) == 20 and str(me["load"].get("item", "")) == "granite_rubble", "the batch went down the chute into the mill's hopper (%d)" % Machines.loaded(me))
	t.check((he["contents"] as Array).all(func(s) -> bool: return s == null), "the hopper is empty")
	t.check(int(a.entities.get_entity(cid).get("slid", 0)) == 1 and str(a.entities.get_entity(cid).get("slid_item", "")) == "granite_rubble",
		"the chute counts the slide for its look")
	# The mill full: the hopper keeps what doesn't fit.
	a.give(1, "granite_rubble", 60)
	t._select("granite_rubble")
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	a.request_place(1, "", {"kind": "entity", "id": hid, "distance": 1.0, "position": _top(site, 0), "normal": Vector3i(0, 1, 0)})
	Chutes.step(a, hid, he, 0.1)
	var held := 0
	for s in he["contents"]:
		if s != null:
			held += int(s["count"])
	var cap := int(Machines.cfg("stamp_mill").get("hopper", 64))
	t.check(Machines.loaded(me) == cap and held == 80 - cap, "only what the mill has room for goes down; the rest waits in the hopper (%d in the mill, %d waiting)" % [Machines.loaded(me), held])
	# What the mill made slides out of the chute behind it into the basket.
	var gravel := Quality.make_stack("granite_rubble", 5)
	me["done"] = [gravel]
	Chutes.step(a, oid, a.entities.get_entity(oid), 0.1)
	var in_basket := 0
	for s in Storage.contents(a.entities.get_entity(sid)):
		if s != null:
			in_basket += int(s["count"])
	t.check((me["done"] as Array).is_empty() and in_basket == 5, "a chute behind the mill takes what it made into the basket (%d)" % in_basket)
	# A hopper with its back to the mill takes the output too.
	a.entities.remove(oid)
	var bid := _piece(t, a, "plank_hopper", _top(site, 3), east, made)
	me["done"] = [Quality.make_stack("granite_rubble", 3)]
	a.entities.remove(sid)
	Chutes.step(a, bid, a.entities.get_entity(bid), 0.1)
	var be := a.entities.get_entity(bid)
	var took := 0
	for s in be["contents"]:
		if s != null:
			took += int(s["count"])
	t.check((me["done"] as Array).is_empty() and took == 3, "a hopper with its back to the mill takes what it made (%d)" % took)
	for id in [hid, cid, mid, bid]:
		if not a.entities.get_entity(int(id)).is_empty():
			a.entities.remove(int(id))
	t._clear_inv()


## Question 100804 (a): the gate's item runs straight on, the rest out of its side.
static func _gate(t, a: GameAuthority, site: Vector3i, made: Array) -> void:
	var east := Vector2i(1, 0)
	var row := Vector3i(site.x, site.y + 1, site.z + 2)
	var gid := _piece(t, a, "sorting_gate", _top(site, 1, 2), east, made)
	var straight := _piece(t, a, "plank_hopper", _top(site, 2, 2), east, made)
	var side := _piece(t, a, "plank_hopper", _top(site, 1, 1), east, made)
	t._stand(_top(site, 1, 3) + Vector3(0, 0, 0.5))
	a.give(1, "stick", 4)
	t._select("stick")
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	var r: Dictionary = a.request_place(1, "", {"kind": "entity", "id": gid, "distance": 1.0, "position": _top(site, 1, 2), "normal": Vector3i(0, 1, 0)})
	t.check(r.get("action", "") == "set_sort" and str(a.entities.get_entity(gid).get("sort", "")) == "stick", "right-clicking a stick sets the gate to it (%s)" % r.get("reason", ""))
	t.check(Inventory.count_item(a.inventory(1), "stick") > 0, "setting the gate keeps the stick in the hand")
	var sticks := Quality.make_stack("stick", 4)
	var rubble := Quality.make_stack("granite_rubble", 6)
	t.check(Chutes.send(a, row, east, sticks, 4) == 4 and Chutes.send(a, row, east, rubble, 6) == 6, "both batches go through the gate")
	var se := a.entities.get_entity(straight)
	var de := a.entities.get_entity(side)
	t.check(se["contents"][0] != null and str(se["contents"][0]["item"]) == "stick" and int(se["contents"][0]["count"]) == 4, "the sticks run straight on")
	t.check(de["contents"][0] != null and str(de["contents"][0]["item"]) == "granite_rubble" and int(de["contents"][0]["count"]) == 6, "the rubble goes out of the side")
	# E takes the peg off: everything straight on.
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	r = a.request_interact(1, {"kind": "entity", "id": gid})
	t.check(r.get("action", "") == "clear_sort" and str(a.entities.get_entity(gid).get("sort", "x")) == "", "E takes the peg off the gate (%s)" % r.get("reason", ""))
	t.check(Chutes.out_dir(a.entities.get_entity(gid), "granite_rubble") == east, "an unset gate lets everything run straight on")
	for id in [gid, straight, side]:
		a.entities.remove(int(id))
	t._clear_inv()


## Nothing goes into a chute's low end; a chute's foot reaches a hopper a block lower.
static func _low_end(t, a: GameAuthority, site: Vector3i, made: Array) -> void:
	var east := Vector2i(1, 0)
	var row := Vector3i(site.x, site.y + 1, site.z + 6)
	var cid := _piece(t, a, "plank_chute", _top(site, 2, 6), Vector2i(-1, 0), made)
	t.check(Chutes.route(a, row + Vector3i(1, 0, 0), east, "stick").is_empty(), "nothing goes into a chute's low end")
	a.entities.remove(cid)
	var up := _piece(t, a, "plank_chute", _top(site, 1, 6), east, made)
	var low := _piece(t, a, "plank_hopper", _top(site, 2, 6) - Vector3(0, 1, 0), east, made)
	var rt := Chutes.route(a, row, east, "stick")
	t.check(int(rt.get("e", {}).get("id", -1)) == low, "a chute's foot reaches a hopper a block lower")
	a.entities.remove(up)
	a.entities.remove(low)


## Belt conveyor and bucket elevator under a mill's power (question 100803 (a)).
static func _carriers(t, a: GameAuthority, site: Vector3i, made: Array) -> void:
	var y := site.y + 1
	var mill := {"type": Mills.TYPE, "kind": "wind", "pos": _top(site, 0, 0), "yaw": 0.0, "load": {}, "work": 0.0,
		"done": [], "w": 0.0, "w_h": -INF, "stack": Quality.make_stack(Mills.WIND_ITEM)}
	var wid := int(a.entities.add(mill, true))
	made.append(wid)
	# The conveyor, set down by hand east of the mill, carrying east.
	t._clear_inv()
	t._stand(_top(site, 0, 0) + Vector3(-1.0, 0, 0))
	a.give(1, "belt_conveyor", 1)
	t._select("belt_conveyor")
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	var r: Dictionary = a.request_place(1, "", t._top_target(Vector3i(site.x + 1, site.y, site.z)))
	var cid := int(r.get("id", -1))
	var ce := a.entities.get_entity(cid)
	t.check(r.get("action", "") == "set_machine" and bool(r.get("linked", false)) and str(ce.get("kind", "")) == "conveyor",
		"a belt conveyor beside a mill is set down in gear (%s)" % r.get("reason", ""))
	if ce.is_empty():
		return
	made.append(cid)
	t.check(Chutes.dir_of(ce) == Vector2i(1, 0) and absf(sin(2.0 * float(ce["yaw"]))) < 0.0001, "it carries away from the player, square to the blocks")
	var hid := _piece(t, a, "plank_hopper", _top(site, 2, 0), Vector2i(1, 0), made)
	a.give(1, "granite_rubble", 10)
	t._select("granite_rubble")
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	r = a.request_place(1, "", {"kind": "entity", "id": cid, "distance": 1.0, "position": ce["pos"], "normal": Vector3i(0, 1, 0)})
	t.check(r.get("action", "") == "fill_machine" and Machines.loaded(ce) == 10, "rubble put on the conveyor lies on it (%s)" % r.get("reason", ""))
	# No power: nothing moves.
	Machines.step(a, cid, ce, 0.05)
	t.check(Machines.loaded(ce) == 10 and float(ce.get("w", 0.0)) == 0.0, "with the mill still, the conveyor stands")
	var me := a.entities.get_entity(wid)
	me["w"] = 500.0
	me["w_h"] = a.clock.hours
	t.check(DriveTrain.demand(ce)[1] > 0.0, "a loaded conveyor asks for power")
	Machines.step(a, cid, ce, 0.05)
	var he := a.entities.get_entity(hid)
	var got := 0
	for s0 in he["contents"]:
		if s0 != null:
			got += int(s0["count"])
	t.check(Machines.loaded(ce) == 0 and got == 10, "turning, the conveyor carries the rubble off its end into the hopper (%d)" % got)
	t.check(int(ce.get("carried", 0)) > 0 and float(ce.get("w", 1.0)) == 0.0 and DriveTrain.demand(ce)[1] == 0.0, "empty again, it stops asking for power")
	# The elevator south of the mill lifts into a hopper standing in front of it.
	var eid := int(a.entities.add({"type": Machines.TYPE, "kind": "elevator", "pos": _top(site, 0, 1), "yaw": PI * 0.5, "load": {}, "mid": {}, "work": 0.0, "done": [], "w": 0.0,
		"axis": "x", "stack": Quality.make_stack("bucket_elevator", 1)}, true))
	made.append(eid)
	var lid := _piece(t, a, "plank_hopper", _top(site, 1, 1), Vector2i(1, 0), made)
	var ee := a.entities.get_entity(eid)
	t.check(Chutes.outlets(ee)[0] == Vector3i(site.x, y + 2, site.z + 1), "the elevator lets things off two blocks up")
	ee["load"] = Quality.make_stack("granite_rubble", 8)
	me["w_h"] = a.clock.hours
	Machines.step(a, eid, ee, 0.05)
	var le := a.entities.get_entity(lid)
	t.check(Machines.loaded(ee) == 0 and le["contents"][0] != null and int(le["contents"][0]["count"]) == 8,
		"turning, the elevator lifts the rubble and tips it into the hopper beside it")
	for id in [wid, cid, hid, eid, lid]:
		if not a.entities.get_entity(int(id)).is_empty():
			a.entities.remove(int(id))
	t._clear_inv()


## Taking back: a hopper gives its stacks back first, then itself; nothing extra.
static func _take_back(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var made := []
	var hid := _piece(t, a, "plank_hopper", _top(site, 0, 8), Vector2i(1, 0), made)
	var he := a.entities.get_entity(hid)
	he["contents"][0] = Quality.make_stack("stick", 5)
	t._stand(_top(site, 0, 9) + Vector3(0, 0, 0.3))
	var got := {}
	for _i in 4:
		a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
		var r: Dictionary = a.request_interact(1, {"kind": "entity", "id": hid})
		if not bool(r.get("ok", false)):
			break
		got[str(r.get("item", ""))] = int(got.get(str(r.get("item", "")), 0)) + int(r.get("count", 1))
		if a.entities.get_entity(hid).is_empty():
			break
	t.check(a.entities.get_entity(hid).is_empty(), "E takes the hopper up after its contents")
	t.check(Inventory.count_item(a.inventory(1), "stick") == 5 and Inventory.count_item(a.inventory(1), "plank_hopper") == 1, "the hopper gave back its 5 sticks and itself, no more (%s)" % str(got))
	t._clear_inv()
	var cid := _piece(t, a, "plank_chute", _top(site, 0, 8), Vector2i(1, 0), made)
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	var rc: Dictionary = a.request_interact(1, {"kind": "entity", "id": cid})
	t.check(rc.get("action", "") == "take_chute" and Inventory.count_item(a.inventory(1), "plank_chute") == 1 and a.entities.get_entity(cid).is_empty(), "E takes a chute back as one chute")
	t._clear_inv()
