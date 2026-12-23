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
	p["pos"] = saved_pos
