extends RefCounted
## Smoke checks for the goal-first pick list (Block, 2026-12-26, card "A: Pick
## a goal first"): a long list (a stick's 20-odd recipes) opens on goal tiles,
## one per group with how many things are ready, a tile opens a short list
## inside the goal, Esc goes back to the tiles, a short list or work already
## started skips the tiles, and every tile and row shows a real item picture.
## Found by tests/step_finder.gd as the step smoke_craft_goals.


static func run(t) -> void:
	print("-- Goal-first crafting pick list")
	var a: GameAuthority = t.authority
	var site: Vector3i = t._find_flat_site(200, 260)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the goal tile checks")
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

	# The data side: tiles per goal, counts that add up, a last "pick it back up" tile.
	var all := CraftChoices.entries(a, 1, e)
	var tiles := CraftInWorld.goals(e, a, 1)
	t.check(tiles.size() >= 5 and str(tiles[-1]["goal"]) == CraftInWorld.TAKE and str(tiles[-2]["goal"]) == "",
		"a stick offers goal tiles, an Everything tile and the pick-it-up tile (%d)" % tiles.size())
	var goals := tiles.slice(0, tiles.size() - 2).map(func(x): return str(x["goal"]))
	t.check(goals.has("Tools") and goals.has("Fire and light") and goals.has("Hunting and traps"), "the tiles name the stick's goals (%s)" % str(goals))
	var order := tiles.slice(0, tiles.size() - 2).map(func(x): return CraftChoices.cfg()["groups"].find(str(x["goal"])))
	var sorted := order.duplicate()
	sorted.sort()
	t.check(order == sorted, "the goal tiles follow the data's group order")
	var every: Dictionary = tiles[-2]
	t.check(int(every["ready"]) + int(every["later"]) == CraftChoices.visible_entries(all, a.held_tool(1)[0])["rows"].filter(func(x): return not x.has("heading")).size(),
		"the Everything tile counts what the whole list shows")
	var per_goal := 0
	for tile in tiles.slice(0, tiles.size() - 2):
		per_goal += int(tile["ready"]) + int(tile["later"])
	t.check(per_goal >= int(every["ready"]) + int(every["later"]) and per_goal <= all.size(),
		"each recipe sits in one goal (tiles hold %d of %d)" % [per_goal, all.size()])
	var tools_rows := CraftInWorld.rows(e, a, 1, false, "Tools")
	t.check(tools_rows.size() >= 2 and tools_rows.all(func(r): return r.get("heading", false) or str(r["id"]) in [CraftInWorld.TAKE, CraftInWorld.MORE] or CraftChoices.group_of(str(r["id"])) == "Tools"),
		"a goal's list holds only that goal's recipes")
	t.check(str(CraftInWorld.rows(e, a, 1, true)[-1]["id"]) == CraftInWorld.TAKE, "without a goal the whole list is still there")

	# Pictures: no tile or row of any stock goes without one.
	var blank := []
	for tile in tiles:
		if str(tile["goal"]) == CraftInWorld.TAKE:
			continue
		if CraftPicker.output_icon(e, str(tile["out"])) == null:
			blank.append(str(tile["goal"]))
	t.check(blank.is_empty(), "every goal tile has an item picture (%s)" % str(blank))
	var no_pic := []
	for rid in GameData.recipes_for_input("stick"):
		if CraftPicker.icon_for(e, rid) == null:
			no_pic.append(rid)
	t.check(no_pic.is_empty(), "every recipe row for a stick has an item picture (%s)" % str(no_pic))

	# The picker: tiles, a goal's list, back to the tiles.
	var picker := CraftPicker.new()
	t.root.add_child(picker)
	picker.setup(a)
	var got := []
	picker.chosen.connect(func(wid, rid): got.append([wid, rid]))
	picker.open_on(id)
	t.check(picker.is_open() and picker._on_tiles and picker.selected_id() == "" and picker._grid.get_child_count() == tiles.size(),
		"E opens a long list on its goal tiles (%d)" % picker._grid.get_child_count())
	var with_tex := 0
	for box in picker._grid.get_children():
		var rect: TextureRect = box.get_child(0).get_child(0)
		if rect.texture != null:
			with_tex += 1
	t.check(with_tex == tiles.size(), "each tile shows a picture (%d of %d)" % [with_tex, tiles.size()])
	picker.move(1)
	picker.move(-1)
	var tools_at := goals.find("Tools")
	picker.move(tools_at - picker._tsel)
	picker.take()
	t.check(not picker._on_tiles and picker._goal == "Tools" and picker.is_open() and picker._rows.size() < all.size(),
		"a tile opens a shorter list for its goal (%d rows)" % picker._rows.size())
	t.check(picker._grid.get_child_count() == picker._rows.size() and picker._rows.all(func(r): return not r.get("heading", false)),
		"a goal's recipes are tiles, one for each row, with no heading rows (%d)" % picker._rows.size())
	var no_tex := 0
	for tile in picker._grid.get_children():
		if ((tile.get_child(0) as VBoxContainer).get_child(0) as TextureRect).texture == null:
			no_tex += 1
	t.check(no_tex == 0, "every recipe tile shows an item picture (%d without)" % no_tex)
	# The cursor over a tile highlights it; the highlight moves without rebuilding the tiles.
	var first_tile_node: Node = picker._grid.get_child(0)
	picker.hover(2)
	t.check(picker._sel == 2 and picker._grid.get_child(0) == first_tile_node, "the cursor over a tile highlights it without rebuilding the tiles")
	picker.back()
	t.check(picker.is_open() and picker._on_tiles, "Esc goes back from the list to the tiles")
	picker.move(tools_at - picker._tsel)
	picker.take()
	var club_at := -1
	for i in picker._rows.size():
		if str(picker._rows[i]["id"]) == "club":
			club_at = i
	t.check(club_at >= 0, "the Tools list holds the club")
	picker.hover(club_at)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	picker._tile_input(press, club_at)
	t.check(picker.is_open(), "the button going down on a tile takes nothing yet")
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	picker._tile_input(release, club_at)
	t.check(not picker.is_open() and got.size() == 1 and got[0] == [id, "club"], "a click on a recipe tile hands on that recipe (%s)" % [got])
	var other := CraftPicker.new()
	t.check(other.get_class() == "PanelContainer", "the picker is a panel")
	other.queue_free()

	# The pick-it-up tile closes the list and hands the stock back.
	var back_got := []
	picker.take_back.connect(func(wid): back_got.append(wid))
	picker.open_on(id)
	picker.move(tiles.size() - 1 - picker._tsel)
	picker.take()
	t.check(not picker.is_open() and back_got == [id], "the last tile picks the stock back up")
	picker.open_on(id)
	picker.back()
	t.check(not picker.is_open(), "Esc on the tiles closes the list")
	# A name too long for a tile's three lines leaves off its note in brackets
	# (build 15's picture tour: "Stone sickle (three flakes glued in a" was cut off).
	var font: Font = ThemeDB.fallback_font
	var w := CraftPicker.TILE_W - 14.0
	var px := CraftPicker.TILE_NAME_PX
	var long_name := "Stone sickle (three flakes glued in a grooved haft)"
	var shown := CraftPicker.tile_name(long_name, font, px, w, CraftPicker.TILE_NAME_LINES)
	t.check(CraftPicker._lines_of(long_name, font, px, w) <= CraftPicker.TILE_NAME_LINES or shown == "Stone sickle",
		"a tile name too long for its lines drops its bracketed note (%s)" % shown)
	t.check(CraftPicker.tile_name("Club", font, px, w, CraftPicker.TILE_NAME_LINES) == "Club", "a short tile name is kept whole")

	# A short list and started work skip the tiles.
	var chosen := e.duplicate(true)
	Crafting.choose(chosen, "club")
	t.check(CraftChoices.goal_tiles(CraftChoices.entries(a, 1, chosen), ToolDefs.HAND).is_empty(), "a piece with a recipe chosen opens the whole list, no tiles")
	t.check(CraftChoices.goal_tiles(all.slice(0, 5), ToolDefs.HAND).is_empty(), "a list of a few recipes needs no tiles")
	picker.queue_free()
	a.request_craft_take_back(1, id)
	_restore(a, saved_pos, saved_last, was_frozen)


static func _restore(a: GameAuthority, pos: Vector3, last, frozen: bool) -> void:
	a.players[1]["pos"] = pos
	a.players[1][CraftChoices.LAST_KEY] = last
	a.survival_frozen = frozen
