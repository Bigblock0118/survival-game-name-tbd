extends RefCounted
## Smoke checks for the pick list's order and icons (Block, 2026-12-25: "the
## crafting choices should be visual and in order of when it can be made"):
## every recipe has a place in the making order (CraftOrder), later work
## comes after what it needs, a workpiece's list runs earliest first in both
## its runs (can make now, missing something), and the pick list by the
## crosshair shows each choice's icon and what the highlighted one takes.
## Found by tests/step_finder.gd as the step smoke_craft_order.


static func run(t) -> void:
	print("-- Crafting choices in making order, with icons")
	var a: GameAuthority = t.authority

	# The order itself, from the data.
	var t0 := Time.get_ticks_usec()
	var table := CraftOrder.build()
	var build_ms := (Time.get_ticks_usec() - t0) / 1000.0
	var unreached := []
	for rid in GameData.recipes():
		if str(GameData.recipe(rid).get("kind", "")) != "repair" and CraftOrder.recipe_step(rid) >= CraftOrder.FAR:
			unreached.append(rid)
	t.check(unreached.is_empty(), "every recipe has a place in the making order (none past reach: %s)" % str(unreached))
	t.check(GameData.items().keys().all(func(k): return (table["items"] as Dictionary).has(k)), "every item has a making step")
	t.check(build_ms < 400.0, "the making order is worked out in %.0f ms (once, behind the loading screen)" % build_ms)
	var chain := ["stone_hand_axe", "hafted_stone_axe", "crucible", "cast_axe_head", "bronze_saw"]
	var steps := chain.map(func(x): return CraftOrder.item_step(x))
	var rising := true
	for i in range(1, steps.size()):
		if int(steps[i]) <= int(steps[i - 1]):
			rising = false
	t.check(rising, "later work comes later: hand axe, hafted axe, crucible, cast axe head, bronze saw (%s)" % str(steps))
	t.check(CraftOrder.item_step("copper_cake") > CraftOrder.item_step("furnace_shaft"),
		"the furnace's ingots come after the furnace shaft (data \"given_after\")")
	t.check(CraftOrder.recipe_step("improvised_digging_stick") < CraftOrder.recipe_step("bow_drill"),
		"a rough digging stick comes before a bow drill, which needs made parts")

	# A stick on the ground: both runs earliest first.
	var site: Vector3i = t._find_flat_site(160, 220)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the making order checks")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_last = a.players[1].get(CraftChoices.LAST_KEY, {}).duplicate()
	var was_frozen: bool = a.survival_frozen
	a.survival_frozen = true
	a.players[1].erase(CraftChoices.LAST_KEY)
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	t._give_raw("stick", "oak", "deadwood", 3)
	t._select("stick")
	var id: int = int(a.request_place(1, "", t._top_target(site)).get("id", -1))
	var e: Dictionary = a.entities.get_entity(id)
	t.check(id >= 0 and str(e.get("recipe", "x")) == "", "a stick lies waiting for a choice")
	if e.is_empty():
		_restore(a, saved_pos, saved_last, was_frozen)
		return
	t._hold_last("chert_flake")
	var all := CraftChoices.entries(a, 1, e)
	var ok_order := true
	var run_ready := true
	var last_step := -1
	for x in all:
		if run_ready and not bool(x["ready"]):
			run_ready = false
			last_step = -1
		if int(x["step"]) < last_step:
			ok_order = false
		last_step = int(x["step"])
	t.check(ok_order, "what can be made now, then what can't, each run earliest first (%s)" % str(all.map(func(x): return "%s:%d" % [x["rid"], int(x["step"])])))
	var pos := {}
	for i in all.size():
		pos[str(all[i]["rid"])] = i
	t.check(int(pos["improvised_digging_stick"]) < int(pos["basic_digging_stick"]) and int(pos["basic_digging_stick"]) < int(pos["refined_digging_stick"]),
		"on one step the rougher stage comes first: rough, basic, then refined digging stick")
	var heads := (CraftChoices.visible_entries(all, ToolDefs.HAND)["rows"] as Array).filter(func(x): return x.has("heading")).map(func(x): return str(x["heading"]))
	t.check(heads == [CraftChoices.READY_GROUP, CraftChoices.MISSING_GROUP], "a long list is headed by its two runs (%s)" % str(heads))

	# The pick list shows icons.
	t.check(CraftPicker.icon_for(e, "haft") != null and CraftPicker.icon_for(e, CraftInWorld.TAKE) != null and CraftPicker.icon_for(e, CraftInWorld.MORE) == null,
		"a recipe row and the pick-it-up row have icons, \"show more\" none")
	var needs := CraftPicker.needs_for(a, 1, "stone_knife")
	var cord := needs.filter(func(n): return str(n["item"]) == "cordage")
	t.check(cord.size() == 1 and int(cord[0]["have"]) == 0 and int(cord[0]["need"]) >= 1, "a stone knife takes cordage, none carried (%s)" % str(needs))
	var picker := CraftPicker.new()
	t.root.add_child(picker)
	picker.setup(a)
	picker.open_on(id)
	t.check(picker._on_tiles, "a stick's long list opens on the goal tiles")
	picker._tsel = picker._tiles.size() - 2   # "Everything": the whole list, as before
	picker.take()
	var icons := 0
	var with_tex := 0
	for row in picker._list.get_children():
		if row is HBoxContainer:
			icons += 1
			if ((row as HBoxContainer).get_child(0) as TextureRect).texture != null:
				with_tex += 1
	t.check(icons > 0 and with_tex >= icons - 1, "each row in the list shows an icon (%d of %d rows)" % [with_tex, icons])
	var knife_at := -1
	for i in picker._rows.size():
		if str(picker._rows[i]["id"]) == "stone_knife":
			knife_at = i
	picker.move(knife_at - picker._sel)
	t.check(picker.selected_id() == "stone_knife" and picker._needs.visible and picker._needs.get_child_count() >= 2,
		"the highlighted stone knife shows what it takes as icons (%d)" % picker._needs.get_child_count())
	picker.close()
	picker.queue_free()
	a.request_craft_take_back(1, id)
	_restore(a, saved_pos, saved_last, was_frozen)


static func _restore(a: GameAuthority, pos: Vector3, last, frozen: bool) -> void:
	a.players[1]["pos"] = pos
	a.players[1][CraftChoices.LAST_KEY] = last
	a.survival_frozen = frozen
