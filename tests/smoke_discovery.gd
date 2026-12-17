extends RefCounted
## Smoke checks for the immersive progression aids (asked for by Block,
## 2026-12-17; data/discovery.json). Kept in their own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test.


static func run(t) -> void:
	print("-- progression aids: inspect thoughts")
	_data(t)
	_pick(t)
	_subjects(t)
	_repeat(t)


static func _data(t) -> void:
	var bad := []
	for e in GameData.errors():
		if str(e).contains("discovery"):
			bad.append(e)
	t.check(bad.is_empty(), "discovery.json loads without errors %s" % [bad])
	var thoughts: Array = GameData.discovery().get("thoughts", [])
	t.check(thoughts.size() >= 40, "there are thoughts for the early game (%d)" % thoughts.size())
	var digits := RegEx.create_from_string("[0-9]")
	var ok := true
	var blocks_ok := true
	for th in thoughts:
		var tx := str(th["text"])
		if tx.contains("\n") or tx.length() > 140 or digits.search(tx) != null:
			ok = false
			print("  thought text: ", th["id"])
		for s in th["on"]:
			if str(s).begins_with("block:") and BlockRegistry.states_of_type(str(s).substr(6)).is_empty():
				blocks_ok = false
	t.check(ok, "every thought is one short line with no numbers (units go through Units elsewhere)")
	t.check(blocks_ok, "every block a thought is about exists")


static func _id(subs: Array, have: Dictionary) -> String:
	return str(Thoughts.pick(subs, have).get("id", ""))


static func _pick(t) -> void:
	t.check(_id(["item:chert_flake"], {"chert_flake": 1}) == "flake", "a flake alone: a plain remark about its edge")
	t.check(_id(["item:chert_flake"], {"chert_flake": 1, "stick": 1}) == "flake_knife",
		"a flake with a stick carried: the knife remark shows")
	t.check(_id(["item:chert_flake"], {"chert_flake": 1, "stick": 1, "pole": 1, "hammerstone": 1}) == "flake_point",
		"the remark needing the most carried parts wins")
	t.check(_id(["item:stone_axe_head"], {"stone_axe_head": 1}) == "axe_head"
		and Thoughts.pick(["item:stone_axe_head"], {}).get("text", "").contains("bite into a haft"),
		"an axe head alone: Block's own example remark")
	t.check(_id(["item:stone_axe_head"], {"haft": 1, "root_lashing": 1}) == "axe_head_haft",
		"an axe head with a haft and lashing: the hafting remark shows")
	t.check(_id(["item:stone_axe_head"], {"haft": 1}) == "axe_head", "without anything to bind it, the hafting remark stays hidden")
	t.check(_id(["tree:oak", "tree"], {}) == "tree_nothing" and _id(["tree:oak", "tree"], {"hafted_stone_axe": 1}) == "hand_axe_tree",
		"a tree: a chopping tool carried (any tool with the chop action) brings up the felling remark")
	t.check(_id(["tree:birch", "tree"], {"chert_flake": 1}) != "", "a birch with a flake carried has a remark")
	t.check(_id(["item:hammerstone"], {}) == "hammerstone_chert", "a hammerstone alone: a remark about harder stone")
	t.check(_id(["block:limestone"], {}) == "limestone", "limestone: a remark that chert grows in it")
	t.check(_id(["item:wooden_bowl"], {}) == "", "something with no thought: nothing")
	t.check(Thoughts.quoted({"text": "Hm."}) == "\u201cHm.\u201d" and Thoughts.quoted({}) == "", "a thought shows in quotes")


static func _subjects(t) -> void:
	var a: GameAuthority = t.authority
	t._clear_inv()
	var inv := a.inventory(1)
	inv["hotbar"][0] = Quality.make_stack("stick")
	inv["sel"] = 0
	var held = Inventory.held(inv)
	t.check(held != null and Thoughts.subjects(a, 1, {}) == ["item:" + str(held["item"])],
		"E at nothing: the held item is what is inspected")
	t.check(Thoughts.subjects(a, 1, {"kind": "voxel", "material": BlockRegistry.state_of("clay")}) == ["block:clay"],
		"E at a block: its block type")
	t.check(Thoughts.subjects(a, 1, {"kind": "water"}) == ["water"], "E at water")
	var trees: Array = a.entities.of_type("tree")
	if not trees.is_empty():
		var tr: Dictionary = trees[0]
		var subs := Thoughts.subjects(a, 1, {"kind": "entity", "id": int(tr["id"])})
		t.check(subs == ["tree:" + str(tr["species"]), "tree"], "E at a tree: its species, then any tree (%s)" % [subs])
	t.check(not Thoughts.remark_item(a, 1, "stick").is_empty(), "a stick in the inventory has a remark")
	t._clear_inv()


static func _repeat(t) -> void:
	var a: GameAuthority = t.authority
	t._clear_inv()
	a.give(1, "chert_flake", 1)
	var th := Thoughts.new()
	var tgt := {"kind": "voxel", "material": BlockRegistry.state_of("limestone")}
	t.check(not th.on_inspect(a, 1, tgt, true, 1000).is_empty(), "the first remark shows")
	t.check(th.on_inspect(a, 1, tgt, true, 3000).is_empty(), "the same remark right after picking up or gathering stays quiet")
	t.check(not th.on_inspect(a, 1, tgt, false, 3000).is_empty(), "a plain inspect always shows it")
	t.check(not th.on_inspect(a, 1, tgt, true, 1000 + 60000).is_empty(), "after a while it shows again")
	t._clear_inv()
