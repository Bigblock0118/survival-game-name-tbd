extends RefCounted
## Smoke checks for the drawn tech tree (asked for by Block, 2026-12-26;
## TechGraph, TechTreeView, TechTreePanel, TechPrefs). Found by
## tests/step_finder.gd as the step smoke_tech_graph.


static func run(t) -> void:
	print("-- progression aids: the drawn tech tree")
	var g := TechGraph.graph()
	var nodes: Dictionary = g["nodes"]
	t.check(nodes.size() > 250, "the graph has a box for every item in the recipes (%d boxes)" % nodes.size())
	var seg_ids := []
	for s in g["segments"]:
		seg_ids.append(s["id"])
	var bad_seg := []
	for nid in nodes:
		if not seg_ids.has(nodes[nid]["seg"]):
			bad_seg.append(nid)
	t.check(bad_seg.is_empty(), "every box is in a known segment (%s)" % str(bad_seg.slice(0, 5)))
	t.check(nodes["stone_hand_axe"]["seg"] == "tools" and nodes["bow"]["seg"] == "hunting", "segments: a hand axe is a tool, a bow is hunting gear")
	t.check(g["of"]["wolf_pelt_scraped"] == g["of"]["hare_pelt_scraped"], "every animal's scraped pelt is one box")
	var hafted: Dictionary = nodes["hafted_stone_axe"]
	t.check((hafted["ins"] as Dictionary).has("stone_axe_head") and (hafted["ins"] as Dictionary).has("haft"),
		"the hafted axe's box is joined to its head and haft")
	var casting: Dictionary = nodes.get("cast_axe_head", {})
	t.check(not casting.is_empty() and (casting["ins"] as Dictionary).has("group:clay_moulds"),
		"a process joins boxes too: a baked clay mould makes the cast axe head")
	t.check(g["of"]["axe_mould"] == g["of"]["hoe_mould"] and g["of"]["unfired_axe_mould"] == g["of"]["unfired_hoe_mould"] and g["of"]["axe_mould"] != g["of"]["unfired_axe_mould"],
		"the moulds are two boxes: unfired and baked")
	var missing_tools := []
	for dst: String in nodes:
		for recipe: Dictionary in nodes[dst]["ways"]:
			for work: Dictionary in recipe["works"]:
				for item: String in work["ok"]:
					var source: String = g["of"][item]
					if source != dst and not nodes[dst]["ins"].has(source):
						missing_tools.append([source, dst])
	t.check(missing_tools.is_empty(), "every capable tool links to its product")
	var has_tool_edge := false
	for nid in nodes:
		for src in nodes[nid]["ins"]:
			if nodes[nid]["ins"][src] == "tool":
				has_tool_edge = true
	t.check(has_tool_edge, "tool work is a line too (a tool to the thing it is used on)")
	# What a player has.
	var st0 := TechGraph.states(g, {}, {})
	var any_ready := false
	for nid in st0:
		if st0[nid]["s"] != TechGraph.FAR:
			any_ready = true
	t.check(not any_ready, "with nothing found, no box is made, found, ready or short")
	var rway: Dictionary = hafted["ways"][0]
	var kn := {}
	for i in rway["in"]:
		kn[i] = true
	for w in rway["works"]:
		if not (w["ok"] as Array).is_empty():
			kn[w["ok"][0]] = true
	var st1 := TechGraph.states(g, kn, {})
	t.check(st1["hafted_stone_axe"]["s"] == TechGraph.READY, "everything its recipe needs found: the hafted axe is ready")
	var drop := str(rway["in"][0])
	var kn2 := kn.duplicate()
	kn2.erase(drop)
	var st2 := TechGraph.states(g, kn2, {})
	t.check(st2["hafted_stone_axe"]["s"] == TechGraph.SHORT and (st2["hafted_stone_axe"]["miss"] as Array).size() == 1,
		"one thing short: it shows as short and names the one missing thing")
	t.check(TechGraph.states(g, kn, {"hafted_stone_axe": true})["hafted_stone_axe"]["s"] == TechGraph.MADE, "made beats ready")
	t.check(TechGraph.next_try(g, st1) != "", "something is pointed at as next to try")
	# What is shown.
	var vnext := TechGraph.visible(g, st1, TechGraph.MODE_NEXT, {})
	var vfound := TechGraph.visible(g, st1, TechGraph.MODE_FOUND, {})
	var vall := TechGraph.visible(g, st1, TechGraph.MODE_ALL, {})
	t.check(TechGraph.visible(g, st0, TechGraph.MODE_FOUND, {}).is_empty(), "the tree starts empty with nothing found")
	t.check(vnext.has("hafted_stone_axe") and vfound.has("hafted_stone_axe"), "a ready box is in the next steps and the found view")
	t.check(vnext.size() < vall.size() and vfound.size() < vall.size() / 2, "next steps and what is found show far less than the whole tree (%d, %d of %d)" % [vnext.size(), vfound.size(), vall.size()])
	var trunk_only := TechGraph.visible(g, st1, TechGraph.MODE_ALL, {}, false)
	var goods := 0
	for box: String in vall:
		if not nodes[box]["leaf"] and not trunk_only.has(box):
			goods += 1
	t.check(not TechPrefs.DEFAULT_ENDS and goods > 100 and trunk_only.size() < vall.size() / 2,
		"finished goods are off by default (Block, 2026-12-28) and the trunk is under half the whole drawing (%d goods; %d of %d)" % [goods, trunk_only.size(), vall.size()])
	t.check(not trunk_only.has("basket") and trunk_only.has("hafted_stone_axe"), "the trunk has the tools and leaves out the baskets")
	var vtools := TechGraph.visible(g, st1, TechGraph.MODE_ALL, {"tools": true})
	var tool_shown := false
	for nid in vtools:
		if nodes[nid]["seg"] == "tools" and not bool(nodes[nid]["leaf"]):
			tool_shown = true
	t.check(not tool_shown and vtools.size() < vall.size(), "switching a segment off takes its boxes away")
	# The layout.
	var lay := TechGraph.layout(g, vall)
	var seen := {}
	var dup := false
	for nid in vall:
		var p: Vector2i = lay["pos"].get(nid, Vector2i(-1, -1))
		if p.x < 0 or seen.has(p):
			dup = true
		seen[p] = true
	t.check(not dup and lay["height"] <= int(TechGraph.cfg()["rows_per_column"]), "every shown box has its own place, in columns no taller than the limit")
	var left_of := 0
	var total := 0
	for nid in vall:
		for src in nodes[nid]["main"]:
			if vall.has(src):
				total += 1
				if (lay["pos"][src] as Vector2i).x < (lay["pos"][nid] as Vector2i).x:
					left_of += 1
	t.check(total > 0 and float(left_of) / total > 0.97, "every drawn line runs left to right (%d of %d)" % [left_of, total])
	# The trunk tree (Block, 2026-12-28, question 103101).
	var trunk: Dictionary = g["trunk"]
	var ins_all := 0
	var lines := 0
	var tool_lines := 0
	for nid in trunk:
		ins_all += (nodes[nid]["ins"] as Dictionary).size()
		lines += (nodes[nid]["main"] as Array).size()
		for src in nodes[nid]["main"]:
			if nodes[nid]["ins"].get(src, "") == "tool":
				tool_lines += 1
	t.check(trunk.size() > 50 and trunk.size() < 190 and lines * 3 < ins_all,
		"the trunk is %d boxes and draws %d lines, under a third of the %d links the data has" % [trunk.size(), lines, ins_all])
	t.check(tool_lines * 5 < lines, "tool lines are a small part of what is drawn (%d of %d)" % [tool_lines, lines])
	t.check((hafted["main"] as Array).has("haft") and (hafted["main"] as Array).has("stone_axe_head") and not (hafted["main"] as Array).has("cordage")
		and (hafted["common"] as Array).has("Cordage"), "the hafted axe is drawn joined to its head and haft; cordage is named in the box")
	t.check((nodes["stone_hand_axe"]["main"] as Array).has("hammerstone"), "a box made only from found stone gets the one tool that does the work")
	var deeper := true
	for nid in nodes:
		for src in nodes[nid]["main"]:
			if int(nodes[src]["depth"]) >= int(nodes[nid]["depth"]):
				deeper = false
	t.check(deeper, "a box is always a column right of the boxes it is drawn joined to")
	t.check(not (nodes["copper_bar"]["main"] as Array).has("iron_bloom") and (nodes["iron_bloom"]["main"] as Array).has("bloomery")
		and (nodes["copper_cake"]["main"] as Array).has("crucible"), "steps a station does are linked (crucible, bloomery) and an iron bar is no step to a copper bar")
	_progression(t, g)
	_landmarks(t, g)
	t.check(nodes["stone_hand_axe"]["era"] == "stone" and nodes["copper_axe"]["era"] == "copper" and nodes["iron_anvil"]["era"] == "iron",
		"each box has an era for its stripe")
	var way := TechGraph.way_to(g, str(g["of"]["copper_axe"]))
	var at := {}
	for i in way.size():
		at[way[i]] = i
	var ordered := way.size() > 5 and way[way.size() - 1] == "copper_axe"
	for x in way:
		for p in nodes[x]["main"]:
			ordered = ordered and int(at[p]) < int(at[x])
	t.check(ordered, "the way to a box lists what it needs first and the box last (%d steps)" % way.size())
	# Choices kept between runs.
	TechPrefs.reset_cache()
	TechPrefs.set_mode(TechGraph.MODE_ALL, false)
	TechPrefs.set_off({"tools": true, "metal": true}, false)
	t.check(TechPrefs.mode() == "all" and TechPrefs.off().has("metal") and not TechPrefs.off().has("fire"), "the Show choice and switched-off segments are remembered")
	TechPrefs.set_mode("nonsense", false)
	t.check(TechPrefs.mode() == TechGraph.MODE_FOUND, "an unknown Show choice falls back to found")
	TechPrefs.set_off({}, false)
	# The panel.
	TechPrefs.set_ends(false, false)
	var panel := TechTreePanel.new()
	panel.setup()
	t.check(not panel._ends_box.button_pressed, "show finished goods starts unchecked")
	panel.refresh({"known": kn, "made": {}})
	t.check(panel._view.vis.has("hafted_stone_axe"), "the panel draws the hafted axe once its needs are found")
	panel._show_info("hafted_stone_axe")
	t.check(panel._info.get_parsed_text().contains("Needs"), "a picked box lists what it needs")
	panel._show_info("copper_axe")
	t.check(panel._info.get_parsed_text().contains("Way there") and panel._info.get_parsed_text().contains("1 "), "a picked box lists the way to it in order")
	panel._view.select("hafted_stone_axe")
	t.check(panel._view._way.has("haft") and panel._view._way.has("hafted_stone_axe") and not panel._view._way.has("copper_axe"), "the picked box lights its way back")
	var before: int = panel._view.vis.size()
	panel._on_ends(true)
	t.check(TechPrefs.ends() and panel._view.vis.size() > before, "show finished goods draws them")
	TechPrefs.set_ends(false, false)
	panel._show_info("stone_hand_axe")
	t.check(panel._info.get_parsed_text().contains("Does the work of"), "a tool says what work it does")
	panel.free()
	TechPrefs.reset_cache()
	# The guide shows it, and the list stays one click away.
	var a: GameAuthority = t.authority
	var gp := GuidePanel.new()
	gp.setup()
	gp.tech_text = func() -> String: return TechTree.page_text(a, 1)
	gp.tech_state = func() -> Dictionary: return {"known": kn, "made": {}}
	gp._fill_tree()
	gp.open_page(GuidePanel.TECH)
	t.check(gp._tech_panel.visible and not gp._text.visible, "the guide's tech tree page is the drawing")
	gp.follow("tech:tree")
	gp._tech_panel.list_requested.emit()
	t.check(not gp._tech_panel.visible and gp._text.visible and gp.shown_text().contains("tech:tree"), "the list view stays, with a link back to the tree")
	gp.follow(GuidePanel.TECH_LIST_LINK)
	t.check(gp._tech_panel.visible, "the link opens the drawing again")
	gp.follow("recipe:hafted_stone_axe")
	t.check(gp._text.visible and not gp._tech_panel.visible, "another page shows its text again")
	gp.free()


## Block, 2026-12-28: "keep it covering all progression". The boxes and steps
## the recipes can't say (data/discovery.json), checked against each other.
static func _progression(t, g: Dictionary) -> void:
	var nodes: Dictionary = g["nodes"]
	var boxes := {}
	for box: Dictionary in TechGraph.cfg()["boxes"]:
		boxes[str(box["id"])] = box
	var unknown := []
	for step: Dictionary in TechGraph.cfg()["steps"]:
		var ids := [str(step["to"])]
		for way: Array in step["ways"]:
			ids.append_array(way)
		for id in ids:
			if not (boxes.has(str(id)) or GameData.has_item(str(id))):
				unknown.append(id)
	for nid: String in boxes:
		var box: Dictionary = boxes[nid]
		if not GuideBook.exists(str(box["page"])) or BlockTextures.icon(str(box["icon"])) == null:
			unknown.append(nid)
		for key: String in box["keys"]:
			if not key.begins_with("journal:") and not GameData.has_item(key.get_slice(StoneLooks.SEP, 0)):
				unknown.append(key)
	t.check(unknown.is_empty(), "every step and box names real items, boxes, pictures and guide pages (%s)" % str(unknown.slice(0, 5)))
	var shown: Dictionary = g["trunk"]
	var absent := ["fire_drill", "bow_drill", "drying_rack", "warp_loom", "updraft_kiln", "waterwheel_mill", "trip_hammer", "iron_tools"].filter(
		func(id: String) -> bool: return not shown.has(g["of"][id]))
	t.check(absent.is_empty(), "fire, the workstations and the mills are boxes without asking for finished goods (%s)" % str(absent))
	var way := TechGraph.way_to(g, "iron_tools")
	var order := ["copper_cake", "bronze_metal", "bronze_pick", "iron_ore", "iron_bloom", "iron_bar", "iron_tools"]
	var last := -1
	var in_order := true
	for id: String in order:
		in_order = in_order and way.find(id) > last
		last = way.find(id)
	t.check(in_order and way.has("tin_cake") and way.has("bronze_hammer") and way.has("forge_hearth") and way.has("bloomery"),
		"the way to iron goes through copper, tin, bronze, the bronze pick and hammer, the bloomery and the forge")
	t.check(not (nodes["cast_axe_head"]["ins"] as Dictionary).has("copper_bar") and (nodes["cast_axe_head"]["ins"] as Dictionary).has("crucible")
		and (nodes["cast_axe_head"]["common"] as Array).has(nodes["crucible"]["name"]),
		"a copper head is cast from the crucible, not forged from a bar (that is iron's way); the crucible is named, not drawn")
	var pick := {"item": "copper_pick", "state": {"parts": [{"role": "head", "material": "bronze"}]}}
	var key := TechTree.metal_key(pick)
	t.check(key == "copper_pick" + StoneLooks.SEP + "bronze" and TechTree.metal_key({"item": "copper_pick"}) == "",
		"a bronze pick is noted apart from a copper one (%s)" % key)
	var copper := TechGraph.states(g, {"copper_pick": true}, {})
	var bronze := TechGraph.states(g, {"copper_pick": true, key: true}, {})
	t.check(copper["iron_ore"]["s"] != TechGraph.READY and copper["bronze_pick"]["s"] != TechGraph.HAVE,
		"a copper pick opens no iron ore")
	t.check(bronze["bronze_pick"]["s"] == TechGraph.HAVE and bronze["iron_ore"]["s"] == TechGraph.READY,
		"a bronze pick counts as the bronze pick box and puts iron ore within reach")
	var built := TechGraph.states(g, {"journal:forge": true}, {"journal:forge": true})
	t.check(built["forge_hearth"]["s"] == TechGraph.MADE, "a forge the journal notes as built counts as made")


## Block, 2026-12-28: age bands, turning points, clues and the pinned project.
static func _landmarks(t, g: Dictionary) -> void:
	var nodes: Dictionary = g["nodes"]
	var order := TechGraph.era_order()
	var back := 0
	var all := {}
	for nid in nodes:
		if not bool(nodes[nid]["leaf"]):
			all[nid] = true
		for src in nodes[nid]["main"]:
			if order.find(str(nodes[src]["era"])) > order.find(str(nodes[nid]["era"])):
				back += 1
	t.check(back == 0 and order.size() == 5, "no line runs back into an older age (%d)" % back)
	var lay := TechGraph.layout(g, all)
	var seen: Array = []
	var runs := true
	for c: Dictionary in lay["cols"]:
		if seen.is_empty() or str(seen[-1]) != str(c["era"]):
			runs = runs and not seen.has(str(c["era"]))
			seen.append(str(c["era"]))
	t.check(runs and seen == order, "the tree is laid out as one band per age, oldest first: %s" % str(seen))
	t.check(nodes["updraft_kiln"]["era"] == "hearth" and nodes["fireclay"]["era"] == "hearth" and nodes["crucible"]["era"] == "copper",
		"the hearth and clay age holds the clay work and the kiln")
	for k in TechGraph.cfg()["keystones"]:
		t.check(nodes.has(str(k)) and (g["trunk"] as Dictionary).has(str(k)), "turning point %s is a box in the trunk" % k)
	for k in TechGraph.cfg()["clues"]:
		t.check((g["of"] as Dictionary).has(str(k)), "the clue for %s is for a box in the tree" % k)
	var tin := str(nodes[g["of"]["tin_sand"]]["name"])
	var found := TechGraph.missing_clues(g, [tin, "no such thing"])
	t.check(found.size() == 1 and str(found[0][1]).contains("granite moor"), "a missing thing says where to look")
	# Fit shows every age at once on an ordinary screen, far enough out to name the turning points.
	var wide := {}
	for nid in nodes:
		if (g["trunk"] as Dictionary).has(nid) and not bool(nodes[nid]["leaf"]):
			wide[nid] = true
	var view := TechTreeView.new()
	view.size = Vector2(1540, 690)
	view.set_data(g, {}, wide, TechGraph.layout(g, wide), false)
	view.fit()
	t.check(view.tree_size().x * view.zoom <= view.size.x and view.zoom < TechTreeView.OVERVIEW_ZOOM,
		"Fit shows all five ages (%.0f px wide at zoom %.3f)" % [view.tree_size().x, view.zoom])
	view.free()
	# The pinned project.
	TechPin.reset_cache()
	TechPin.set_pin(7, "", false)
	t.check(TechPin.view({}, 7, false).is_empty(), "nothing pinned shows nothing")
	TechPin.set_pin(7, "hafted_stone_axe", false)
	var v := TechPin.view({}, 7, false)
	t.check(str(v.get("title", "")) == str(nodes["hafted_stone_axe"]["name"]) and (v["lines"] as PackedStringArray).size() == TechPin.SHOWN
		and str(v["lines"][0]).begins_with("Find "), "a pin shows the next two things to find: %s" % str(v.get("lines")))
	var kn := {}
	for x in TechGraph.way_to(g, "hafted_stone_axe"):
		if x != "hafted_stone_axe":
			for m in nodes[x]["members"]:
				kn[str(m)] = true
	var last := TechPin.next_lines(g, kn, "hafted_stone_axe")
	t.check(last.size() == 1 and last[0] == "Make " + str(nodes["hafted_stone_axe"]["name"]), "with every part in hand it says to make it: %s" % str(last))
	kn["hafted_stone_axe"] = true
	t.check(TechPin.view(kn, 7, false).is_empty() and TechPin.pinned(7) == "", "a pin the player now has comes down")
	var pinner := HudPin.new()
	pinner.show_view({"title": "A", "lines": PackedStringArray(["Find B", "Make C"]), "icon": "hammerstone"})
	t.check(pinner.visible and pinner._lines.text == "Find B\nMake C", "the corner lists the next steps")
	pinner.show_view({})
	t.check(not pinner.visible, "and hides without a pin")
	pinner.free()
	var panel := TechTreePanel.new()
	panel.setup()
	var picked: Array = []
	panel.unread = {"hammerstone": true}
	panel.on_seen = func(nid: String) -> void: picked.append(nid)
	panel.refresh({"known": {}, "made": {}, "seed": 7})
	panel._view.select("hammerstone")
	t.check(panel._view.unread.is_empty() and picked == ["hammerstone"], "picking a box with a dot clears it and says so")
	TechPin.set_pin(7, "hammerstone", false)
	panel.refresh({"known": {}, "made": {}, "seed": 7})
	panel._show_info("hammerstone")
	t.check(panel._view.pinned == "hammerstone" and panel._pin_button.text == TechGraph.label("unpin") and panel._head.get_parsed_text().begins_with("Pinned"),
		"the page shows the pinned project")
	TechPin.set_pin(7, "", false)
	panel.free()
	TechPin.reset_cache()
