extends RefCounted
## Smoke checks for the craft cues (Block, 2026-12-28; docs/design/craft-cues.md):
## the join cue names the carried part and R takes it into the off-hand, a
## piece on the ground knows which part to outline, and solid rock takes a work
## spot only while a hard cobble is held. The outline and the spot show only
## with Tip help on. A found step (tests/step_finder.gd).


static func run(t) -> void:
	print("-- Craft cues: join, faint part, rock spot")
	var a: GameAuthority = t.authority
	var saved_last = a.players[1].get(CraftChoices.LAST_KEY, {}).duplicate()
	a.survival_frozen = true
	var was_help: bool = bool(GameSettings.get_value("gameplay", "step_help"))
	GameSettings.set_value("gameplay", "step_help", true, false)
	t._clear_inv()
	var inv := a.inventory(1)

	inv["hotbar"][0] = Quality.make_stack("haft")
	inv["sel"] = 0
	t.check(JoinPartner.find(a, 1).is_empty(), "a haft with nothing to join gets no cue")
	inv["hotbar"][3] = Quality.make_stack("stone_axe_head")
	var p := JoinPartner.find(a, 1)
	t.check(str(p.get("item", "")) == "stone_axe_head" and str(p.get("words", "")).begins_with("Join with"),
		"a haft in hand with a head carried names the join (%s)" % str(p))
	var res: Dictionary = a.request_hand_work(1)
	t.check(not res.get("ok", false) and inv["offhand"][0] == null and inv["hotbar"][3] != null,
		"without a tool to carve the socket R moves nothing (%s)" % str(res))
	inv["hotbar"][4] = Quality.make_stack("chert_flake")
	res = a.request_hand_work(1)
	t.check(res.get("ok", false) and inv["offhand"][0] != null and str(inv["offhand"][0]["item"]) == "stone_axe_head",
		"with a flake carried R takes the head into the off-hand (%s)" % str(res))
	t.check(HandAssembly.match_recipe(a, 1) == "hafted_stone_axe", "and the two then join")
	t.check(JoinPartner.find(a, 1).is_empty(), "no cue once the off-hand holds the part")

	# Holding the head, the haft comes from the pack the same way.
	t._clear_inv()
	inv["hotbar"][0] = Quality.make_stack("stone_axe_head")
	inv["hotbar"][3] = Quality.make_stack("haft")
	t.check(str(JoinPartner.find(a, 1).get("item", "")) == "haft", "a head in hand with a haft carried names the join too")

	var wp := Crafting.make_workpiece(Quality.make_stack("stick"), Vector3.ZERO, "ground")
	wp["recipe"] = "pitch_torch"
	wp["stage"] = 1
	t.check(GhostPart.needs(wp) == ["birch_bark"], "a torch at its wrapping stage outlines the bark (%s)" % str(GhostPart.needs(wp)))
	wp["stage"] = 0
	t.check(GhostPart.needs(wp).is_empty(), "a stage that only cuts outlines nothing")
	var clay := Crafting.make_workpiece(Quality.make_stack("stick"), Vector3.ZERO, "ground")
	clay["recipe"] = "cob"
	t.check(ClayForm.applies(clay) and GhostPart.needs(clay).is_empty(),
		"clay formed by hand, which shows its own next piece, outlines no part")
	wp["stage"] = 1
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	var root := Node3D.new()
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	views.add_child(root)
	GameSettings.set_value("gameplay", "step_help", false, false)
	GhostPart.add(views, wp, root)
	var ghosts := root.find_children("*", "MeshInstance3D", true, false)
	var hidden := ghosts.all(func(n: Node) -> bool: return not (n as MeshInstance3D).visible)
	t.check(not ghosts.is_empty() and hidden, "with Tip help off the outline is hidden")
	GameSettings.set_value("gameplay", "step_help", true, false)
	GhostPart.show_all(root.get_tree())
	var shown := ghosts.all(func(n: Node) -> bool: return (n as MeshInstance3D).visible)
	t.check(shown, "switching Tip help on shows it")
	views.free()
	ents.free()

	t._clear_inv()
	var was_pos: Vector3 = a.players[1]["pos"]
	var site := Vector3i(floori(was_pos.x), floori(was_pos.y), floori(was_pos.z) - 2)
	var was := a.world.get_block(site.x, site.y, site.z)
	a.world.set_block(site.x, site.y, site.z, VoxelDefs.GRANITE)
	var aim := {"kind": "voxel", "micro": site * 2, "normal": Vector3i.UP}
	inv["hotbar"][0] = Quality.make_stack("chert_nodule", 1, [{"material": "granite", "condition": "sound"}])
	t.check(RockMark.wanted(a, 1, aim), "a granite cobble aimed at solid rock shows the spot")
	inv["hotbar"][0] = Quality.make_stack("chert_nodule", 1, [{"material": "chert", "condition": "sound"}])
	t.check(not RockMark.wanted(a, 1, aim), "a chert stone, too brittle to shape, shows none")
	inv["hotbar"][0] = Quality.make_stack("chert_nodule", 1, [{"material": "granite", "condition": "sound"}])
	GameSettings.set_value("gameplay", "step_help", false, false)
	t.check(not RockMark.wanted(a, 1, aim), "with Tip help off the granite cobble shows no spot")
	a.world.set_block(site.x, site.y, site.z, was)

	t._clear_inv()
	a.players[1][CraftChoices.LAST_KEY] = saved_last
	a.players[1].erase(HandAssembly.JOB)
	a.survival_frozen = false
	GameSettings.set_value("gameplay", "step_help", was_help, false)
