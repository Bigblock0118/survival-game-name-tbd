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
	_bare(t)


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
	# A swimming fish has its own thought (Block, question 85701); land
	# animals still have none.
	var fid := a.entities.add(Animals.make("trout", Vector3(300.5, 20.0, 300.5)))
	var deer := a.entities.add(Animals.make("red_deer", Vector3(302.5, 20.0, 300.5)))
	var fsubs := Thoughts.subjects(a, 1, {"kind": "entity", "id": fid})
	t.check(fsubs == ["fish:trout", "fish"], "I at a swimming trout: that fish, then any fish (%s)" % [fsubs])
	t.check(Thoughts.subjects(a, 1, {"kind": "entity", "id": deer}).is_empty(), "I at a deer: no subject, as before")
	t._clear_inv()
	var bare := Thoughts.remark(a, 1, {"kind": "entity", "id": fid})
	t.check(str(bare.get("id", "")) == "fish_bare" and str(bare.get("text", "")).contains("stick"),
		"empty-handed, the fish thought points at a pointed stick (%s)" % [bare.get("id", "")])
	a.inventory(1)["hotbar"][0] = Quality.make_stack("wooden_spear")
	var armed := Thoughts.remark(a, 1, {"kind": "entity", "id": fid})
	t.check(str(armed.get("id", "")) == "fish_spear" and str(armed.get("text", "")).contains("rack"),
		"carrying a spear, the fish thought says how to strike and keep the catch (%s)" % [armed.get("id", "")])
	a.entities.remove(fid)
	a.entities.remove(deer)
	t._clear_inv()


## Looking at a key thing empty-handed says something (Block, 2026-12-28: I is
## for finding out, before the other parts are carried).
static func _bare(t) -> void:
	var silent := []
	for s in ["item:clay", "block:clay", "item:copper_ore", "block:copper_ore", "item:limestone_rubble", "block:granite", "block:sandstone",
			"block:sand", "block:dirt", "block:subsoil", "block:peat", "block:coal", "block:flint_band", "stone:granite", "stone:limestone",
			"tree:birch", "plant:nettle", "plant:yarrow", "plant:wild_flax", "plant:gorse", "water"]:
		if Thoughts.pick([s], {}).is_empty():
			silent.append(s)
	t.check(silent.is_empty(), "each key thing has a thought with nothing carried (%s)" % [silent])
	t.check(Thoughts.item_subjects("chert_nodule", Quality.make_stack("chert_nodule", 1, [{"material": "granite"}])).has("item:chert_nodule")
		and Thoughts.item_subjects("chert_nodule", Quality.make_stack("chert_nodule", 1, [{"material": "limestone"}])) == ["stone:limestone"],
		"a knapping stone is remarked on by its rock, and a soft cobble never as one to flake")
	t.check(Thoughts.base_block("loose_dirt") == "dirt" and Thoughts.base_block("granite_rubble") == "granite" and Thoughts.base_block("clay") == "clay",
		"rubble and loose earth are remarked on as the rock or soil they are")


static func _repeat(t) -> void:
	t.check(Thoughts.nothing_text().begins_with("\u201c") and Thoughts.nothing_text().length() > 4,
		"with nothing to remark, I says nothing comes to mind")
	t.check((load("res://scripts/player/player.gd") as Script).has_script_signal("inspected"), "the player tells main when I is pressed (inspected)")
