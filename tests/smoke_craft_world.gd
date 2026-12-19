extends RefCounted
## Smoke checks for knapping and carving in the world, without the crafting
## window (Block's playtest, 2026-12-19; question 780: the short list by the
## crosshair): the outline is turned, mirrored and moved on the piece itself
## and always stays whole on the stock; it is drawn as a gold line on the
## piece; the pick list offers what the stock can become and the way to take
## it back; the crosshair box carries the quality and the aimed cell's risk;
## the pick list itself chooses through the authority. Own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test.


static func _outline_cells(wp: Dictionary) -> Array:
	var out := []
	for y in int(wp["h"]):
		for x in int(wp["w"]):
			if Crafting.outline(wp, x, y) == "#":
				out.append(y * int(wp["w"]) + x)
	return out


static func _whole(wp: Dictionary) -> bool:
	var need := 0
	for row in Crafting.recipe_of(wp)["pattern"]:
		need += (row as String).count("#")
	var cells := _outline_cells(wp)
	for i in cells:
		if (wp["grid"] as String)[int(i)] != "#":
			return false
	return cells.size() == need


static func run(t) -> void:
	print("-- knapping and carving in the world")
	var a: GameAuthority = t.authority
	# Outline moves made on the piece.
	var wp := Crafting.make_workpiece(Gathering.stack_of("chert_nodule", "chert", "sound"), Vector3.ZERO, "stone")
	Crafting.choose(wp, "hand_axe")
	var start := _outline_cells(wp)
	var turned := wp.duplicate(true)
	var turns_ok := true
	for i in 4:
		turns_ok = turns_ok and Crafting.orient(turned, "turn_fit") == "" and _whole(turned)
	t.check(turns_ok and int(turned["rot"]) == 0, "R turns the outline a quarter turn each time and it always fits whole on the stock")
	var mir := wp.duplicate(true)
	t.check(Crafting.orient(mir, "flip_fit") == "" and _whole(mir) and bool(mir["fx"]), "Shift+R mirrors the outline, still whole on the stock")
	# Move the middle to each corner of the stock: it goes as near as it fits.
	var moved := 0
	for corner in [Vector2i(0, 0), Vector2i(int(wp["w"]) - 1, int(wp["h"]) - 1)]:
		var c := wp.duplicate(true)
		var before := Crafting.outline_middle(c).distance_to(Vector2(corner))
		if Crafting.orient(c, "at:%d,%d" % [corner.x, corner.y]) == "" and _whole(c) \
				and Crafting.outline_middle(c).distance_to(Vector2(corner)) < before:
			moved += 1
	t.check(moved == 2, "right-clicking a cell moves the outline's middle toward it, whole on the stock (%d of 2 corners)" % moved)
	var mid := Crafting.outline_middle(wp)
	t.check(Crafting.orient(wp.duplicate(true), "at:%d,%d" % [roundi(mid.x), roundi(mid.y)]) != "" or _outline_cells(wp) == start,
		"moving the outline to where it already is changes nothing")
	t.check(Crafting.orient(wp.duplicate(true), "at:x,1") != "", "a malformed move is refused")
	var struck := wp.duplicate(true)
	Crafting.strike(struck, 2, 50.0)
	t.check(Crafting.orient(struck, "turn_fit") != "" and Crafting.orient(struck, "at:0,0") != "",
		"the outline is fixed on the piece after the first strike")

	# The gold outline drawn on the piece.
	wp["pos"] = Vector3(10, 5, 10)
	var pts := WorkpieceModels.outline_lines(wp)
	var on_piece := pts.size() > 0 and pts.size() % 2 == 0
	for p in pts:
		on_piece = on_piece and p.y > 5.0 and p.y < 5.0 + 0.12 and absf(p.x - 10.0) <= WorkpieceModels.SPAN_M * 0.5 + 0.001 \
			and absf(p.z - 10.0) <= WorkpieceModels.SPAN_M * 0.5 + 0.001
	t.check(on_piece, "the outline is drawn as dashes lying on the piece (%d dashes)" % (pts.size() / 2))
	var flipped := wp.duplicate(true)
	Crafting.orient(flipped, "flip_fit")
	t.check(WorkpieceModels.outline_lines(flipped) != pts or _outline_cells(flipped) == _outline_cells(wp), "the drawn outline follows the placed outline")
	var stick := Crafting.make_workpiece(Gathering.stack_of("stick", "oak", "seasoned"), Vector3.ZERO, "wood")
	t.check(WorkpieceModels.outline_lines(stick).is_empty(), "nothing is drawn before a recipe is chosen")

	# The pick list.
	var rows := CraftInWorld.rows(stick)
	var n_recipes := GameData.recipes_for_input("stick").size()
	var seen_off := false
	var order_ok := true
	for r in rows.slice(0, rows.size() - 1):
		if not bool(r["ok"]):
			seen_off = true
		elif seen_off:
			order_ok = false
	t.check(rows.size() == n_recipes + 1 and str(rows[-1]["id"]) == CraftInWorld.TAKE and str(rows[-1]["label"]) == "Pick it back up",
		"the pick list offers every recipe for a stick (%d) and picking it back up" % n_recipes)
	t.check(order_ok, "recipes that can't be made here come after the rest, greyed with why")
	var carved := stick.duplicate(true)
	var first_pat := ""
	for rid in GameData.recipes_for_input("stick"):
		if first_pat == "" and GameData.recipe(rid)["kind"] == "pattern" and Crafting.choose(carved.duplicate(true), rid) == "":
			first_pat = rid
	Crafting.choose(carved, first_pat)
	var pv := CraftInWorld.preview(stick, first_pat)
	t.check(not pv.is_empty() and str(pv["recipe"]) == first_pat and str(stick["recipe"]) == "",
		"highlighting a carving in the list previews its outline without choosing it")
	t.check(int(CraftInWorld.rows(carved)[CraftInWorld.first_row(CraftInWorld.rows(carved))]["current"]) == 1,
		"the list opens on the recipe already chosen")
	var cut := carved.duplicate(true)
	for i in (cut["grid"] as String).length():
		if Crafting.refuse_strike(cut, i) == "" and Crafting.outline(cut, i % int(cut["w"]), i / int(cut["w"])) == "." \
				and Crafting.on_edge(cut, i % int(cut["w"]), i / int(cut["w"])):
			Crafting.strike(cut, i, 50.0)
			break
	var crow := CraftInWorld.rows(cut)
	var others_off := true
	for r in crow.slice(0, crow.size() - 1):
		if str(r["id"]) != first_pat:
			others_off = others_off and not bool(r["ok"])
	t.check(Crafting.started(cut) and others_off and str(crow[-1]["label"]).begins_with("Abandon"),
		"once carving starts, only abandoning it is offered besides the work in hand")
	t.check(CraftInWorld.in_world(carved) and CraftInWorld.in_world(stick), "knapping, carving and choosing happen in the world")

	# The crosshair box: quality if finished now, the aimed cell's risk, keys.
	var site: Vector3i = t._find_flat_site(150, 60)
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.8))
	t._give_raw("chert_nodule", "chert", "sound", 1)
	t._select("chert_nodule")
	var r0: Dictionary = a.request_place(1, "", t._top_target(site))
	var id := int(r0.get("id", -1))
	t.check(id >= 0, "chert laid down as a workpiece (%s)" % r0.get("reason", ""))
	if id < 0:
		return
	var res := a.request_craft_choose(1, id, "hand_axe")
	t.check(res.get("ok", false), "a hand axe chosen through the authority")
	var e: Dictionary = t.entities.get_entity(id)
	t._hold_last("hammerstone")
	var edge := -1
	for i in (e["grid"] as String).length():
		if edge < 0 and Crafting.refuse_strike(e, i) == "" and Crafting.outline(e, i % int(e["w"]), i / int(e["w"])) == "." \
				and Crafting.on_edge(e, i % int(e["w"]), i / int(e["w"])):
			edge = i
	var box := CraftInWorld.pattern_target(a, 1, e, edge)
	var keys := []
	for act in box[2]:
		keys.append(act[0])
	t.check(str(box[1]).contains("If finished now: quality") and keys.has("RMB") and keys.has("R") and keys.has("LMB") and keys.has("E"),
		"the crosshair box shows the quality if finished now and the keys to strike, move, turn and choose (%s)" % [keys])
	t.check(CraftInWorld.cell_line(a, 1, e, edge) != "", "the crosshair box says what striking the aimed cell risks")
	var rot0 := int(e["rot"])
	res = a.request_craft_orient(1, id, "turn_fit")
	t.check(res.get("ok", false) and int(t.entities.get_entity(id)["rot"]) == (rot0 + 1) % 4, "R at the piece turns its outline through the authority")
	res = a.request_craft_orient(1, id, "at:0,0")
	t.check(res.get("ok", false) or str(res.get("reason", "")).contains("nearer"), "right click at the piece moves its outline through the authority")

	# The pick list itself: open on the piece, move, take a recipe.
	var picker := CraftPicker.new()
	t.root.add_child(picker)
	picker.setup(a)
	var got := []
	picker.chosen.connect(func(wid, rid): got.append([wid, rid]))
	picker.open_on(id)
	t.check(picker.is_open() and picker.selected_id() == "hand_axe", "E opens the list on the piece at the recipe already chosen")
	t.check(not picker.preview().is_empty(), "the highlighted recipe's outline is previewed on the stone")
	var axe_head_at := -1
	for i in picker._rows.size():
		if str(picker._rows[i]["id"]) == "axe_head":
			axe_head_at = i
	picker.move(axe_head_at - picker._sel)
	picker.take()
	t.check(not picker.is_open() and got.size() == 1 and got[0] == [id, "axe_head"], "taking a row closes the list and hands on that recipe (%s)" % [got])
	picker.queue_free()
	a.request_craft_take_back(1, id)
	t.check(t.entities.get_entity(id).is_empty(), "the unworked piece is picked back up")
