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
	var way: Dictionary = hafted["ways"][0]
	var kn := {}
	for i in way["in"]:
		kn[i] = true
	for w in way["works"]:
		if not (w["ok"] as Array).is_empty():
			kn[w["ok"][0]] = true
	var st1 := TechGraph.states(g, kn, {})
	t.check(st1["hafted_stone_axe"]["s"] == TechGraph.READY, "everything its recipe needs found: the hafted axe is ready")
	var drop := str(way["in"][0])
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
	var branches := TechGraph.visible(g, st1, TechGraph.MODE_ALL, {}, false)
	var hidden := 0
	for box: String in vall:
		if not nodes[box]["leaf"] and TechGraph.is_end(nodes[box]) and not branches.has(box):
			hidden += 1
	t.check(TechPrefs.DEFAULT_ENDS and hidden > 0, "finished goods appear by default and can be hidden")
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
		for src in nodes[nid]["ins"]:
			if vall.has(src) and nodes[nid]["ins"][src] != "tool":
				total += 1
				if (lay["pos"][src] as Vector2i).x <= (lay["pos"][nid] as Vector2i).x:
					left_of += 1
	t.check(total > 0 and float(left_of) / total > 0.9, "material and process lines run left to right (%d of %d)" % [left_of, total])
	# Choices kept between runs.
	TechPrefs.reset_cache()
	TechPrefs.set_mode(TechGraph.MODE_ALL, false)
	TechPrefs.set_off({"tools": true, "metal": true}, false)
	t.check(TechPrefs.mode() == "all" and TechPrefs.off().has("metal") and not TechPrefs.off().has("fire"), "the Show choice and switched-off segments are remembered")
	TechPrefs.set_mode("nonsense", false)
	t.check(TechPrefs.mode() == TechGraph.MODE_FOUND, "an unknown Show choice falls back to found")
	TechPrefs.set_off({}, false)
	# The panel.
	TechPrefs.set_ends(true, false)
	var panel := TechTreePanel.new()
	panel.setup()
	t.check(not panel._ends_box.button_pressed, "hide finished goods starts unchecked")
	panel.refresh({"known": kn, "made": {}})
	t.check(panel._view.vis.has("hafted_stone_axe"), "the panel draws the hafted axe once its needs are found")
	panel._show_info("hafted_stone_axe")
	t.check(panel._info.text.contains("Needs"), "a picked box lists what it needs")
	panel._show_info("stone_hand_axe")
	t.check(panel._info.text.contains("Does the work of"), "a tool says what work it does")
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
