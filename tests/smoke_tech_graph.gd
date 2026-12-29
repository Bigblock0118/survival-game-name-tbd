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
	_pages(t, g, vall)
	_building(t, g)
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
	t.check(deeper, "a box is always deeper than the boxes it is drawn joined to")
	t.check(not (nodes["copper_bar"]["main"] as Array).has("iron_bloom") and (nodes["iron_bloom"]["main"] as Array).has("bloomery")
		and (nodes["copper_cake"]["main"] as Array).has("crucible"), "steps a station does are linked (crucible, bloomery) and an iron bar is no step to a copper bar")
	_progression(t, g)
	_landmarks(t, g)
	t.check(nodes["stone_hand_axe"]["era"] == "stone" and nodes["copper_axe"]["era"] == "copper" and nodes["iron_anvil"]["era"] == "iron",
		"each box has an age, so it has one page")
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
	_panel(t, g, kn)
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


## Block, 2026-12-28: chapter pages (an overview and one page per age).
static func _pages(t, g: Dictionary, vall: Dictionary) -> void:
	var nodes: Dictionary = g["nodes"]
	var order := TechGraph.era_order()
	t.check(TechPages.ids() == [TechPages.OVERVIEW] + order, "the tabs are the overview and the five ages, oldest first")
	for page: String in order:
		var lay := TechPages.layout(g, vall, page)
		var pos: Dictionary = lay["pos"]
		var want := 0
		for nid in vall:
			if str(nodes[nid]["era"]) == page and not bool(nodes[nid]["leaf"]) and not bool(nodes[nid].get("part", false)):
				want += 1
		var pills := {}
		for group: Dictionary in lay["pills"]:
			for nid in group["ids"]:
				pills[nid] = true
		var apart := true
		var full := {}
		var rows := 0.0
		for nid in pos:
			var p: Vector2 = pos[nid]
			full[int(p.x)] = int(full.get(int(p.x), 0)) + 1
			rows = maxf(rows, p.y)
			for o in pos:
				if o != nid and int((pos[o] as Vector2).x) == int(p.x) and absf((pos[o] as Vector2).y - p.y) < 0.999:
					apart = false
		var tallest := 0
		for c in full:
			tallest = maxi(tallest, int(full[c]))
		var most := TechPages.COLS if pills.is_empty() else TechPages.COLS_PILLS
		t.check(pos.size() == want and apart and int(lay["cols"]) <= most and rows <= tallest + TechPages.SPARE_ROWS,
			"the %s page holds its %d boxes apart, in %d columns and no taller than its fullest and a bit" % [page, pos.size(), int(lay["cols"])])
		var back := 0
		for e: Array in lay["edges"]:
			if (pos[e[0]] as Vector2).x > (pos[e[1]] as Vector2).x:
				back += 1
		var unnamed := []
		for nid in pos:
			for src in nodes[nid]["main"]:
				if str(nodes[src]["era"]) != page and not bool(nodes[src]["leaf"]) and not pills.has(src):
					unnamed.append(src)
		t.check(back == 0 and unnamed.is_empty(), "%s: no arrow runs backwards and earlier ages are named at the left (%s)" % [page, str(unnamed.slice(0, 3))])
	var over := TechPages.layout(g, {}, TechPages.OVERVIEW)
	var marks: Array = TechGraph.cfg()["keystones"]
	t.check((over["pos"] as Dictionary).size() == marks.size() and marks.size() >= 10 and marks.size() <= 14 and (over["pills"] as Array).is_empty(),
		"the overview is the %d turning points on their own, whatever is filtered" % marks.size())


## Block, 2026-12-29: the building parts go on the age pages, under each tree,
## each saying what it takes.
static func _building(t, g: Dictionary) -> void:
	var nodes: Dictionary = g["nodes"]
	var of: Dictionary = g["of"]
	var listed := TechBuilding.entries()
	var wrong := []
	var silent := []
	for id: String in listed:
		if not of.has(id) or (g["trunk"] as Dictionary).has(of[id]):
			wrong.append(id)
		elif TechBuilding.takes(of[id]) == "":
			silent.append(id)
	t.check(listed.size() > 30 and wrong.is_empty(), "every listed building part is a box of its own, not one of the tree's (%s)" % str(wrong))
	t.check(silent.is_empty(), "every building part says what it takes (%s)" % str(silent))
	var unlisted := []
	var skip: Array = TechBuilding.cfg().get("skip", [])
	for id: String in GameData.items():
		var it := GameData.item(id)
		if not (it.has("places_shape") or it.has("places_block") or it.has("roof_cover") or it.has("ladder")):
			continue
		if not (listed.has(id) or skip.has(id) or (of.has(id) and (g["trunk"] as Dictionary).has(of[id]))):
			unlisted.append(id)
	t.check(unlisted.is_empty(), "every placed building item is on the tree, listed under it or left out on purpose (%s)" % str(unlisted))
	t.check(TechBuilding.takes("plank_block") == "%s ×4" % ItemDefs.item_name("plank"), "a part's line is counted from its recipe (%s)" % TechBuilding.takes("plank_block"))
	t.check(not (nodes["plank_door"]["main"] as Array).has("razor_shell"), "a plank door is not drawn as needing a razor shell")
	var kn := {}
	for id in GameData.items():
		kn[str(id)] = true
	var st := TechGraph.states(g, kn, {})
	var vis := TechGraph.visible(g, st, TechGraph.MODE_FOUND, {}, false)
	var shown := 0
	var in_tree := []
	for age: String in TechGraph.era_order():
		var lay := TechPages.layout(g, vis, age)
		for kind: Dictionary in lay["building"]:
			shown += (kind["ids"] as Array).size()
			for nid in kind["ids"]:
				if (lay["pos"] as Dictionary).has(nid):
					in_tree.append(nid)
	t.check(shown == listed.size() and in_tree.is_empty(), "with everything found each part is under one age's tree and not in it (%d of %d)" % [shown, listed.size()])
	var none := TechPages.layout(g, {}, "stone")["building"] as Array
	t.check(not none.is_empty() and (none[0]["ids"] as Array).is_empty() and int(none[0]["more"]) > 0, "parts not yet in reach are counted, not named")
	t.check(TechBuilding.columns(g, vis, "stone", {"building": true}).is_empty(), "the building segment switched off takes the section away")
	var panel := TechTreePanel.new()
	panel.setup()
	panel.refresh({"known": kn, "made": {}})
	panel.show_tab("stone")
	t.check(panel.parts_button.visible and panel._view.has_parts() and panel._view.has("plank_door"), "the Stone page lists the plank door under its tree")
	panel.go_to("plank_door")
	t.check(panel._view.selected == "plank_door" and panel._info.get_parsed_text().contains(TechGraph.label("takes")), "picking a part says what it takes")
	panel.show_tab(TechPages.OVERVIEW)
	t.check(not panel.parts_button.visible and not panel._view.has_parts(), "the overview has no building parts")
	panel.free()


## The page: tabs, one Filter menu and the card beside a picked box.
static func _panel(t, g: Dictionary, kn: Dictionary) -> void:
	var nodes: Dictionary = g["nodes"]
	TechPrefs.set_ends(false, false)
	TechPin.reset_cache()
	TechPin.set_pin(0, "", false)
	var panel := TechTreePanel.new()
	panel.setup()
	var pop := panel.filter_button.get_popup()
	var ends := pop.get_item_index(TechTreePanel.MENU_ENDS)
	t.check(not pop.is_item_checked(ends), "show finished goods starts unchecked")
	panel.refresh({"known": kn, "made": {}})
	t.check(panel._tab == TechPages.OVERVIEW and (panel._tabs[TechPages.OVERVIEW] as Button).button_pressed, "with nothing pinned the tree opens on the overview")
	panel.show_tab("copper")
	panel.show_tab("stone")
	var on := panel._tabs.values().filter(func(b: Button) -> bool: return b.button_pressed)
	t.check(on.size() == 1 and on[0] == panel._tabs["stone"], "only the shown page's tab is lit")
	t.check(panel._view.has("hafted_stone_axe"), "the panel draws the hafted axe once its needs are found")
	panel._view.select("hafted_stone_axe")
	t.check(panel._info.get_parsed_text().contains("Needs"), "a picked box lists what it needs")
	t.check(panel._view._way.has("haft") and panel._view._way.has("hafted_stone_axe") and not panel._view._way.has("copper_axe"), "the picked box lights its way back")
	panel.go_to("copper_axe")
	var text := panel._info.get_parsed_text()
	t.check(panel._tab == "copper" and panel._view.selected == "copper_axe", "a box can be asked for on its age's page")
	var way := TechGraph.way_to(g, "copper_axe")
	var named := way.filter(func(x: String) -> bool: return text.contains(str(nodes[x]["name"])))
	t.check(text.contains("Next steps") and text.contains("more after these") and way.size() > TechTreePanel.STEPS and named.size() < way.size(),
		"the card names the next few steps, not the whole way (%d of %d)" % [named.size(), way.size()])
	panel._on_meta("done")
	var opened := panel._info.get_parsed_text()
	t.check(text.contains("earlier step") and opened.length() > text.length(), "finished steps fold into one row that opens")
	panel.show_tab(TechPages.OVERVIEW)
	t.check(panel._info.get_parsed_text().contains(TechGraph.label("show_on") % "Copper"), "on the overview the card links to the box's page")
	panel.go_to("tin_cake")
	var card := panel._info.get_parsed_text()
	var washed := str(nodes["tin_stone"]["name"])
	t.check(not card.contains("Still needed") or not card.contains(washed) or (panel._view.named("tin_stone") and not panel._sealed("tin_stone")),
		"a thing the card says is still needed is never a ??? below it")
	panel._view.select("")
	var before: int = panel._view.vis.size()
	panel._on_menu(TechTreePanel.MENU_ENDS)
	t.check(TechPrefs.ends() and pop.is_item_checked(ends) and panel._view.vis.size() > before, "show finished goods draws them")
	panel._on_menu(TechTreePanel.MENU_ENDS)
	panel._on_menu(TechTreePanel.MENU_NEXT + TechTreePanel.MODES.find(TechGraph.MODE_ALL))
	t.check(TechPrefs.mode() == TechGraph.MODE_ALL, "the Filter menu picks what is shown")
	panel._on_menu(TechTreePanel.MENU_NEXT + TechTreePanel.MODES.find(TechGraph.MODE_FOUND))
	panel.show_tab("stone")
	panel._view.select("stone_hand_axe")
	t.check(panel._info.get_parsed_text().contains("Does the work of"), "a tool says what work it does")
	panel.free()
	TechPrefs.reset_cache()


## Block, 2026-12-28: ages, turning points, clues and the pinned project.
static func _landmarks(t, g: Dictionary) -> void:
	var nodes: Dictionary = g["nodes"]
	var order := TechGraph.era_order()
	var back := 0
	for nid in nodes:
		for src in nodes[nid]["main"]:
			if order.find(str(nodes[src]["era"])) > order.find(str(nodes[nid]["era"])):
				back += 1
	t.check(back == 0 and order.size() == 5, "no line runs back into an older age (%d)" % back)
	t.check(nodes["updraft_kiln"]["era"] == "hearth" and nodes["fireclay"]["era"] == "hearth" and nodes["crucible"]["era"] == "copper",
		"the hearth and clay age holds the clay work and the kiln")
	for k in TechGraph.cfg()["keystones"]:
		t.check(nodes.has(str(k)) and (g["trunk"] as Dictionary).has(str(k)), "turning point %s is a box in the trunk" % k)
	for k in TechGraph.cfg()["clues"]:
		t.check((g["of"] as Dictionary).has(str(k)), "the clue for %s is for a box in the tree" % k)
	var tin := str(nodes[g["of"]["tin_sand"]]["name"])
	var found := TechGraph.missing_clues(g, [tin, "no such thing"])
	t.check(found.size() == 1 and str(found[0][1]).contains("granite moor"), "a missing thing says where to look")
	# The pinned project.
	TechPin.reset_cache()
	TechPin.set_pin(7, "", false)
	t.check(TechPin.view({}, 7, false).is_empty(), "nothing pinned shows nothing")
	# (the stone knife has two things to find; the hafted axe has one since no
	# razor shell is on its way)
	TechPin.set_pin(7, "stone_knife", false)
	var v := TechPin.view({}, 7, false)
	t.check(str(v.get("title", "")) == str(nodes["stone_knife"]["name"]) and (v["lines"] as PackedStringArray).size() == TechPin.SHOWN
		and str(v["lines"][0]).begins_with("Find "), "a pin shows the next two things to find: %s" % str(v.get("lines")))
	TechPin.set_pin(7, "hafted_stone_axe", false)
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
	panel.show_tab("stone")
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
