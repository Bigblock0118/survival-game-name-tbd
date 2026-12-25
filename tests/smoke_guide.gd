extends RefCounted
## Smoke checks for the field guide update (playtest notes, item 3): pages for
## every built system, generated tables that follow the data, and search.
## Kept in their own file so parallel branches don't collide at the end of
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- field guide: current content and search")
	var was_us := Units.imperial()
	for us in [false, true]:
		Units.set_imperial(us, false)
		for table in ["boiling", "hot_stones"]:
			var boiling_text := GuideBook.auto(table)
			t.check(boiling_text.contains(Units.volume(1.0, 2)) and not boiling_text.to_lower().contains("litre"),
				"%s gives rates for the displayed volume (US: %s)" % [table, us])
	Units.set_imperial(was_us, false)
	# A written page for every system that's in the game.
	var want := ["worlds", "settings", "your_look", "hands_belt", "finding", "weaving", "tool_forms", "bone_work", "archery", "hide_work",
		"swimming", "wild_plants", "tall_grass", "trails", "clothing", "wild_foods", "bees", "acorns", "smoking",
		"storage", "raiders", "animals", "hunting", "butchery", "traps", "building", "walls", "beams", "roofs",
		"shelter", "cellars", "smokehouses", "lighting", "maps", "coop"]
	var missing := []
	for id in want:
		if not GuideBook.exists("entry:" + id) or GuideBook.plain("entry:" + id).length() < 200:
			missing.append(id)
	t.check(missing.is_empty(), "the guide has a written page on every built system %s" % str(missing))
	var planned := []
	for p in GuideBook.all_pages():
		if GuideBook.planned(p):
			planned.append(p)
	t.check(planned.is_empty(), "no page calls a built system planned %s" % str(planned))
	var stale := []
	for p in GuideBook.all_pages():
		if not p.begins_with("entry:"):
			continue
		var low := GuideBook.plain(p).to_lower()
		for phrase in ["food comes from the debug menu", "bedding is planned", "come with m4.1", "comes later", "(m5) will"]:
			if low.contains(phrase):
				stale.append("%s: %s" % [p, phrase])
	t.check(stale.is_empty(), "no written page promises a system that is already built %s" % str(stale))

	# Generated tables follow the data files.
	var an := GuideBook.auto("animals")
	var all_species := true
	for sp in Animals.cfg("species"):
		all_species = all_species and an.contains(str(Animals.cfg("species")[sp]["name"]))
	t.check(all_species, "the animals page lists every species in animals.json")
	var tr := GuideBook.auto("traps")
	var all_traps := true
	for kind in Animals.cfg("traps"):
		if not str(kind).begins_with("_"):
			all_traps = all_traps and tr.contains(ItemDefs.item_name(kind))
	t.check(all_traps, "the traps page lists every trap with what it catches")
	var sc := Survival.cfg("shelter")
	t.check(GuideBook.auto("shelter_classes").contains(Units.temp_diff(float(sc["solid_c"]), 0, true))
		and GuideBook.auto("shelter_classes").contains("%d openings" % int(sc["openings_max"])), "the shelter page takes its warmth and openings from survival.json")
	var lt := GuideBook.auto("lights")
	t.check(lt.contains(Fires.game_time(float(GameData.item("tallow_torch")["light"]["burn_h"]))) and lt.contains(ItemDefs.item_name("fat_lamp")),
		"the lighting page takes burn times from items.json")
	var mt := GuideBook.auto("map_tiers")
	t.check(mt.contains(ItemDefs.item_name("map_stone")) and mt.contains(ItemDefs.item_name("map_bound")) and mt.contains("4 pages"),
		"the maps page lists every map tier from maps.json")
	var wp := GuideBook.auto("wild_plants")
	t.check(wp.contains(str(GameData.plant("cattail")["name"])) and wp.contains(ItemDefs.item_name("withies")),
		"the wild plants page lists each species and what it gives")

	# The search index built a few pages at a time (the guide panel does it
	# in the background) is the one built in one go, and an empty search
	# doesn't build it (the bug hunt, 2026-12-24).
	GuideBook.reset_index()
	t.check(GuideBook.find("")["groups"][0][1].size() == GuideBook.all_pages().size() and not GuideBook.index_ready(),
		"an empty search lists every page without building the search index")
	var whole: Dictionary = GuideBook._index().duplicate(true)
	GuideBook.reset_index()
	var calls := 0
	while not GuideBook.index_some(0) and calls < 100000:
		calls += 1
	var sliced: Dictionary = GuideBook._index()
	t.check(calls > 100 and GuideBook.index_ready() and sliced.hash() == whole.hash() and sliced == whole,
		"the search index built a page a call is the one built in one go (%d calls)" % calls)

	# Search: every word must match, best pages first.
	t.check(GuideBook.search("smokehouse")[0] == "entry:smokehouses", "searching 'smokehouse' puts the smokehouse page first")
	t.check(GuideBook.title(GuideBook.search("bark box")[0]).to_lower().contains("bark box"), "a two-word search puts a page with those words in its title first")
	var both := GuideBook.search("chimney smoke")
	var all_both := true
	for p in both:
		var ws := GuideBook.words(GuideBook.title(p) + " " + GuideBook.plain(p))
		var has_c := false
		var has_s := false
		for w in ws:
			has_c = has_c or GuideBook.stem(w).begins_with(GuideBook.stem("chimney"))
			has_s = has_s or GuideBook.stem(w).begins_with(GuideBook.stem("smoke"))
		all_both = all_both and has_c and has_s
	t.check(not both.is_empty() and all_both, "every result of a two-word search has a word starting with each")

	# Search finds what players type (question 3000, Block 2026-12-23).
	t.check(GuideBook.stem("axes") == GuideBook.stem("axe") and GuideBook.stem("knives") == GuideBook.stem("knife")
		and GuideBook.stem("berries") == GuideBook.stem("berry") and GuideBook.stem("tanning") == GuideBook.stem("tan")
		and GuideBook.stem("hives") == GuideBook.stem("hive") and GuideBook.stem("string") == "string",
		"plurals and -ing endings meet their words; 'string' isn't cut to 'str'")
	t.check(GuideBook.search("axes").has("recipe:axe_head") and GuideBook.search("knives").has("recipe:stone_knife"),
		"a plural finds the pages for the thing (axes, knives)")
	t.check(not GuideBook.search("bed").has("item:barbed_point"), "a word only matches from the start of words ('bed' doesn't find barbed)")
	t.check(GuideBook.search("how to make fire")[0] == "entry:fire", "filler words are skipped: 'how to make fire' opens the Fire page first")
	t.check(GuideBook.search("firestarter").has("item:fire_drill") and GuideBook.search("house").has("entry:shelter")
		and GuideBook.search("coop")[0] == "entry:coop", "the other words in guide.json are tried (firestarter, house, coop)")
	var fx := GuideBook.find("fier")
	t.check(bool(fx["fixed"]) and fx["query"] == "fire" and GuideBook.search("fier")[0] == "entry:fire",
		"a typo one letter off is fixed when it finds far more ('fier' -> fire)")
	var groups := []
	for g in GuideBook.find("stone axe")["groups"]:
		groups.append(g[0])
	t.check(groups == [GuideBook.BEST_GROUP, GuideBook.ENTRY_GROUP, GuideBook.ITEMS_CHAPTER, GuideBook.RECIPES_CHAPTER]
		and (GuideBook.find("stone axe")["groups"][0][1] as Array).has("item:stone_axe_head"),
		"results come grouped: best match (titles starting with the words), guide pages, items, recipes %s" % str(groups))
	t.check((GuideBook.find("copper")["groups"][0][1] as Array).size() <= GuideBook.BEST_MAX, "best match keeps to a few pages")
	t.check(GuideBook.search("zzqxj").is_empty() and GuideBook.search("  ").size() == GuideBook.all_pages().size(),
		"a search for nonsense finds nothing; an empty one lists every page")
	t.check(GuideBook.search("SNARE").has("recipe:snare"), "search ignores case")
	t.check(GuideBook.snippet("entry:traps", "beaver musk").to_lower().contains("beaver musk"), "a search result shows the line that matched")
	var page := GuideBook.text("entry:traps")
	var hl := GuideBook.highlight(page, "trap")
	t.check(hl.count("[url=") == page.count("[url=") and hl.contains("[bgcolor=") and GuideBook.highlight(page, "") == page,
		"search words are highlighted on the page without breaking its links")
	t.check(GuideBook.highlight("[center][img=600]res://assets/guide/x.png[/img][/center] guide", "guide").count("[bgcolor=") == 1,
		"highlighting leaves picture paths alone")
	t.check(GuideBook.chapter_of("entry:cellars") == "Building and shelter", "a search result knows its chapter")
	Units.set_imperial(true, false)
	var us := GuideBook.search("°F").size()
	Units.set_imperial(false, false)
	t.check(us > 0 and GuideBook.search("°F").is_empty(), "the search index follows the units setting")

	# The panel: typing searches, Enter opens the best match, words are lit.
	var gp := GuidePanel.new()
	gp.setup()
	gp.search_for("pit trap")
	t.check(gp.results().size() > 0, "typing in the guide's search box lists matches")
	gp.open_first_result()
	t.check(gp.current_page() == gp.results()[0] and gp.shown_text().contains("[bgcolor="),
		"Enter opens the best match with the search words highlighted")
	gp.search_for("stone axe")
	var heads := []
	var lines := 0
	var top := gp._tree.get_root().get_first_child()
	while top != null:
		heads.append(top.get_text(0))
		var kid := top.get_first_child()
		while kid != null:
			lines += 1 if kid.get_metadata(0) == null and kid.get_text(0).strip_edges() != "" else 0
			kid = kid.get_next()
		top = top.get_next()
	t.check(heads.size() == 4 and str(heads[0]).begins_with(GuideBook.BEST_GROUP) and lines > 0,
		"the guide lists results under group headings with the matching line under each %s" % str(heads))
	gp.search_for("fier")
	t.check(gp._found.text.contains("Showing results for \"fire\""), "the guide says when it searched a fixed word")
	gp.search_for("")
	t.check(not gp.shown_text().contains("[bgcolor="), "clearing the search clears the highlights")
	gp.free()

	# G opens the page for what the crosshair is on (question 3001).
	t.check(GuideTarget.for_entity({"type": "tree"}, "Birch") == "entry:felling"
		and GuideTarget.for_entity({"type": "carcass"}, "") == "entry:butchery"
		and GuideTarget.for_entity({"type": "plant", "species": "raspberry"}, "") == "entry:wild_plants"
		and GuideTarget.for_entity({"type": "fire"}, "") == "entry:fire",
		"G on a tree, carcass, plant or fire opens its system's page")
	var fungus := ""
	for sp in GameData.plants_cfg("species"):
		if bool(GameData.plant(sp).get("fungus", false)):
			fungus = sp
			break
	t.check(fungus != "" and GuideTarget.for_entity({"type": "plant", "species": fungus}, "") == "entry:mushrooms",
		"G on a mushroom opens the mushrooms page, not one that names it")
	t.check(GuideTarget.for_entity({"type": "item", "item": "fire_drill"}, "Fire drill") == "item:fire_drill"
		and GuideTarget.for_entity({"type": "trap", "kind": "snare", "stack": {"item": "snare"}}, "") == "item:snare",
		"G on an item on the ground or a placed trap opens that item's page")
	t.check(GuideTarget.page({"kind": "water"}, null, "Water") == "entry:water" and GuideTarget.page({}, null, "") == ""
		and GuideTarget.named("Smokehouses", "") == "entry:smokehouses",
		"G on water opens the water page; with nothing aimed at it opens the guide where it was; other things go by their name")

	# The guide fills most of the screen with the page at a readable width (question 3003).
	var svp := SubViewport.new()
	svp.size = Vector2i(1920, 1080)
	t.root.add_child(svp)
	var big := GuidePanel.new()
	svp.add_child(big)
	big.setup()
	big.open_on("entry:fire")
	t.check(big.size.x >= 1920 * 0.8 and big.size.y >= 1080 * 0.8 and big.size.x <= 1920 and big.size.y <= 1080
		and big._right.custom_minimum_size.x <= GuidePanel.READ_WIDTH * TextSize.factor() + 0.5,
		"the guide fills most of a 1920 x 1080 screen and keeps the page to a reading width %s" % str(big.size))
	svp.size = Vector2i(1280, 720)
	big.fit_screen()
	t.check(big.size.x <= 1280 and big.position.x >= 0, "the guide fits a 1280 x 720 screen too %s" % str(big.size))
	# The list and the page fill the guide's height on every screen shape, so a
	# picture isn't cut off in a strip at the top (Block's ultrawide playtest,
	# 2026-12-24: 3440 x 1440 shows the interface at 133%, about 2580 x 1080).
	big.open_on("entry:first_shelters")
	for screen in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1080), Vector2i(2580, 1080), Vector2i(1280, 1024)]:
		svp.size = screen
		big.fit_screen()
		_lay_out(big)
		var inner := big.size.y - 150.0   # less the binding, the top row and the page's Back/Next row
		t.check(big._text.size.y >= inner - 120.0 and big._tree.size.y >= inner - 40.0
			and big._text.get_global_rect().end.y <= big.get_global_rect().end.y + 0.5,
			"the guide's page and list fill its height on a %s screen (page %d, list %d, guide %d high)"
			% [str(screen), int(big._text.size.y), int(big._tree.size.y), int(big.size.y)])
	svp.queue_free()

	# Long lists on generated pages are joined and cut short (question 3002).
	t.check(GuideBook._trim_common(["cut from beaver rawhide", "cut from fox rawhide"]) == ["beaver", "fox"],
		"joined recipes are named by what sets them apart")
	var short_cord := GuideBook.text("item:cordage", false)
	var full_cord := GuideBook.text("item:cordage")
	t.check(short_cord.contains(" ways: ") and short_cord.contains("[url=%s]" % GuideBook.MORE)
		and not full_cord.contains("[url=%s]" % GuideBook.MORE) and short_cord.length() < full_cord.length() / 2,
		"cordage's page joins the ways to make it into one entry and shows the rest of a long list behind 'and N more'")

	# The generated chapters come in folders (question 3005).
	var in_folders := 0
	var folder_names := []
	for ch in GuideBook.chapters():
		if ch.has("folders"):
			for f in ch["folders"]:
				in_folders += (f["pages"] as Array).size()
				folder_names.append(f["title"])
	t.check(in_folders == GameData.recipes().size() + GameData.items().size() and folder_names.has("Knapping") and folder_names.has("Tools")
		and folder_names.has(GuideBook.REPAIR_FOLDER), "every recipe and item page is in one folder (by method and by category)")
	t.check(GuideBook.folder_of("recipe:sharp_flakes") == "Knapping" and GuideBook.chapter_of("recipe:sharp_flakes") == GuideBook.RECIPES_CHAPTER,
		"a recipe knows its folder and chapter")

	# The controls are in the guide too (question 3006), made from F1's pages.
	var ctl := []
	for ch in GuideBook.chapters():
		if ch["title"] == GuideBook.CONTROLS_CHAPTER:
			ctl = ch["pages"]
	t.check(ctl.size() == HUD.help_pages().size() and GuideBook.title(ctl[0]) == str(HUD.help_pages()[0][0])
		and GuideBook.text(ctl[0]).contains("[table=2]") and GuideBook.search("emote").has(ctl[0]),
		"the guide has a Controls chapter of F1's pages, and search finds keys there")

	# Moving around the guide (question 3004).
	var nb := GuideBook.neighbours("entry:first_day")
	var nb0 := GuideBook.neighbours(GuideBook.contents_page("start"))
	t.check(GuideBook.neighbours(GuideBook.CONTENTS)[0] == "" and nb0[0] == GuideBook.CONTENTS and nb0[1] == "entry:first_day"
		and nb[0] == GuideBook.contents_page("start") and nb[1] == GuideBook.all_pages()[1],
		"the guide's Contents page comes first, then the first chapter's contents page, its first page and the second")
	var nav := GuidePanel.new()
	nav.setup()
	nav.open_page("entry:fire")
	t.check(nav._crumb.text.begins_with(GuideBook.chapter_of("entry:fire")) and nav._next_btn.text.ends_with(">") and not nav._prev_btn.disabled,
		"a page shows its chapter and its Previous and Next pages")
	t.check(nav.shown_text().contains("\n[i]On this page:[/i]") and nav._sections.size() >= 3, "a long page starts with links to its sections")
	nav.open_page("entry:water")
	nav.go_back()
	t.check(nav.current_page() == "entry:fire" and not nav._fwd.disabled, "Back goes back and Forward is ready")
	nav.go_forward()
	t.check(nav.current_page() == "entry:water", "Forward goes forward again")
	nav.go_back()
	nav.open_page("entry:food")
	t.check(nav._fwd.disabled, "opening another page clears Forward")
	var next_page := GuideBook.neighbours("entry:food")[1]
	nav.step_page(1)
	t.check(nav.current_page() == next_page, "Next opens the next page in reading order")
	nav.open_page("item:cordage")
	t.check(nav.shown_text().contains("[url=%s]" % GuideBook.MORE), "the guide shows a long list cut short")
	nav.follow(GuideBook.MORE)
	t.check(not nav.shown_text().contains("[url=%s]" % GuideBook.MORE), "'and N more' opens the rest of the page's lists")
	nav.search_for("axe")
	nav.close()
	t.check(not nav.searching(), "closing the guide clears its search")
	nav.free()

	# Pictures: every {img:} a page uses exists (GameData also refuses a missing one).
	var bad := []
	for p in GuideBook.all_pages():
		for path in GuideBook.images(p):
			if not ResourceLoader.exists(path):
				bad.append(path)
	t.check(bad.is_empty(), "every guide picture exists %s" % str(bad))

	# A belt pouch says it hangs from a belt, not that it goes in the back slot
	# (Block, 2026-12-22); a basket still says it goes on the back.
	for pid in ["grass_pouch", "bark_pouch", "leather_pouch", "cloth_pouch"]:
		var ptxt: String = GuideBook._item_text(pid)
		t.check(ptxt.contains("needs a belt") and not ptxt.contains("back slot"), "%s's page says it needs a belt, not the back slot" % pid)
		t.check(GuideBook.purpose(pid).contains("Needs a belt"), "%s's hotbar line says it needs a belt" % pid)
	t.check(GuideBook._item_text("grass_basket").contains("back slot") and GuideBook.purpose("grass_basket").contains("back"), "a grass basket still says back slot")


## Lay a panel out now, as the next frame would: each container places its
## children, from the top down (a container sorts only when its frame comes).
static func _lay_out(c: Control) -> void:
	for _pass in 2:
		var todo: Array[Node] = [c]
		while not todo.is_empty():
			var n: Node = todo.pop_front()
			if n is Container:
				n.notification(Container.NOTIFICATION_SORT_CHILDREN)
			todo.append_array(n.get_children())
