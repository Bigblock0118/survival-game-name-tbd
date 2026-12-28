extends RefCounted
## Smoke checks for saying why a try did nothing (CraftWhy; Block,
## 2026-12-28): hold R when the two hands join nothing, and a right click with
## something that has no right-click use. A found step (tests/step_finder.gd).


static func run(t) -> void:
	print("-- A failed try says what is missing")
	var a: GameAuthority = t.authority
	var frozen := a.survival_frozen
	a.survival_frozen = true
	var said: Array[String] = []
	var hear := func(pid: int, text: String):
		if pid == 1:
			said.append(text)
	a.feedback.connect(hear)
	t._clear_inv()
	var inv := a.inventory(1)
	inv["sel"] = 0

	t.check(CraftWhy.hands(a, 1) == CraftWhy.HANDS_EMPTY, "empty hands: hold R says what it is for")

	inv["hotbar"][0] = _stack("haft")
	var s := CraftWhy.hands(a, 1)
	t.check(s.contains("in your other hand (F)") and s.contains("stone axe head"), "a haft alone names what goes in the other hand (\"%s\")" % s)
	inv["hotbar"][3] = _stack("stone_axe_head")
	s = CraftWhy.hands(a, 1)
	t.check(s.find("notched stone axe head") >= 0 and s.find("notched stone axe head") < s.find("ground"), "the part you carry is named first (\"%s\")" % s)
	inv["hotbar"][3] = null

	inv["hotbar"][0] = null
	inv["offhand"][0] = _stack("stone_axe_head")
	s = CraftWhy.hands(a, 1)
	t.check(s == "The notched stone axe head needs the axe haft in your other hand (F) to make the hafted stone axe.", "the off-hand part alone says what it needs (\"%s\")" % s)

	inv["hotbar"][0] = _stack("chert_flake")
	inv["offhand"][0] = _stack("haft")
	s = CraftWhy.hands(a, 1)
	t.check(s.begins_with("The axe haft doesn't join with the sharp flake.") and s.contains("needs the stick"), "a wrong pair says so and what would join (\"%s\")" % s)

	# Pressing R reaches the player through the authority.
	t.tick(5000)
	said.clear()
	var res := a.request_hand_work(1)
	t.check(not res.get("ok", false) and said == [s], "hold R says it on screen (%s)" % str(said))

	inv["hotbar"][0] = _stack("hafted_stone_axe")
	inv["offhand"][0] = null
	said.clear()
	res = a.request_hand_work(1)
	t.check(CraftWhy.hands(a, 1) == "" and said.is_empty(), "a tool on its own says nothing")

	# An unfinished piece says what it wants next.
	var piece := _stack(HandAssembly.PIECE)
	piece["piece"] = {"rid": "hafted_stone_axe", "next": 1, "wp": Crafting.make_workpiece(_stack("stone_axe_head"), Vector3.ZERO, "ground")}
	inv["hotbar"][0] = piece
	s = CraftWhy.hands(a, 1)
	t.check(s.contains("Next: hold") and s.contains("cordage"), "an unfinished axe alone says what goes in next (\"%s\")" % s)
	inv["offhand"][0] = _stack("chert_flake")
	s = CraftWhy.hands(a, 1)
	t.check(s.begins_with("The sharp flake doesn't go on it."), "a wrong part for the piece is named (\"%s\")" % s)

	# Right click with a part that has no right-click use.
	inv["offhand"][0] = null
	var haft := _stack("haft")
	t.check(not RightClick.sends(a, 1, "haft", {"kind": "voxel"}), "a haft has no right-click use")
	s = CraftWhy.right_click(a, 1, haft)
	t.check(s.begins_with("The axe haft isn't placed by itself.") and s.ends_with("Then hold R."), "right-click with a haft says how it is used (\"%s\")" % s)
	s = CraftWhy.right_click(a, 1, _stack("hafted_stone_axe"))
	t.check(s == "The hafted stone axe can't be placed or used like that. Q sets it down.", "right-click with a tool says it isn't placed (\"%s\")" % s)
	t.check(CraftWhy.right_click(a, 1, null) == CraftWhy.GENERIC, "an empty hand keeps the old line")

	a.feedback.disconnect(hear)
	a.survival_frozen = frozen
	t._clear_inv()


static func _stack(item: String) -> Dictionary:
	var st := Quality.make_stack(item)
	st["q"] = 60.0
	return st
