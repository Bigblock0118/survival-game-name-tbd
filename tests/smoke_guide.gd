extends RefCounted
## Smoke checks for the field guide update (playtest notes, item 3): pages for
## every built system, generated tables that follow the data, and search.
## Kept in their own file so parallel branches don't collide at the end of
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- field guide: current content and search")
	# A written page for every system that's in the game.
	var want := ["hands_belt", "finding", "weaving", "tool_forms", "bone_work", "archery", "hide_work",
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

	# Search: every word must match, best pages first.
	t.check(GuideBook.search("smokehouse")[0] == "entry:smokehouses", "searching 'smokehouse' puts the smokehouse page first")
	t.check(GuideBook.title(GuideBook.search("bark box")[0]).to_lower().contains("bark box"), "a two-word search puts a page with those words in its title first")
	var both := GuideBook.search("chimney smoke")
	var all_both := true
	for p in both:
		var low := (GuideBook.title(p) + " " + GuideBook.plain(p)).to_lower()
		all_both = all_both and low.contains("chimney") and low.contains("smoke")
	t.check(not both.is_empty() and all_both, "every result of a two-word search contains both words")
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
	t.check(GuideBook.chapter_of("entry:cellars") == "Building", "a search result knows its chapter")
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
	gp.search_for("")
	t.check(not gp.shown_text().contains("[bgcolor="), "clearing the search clears the highlights")
	gp.free()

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
