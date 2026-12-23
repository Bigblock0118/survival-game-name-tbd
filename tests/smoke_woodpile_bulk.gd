extends RefCounted
## Smoke checks for Shift with right-click on a woodpile (Block, question 2316,
## 2026-12-22): a plain right-click stacks one piece, Shift stacks as much of
## the held stack as fits under the pile's weight, and the rest stays in the
## hand. Own file so parallel branches don't collide in smoke_test.gd; run
## from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Woodpile: Shift with right-click stacks as much as fits")
	var a: GameAuthority = t.authority
	var p: Dictionary = a.players[1]
	var saved_pos: Vector3 = p["pos"]
	var at := Vector3(site.x + 0.5, a.world.ground_height_at(site.x + 0.5, site.z + 0.5, site.y + 4.0), site.z + 0.5)
	p["pos"] = at + Vector3(1.2, 0, 0)
	var wid := a.entities.add(Woodpiles.make_pile(at), true)
	var pile: Dictionary = a.entities.get_entity(wid)

	t._clear_inv()
	a.give_stack(1, Gathering.stack_of("stick", "birch", "deadwood", 10))
	t._select("stick")
	var r := a.request_place(1, "", {"kind": "entity", "id": wid})
	t.check(r.get("ok", false) and Woodpiles.piece_count(pile) == 1 and a.count_item(1, "stick") == 9, "a plain right-click stacks one stick (%s)" % r.get("reason", ""))
	r = a.request_place(1, "", {"kind": "entity", "id": wid, "lay": true})
	t.check(r.get("ok", false) and int(r.get("count", 0)) == 9 and Woodpiles.piece_count(pile) == 10 and t._addr_of("stick") == "",
		"Shift with right-click stacks the other nine at once (%s)" % r.get("reason", r.get("count", "")))
	var stacks: Array = pile["stacks"]
	t.check(stacks.size() == 1 and int(stacks[0]["count"]) == 10 and str(stacks[0]["state"]["parts"][0]["material"]) == "birch",
		"the ten sticks keep their wood and lie as one stack")

	# Near full: only what fits goes on, and the rest stays in the hand.
	var billet := Inventory.unit_weight("billet")
	while Woodpiles.weight(pile) + billet <= Woodpiles.max_kg():
		Woodpiles._put(pile, Gathering.stack_of("billet", "birch", "seasoned", 1))
	var unit := Inventory.unit_weight("stick")
	var room := int(floor((Woodpiles.max_kg() - Woodpiles.weight(pile)) / unit + 0.0001))
	t.check(room >= 1 and room + 3 <= int(GameData.item("stick").get("stack", 99)), "the test pile has room for a few sticks (%d)" % room)
	a.give_stack(1, Gathering.stack_of("stick", "birch", "deadwood", room + 3))
	t._select("stick")
	var heard: Array[String] = []
	var listen := func(who: int, line: String) -> void:
		if who == 1:
			heard.append(line)
	a.feedback.connect(listen)
	r = a.request_place(1, "", {"kind": "entity", "id": wid, "lay": true})
	a.feedback.disconnect(listen)
	t.check(r.get("ok", false) and int(r.get("count", 0)) == room and a.count_item(1, "stick") == 3
		and Woodpiles.weight(pile) <= Woodpiles.max_kg() + 0.0001,
		"a nearly full pile takes the %d that fit and leaves 3 in the hand (%s)" % [room, r.get("count", r.get("reason", ""))])
	t.check(not heard.is_empty() and heard[-1].contains("full"), "and says the pile is full")
	r = a.request_place(1, "", {"kind": "entity", "id": wid, "lay": true})
	t.check(not r.get("ok", true) and a.count_item(1, "stick") == 3, "a full pile refuses more without taking any")

	a.entities.remove(wid)
	t._clear_inv()
	_regressions(t, site, at)
	p["pos"] = saved_pos


## Exercise real authority requests, including a client whose list is stale,
## a partial mixed-bundle transfer through several slots, and both paths
## into a woodpile that is being made into a charcoal clamp.
static func _regressions(t, site: Vector3i, at: Vector3) -> void:
	var a: GameAuthority = t.authority
	var first := 901
	var second := 902
	a.add_player(first, at + Vector3(1.2, 0, 0))
	a.add_player(second, at + Vector3(1.2, 0, 0))
	var id := a.entities.add(Woodpiles.make_pile(at))
	var pile := a.entities.get_entity(id)

	# Both sides of a one-piece split must keep their actual species and quality.
	Woodpiles._put(pile, Gathering.stack_of("stick", "birch", "green", 1))
	Woodpiles._put(pile, Gathering.stack_of("stick", "oak", "green", 1))
	var row := Woodpiles.selection_key(pile["stacks"][0])
	var r := a.request_woodpile_take(first, id, 0, row, 1)
	var taken: Dictionary = Inventory.get_slot(a.inventory(first), "hotbar:0")
	t.check(r.get("ok", false) and Bundles.kinds(taken) == {"birch/green": 1}
		and Bundles.kinds(pile["stacks"][0]) == {"oak/green": 1}
		and is_equal_approx(float(taken["q"]), Bundles.kind_q("stick", "birch/green"))
		and is_equal_approx(float(pile["stacks"][0]["q"]), Bundles.kind_q("stick", "oak/green")),
		"taking one mixed stick preserves both species and their quality")
	a.entities.remove(id)

	# One operation can span two partially full slots. The second slot must
	# continue the prefix already moved, not start with another species.
	a.players[first]["inv"] = Inventory.create()
	var inv := a.inventory(first)
	var limit := Inventory.stack_limit("stick")
	for i in Inventory.hotbar_size(inv):
		inv["hotbar"][i] = Quality.make_stack("chert_flake")
	inv["hotbar"][0] = Gathering.stack_of("stick", "hazel", "green", limit - 6)
	inv["hotbar"][1] = Gathering.stack_of("stick", "hazel", "green", limit - 2)
	id = a.entities.add(Woodpiles.make_pile(at))
	pile = a.entities.get_entity(id)
	Woodpiles._put(pile, Gathering.stack_of("stick", "birch", "green", 1))
	Woodpiles._put(pile, Gathering.stack_of("stick", "oak", "green", 10))
	Woodpiles._put(pile, Gathering.stack_of("stick", "pine", "green", 9))
	var original := Bundles.kinds(pile["stacks"][0])
	row = Woodpiles.selection_key(pile["stacks"][0])
	r = a.request_woodpile_take(first, id, 0, row, -1)
	var before := {"hazel/green": 2 * limit - 8}
	var now := Bundles.plus(Bundles.kinds(inv["hotbar"][0]), Bundles.kinds(inv["hotbar"][1]))
	var moved := Bundles.minus(now, before)
	t.check(int(r.get("count", 0)) == 8 and moved == {"birch/green": 1, "oak/green": 7}
		and Bundles.plus(moved, Bundles.kinds(pile["stacks"][0])) == original,
		"Take all with room for only 8 in two slots conserves the exact tally (%s + %s)" % [moved, Bundles.kinds(pile["stacks"][0])])
	var remaining := Woodpiles.selection_key(pile["stacks"][0])
	r = a.request_woodpile_take(first, id, 0, remaining, -1)
	t.check(not r.get("ok", true) and Woodpiles.selection_key(pile["stacks"][0]) == remaining,
		"with no room, an untouched mixed stack stays on the pile")
	a.entities.remove(id)

	# Player one clicks an old dry row after player two takes its last piece.
	# The same index now points at green wood of the same item ID.
	a.players[first]["inv"] = Inventory.create()
	id = a.entities.add(Woodpiles.make_pile(at))
	pile = a.entities.get_entity(id)
	Woodpiles._put(pile, Gathering.stack_of("stick", "oak", "seasoned", 1))
	Woodpiles._put(pile, Gathering.stack_of("stick", "oak", "green", 2))
	row = Woodpiles.selection_key(pile["stacks"][0])
	r = a.request_woodpile_take(second, id, 0, row, 1)
	t.check(r.get("ok", false) and a.count_item(second, "stick") == 1, "the second player takes the last seasoned stick")
	r = a.request_woodpile_take(first, id, 0, row, 1)
	t.check(not r.get("ok", true) and r.get("reason", "").contains("changed") and a.count_item(first, "stick") == 0
		and Woodpiles.piece_count(pile) == 2, "a stale dry row cannot take green wood of the same item")
	row = Woodpiles.selection_key(pile["stacks"][0])
	pile["stacks"][0]["cure"] = 0.1
	t.check(Woodpiles.selection_key(pile["stacks"][0]) == row
		and Woodpiles.selection_key(bytes_to_var(var_to_bytes(pile["stacks"][0]))) == row,
		"normal seasoning progress and replica serialization do not invalidate a row")
	r = a.request_woodpile_take(first, id, 0, row, 1)
	t.check(r.get("ok", false) and a.count_item(first, "stick") == 1 and Woodpiles.piece_count(pile) == 1,
		"the refreshed green row can be selected")
	r = a.request_woodpile_take(first, id, 0, row, 1)
	t.check(not r.get("ok", true) and Woodpiles.piece_count(pile) == 1, "a stale count is also refused")
	r = a.request_take_up(first, {"kind": "entity", "id": id})
	t.check(r.get("ok", false) and a.entities.get_entity(id).is_empty() and a.count_item(first, "stick") == 2,
		"hold E still takes the remaining wood and removes the empty pile")

	# The nearby bare-ground route used to bypass Charcoal.use.
	a.players[first]["inv"] = Inventory.create()
	a.give_stack(first, Gathering.stack_of("firewood", "oak", "green", 3))
	var top: Dictionary = t._top_target(site)
	var mc: Vector3i = top["micro"]
	var c := GameAuthority.micro_center(mc)
	var pile_pos := Vector3(c.x, (mc.y + 1) * VoxelDefs.MICRO_SIZE, c.z) + Vector3(0.5, 0, 0)
	id = a.entities.add(Woodpiles.make_pile(pile_pos))
	pile = a.entities.get_entity(id)
	Woodpiles._put(pile, Gathering.stack_of("firewood", "oak", "green", 1))
	pile["cover"] = ["loose_dirt"]
	r = a.request_place(first, "hotbar:0", {"kind": "entity", "id": id})
	t.check(not r.get("ok", true) and r.get("reason", "").contains("charcoal"), "a covered pile refuses direct stacking")
	r = a.request_place(first, "hotbar:0", top)
	t.check(not r.get("ok", true) and r.get("reason", "").contains("charcoal")
		and Woodpiles.piece_count(pile) == 1 and a.count_item(first, "firewood") == 3,
		"nearby ground cannot bypass the covered pile (%s)" % r.get("reason", ""))
	pile.erase("cover")
	pile["lit_h"] = 0.0
	r = a.request_place(first, "hotbar:0", top)
	t.check(not r.get("ok", true) and r.get("reason", "").contains("charcoal")
		and Woodpiles.piece_count(pile) == 1 and a.count_item(first, "firewood") == 3, "a lit clamp also refuses nearby ground stacking")
	pile.erase("lit_h")
	r = a.request_place(first, "hotbar:0", top)
	t.check(r.get("ok", false) and Woodpiles.piece_count(pile) == 2 and a.count_item(first, "firewood") == 2,
		"nearby ground can still stack wood on an ordinary pile (%s)" % r.get("reason", ""))
	a.entities.remove(id)
	a.players.erase(first)
	a.players.erase(second)


## The real ENet smoke test calls this after the client has joined: check
## that the row key survives forwarding, the host refuses a stale request,
## and a refreshed request updates both inventories and piles.
static func coop(t, cauth: ReplicaAuthority, nets: Array, apis: Array, pid: int, results: Array) -> void:
	var a: GameAuthority = t.authority
	var at := ((a.players[pid]["pos"] as Vector3) + (a.players[1]["pos"] as Vector3)) * 0.5
	var saved_host := a.inventory(1)
	var saved_guest := a.inventory(pid)
	a.players[1]["inv"] = Inventory.create()
	a.players[pid]["inv"] = Inventory.create()
	a.inventory_changed.emit(1)
	a.inventory_changed.emit(pid)
	var id := a.entities.add(Woodpiles.make_pile(at))
	var pile := a.entities.get_entity(id)
	Woodpiles._put(pile, Gathering.stack_of("stick", "oak", "seasoned", 1))
	Woodpiles._put(pile, Gathering.stack_of("stick", "oak", "green", 2))
	a.entities.changed(id)
	t._coop_settle(nets, apis)
	var client_pile := cauth.entities.get_entity(id)
	t.check(not client_pile.is_empty() and client_pile.get("stacks", []).size() == 2, "co-op: guest sees both rows of the shared woodpile")
	if not client_pile.is_empty() and client_pile.get("stacks", []).size() == 2:
		var old_row := Woodpiles.selection_key(client_pile["stacks"][0])
		var host_take := a.request_woodpile_take(1, id, 0, Woodpiles.selection_key(pile["stacks"][0]), 1)
		t.check(host_take.get("ok", false), "co-op: host takes the last dry piece before the guest")
		var n0 := results.size()
		cauth.request_woodpile_take(pid, id, 0, old_row, 1)
		var answered: bool = t._coop_pump(nets, apis, func(): return results.size() > n0)
		t._coop_settle(nets, apis)
		t.check(answered and results[-1][0] == "request_woodpile_take" and not results[-1][1].get("ok", true)
			and a.count_item(pid, "stick") == 0 and cauth.count_item(pid, "stick") == 0,
			"co-op: guest's delayed dry row is refused by the real host")
		client_pile = cauth.entities.get_entity(id)
		if not client_pile.is_empty() and not client_pile.get("stacks", []).is_empty():
			var current_row := Woodpiles.selection_key(client_pile["stacks"][0])
			n0 = results.size()
			cauth.request_woodpile_take(pid, id, 0, current_row, 1)
			answered = t._coop_pump(nets, apis, func(): return results.size() > n0)
			t._coop_settle(nets, apis)
			client_pile = cauth.entities.get_entity(id)
			t.check(answered and results[-1][1].get("ok", false) and a.count_item(pid, "stick") == 1
				and cauth.count_item(pid, "stick") == 1 and Woodpiles.piece_count(pile) == 1
				and not client_pile.is_empty() and Woodpiles.piece_count(client_pile) == 1,
				"co-op: a refreshed row transfers exactly one piece on the host and guest")
		else:
			t.check(false, "co-op: guest receives the remaining green row")
	a.entities.remove(id)
	a.players[1]["inv"] = saved_host
	a.players[pid]["inv"] = saved_guest
	a.inventory_changed.emit(1)
	a.inventory_changed.emit(pid)
	t._coop_settle(nets, apis)
