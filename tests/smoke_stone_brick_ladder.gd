extends RefCounted
## Smoke checks for the cut-stone block, the fired-brick block and the wooden
## ladder (Block, 2026-12-27, question 95101 option B): their recipes, made in
## the hands, placed like the whole wall blocks, held up and taken down whole,
## and the wooden ladder hung over an edge, climbed to and taken up again.
## Own file, found by the step finder: `t` is the smoke test.

const BLOCKS := ["stone_block", "brick_block"]
const ROCKS := ["limestone", "sandstone", "granite"]   # basalt and slate make dark stone (smoke_stone_moves)


static func run(t) -> void:
	print("-- stone block, brick block and wooden ladder")
	var site: Vector3i = t._find_flat_site(220, 330)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the stone, brick and ladder parts")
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
	_ladder(t, a, w)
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
	for item in ["stone_block", "brick_block", "wooden_ladder"]:
		t.check(ResourceLoader.exists("res://assets/textures/items/%s.png" % item), "%s has an inventory icon" % item)
		t.check(VoxelItems.has_model(item), "%s has a ground model" % item)
	for rock in ROCKS:
		var rid := "stone_block_%s" % rock
		t.check(GameData.recipes().has(rid) and str(GameData.recipe(rid)["output"]) == "stone_block", "recipe %s makes a stone block" % rid)
		t.check(_uses(rid) == {"%s_rubble" % rock: 8}, "a cut-stone block is 8 %s rubble (%s)" % [rock, str(_uses(rid))])
	t.check(_uses("brick_block") == {"fireclay_brick": 4, "lime_mortar": 1}, "a brick block is 4 fireclay bricks and a lime mortar (%s)" % str(_uses("brick_block")))
	t.check(_uses("wooden_ladder") == {"pole": 2, "stick": 8, "cordage": 2}, "a wooden ladder is 2 poles, 8 sticks and 2 cordage (%s)" % str(_uses("wooden_ladder")))
	for item in BLOCKS:
		var blk := BlockRegistry.states_of_type(item)
		t.check(blk.size() == 1 and VoxelDefs.seals(blk[0]) and VoxelDefs.covers(blk[0]) and VoxelDefs.drops(blk[0]) == item,
			"a %s is one sealing block that comes back as itself" % item)
	t.check(RopeLadders.is_ladder_item("wooden_ladder") and RopeLadders.is_wooden("wooden_ladder") and RopeLadders.is_ladder_item("rope_ladder") and not RopeLadders.is_wooden("rope_ladder"),
		"the wooden ladder is a ladder item of wood kind, the rope ladder one of rope")
	t.check(not RopeLadders.is_ladder_item("plank") and not RopeLadders.is_ladder_item("nothing_here"), "other items are not ladders")


## Made in the hands (hold R): one stack in each hand, the rest in the pack.
static func _in_the_hands(t, a: GameAuthority) -> void:
	var inv := a.inventory(1)
	var cases := [
		{"rid": "stone_block_granite", "out": "stone_block", "main": ["granite_rubble", 1], "off": ["granite_rubble", 7], "pack": {}},
		{"rid": "brick_block", "out": "brick_block", "main": ["fireclay_brick", 1], "off": ["fireclay_brick", 3], "pack": {"lime_mortar": 1}},
		{"rid": "wooden_ladder", "out": "wooden_ladder", "main": ["pole", 1], "off": ["pole", 1], "pack": {"stick": 8, "cordage": 2}},
	]
	for c in cases:
		t._clear_inv()
		inv["hotbar"][0] = Quality.make_stack(str(c["main"][0]), int(c["main"][1]))
		inv["sel"] = 0
		inv["offhand"][0] = Quality.make_stack(str(c["off"][0]), int(c["off"][1]))
		inv["hotbar"][1] = Quality.make_stack("hammerstone", 1)
		inv["hotbar"][2] = Quality.make_stack("chert_flake", 1)
		for k in c["pack"]:
			a.give(1, str(k), int(c["pack"][k]))
		var out := str(c["out"])
		var first := str(c["main"][0])
		if first == "pole":
			CraftChoices.remember(a, 1, "pole", str(c["rid"]))
		var got := HandAssembly.match_recipe(a, 1)
		t.check(got == str(c["rid"]) or (out == "stone_block" and got.begins_with("stone_block_")), "the %s's two hands match a recipe for it (%s)" % [out, got])
		var r := {}
		for i in 24:
			t.tick(5000)
			r = a.request_hand_work(1)
			if r.get("completed", false):
				break
		t.check(r.get("completed", false) and a.count_item(1, out) == 1,
			"worked in the hands into a %s (%s)" % [out, str(r.get("why", r.get("reason", "")))])
		t.check(a.count_item(1, str(c["main"][0])) == 0 or str(c["main"][0]) == "pole", "the %s used all its main stack" % out)
	inv["offhand"][0] = null
	t._clear_inv()


static func _placing(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	var x := 0
	for item in BLOCKS:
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
		t.check(Roofs.is_wall_top(w.get_block(b.x, b.y + 1, b.z)), "a %s holds a roof laid on it" % item)
		t.tick(5000)
		r = Shapes.take_down(a, 1, (b + Vector3i(0, 1, 0)) * 2)
		t.check(r.get("ok", false) and t._have(item) == 1 and w.get_block(b.x, b.y + 1, b.z) == VoxelDefs.AIR, "a %s comes down whole" % item)
		t.tick(5000)
		Shapes.take_down(a, 1, b * 2)
		t._clear_inv()


## A ledge of stone blocks 3 m high; the wooden ladder is hung over its edge,
## looks wooden, and is taken up at the top.
static func _ladder(t, a: GameAuthority, w: VoxelWorld) -> void:
	var site: Vector3i = t._find_flat_site(280, 330)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the ladder ledge")
	if site == Vector3i(-1, -1, -1):
		return
	var stone := BlockRegistry.states_of_type("stone_block")[0]
	var placed: Array[Vector3i] = []
	for by in range(site.y + 1, site.y + 4):
		for bx in range(site.x, site.x + 2):
			for bz in range(site.z - 1, site.z + 1):
				w.set_block(bx, by, bz, stone)
				placed.append(Vector3i(bx, by, bz))
	var top_y := float(site.y + 4)
	var mc := Vector3i(site.x * 2, (site.y + 3) * 2 + 1, site.z * 2 + 1)
	var tgt := {"kind": "voxel", "micro": mc, "normal": Vector3i(0, 1, 0), "position": Vector3(site.x + 0.25, top_y, site.z + 0.8)}
	t._clear_inv()
	t._stand(Vector3(site.x + 0.25, top_y, site.z - 0.4))
	a.give(1, "wooden_ladder", 1)
	t._select("wooden_ladder")
	var r: Dictionary = a.request_place(1, "", tgt)
	t.check(r.get("action", "") == "hang_ladder", "right-clicking the wooden ladder at the stone ledge's edge pegs it (%s)" % r.get("reason", r.get("action", "")))
	if r.get("action", "") == "hang_ladder":
		var id := int(r["id"])
		var e := a.entities.get_entity(id)
		t.check(RopeLadders.item_of(e) == "wooden_ladder" and absf(float(e["len"]) - 3.0) < 0.01, "it is a wooden ladder reaching the ground, 3 m (%.2f)" % float(e["len"]))
		t.check(RopeLadders.is_wooden(RopeLadders.item_of(e)) and RopeLadders.describe(e).contains("pole"), "the target text names pole rails")
		var rope_e := e.duplicate()
		rope_e["stack"] = Quality.make_stack("rope_ladder")
		var m_wood := LadderVoxels.mesh(e)
		t.check(m_wood != null and m_wood.get_surface_count() > 0 and m_wood != LadderVoxels.mesh(rope_e), "the wooden ladder has its own model, not the rope one")
		var feet := Vector3(site.x + 0.25, top_y - 1.0, site.z + 1.4)
		t.check(not RopeLadders.at(a.entities, feet).is_empty(), "a body next to the rungs can hold on to it")
		t._stand(Vector3(site.x + 0.25, top_y, site.z + 0.2))
		r = a.request_interact(1, {"kind": "entity", "id": id})
		t.check(r.get("action", "") == "take_ladder" and a.entities.get_entity(id).is_empty() and a.count_item(1, "wooden_ladder") == 1,
			"E at the top takes the wooden ladder up whole (%s)" % [r])
	for p in placed:
		w.set_block(p.x, p.y, p.z, VoxelDefs.AIR)
	t._clear_inv()
