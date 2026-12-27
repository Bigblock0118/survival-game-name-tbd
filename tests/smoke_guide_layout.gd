extends RefCounted
## The field guide's chapter order, contents pages and easier-to-read pages
## (Block, 2026-12-25: "easier to read, more user friendly, and more logically
## organized"; data/guide_layout.json, GuideBook._written_chapters, GuidePanel._with_contents).


static func run(t) -> void:
	var lay := GameData.guide_layout()
	var about: Dictionary = lay.get("about", {})

	# Every written page is in exactly one chapter, and the layout's chapters come first, in its order.
	var seen := {}
	var twice := []
	var written := []
	for ch in GuideBook.chapters():
		if not ch.has("id"):
			continue
		written.append(ch["id"])
		for p in ch["pages"]:
			if seen.has(p):
				twice.append(p)
			seen[p] = true
	var entries := 0
	var unlisted := []
	for gc in GameData.guide_chapters():
		for en in gc.get("entries", []):
			entries += 1
			if not seen.has("entry:" + str(en["id"])):
				unlisted.append(en["id"])
	t.check(twice.is_empty() and unlisted.is_empty() and seen.size() == entries,
		"every written guide page is in one chapter (twice %s, missing %s)" % [str(twice), str(unlisted)])
	# Under each tab the written chapters come in the layout's order, and the tabs in theirs.
	var order := []
	for tb in GuideBook.tabs():
		for lc in lay.get("chapters", []):
			if str(lc.get("tab", "guides")) == str(tb["id"]):
				order.append(str(lc["id"]))
	t.check(written.slice(0, order.size()) == order, "the written chapters come in the layout's order under each tab, Guides first")
	t.check(GuideBook.chapter_of("entry:smelting") == "Copper, bronze and iron" and GuideBook.chapter_of("entry:farming") == "Farming and keeping animals"
		and GuideBook.chapter_of("entry:stews") == GuideBook.chapter_of("entry:fire") and GuideBook.chapter_of("entry:bug_reports") != GuideBook.chapter_of("entry:first_day"),
		"related pages share a chapter: metal together, farming out of hunting, cooking with fire, help pages out of Getting started")

	# Every page the layout lists has its line saying what it is for.
	var no_line := []
	for lc in lay.get("chapters", []):
		for p in lc.get("pages", []):
			if str(about.get(p, "")) == "":
				no_line.append(p)
	t.check(no_line.is_empty(), "every listed page has a line saying what it is for (missing %s)" % str(no_line))

	# A page no chapter lists (a new one from another branch, a data part or a
	# mod) goes to the chapter that takes its guide.json chapter.
	var start_home := ""
	for lc in lay.get("chapters", []):
		if (lc.get("takes", []) as Array).has("survival"):
			start_home = str(lc["title"])
	t.check(start_home != "" and GuideBook.chapter_of("entry:day_night") == start_home, "a guide.json chapter's pages have a home chapter")

	# Each written chapter has a contents page linking its pages with their lines.
	var cp := GuideBook.contents_page("hunting")
	var ctext := GuideBook.text(cp)
	t.check(GuideBook.exists(cp) and GuideBook.title(cp) == "Hunting and fishing" and ctext.contains("[url=entry:traps]")
		and ctext.contains(GuideBook.summary("entry:traps")) and not GuideBook.all_pages().has(cp),
		"a chapter's contents page links each page with its line, and search doesn't list it")
	t.check(GuideBook.neighbours("entry:animals")[0] == cp, "Previous from a chapter's first page is the chapter's contents page")

	# The page as shown: the summary first, standalone bold leads as headings, tables as hanging lists.
	var g := GuidePanel.new()
	g.setup()
	g.open_page("entry:first_day")
	var shown := g.shown_text()
	t.check(shown.begins_with("[i][color=") and shown.contains(GuideBook.summary("entry:first_day")), "a page opens with its summary line")
	t.check(shown.contains("%s[/color][/font_size][/font]\nDrink at a stream" % "1. Water and sticks") and not shown.contains("[b]1. Water and sticks.[/b]"),
		"a bold lead that ends a sentence is shown as a heading on its own line")
	var paras := shown.split("\n")
	t.check(g._sections.size() >= 3 and paras[g._sections[0]].contains("1. Water and sticks"), "On this page's links land on their headings")
	g.open_page("entry:progression")
	t.check(g.shown_text().contains("[ul]") and not g.shown_text().contains("\n  •  "), "a generated table is shown as a list that wraps under its text")
	g.open_page("entry:weather")
	t.check(g.shown_text().contains("[b]Weather[/b] comes in spells"), "a bold word that starts a sentence stays in its sentence")

	# Long paragraphs are cut into short ones between sentences, never inside a tag pair.
	var long_para := "[b]Lead.[/b] " + "One short sentence here. ".repeat(30) + "[i]A tag. With a stop inside.[/i] The end."
	var cut := GuidePanel._short_paragraphs(long_para)
	var pieces := []
	for piece in cut:
		if piece != "":
			pieces.append(piece)
	var whole := true
	for piece in pieces:
		if str(piece).count("[i]") != str(piece).count("[/i]") or str(piece).count("[b]") != str(piece).count("[/b]"):
			whole = false
	t.check(pieces.size() >= 2 and whole and " ".join(PackedStringArray(pieces)).replace("  ", " ") == long_para.strip_edges(),
		"a long paragraph is cut into short ones between sentences, keeping every word and tag pair (%d pieces)" % pieces.size())
	t.check(GuidePanel._short_paragraphs("Short. Two sentences.").size() == 1, "a short paragraph is left whole")

	# The longest pages were split, each part beside the page it came from (question 87200).
	var split_ok := true
	for pair in [["weather", "climate"], ["snow_ice", "climate"], ["fishing", "traps"], ["pit_firing", "pottery"], ["beekeeping", "bees"]]:
		if not GuideBook.exists("entry:" + pair[0]) or GuideBook.chapter_of("entry:" + pair[0]) != GuideBook.chapter_of("entry:" + pair[1]):
			split_ok = false
	t.check(split_ok and GuideBook.text("entry:climate").contains("entry:weather") and GuideBook.text("entry:traps").contains("entry:fishing"),
		"a split page's parts share its chapter and the first part links on to the rest")

	# The list: every chapter folded but the one being read.
	g.open_page("entry:traps")
	var root: TreeItem = g._tree.get_root()
	var open_heads := []
	var it := root.get_first_child()
	while it != null:
		if not it.collapsed:
			open_heads.append(it.get_text(0))
		it = it.get_next()
	t.check(open_heads == ["Hunting and fishing"], "only the chapter being read is open in the list (open: %s)" % str(open_heads))
	g.open_page(GuideBook.contents_page("metal"))
	open_heads.clear()
	it = root.get_first_child()
	while it != null:
		if not it.collapsed:
			open_heads.append(it.get_text(0))
		it = it.get_next()
	t.check(open_heads == ["Copper, bronze and iron"] and g._crumb.text == "Chapter contents" and g._page_title.text == "Copper, bronze and iron",
		"a chapter's heading opens its contents page and unfolds it")
	g.free()

	# A fresh guide opens on the Contents page with every chapter folded.
	t.check(GuideBook.exists(GuideBook.CONTENTS) and GuideBook.text(GuideBook.CONTENTS).contains("[url=%s]" % GuideBook.contents_page("metal"))
		and not GuideBook.all_pages().has(GuideBook.CONTENTS), "the Contents page links every chapter, and search doesn't list it")
	var fresh := GuidePanel.new()
	fresh.setup()
	fresh.open_on()
	var unfolded := 0
	it = fresh._tree.get_root().get_first_child()
	while it != null:
		if not it.collapsed:
			unfolded += 1
		it = it.get_next()
	t.check(fresh.current_page() == GuideBook.CONTENTS and fresh._crumb.text == "Field guide" and unfolded == 0,
		"a fresh guide opens on Contents with every chapter folded (%d open)" % unfolded)
	fresh.free()

	# Tabs over the list (Block, 2026-12-25: "We need 3-4 chapter tabs, such as
	# guides, mechanics, blocks and items").
	var tab_ids := []
	for tb in GuideBook.tabs():
		tab_ids.append(str(tb["id"]))
	t.check(tab_ids == ["guides", "mechanics", "blocks", "items"], "the guide has four tabs: Guides, Mechanics, Blocks and Items (%s)" % str(tab_ids))
	t.check(GuideBook.tab_of(GuideBook.CONTENTS) == "guides" and GuideBook.tab_of("entry:fire") == "guides" and GuideBook.tab_of("entry:temperature") == "mechanics"
		and GuideBook.tab_of("controls:0") == "mechanics" and GuideBook.tab_of("block:granite") == "blocks" and GuideBook.tab_of("item:stone_hand_axe") == "items"
		and GuideBook.tab_of(GuideBook.all_pages().filter(func(p): return str(p).begins_with("recipe:"))[0]) == "items",
		"each page is under its tab: how-to pages under Guides, survival and controls under Mechanics, blocks, items and recipes")
	var tabbed := GuidePanel.new()
	tabbed.setup()
	tabbed.open_page("entry:temperature")
	var heads := []
	it = tabbed._tree.get_root().get_first_child()
	while it != null:
		heads.append(it.get_text(0))
		it = it.get_next()
	t.check(tabbed.current_tab() == "mechanics" and heads.has("Staying alive") and not heads.has("Getting started") and not heads.has("Contents"),
		"opening a page shows its tab's chapters only (%s)" % str(heads))
	tabbed._on_tab_changed(2)
	heads.clear()
	it = tabbed._tree.get_root().get_first_child()
	while it != null:
		heads.append(it.get_text(0))
		it = it.get_next()
	t.check(tabbed.current_tab() == "blocks" and heads.has("Rock and ore") and not heads.has("Staying alive") and tabbed.current_page() == "entry:temperature",
		"clicking a tab shows its chapters and keeps the page open (%s)" % str(heads))
	tabbed.open_page("item:stone_hand_axe")
	var sel: TreeItem = tabbed._tree.get_selected()
	t.check(tabbed.current_tab() == "items" and sel != null and str(sel.get_metadata(0)) == "item:stone_hand_axe", "a link to an item switches to Items and selects it in its folder")
	tabbed.free()
	t.check(GuideBook.text(GuideBook.CONTENTS).contains("[b]Mechanics[/b]") and GuideBook.text(GuideBook.CONTENTS).contains("[url=block:"),
		"the Contents page lists every tab's chapters")

	# A page for every block: how to break or collect it and what it gives.
	var no_page := []
	var tb_names: PackedStringArray = BlockRegistry.tables()["type_names"]
	for tn in tb_names:
		var st := BlockRegistry.state_of(tn)
		if tn == "air" or tn == BlockRegistry.UNKNOWN or int(BlockRegistry.tables()["half_base"][st]) != 0:
			continue
		if not GuideBook.exists("block:" + tn) or GuideBook.text("block:" + tn) == "":
			no_page.append(tn)
	t.check(no_page.is_empty() and not GuideBook.exists("block:granite_half"), "every block but half steps has a page (missing %s)" % str(no_page))
	var granite := GuideBook.text("block:granite")
	t.check(GuideBook.title("block:granite") == "Granite" and granite.contains("breaks rock") and granite.contains("[url=block:granite_rubble]") and granite.contains("half-height step"),
		"a rock's page says what breaks it, what it breaks into, and that it lies as a half step")
	t.check(GuideBook.text("block:loose_dirt").contains("[url=item:dirt]") and GuideBook.text("block:wattle_wall").contains("[url=item:wattle_panel]"),
		"loose ground says what it gives, a placed piece what it comes back as")
	var bfound := false
	for grp in GuideBook.find("granite")["groups"]:
		if grp[0] == GuideBook.BLOCKS_GROUP or (grp[1] as Array).has("block:granite"):
			bfound = true
	t.check(bfound, "search finds block pages")

	# The layout file is checked: a page listed that no guide page has is an error.
	var errors: Array[String] = []
	GameData._validate_guide_layout({"chapters": [{"id": "x", "title": "X", "pages": ["no_such_page"], "takes": ["no_such_chapter"]}], "about": {"nope": "y"}},
		{"fire": true}, [{"id": "start"}], errors)
	t.check(errors.size() == 3, "the layout refuses a page, a chapter and a line about nothing (%d errors)" % errors.size())
	errors.clear()
	GameData._validate_guide_layout({"tabs": [{"id": "guides", "title": "Guides"}], "chapters": [{"id": "x", "title": "X", "tab": "nope"}],
		"block_folders": {"Rock": ["granite", "no_such_block"], "Again": ["granite"]}}, {}, [], errors)
	t.check(errors.size() == 3, "the layout refuses a chapter under no tab and a block folder listing no block or one twice (%d errors)" % errors.size())
