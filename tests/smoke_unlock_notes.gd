extends RefCounted
## Smoke checks for UnlockNotes (Block, 2026-12-28, question 4122: "one
## immediate grouped line on first pickup" and an unread dot on what it opens).
## Auto-discovered by step_finder.


static func run(t) -> void:
	print("-- progression aids: what a find opens, and its unread dot")
	var a: GameAuthority = t.authority
	var pos := Vector3(108.0, 40.0, 128.0)
	var saved := {}
	for pid in [2, 3]:
		saved[pid] = a.players.get(pid, null)
		a.add_player(pid, pos)
		a.players[pid]["known"] = {}
		a.players[pid]["journal"] = []
	_first_pickup(t, a)
	_grouped(t, a)
	_hints_off(t, a)
	_players_apart(t, a)
	_guide_dots(t)
	for pid in saved:
		if saved[pid] == null:
			a.players.erase(pid)
		else:
			a.players[pid] = saved[pid]


static func _fresh(a: GameAuthority, pid: int) -> UnlockNotes:
	a.players[pid]["known"] = {}
	a.players[pid]["journal"] = []
	var notes := UnlockNotes.new(false)
	notes.poll(a, pid)
	return notes


static func _first_pickup(t, a: GameAuthority) -> void:
	a.players[2]["known"] = {"clay": true}
	a.players[2]["journal"] = []
	var old := UnlockNotes.new(false)
	t.check(old.poll(a, 2) == "" and old.unread.is_empty(), "a loaded game tells nothing of what it already has")

	var notes := _fresh(a, 2)
	TechTree.learn(a, 2, "clay")
	var line := notes.poll(a, 2)
	t.check(line == "Raw clay found — opens pottery, bricks & kiln work (G)" or (line.ends_with(" found — opens pottery, bricks & kiln work (G)")),
		"the first clay says at once what it opens (got '%s')" % line)
	t.check(not notes.unread.is_empty(), "what it opens is unread")
	var scans := notes.scans
	t.check(notes.poll(a, 2) == "" and notes.scans == scans, "unchanged finds are not scanned again, and nothing more is said")
	TechTree.learn(a, 2, "clay")
	t.check(notes.poll(a, 2) == "", "the same find again says nothing")
	var one := str(notes.unread.keys()[0])
	var count := notes.unread.size()
	notes.seen([one])
	t.check(notes.unread.size() == count - 1 and not notes.unread.has(one), "looking at it clears its dot")


static func _grouped(t, a: GameAuthority) -> void:
	var notes := _fresh(a, 2)
	for id in ["clay", "stick", "chert_nodule", "cut_grass"]:
		TechTree.learn(a, 2, id)
	var line := notes.poll(a, 2)
	t.check(line.contains(" found — opens ") and line.contains("and 2 more") and line.ends_with(" (G)"),
		"several finds at once make one short line (got '%s')" % line)
	t.check(line.length() <= 140, "the line stays short (%d characters)" % line.length())
	t.check(notes.poll(a, 2) == "", "and only one")


static func _hints_off(t, a: GameAuthority) -> void:
	var notes := _fresh(a, 2)
	TechTree.learn(a, 2, "clay")
	t.check(notes.poll(a, 2, false) == "" and not notes.unread.is_empty(), "with tips off nothing is said, but the dots still show")
	TechTree.learn(a, 2, "stick")
	t.check(notes.poll(a, 2, false) == "", "still quiet")
	var line := notes.poll(a, 2)
	t.check(line.contains(" found — opens "), "tips back on: one line for all of it (got '%s')" % line)
	t.check(notes.poll(a, 2) == "", "and nothing left over")


static func _players_apart(t, a: GameAuthority) -> void:
	var two := _fresh(a, 2)
	a.players[3]["known"] = {}
	two.poll(a, 3)
	TechTree.learn(a, 2, "clay")
	t.check(two.poll(a, 3) == "", "one player's find is not told to another")
	t.check(two.poll(a, 2) != "", "and is told to its own")


## The guide marks an unread recipe or item page, and reading it clears the dot.
static func _guide_dots(t) -> void:
	t.check(GuidePanel._page_output("item:clay") == "clay" and GuidePanel._page_output("entry:fire") == "",
		"recipe and item pages have something to be unread")
	var panel := GuidePanel.new()
	t.check(panel.unread_dot().get_width() == 10, "the dot picture")
	panel.free()
	var list := GuidePanel.new()
	list.setup()
	list.tech_text = func() -> String: return ""
	list.list_own_pages()
	list.unread["cordage"] = true   # found while the guide is closed
	list.open_on("")
	var rows := list._tree.get_root().get_children().filter(func(it: TreeItem) -> bool: return it.get_metadata(0) == GuidePanel.TECH)
	t.check(rows.size() == 1 and rows[0].get_icon(0) != null, "opening the guide dots the tech tree's row for what was found while it was closed")
	list.free()
	var g: Dictionary = TechGraph.graph()
	t.check(g.has("of") and g.has("nodes"), "the tree can tell which box holds an item")
