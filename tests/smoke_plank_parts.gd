extends RefCounted
## Smoke checks for the plank building parts (Block, 2026-12-27, question
## 95102 (a)): the plank block, plank floor and wooden stairs, made in the
## hands from split planks, placed like the whole wall blocks, held up and
## taken down whole. Own file, found by the step finder: `t` is the smoke test.

const PARTS := ["plank_block", "plank_floor", "wooden_stairs"]


static func run(t) -> void:
	print("-- plank parts (block, floor, stairs)")
	var site: Vector3i = t._find_flat_site(160, 330)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the plank parts")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	_data(t)
	_in_the_hands(t, a)
	_placing(t, a, w, site)
	_stairs(t, a, w, site)
	t._clear_inv()
	a.inventory(1)["offhand"][0] = null
	a.update_player_position(1, saved_pos)
	a.survival_frozen = false


static func _data(t) -> void:
	for rid in PARTS:
		t.check(GameData.recipes().has(rid), "recipe %s exists" % rid)
		t.check(ResourceLoader.exists("res://assets/textures/items/%s.png" % rid), "%s has an inventory icon" % rid)
		t.check(VoxelItems.has_model(rid), "%s has a ground model" % rid)
		t.check(GameData.item(rid).has("places_shape"), "%s places as a shape" % rid)
	var uses := func(rid: String) -> Dictionary:
		var out := {str(GameData.recipe(rid)["input"]): 1}
		for sg in Crafting.stages(GameData.recipe(rid)):
			for k in sg.get("uses", {}):
				out[k] = int(out.get(k, 0)) + int(sg["uses"][k])
		return out
	t.check(uses.call("plank_block") == {"plank": 4}, "a plank block is 4 planks (%s)" % str(uses.call("plank_block")))
	t.check(uses.call("plank_floor") == {"plank": 2}, "a plank floor is 2 planks (%s)" % str(uses.call("plank_floor")))
	t.check(uses.call("wooden_stairs") == {"plank": 3}, "wooden stairs are 3 planks (%s)" % str(uses.call("wooden_stairs")))
	var blk := BlockRegistry.states_of_type("plank_block")
	t.check(not blk.is_empty() and VoxelDefs.seals(blk[0]) and VoxelDefs.covers(blk[0]) and VoxelDefs.drops(blk[0]) == "plank_block",
		"a plank block is one sealing block that comes back as itself")
	var flr := BlockRegistry.states_of_type("plank_floor")
	t.check(not flr.is_empty() and VoxelDefs.is_shape(flr[0]) and not VoxelDefs.seals(flr[0]) and VoxelDefs.carries(flr[0]) and VoxelDefs.drops(flr[0]) == "plank_floor",
		"a plank floor is a low piece that holds things up and seals nothing")
	var st := BlockRegistry.states_of_type("wooden_stairs")
	t.check(st.size() >= 4 and st.size() % 4 == 0 and VoxelDefs.carries(st[0]) and not Shapes.is_line_piece(st[0]) and Shapes.is_stairs(st[0]),
		"wooden stairs have four facings in every wood, carry things and never join a wall line (%d states)" % st.size())


## Made in the hands (hold R): one stack of planks in each hand.
static func _in_the_hands(t, a: GameAuthority) -> void:
	var cases := [["plank_block", 1, 3], ["plank_floor", 1, 1], ["wooden_stairs", 1, 2]]
	var inv := a.inventory(1)
	for c in cases:
		t._clear_inv()
		inv["hotbar"][0] = Quality.make_stack("plank", int(c[1]))
		inv["sel"] = 0
		inv["offhand"][0] = Quality.make_stack("plank", int(c[2]))
		inv["hotbar"][1] = Quality.make_stack("chert_flake", 1)   # the stairs' stringers are cut with a knife
		CraftChoices.remember(a, 1, "plank", str(c[0]))   # all three start from a plank: the pick list says which
		t.check(HandAssembly.match_recipe(a, 1) == str(c[0]), "%d planks and %d planks make a %s (%s)" % [c[1], c[2], c[0], HandAssembly.match_recipe(a, 1)])
		var r := {}
		for i in 16:
			t.tick(5000)
			r = a.request_hand_work(1)
			if r.get("completed", false):
				break
		t.check(r.get("completed", false) and a.count_item(1, str(c[0])) == 1 and a.count_item(1, "plank") == 0 and inv["offhand"][0] == null,
			"worked in the hands into a %s, every plank used (%s)" % [c[0], str(r.get("why", r.get("reason", "")))])
	inv["offhand"][0] = null
	t._clear_inv()


static func _placing(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	var x := 0
	for item in ["plank_block", "plank_floor"]:
		t._clear_inv()
		var b := site + Vector3i(x, 1, 0)
		x += 2
		for y in range(b.y, b.y + 4):
			w.set_block(b.x, y, b.z, VoxelDefs.AIR)
		t._stand(Vector3(b.x + 0.5, b.y, b.z + 2.5))
		t.tick(5000)
		a.give(1, item, 2)
		var r := a.request_place(1, t._addr_of(item), t._top_target(b - Vector3i(0, 1, 0)))
		t.check(r.get("ok", false) and BlockRegistry.type_name(w.get_block(b.x, b.y, b.z)) == item, "a %s goes down in one click (%s)" % [item, str(r.get("reason", ""))])
		t.tick(5000)
		r = a.request_place(1, t._addr_of(item), t._top_target(b))
		t.check(r.get("ok", false) and BlockRegistry.type_name(w.get_block(b.x, b.y + 1, b.z)) == item, "a second %s stacks on the first (%s)" % [item, str(r.get("reason", ""))])
		if item == "plank_block":
			t.check(Roofs.is_wall_top(w.get_block(b.x, b.y + 1, b.z)), "a plank block holds a roof laid on it")
		t.tick(5000)
		r = Shapes.take_down(a, 1, (b + Vector3i(0, 1, 0)) * 2)
		t.check(r.get("ok", false) and t._have(item) == 1 and w.get_block(b.x, b.y + 1, b.z) == VoxelDefs.AIR, "a %s comes down whole" % item)
		t.tick(5000)
		Shapes.take_down(a, 1, b * 2)
		t._clear_inv()


## Stairs rise away from the player, two steps each half a block high.
static func _stairs(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	t._clear_inv()
	var b := site + Vector3i(5, 1, 0)
	for y in range(b.y, b.y + 4):
		w.set_block(b.x, y, b.z, VoxelDefs.AIR)
	t._stand(Vector3(b.x + 0.5, b.y, b.z + 3.5))   # south of the block, looking north
	t.tick(5000)
	a.give(1, "wooden_stairs", 1)
	var r := a.request_place(1, t._addr_of("wooden_stairs"), t._top_target(b - Vector3i(0, 1, 0)))
	var s := w.get_block(b.x, b.y, b.z)
	t.check(r.get("ok", false) and BlockRegistry.type_name(s) == "wooden_stairs" and BlockRegistry.property(s, "facing") == "north",
		"stairs placed from the south rise to the north (%s)" % BlockRegistry.property(s, "facing"))
	var tops: Array[float] = []
	for bx in w.piece_boxes(b.x, b.y, b.z, s):
		tops.append(snappedf(bx.position.y + bx.size.y, 0.01))
	tops.sort()
	t.check(tops == [0.5, 1.0], "the stairs have a half-block step and a full-block step (%s)" % str(tops))
	var high_north := false
	for bx in w.piece_boxes(b.x, b.y, b.z, s):
		if bx.position.y + bx.size.y > 0.9 and bx.position.z < 0.1:
			high_north = true
	t.check(high_north, "the high step is on the far side, away from the player")
	t.tick(5000)
	r = Shapes.take_down(a, 1, b * 2)
	t.check(r.get("ok", false) and t._have("wooden_stairs") == 1 and w.get_block(b.x, b.y, b.z) == VoxelDefs.AIR, "stairs come down whole")
	t._clear_inv()
