extends RefCounted
## Smoke checks for soft bog ground (decided by Block, 2026-12-23, question
## 2504: it slows and tires you and refuses buildings; SoftGround). Own file
## so parallel branches don't collide in smoke_test.gd; run from there with
## `t` = the smoke test.


static func run(t) -> void:
	print("-- soft ground")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var c := SoftGround.cfg()
	var blocks: Array = c.get("blocks", [])
	t.check(not blocks.is_empty() and float(c["walk_mult"]) < 1.0 and float(c["activity"]) > float(Survival.cfg("activity")["walk"]),
		"soft ground names its blocks, slows walking and works you harder than a walk")
	for nm in blocks:
		t.check(BlockRegistry.id(String(nm)) > 0, "soft ground block %s is a block state" % nm)
	var keep_pos: Vector3 = a.players[1]["pos"]
	var bx := floori(keep_pos.x) + 3
	var bz := floori(keep_pos.z) + 3
	var by := w.surface_block_y(bx, bz)
	var was := w.get_block_raw(bx, by, bz)
	var feet := Vector3(bx + 0.5, by + 1.0, bz + 0.5)
	a.players[1]["pos"] = feet
	var firm := a.speed_factor(1)
	t.check(not SoftGround.is_soft_at(w, feet) and SoftGround.activity(a, 1, 1.0) < 0.0, "ordinary ground is not soft")
	w.set_block(bx, by, bz, BlockRegistry.id("bog_moss"))
	t.check(SoftGround.is_soft_at(w, feet), "bog moss underfoot is soft ground")
	t.check(is_equal_approx(SoftGround.walk_mult(w, feet), float(c["walk_mult"])) and a.speed_factor(1) < firm, "soft ground slows the player by its walk_mult")
	t.check(is_equal_approx(SoftGround.activity(a, 1, 1.0), float(c["activity"])) and SoftGround.activity(a, 1, 0.0) < 0.0,
		"moving over soft ground counts as hard going; standing on it does not")
	a.players[1]["move_m"] = 1.0
	t.check(is_equal_approx(PlayerSurvival.move_activity(a, 1, 1.0), float(c["activity"])), "the meters see slow bog walking as hard going")
	a.players[1]["move_m"] = 0.0
	var tgt: Dictionary = t._top_target(Vector3i(bx, by, bz))
	var shape_item := ""
	for id in ["wattle_panel", "wooden_post", "pen_hurdle"]:
		if GameData.item(id).size() > 0 and Shapes.is_shape_item(id):
			shape_item = id
			break
	t.check(shape_item != "" and SoftGround.placing_blocked(a, shape_item, tgt), "a building piece can't go on the bog (%s)" % shape_item)
	t.check(not SoftGround.placing_blocked(a, "stick", tgt) and not SoftGround.placing_blocked(a, "tinder_bundle", tgt),
		"things set down and fires are not buildings")
	if shape_item != "":
		t._hold_last(shape_item)
		var refused := a.request_place(1, "", tgt)
		t.check(not refused.get("ok", false) and str(refused.get("reason", "")).contains("bog"),
			"placing a building piece on the bog is refused (%s)" % refused.get("reason", ""))
	# A whole block of other ground laid on it is what the feet are on.
	w.set_block(bx, by + 1, bz, VoxelDefs.DIRT)
	t.check(not SoftGround.is_soft_at(w, feet + Vector3(0, 1, 0)), "ground laid over the bog walks firm")
	w.set_block(bx, by + 1, bz, VoxelDefs.AIR)
	w.set_block(bx, by, bz, was)
	a.players[1]["pos"] = keep_pos
