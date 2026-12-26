extends RefCounted
## Smoke checks for hoists (Hoists; Block, question 1740, 2026-12-21: a
## hoist with a hook, a second pulley doubles the lift): the item, hanging
## a pulley under a ledge (and the refusals), goods on the hook, hauling up
## and letting down, the lift limit, a block and tackle, hooking and
## unhooking a log, the hint, the model, and taking it down; hauling
## counting as work (question 1747); a pole tripod on open ground and over
## a pit (question 1746).


static func run(t, site: Vector3i) -> void:
	print("-- Hoists: hang, hook, haul, tackle")
	var a: GameAuthority = t.authority
	a.survival_frozen = true
	t._clear_inv()
	a.players[1]["sneak"] = false
	_data(t)
	var ground_y := float(site.y + 1)
	# A stone overhang 3 m up (a block hanging in the air will do), and a low one 1 m up.
	var high := Vector3i(site.x, site.y + 4, site.z)
	var low := Vector3i(site.x + 3, site.y + 2, site.z)
	var was := {}
	for b in [high, low]:
		was[b] = a.world.get_block(b.x, b.y, b.z)
		a.world.set_block(b.x, b.y, b.z, VoxelDefs.GRANITE)
	t._stand(Vector3(site.x + 0.25, ground_y, site.z + 1.2))
	var under := _under(high)
	var id := _hang(t, a, under, low, high, ground_y, site)
	if id > 0:
		_goods(t, a, id, ground_y)
		_partial_goods(t, a, id)
		_tackle_and_log(t, a, id, ground_y, site)
		_hint_and_model(t, a, id, under)
		_take_down(t, a, id)
	for b in was:
		a.world.set_block(b.x, b.y, b.z, int(was[b]))
	_tripod(t, a, site)
	a.players[1]["sneak"] = false
	t._clear_inv()


static func _under(b: Vector3i) -> Dictionary:
	return {"kind": "voxel", "micro": Vector3i(b.x * 2, b.y * 2, b.z * 2), "normal": Vector3i(0, -1, 0), "position": Vector3(b.x + 0.25, b.y, b.z + 0.25)}


static func _data(t) -> void:
	t.check(GameData.has_item(Hoists.ITEM) and VoxelItems.has_model(Hoists.ITEM), "a pulley block is an item with a voxel ground model")
	var r: Dictionary = GameData.recipes().get(Hoists.ITEM, {})
	t.check(str(r.get("input", "")) == "plank" and str(r.get("output", "")) == Hoists.ITEM, "a pulley block is carved from planks")
	t.check(Systems.owns(Hoists.TYPE) and Systems.of(Hoists.TYPE).has("work") and Systems.of(Hoists.TYPE).has("restyle"), "the hoist is a registered placed system you haul by holding the left button")


static func _hang(t, a: GameAuthority, under: Dictionary, low: Vector3i, high: Vector3i, ground_y: float, site: Vector3i) -> int:
	t._clear_inv()
	a.give(1, Hoists.ITEM, 1)
	t._select(Hoists.ITEM)
	t.check(RightClick.sends(a, 1, Hoists.ITEM, under), "a pulley block right-clicked under a ledge is sent to the authority")
	var r: Dictionary = a.request_place(1, "", under)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("rope"), "without a rope it says to carry one (%s)" % r.get("reason", ""))
	a.give(1, Hoists.ROPE, 1)
	var top := {"kind": "voxel", "micro": Vector3i(high.x * 2, high.y * 2 + 1, high.z * 2), "normal": Vector3i(0, 1, 0), "position": Vector3(high.x + 0.25, high.y + 1, high.z + 0.25)}
	r = a.request_place(1, "", top)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("tripod"), "on top of a block with no ground round it for a tripod's legs it says so (%s)" % r.get("reason", ""))
	t._stand(Vector3(low.x + 0.25, ground_y, low.z + 1.2))
	r = a.request_place(1, "", _under(low))
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("Too low"), "1 m up is too low to hoist anything (%s)" % r.get("reason", ""))
	t._stand(Vector3(site.x + 0.25, ground_y, site.z + 1.2))
	r = a.request_place(1, "", under)
	t.check(r.get("action", "") == "hang_hoist", "with a rope, it hangs under the ledge (%s)" % r.get("reason", r.get("action", "")))
	if r.get("action", "") != "hang_hoist":
		return -1
	var e := a.entities.get_entity(int(r["id"]))
	var p: Vector3 = e["pos"]
	t.check(p.distance_to(Vector3(high.x + 0.25, high.y, high.z + 0.25)) < 0.01 and absf(float(e["bottom"]) - ground_y) < 0.01 and absf(float(e["hook"]) - ground_y) < 0.01,
		"the pulley hangs at the underside and the hook rests on the ground (%s, %.2f)" % [p, float(e["bottom"])])
	t.check(a.count_item(1, Hoists.ITEM) == 0 and a.count_item(1, Hoists.ROPE) == 0 and Hoists.pulleys(e) == 1, "it takes the pulley block and a rope")
	var again := Hoists.plan(a.world, under, a.entities)
	t.check(not again["ok"] and str(again["why"]).contains("already"), "a second hoist can't hang in the same spot")
	return int(r["id"])


static func _pulls(t, a: GameAuthority, id: int, n: int) -> Dictionary:
	var r := {}
	for i in n:
		t.tick(ceili(float(Hoists.cfg()["pull_s"]) * 1000.0) + 1)   # pulls are paced like swings
		r = a.request_swing(1, {"kind": "entity", "id": id})
	return r


static func _goods(t, a: GameAuthority, id: int, ground_y: float) -> void:
	var e := a.entities.get_entity(id)
	t._clear_inv()
	a.give(1, "hewn_beam", 1)
	t._select("hewn_beam")
	var tgt := {"kind": "entity", "id": id}
	t.check(RightClick.sends(a, 1, "hewn_beam", tgt), "goods right-clicked onto the hoist are sent to the authority")
	var r: Dictionary = a.request_place(1, "", tgt)
	t.check(r.get("action", "") == "hook_goods" and (e["goods"] as Array).size() == 1 and a.count_item(1, "hewn_beam") == 0,
		"right-clicking a beam onto the hoist hangs it on the hook (%s)" % r.get("reason", r.get("action", "")))
	# Haul it up: one pull is haul_mps over a pull, so 2.2 m takes 11 pulls.
	var c := Hoists.cfg()
	var step := float(c["haul_mps"]) * float(c["pull_s"])
	a.players[1]["active_until"] = -1.0
	r = _pulls(t, a, id, 1)
	t.check(r.get("action", "") == "haul" and absf(float(e["hook"]) - (ground_y + step)) < 0.001, "holding the left button on the rope hauls the hook up a step a pull (%.2f)" % float(e["hook"]))
	t.check(float(a.players[1]["active_until"]) > a.clock.hours and float(Survival.cfg("activity")["work"]) >= float(Survival.cfg("activity")["sprint"]),
		"each pull counts as work for the meters, at least as tiring as sprinting (question 1747)")
	r = _pulls(t, a, id, 20)
	t.check(absf(float(e["hook"]) - Hoists.top_of(e)) < 0.001 and not r.get("ok", true) and str(r.get("reason", "")).contains("up at the pulley"),
		"it stops just under the pulley (%.2f; %s)" % [float(e["hook"]), r.get("reason", "")])
	# Too heavy: more than lift_kg won't come up.
	a.players[1]["sneak"] = true
	_pulls(t, a, id, 30)
	a.players[1]["sneak"] = false
	t.check(Hoists.at_bottom(e), "sneaking, the left button lets the hook down to the ground")
	var heavy := Quality.make_stack("hewn_beam", 1)
	heavy["count"] = ceili(Hoists.lift_kg(e) / Inventory.unit_weight("hewn_beam"))
	(e["goods"] as Array).append(heavy)
	r = _pulls(t, a, id, 1)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("heavy") and Hoists.at_bottom(e), "more than it lifts stays on the ground (%s)" % r.get("reason", ""))
	(e["goods"] as Array).pop_back()
	a.give(1, "hewn_beam", 1)
	t._select("hewn_beam")
	var over := Quality.make_stack("hewn_beam", 1)
	over["count"] = ceili(Hoists.lift_kg(e) / Inventory.unit_weight("hewn_beam"))
	(e["goods"] as Array).append(over)
	r = a.request_place(1, "", tgt)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("Too heavy") and a.count_item(1, "hewn_beam") == 1, "hanging on more than it lifts is refused (%s)" % r.get("reason", ""))
	(e["goods"] as Array).pop_back()
	# Up again and take it off at the top (still in reach from the ground under a 3 m ledge).
	_pulls(t, a, id, 20)
	t._clear_inv()
	r = a.request_interact(1, {"kind": "entity", "id": id})
	t.check(r.get("action", "") == "unhook_goods" and a.count_item(1, "hewn_beam") == 1 and (e["goods"] as Array).is_empty(), "E at the hook takes the beam off (%s)" % r.get("reason", r.get("action", "")))
	a.players[1]["sneak"] = true
	_pulls(t, a, id, 30)
	a.players[1]["sneak"] = false


## With room for only one stick, the exact remaining species drop at
## the player's feet; the hook is emptied only once.
static func _partial_goods(t, a: GameAuthority, id: int) -> void:
	t._clear_inv()
	var mixed := Gathering.stack_of("stick", "pine", "seasoned", 1)
	Bundles.merge(mixed, Gathering.stack_of("stick", "oak", "seasoned", 3), 3)
	var inv := a.inventory(1)
	for addr in Inventory.addresses(inv):
		if Inventory.area_of(addr) in GroundSpots.PULL_AREAS:
			Inventory._put(inv, addr, Quality.make_stack("bone", Inventory.stack_limit("bone")))
	inv["hotbar"][0] = Gathering.stack_of("stick", "pine", "seasoned", Inventory.stack_limit("stick") - 1)
	var e := a.entities.get_entity(id)
	(e["goods"] as Array).append(mixed)
	var before := a.entities.next_id
	var r := a.request_interact(1, {"kind": "entity", "id": id})
	var drop := a.entities.get_entity(before)
	t.check(r.get("action", "") == "unhook_goods" and (e["goods"] as Array).is_empty() and int(drop.get("count", 0)) == 3,
		"unhooking with only one free stick slot drops the other three")
	t.check(not drop.is_empty() and Bundles.kinds(drop) == {"oak/seasoned": 3} and Bundles.kinds(inv["hotbar"][0]) == {"pine/seasoned": Inventory.stack_limit("stick")},
		"partial hoist recovery preserves the exact wood species")
	a.entities.remove(before)
	t._clear_inv()


static func _tackle_and_log(t, a: GameAuthority, id: int, ground_y: float, site: Vector3i) -> void:
	var e := a.entities.get_entity(id)
	var single := Hoists.lift_kg(e)
	t._clear_inv()
	a.give(1, Hoists.ITEM, 1)
	t._select(Hoists.ITEM)
	var r: Dictionary = a.request_place(1, "", {"kind": "entity", "id": id})
	t.check(r.get("action", "") == "add_pulley" and Hoists.pulleys(e) == 2 and absf(Hoists.lift_kg(e) - single * float(Hoists.cfg()["tackle_mult"])) < 0.01,
		"a second pulley block makes a block and tackle that lifts twice the weight (%s)" % r.get("reason", r.get("action", "")))
	t._clear_inv()
	# A log too heavy even for the tackle stays where it is.
	var hp := Hoists.hook_point(e)
	var big := a.entities.add({"type": "log", "species": "oak", "pos": hp + Vector3(-1.5, 0.3, 0.5), "dir": Vector3(1, 0, 0), "length": 3.0, "radius": 0.3, "condition": "green"}, true)
	r = a.request_interact(1, {"kind": "entity", "id": id})
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("too heavy") and not a.entities.get_entity(big).is_empty(), "a big green log is too heavy to hook (%s)" % r.get("reason", ""))
	a.entities.remove(big)
	var lid := a.entities.add({"type": "log", "species": "pine", "pos": hp + Vector3(-0.5, 0.15, 0.5), "dir": Vector3(1, 0, 0), "length": 1.0, "radius": 0.15, "condition": "seasoned"}, true)
	r = a.request_interact(1, {"kind": "entity", "id": id})
	t.check(r.get("action", "") == "hook_log" and e.has("log") and a.entities.get_entity(lid).is_empty(), "E at the hook slings the log lying beside it (%s)" % r.get("reason", r.get("action", "")))
	var step := float(Hoists.cfg()["haul_mps"]) * float(Hoists.cfg()["pull_s"]) / float(Hoists.cfg()["tackle_mult"])
	_pulls(t, a, id, 4)
	t.check(absf(float(e["hook"]) - (ground_y + step * 4.0)) < 0.001, "with the tackle each pull lifts half as far (%.2f)" % float(e["hook"]))
	r = a.request_interact(1, {"kind": "entity", "id": id})
	var back := {}
	for o in a.entities.near(a.players[1]["pos"], 3.0, "log"):
		back = o
	t.check(r.get("action", "") == "unhook_log" and not e.has("log") and not back.is_empty() and absf(float(back.get("length", 0.0)) - 1.0) < 0.01,
		"E unhooks the log and lays it down by you (%s)" % r.get("reason", r.get("action", "")))
	if not back.is_empty():
		a.entities.remove(int(back["id"]))
	a.players[1]["sneak"] = true
	_pulls(t, a, id, 30)
	a.players[1]["sneak"] = false


static func _hint_and_model(t, a: GameAuthority, id: int, under: Dictionary) -> void:
	var e := a.entities.get_entity(id)
	var c := HintCtx.new()
	c.bind(a, a.entities, a.world, a.clock, 1)
	c.look({"kind": "entity", "id": id}, a.players[1]["pos"], false)
	var b := HintBox.new()
	HoistHints.fill(c, e, b)
	var txt := str(b.acts)
	t.check(b.title.contains("tackle") and txt.contains("Haul the hook up") and txt.contains("Take the hoist down"), "the target box says how to haul and what E does (%s)" % txt)
	var line = HoistHints.rmb(c, under, Quality.make_stack(Hoists.ITEM), Hoists.ITEM, "pulley block")
	t.check(line is Array and str(line[1]).contains("already"), "a pulley aimed where one hangs says so (%s)" % [line])
	var m := HoistVoxels.pulley_mesh()
	t.check(m != null and m.get_surface_count() > 0 and HoistVoxels.pulley_mesh() == m, "the pulley has a shared voxel model")
	var box := Hoists.aabb(e)
	t.check(box.has_point(Hoists.hook_point(e) + Vector3(0, 0.2, 0)) and box.size.x < 0.7, "its aiming box is the rope from the pulley down to the ground")


static func _take_down(t, a: GameAuthority, id: int) -> void:
	t._clear_inv()
	var recovery = load("res://tests/smoke_no_free_items.gd")
	var prior: Dictionary = recovery.snapshot(a)
	var r: Dictionary = a.request_interact(1, {"kind": "entity", "id": id})
	recovery.returned(t, a, prior, {Hoists.ITEM: 2, Hoists.ROPE: 1}, "hoists")
	t.check(r.get("action", "") == "take_hoist" and a.entities.get_entity(id).is_empty() and a.count_item(1, Hoists.ITEM) == 2 and a.count_item(1, Hoists.ROPE) == 1,
		"with nothing on the hook, E takes the hoist down: both pulleys and the rope back (%s)" % r.get("reason", r.get("action", "")))


## A pole tripod (Block, question 1746): on a stone pad of its own, stood
## on open ground, then over a pit at the pad's edge.
static func _tripod(t, a: GameAuthority, site: Vector3i) -> void:
	var cx := site.x + 8
	var cz := site.z
	var was := {}
	for bx in range(cx - 2, cx + 3):
		for bz in range(cz - 3, cz + 3):
			for by in range(site.y - 2, site.y + 6):
				was[Vector3i(bx, by, bz)] = a.world.get_block(bx, by, bz)
				a.world.set_block(bx, by, bz, VoxelDefs.GRANITE if by <= site.y else VoxelDefs.AIR)
	var ground_y := float(site.y + 1)
	var top := {"kind": "voxel", "micro": Vector3i(cx * 2, site.y * 2 + 1, cz * 2), "normal": Vector3i(0, 1, 0), "position": Vector3(cx + 0.5, ground_y, cz + 0.5)}
	t._stand(Vector3(cx + 0.5, ground_y, cz + 2.2))
	t._clear_inv()
	a.give(1, Hoists.ITEM, 1)
	a.give(1, Hoists.ROPE, 1)
	t._select(Hoists.ITEM)
	var r: Dictionary = a.request_place(1, "", top)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("poles"), "on the ground without poles it says to carry three and a lashing (%s)" % r.get("reason", ""))
	var n := int(Hoists.tripod_cfg()["poles"])
	a.give(1, Hoists.POLE, n)
	a.give(1, Hoists.LASHING, 1)
	t._select(Hoists.ITEM)
	var c := HintCtx.new()
	c.bind(a, a.entities, a.world, a.clock, 1)
	var line = HoistHints.rmb(c, top, Quality.make_stack(Hoists.ITEM), Hoists.ITEM, "pulley block")
	t.check(line is Array and str(line[1]).contains("tripod") and bool(line[2]), "aimed at the ground, the right-click line offers a tripod (%s)" % [line])
	r = a.request_place(1, "", top)
	t.check(r.get("action", "") == "hang_hoist", "with three poles and a lashing it stands a tripod and hangs the pulley from it (%s)" % r.get("reason", r.get("action", "")))
	if r.get("action", "") != "hang_hoist":
		_restore(a, was)
		return
	var id := int(r["id"])
	var e := a.entities.get_entity(id)
	var feet: Array = (e.get("tripod", {}) as Dictionary).get("feet", [])
	var on_ground := feet.size() == 3
	for f in feet:
		on_ground = on_ground and absf((f as Vector3).y - ground_y) < 0.01 and Vector2((f as Vector3).x - (cx + 0.5), (f as Vector3).z - (cz + 0.5)).length() > 0.8
	var p: Vector3 = e["pos"]
	t.check(on_ground and absf(p.x - (cx + 0.5)) < 0.01 and absf(p.y - (ground_y + float(Hoists.tripod_cfg()["apex_m"]))) < 0.01 and absf(float(e["bottom"]) - ground_y) < 0.01,
		"its three legs stand on the ground round the spot, the pulley hangs at the lashing, the hook rests in the middle (%s)" % p)
	t.check(a.count_item(1, Hoists.POLE) == 0 and a.count_item(1, Hoists.LASHING) == 0 and a.count_item(1, Hoists.ROPE) == 0, "it takes the poles, the lashing and the rope")
	a.give(1, "hewn_beam", 1)
	t._select("hewn_beam")
	r = a.request_place(1, "", {"kind": "entity", "id": id})
	_pulls(t, a, id, 4)
	t.check(r.get("action", "") == "hook_goods" and float(e["hook"]) > ground_y + 0.5, "goods hang on its hook and haul up like any hoist (%.2f)" % float(e["hook"]))
	a.players[1]["sneak"] = true
	_pulls(t, a, id, 30)
	a.players[1]["sneak"] = false
	a.request_interact(1, {"kind": "entity", "id": id})
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	root.add_child(mi)
	HoistVoxels.mesh_hook(null, e, root, mi, null)
	t.check(root.get_node_or_null("leg_2") != null and root.get_node_or_null("lashing") != null, "the model draws the three legs and the lashing")
	root.free()
	t._clear_inv()
	r = a.request_interact(1, {"kind": "entity", "id": id})
	t.check(r.get("action", "") == "take_hoist" and a.count_item(1, Hoists.POLE) == n and a.count_item(1, Hoists.LASHING) == 1 and a.count_item(1, Hoists.ROPE) == 1,
		"taking it down gives the poles and the lashing back with the pulley and rope (%s)" % r.get("reason", r.get("action", "")))
	# Over a pit: a hole a block across and two deep just past the spot aimed at.
	for by in [site.y - 1, site.y]:
		a.world.set_block(cx, by, cz - 1, VoxelDefs.AIR)
	a.give(1, Hoists.ITEM, 1)
	t._select(Hoists.ITEM)
	r = a.request_place(1, "", top)
	t.check(r.get("action", "") == "hang_hoist", "aimed at the edge of a pit it stands the tripod over the pit (%s)" % r.get("reason", r.get("action", "")))
	if r.get("action", "") == "hang_hoist":
		var pe := a.entities.get_entity(int(r["id"]))
		var pp: Vector3 = pe["pos"]
		t.check(absf(pp.x - (cx + 0.5)) < 0.01 and absf(pp.z - (cz - 0.5)) < 0.01 and absf(float(pe["bottom"]) - (ground_y - 2.0)) < 0.01,
			"its middle is over the pit and the hook goes down to the pit's floor (%s, %.2f)" % [pp, float(pe["bottom"])])
		a.request_interact(1, {"kind": "entity", "id": int(r["id"])})
		if not a.entities.get_entity(int(r["id"])).is_empty():
			a.entities.remove(int(r["id"]))
	_restore(a, was)
	t._clear_inv()


static func _restore(a: GameAuthority, was: Dictionary) -> void:
	for b in was:
		a.world.set_block(b.x, b.y, b.z, int(was[b]))
