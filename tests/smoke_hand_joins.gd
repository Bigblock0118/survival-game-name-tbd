extends RefCounted
## Smoke checks for putting a tool together part by part in the hands (Block,
## 2026-12-26): the notched axe head is knapped, the head in the off-hand and
## the haft in the main hand make an unfinished piece with hold R, then pitch
## in the off-hand glues it (optional) and cordage binds it into the hafted
## stone axe; the axe is no longer worked on the ground (HandAssembly). A
## found step (tests/step_finder.gd).


static func run(t) -> void:
	print("-- Tools put together part by part in the hands")
	var a: GameAuthority = t.authority
	var saved_last = a.players[1].get(CraftChoices.LAST_KEY, {}).duplicate()
	a.survival_frozen = true
	a.players[1]["skills"] = {}
	var r := GameData.recipe("hafted_stone_axe")

	# The notch is knapped into the head.
	var pat: Array = GameData.recipe("axe_head")["pattern"]
	t.check(str(pat[5]) == "...##..." and str(pat[4]) == "..####..", "the axe head's knapping outline has notches in the butt's sides (%s)" % str(pat))
	t.check(ItemDefs.item_name("stone_axe_head") == "Notched stone axe head", "the knapped head is called a notched stone axe head")
	t.check(HandAssembly.staged(r) and HandAssembly.joins(r) == [[0, 1], [2], [3]],
		"the axe joins in three parts: head to haft, then glue, then binding (%s)" % str(HandAssembly.joins(r)))

	# Not on the ground any more.
	var wp0 := Crafting.make_workpiece(_stack("stone_axe_head", 70.0), Vector3.ZERO, "ground")
	t.check(Crafting.choose(wp0, "hafted_stone_axe").contains("in your hands") and not CraftChoices.choosable(wp0, "hafted_stone_axe"),
		"the axe can't be chosen on a workpiece (\"%s\")" % Crafting.choose(wp0, "hafted_stone_axe"))
	t.check(HandAssembly.lay_refusal("stone_axe_head", "ground").contains("hold R") and HandAssembly.lay_refusal("stone_axe_head", "sandstone") == "",
		"a head isn't laid on the ground to haft, but still on a sandstone slab to grind")
	t.check(HandAssembly.lay_refusal("stick", "ground") == "", "stock with ground recipes is laid as before")

	# Head in the off-hand, haft in the main hand, a flake on the belt.
	t._clear_inv()
	var inv := a.inventory(1)
	inv["offhand"][0] = _stack("stone_axe_head", 70.0)
	inv["hotbar"][0] = _stack("haft", 60.0)
	inv["sel"] = 0
	inv["hotbar"][3] = _stack("chert_flake", 50.0)
	a.give_stack(1, _stack("spruce_pitch", 50.0))
	a.give_stack(1, _stack("cordage", 55.0))
	t.check(HandAssembly.match_recipe(a, 1) == "hafted_stone_axe", "a notched head in the off-hand and a haft in the hand make the axe")
	var p := HandAssembly.plan(a, 1, "hafted_stone_axe")
	t.check(bool(p["ok"]) and int(p["join"]) == 0 and int(p["total"]) == 4 + 2, "the first part carves the socket and seats the head: 6 swings (%s)" % str(p))
	t.check(HandAssembly.hint_text(a, 1).contains("part 1 of 3"), "the hint says it is part 1 of 3 (\"%s\")" % HandAssembly.hint_text(a, 1))
	var res := _work(t, a, 6)
	var piece = inv["hotbar"][0]
	t.check(res.has("piece") and not res.get("completed", false) and HandAssembly.is_piece(piece) and inv["offhand"][0] == null,
		"6 swings seat the head: an unfinished piece in the hand, the off-hand empty (%s)" % str(res))
	t.check(a.count_item(1, "stone_axe_head") == 0 and a.count_item(1, "haft") == 0 and a.count_item(1, "cordage") == 1 and a.count_item(1, "spruce_pitch") == 1,
		"the head and haft are used; the pitch and cordage wait")
	t.check(Inventory.label(piece).begins_with("Hafted stone axe (unfinished)") and ItemDefs.look_id(piece).begins_with("hafted_stone_axe"),
		"the piece is named and drawn as the axe it will be (%s, %s)" % [Inventory.label(piece), ItemDefs.look_id(piece)])
	t.check(HandAssembly.match_recipe(a, 1) == "" and HandAssembly.hint_text(a, 1).contains("cordage") and HandAssembly.hint_text(a, 1).contains("optional"),
		"with nothing in the off-hand the hint says what goes in next (\"%s\")" % HandAssembly.hint_text(a, 1))
	var back = bytes_to_var(var_to_bytes(piece))
	t.check(HandAssembly.is_piece(back) and Inventory.label(back) == Inventory.label(piece), "the piece survives being saved")

	# Birch tar in the off-hand glues it, though spruce pitch is in the pack.
	inv["offhand"][0] = _stack("birch_tar", 60.0)
	p = HandAssembly.plan(a, 1, "hafted_stone_axe")
	t.check(bool(p["ok"]) and int(p["join"]) == 1 and int(p["total"]) == 3, "tar in the off-hand: the glue part, 3 swings (%s)" % str(p))
	res = _work(t, a, 3)
	piece = inv["hotbar"][0]
	t.check(HandAssembly.is_piece(piece) and float(piece["piece"]["wp"].get("glued", 0.0)) == 1.15 and inv["offhand"][0] == null and a.count_item(1, "spruce_pitch") == 1,
		"the held birch tar glues it and the pitch in the pack is left (%s)" % str(piece["piece"]["wp"].get("glued", "-")))

	# Cordage in the off-hand binds it: the axe is made in the hand.
	var cord: Array = Inventory.take_item(inv, "cordage", 1)
	inv["offhand"][0] = cord[0]
	p = HandAssembly.plan(a, 1, "hafted_stone_axe")
	t.check(bool(p["ok"]) and int(p["join"]) == 2 and int(p["total"]) == 5, "cordage in the off-hand: the binding, 5 swings (%s)" % str(p))
	res = _work(t, a, 5)
	var made = inv["hotbar"][0]
	t.check(res.get("completed", false) and made != null and str(made["item"]) == "hafted_stone_axe" and inv["offhand"][0] == null and a.count_item(1, "cordage") == 0,
		"5 swings bind it and the hafted stone axe is in the hand (%s)" % str(res))
	var wp := Crafting.make_workpiece(_stack("stone_axe_head", 70.0), Vector3.ZERO, "ground")
	wp["recipe"] = "hafted_stone_axe"
	wp["taken"] = {"haft": [_stack("haft", 60.0)], "birch_tar": [_stack("birch_tar", 60.0)], "cordage": [_stack("cordage", 55.0)]}
	wp["stage_tq"] = [50.0]
	wp["glued"] = 1.15
	wp["stage"] = 4
	var ref := Crafting.output_stack(wp, {}, ToolDefs.HAND, -1.0, a.craft_mods(1), 0.0)
	t.check(absf(float(made["q"]) - float(ref["q"])) < 1.5, "part by part it comes out as the same parts would on the ground (%.1f vs %.1f)" % [float(made["q"]), float(ref["q"])])
	t.check(not a.players[1].has(HandAssembly.JOB), "the job is cleared when the axe is made")

	# The glue can be passed over: cordage straight after seating the head.
	t._clear_inv()
	inv["offhand"][0] = _stack("haft", 60.0)
	inv["hotbar"][0] = _stack("stone_axe_head", 70.0)
	inv["hotbar"][3] = _stack("chert_flake", 50.0)
	_work(t, a, 6)
	t.check(HandAssembly.is_piece(inv["hotbar"][0]), "the other way round (head in the hand, haft in the off-hand) makes the piece too")
	inv["offhand"][0] = _stack("stick", 40.0)
	t.check(HandAssembly.match_recipe(a, 1) == "", "a stick in the off-hand doesn't fit the piece")
	inv["offhand"][0] = _stack("cordage", 55.0)
	p = HandAssembly.plan(a, 1, "hafted_stone_axe")
	t.check(bool(p["ok"]) and int(p["join"]) == 2, "cordage passes over the optional glue (%s)" % str(p))
	res = _work(t, a, 5)
	t.check(res.get("completed", false) and str(inv["hotbar"][0]["item"]) == "hafted_stone_axe", "and binds the axe unglued")

	t._clear_inv()
	inv["offhand"][0] = null
	a.players[1][CraftChoices.LAST_KEY] = saved_last
	a.survival_frozen = false


## Swing `n` times (spaced past the rate limit); the last result.
static func _work(t, a: GameAuthority, n: int) -> Dictionary:
	var res := {}
	for i in n:
		t.tick(5000)
		res = a.request_hand_work(1)
	return res


static func _stack(item: String, q: float) -> Dictionary:
	var st := Quality.make_stack(item)
	st["q"] = q
	Durability.init(st)
	return st
