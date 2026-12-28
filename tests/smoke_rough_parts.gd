extends RefCounted
## Smoke checks for the rough parts that place straight from gathered
## materials (Block, 2026-12-28, question 105601): the rough log block (three
## raw timbers laid together in the hands) and the boughs-only brush wall
## (six boughs, no stakes or sticks). Own file, found by the step finder: `t`
## is the smoke test.


static func run(t) -> void:
	print("-- rough parts (rough log block, boughs-only brush wall)")
	var site: Vector3i = t._find_flat_site(160, 330)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the rough parts")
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
	t._clear_inv()
	a.inventory(1)["offhand"][0] = null
	a.update_player_position(1, saved_pos)
	a.survival_frozen = false


static func _uses(rid: String) -> Dictionary:
	var out := {str(GameData.recipe(rid)["input"]): 1}
	for sg in Crafting.stages(GameData.recipe(rid)):
		for k in sg.get("uses", {}):
			out[k] = int(out.get(k, 0)) + int(sg["uses"][k])
	return out


static func _data(t) -> void:
	t.check(_uses("rough_log_block") == {"billet": 3}, "a rough log block is 3 raw timbers and nothing else (%s)" % str(_uses("rough_log_block")))
	t.check(_uses("brush_wall") == {"boughs": 6}, "a brush wall is 6 boughs, no stakes or sticks (%s)" % str(_uses("brush_wall")))
	for rid in ["rough_log_block", "brush_wall"]:
		t.check(str(GameData.recipe(rid).get("tool", "")) == "", "%s is made with no tool" % rid)
		for sg in Crafting.stages(GameData.recipe(rid)):
			t.check(str(sg.get("tool", "")) == "", "%s: stage '%s' needs no tool" % [rid, str(sg.get("verb", ""))])
	t.check(ResourceLoader.exists("res://assets/textures/items/rough_log_block.png"), "the rough log block has an inventory icon")
	t.check(VoxelItems.has_model("rough_log_block"), "the rough log block has a ground model")
	t.check(GameData.item("rough_log_block").has("place_hint"), "the rough log block says what it is for when held")
	var blk := BlockRegistry.states_of_type("rough_log_block")
	t.check(not blk.is_empty() and VoxelDefs.seals(blk[0]) and VoxelDefs.covers(blk[0]) and VoxelDefs.carries(blk[0]) and VoxelDefs.drops(blk[0]) == "rough_log_block",
		"a rough log block is one sealing, roof-holding block that comes back as itself")
	var hewn := BlockRegistry.states_of_type("log_block")
	t.check(not blk.is_empty() and not hewn.is_empty() and VoxelDefs.insulation(blk[0]) < VoxelDefs.insulation(hewn[0]) and VoxelDefs.insulation(blk[0]) <= 0.31,
		"a rough log block keeps less heat in than the hewn one")
	if not blk.is_empty():
		var boxes := w_boxes(blk[0])
		t.check(boxes >= 12, "the rough log block is stepped round logs, not a flat slab (%d boxes)" % boxes)
	var bw := BlockRegistry.states_of_type("brush_wall")
	t.check(not bw.is_empty() and VoxelDefs.carries(bw[0]), "a boughs-only brush wall still holds a bough roof")
	var parts: Array = GameData.item("brush_wall").get("parts", [])
	t.check(parts.size() == 1, "a brush wall has one part (the boughs), no stakes (%d)" % parts.size())


static func w_boxes(m: int) -> int:
	return VoxelDefs.shape_boxes(m).size()


## Made in the hands (hold R): one stack in the main hand, the rest in the other.
static func _in_the_hands(t, a: GameAuthority) -> void:
	var cases := [["rough_log_block", "billet", 1, 2], ["brush_wall", "boughs", 1, 5]]
	var inv := a.inventory(1)
	for c in cases:
		t._clear_inv()
		inv["hotbar"][0] = Quality.make_stack(str(c[1]), int(c[2]))
		inv["sel"] = 0
		inv["offhand"][0] = Quality.make_stack(str(c[1]), int(c[3]))
		CraftChoices.remember(a, 1, str(c[1]), str(c[0]))
		t.check(HandAssembly.match_recipe(a, 1) == str(c[0]), "%d and %d %s make a %s (%s)" % [c[2], c[3], c[1], c[0], HandAssembly.match_recipe(a, 1)])
		var r := {}
		for i in 16:
			t.tick(5000)
			r = a.request_hand_work(1)
			if r.get("completed", false):
				break
		t.check(r.get("completed", false) and a.count_item(1, str(c[0])) == 1 and a.count_item(1, str(c[1])) == 0 and inv["offhand"][0] == null,
			"worked in the hands into a %s, every %s used (%s)" % [c[0], c[1], str(r.get("why", r.get("reason", "")))])
	inv["offhand"][0] = null
	t._clear_inv()


static func _placing(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	t._clear_inv()
	var b := site + Vector3i(0, 1, 0)
	for y in range(b.y, b.y + 4):
		w.set_block(b.x, y, b.z, VoxelDefs.AIR)
	t._stand(Vector3(b.x + 0.5, b.y, b.z + 2.5))
	t.tick(5000)
	a.give(1, "rough_log_block", 2)
	var r := a.request_place(1, t._addr_of("rough_log_block"), t._top_target(b - Vector3i(0, 1, 0)))
	t.check(r.get("ok", false) and BlockRegistry.type_name(w.get_block(b.x, b.y, b.z)) == "rough_log_block", "a rough log block goes down in one click (%s)" % str(r.get("reason", "")))
	t.tick(5000)
	r = a.request_place(1, t._addr_of("rough_log_block"), t._top_target(b))
	t.check(r.get("ok", false) and BlockRegistry.type_name(w.get_block(b.x, b.y + 1, b.z)) == "rough_log_block", "a second rough log block stacks on the first (%s)" % str(r.get("reason", "")))
	t.check(Roofs.is_wall_top(w.get_block(b.x, b.y + 1, b.z)), "a rough log block holds a roof laid on it")
	t.tick(5000)
	r = Shapes.take_down(a, 1, (b + Vector3i(0, 1, 0)) * 2)
	t.check(r.get("ok", false) and t._have("rough_log_block") == 1 and w.get_block(b.x, b.y + 1, b.z) == VoxelDefs.AIR, "a rough log block comes down whole")
	t.tick(5000)
	Shapes.take_down(a, 1, b * 2)
	t._clear_inv()
