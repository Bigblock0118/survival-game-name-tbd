extends RefCounted
## The field guide's search index is built a page a frame while playing, so
## one page's cost lands in one frame. Until 2026-12-26 an item page read
## through every recipe and every item a dozen times: the fur clothing pages
## took 45 to 70 ms each and the walk check failed on main with "field guide
## search index" the biggest part of most frames over 100 ms.
## The look-ups are now tables built once (`DataLookups`). This checks that
## each table says what reading through the data says, that a changed recipe
## list drops the tables, and that no page is slow to index again.
## Own file, found by its name (`tests/step_finder.gd`).

## The most one page may take to index here, in ms (the best of two tries).
## The slowest was about 3.5 ms when written and 68 ms before; CI's runners
## run up to three times slower than the machine that measured that.
const PAGE_LIMIT_MS := 25.0
## The most all the pages together may take, in s (about 0.6 s when written,
## 6.1 s before).
const ALL_LIMIT_S := 4.0


## The pages naming an item, read the slow way the guide's helper used to.
static func _scan_item_pages(iid: String) -> Array[String]:
	var out: Array[String] = []
	var tok := "{item:" + iid
	for ch in GameData.guide_chapters():
		for en in ch.get("entries", []):
			for line in en.get("text", []):
				var s := str(line)
				var i := s.find(tok)
				if i >= 0 and s.substr(i + tok.length(), 1) in ["}", "|"]:
					out.append("entry:" + str(en["id"]))
					break
	return out


## The pages naming any of these recipes, the slow way. `joined` is each
## written page's text as one string, in reading order: [[id, text], ...].
static func _scan_recipe_pages(rids: Array[String], joined: Array) -> Array[String]:
	var out: Array[String] = []
	for pair: Array in joined:
		var text: String = pair[1]
		for rid in rids:
			var tok := "{recipe:" + rid
			var i := text.find(tok)
			if i >= 0 and text.substr(i + tok.length(), 1) in ["}", "|"]:
				out.append(str(pair[0]))
				break
	return out


static func run(t) -> void:
	print("-- Field guide: look-ups built once, and what a page costs to index")
	DataLookups.reset()
	var rs := GameData.recipes()
	var its := GameData.items()
	# What each recipe takes, read once, so the slow reading below stays quick.
	var uses := {}
	for rid: String in rs:
		uses[rid] = Crafting.all_uses(rs[rid])
	var joined := []
	for ch in GameData.guide_chapters():
		for en in ch.get("entries", []):
			joined.append(["entry:" + str(en["id"]), " ".join(PackedStringArray(en.get("text", [])))])
	var wrong := PackedStringArray()
	var asked := 0
	for iid: String in its:
		var making: Array[String] = []
		var input: Array[String] = []
		var using: Array[String] = []
		var touching: Array[String] = []
		var tool_for: Array[String] = []
		var actions: Dictionary = ToolDefs.tool_data(iid)
		for rid: String in rs:
			var r: Dictionary = rs[rid]
			var touches := false
			if str(r.get("output", "")) == iid:
				touches = true
				if r.get("kind", "") != "repair":
					making.append(rid)
			if str(r.get("input", "")) == iid:
				touches = true
				input.append(rid)
			if (uses[rid] as Dictionary).has(iid):
				touches = true
				using.append(rid)
			if touches:
				touching.append(rid)
			var asks: Array = [r]
			asks.append_array(r.get("stages", []))
			for d: Dictionary in asks:
				var need := str(d.get("tool", ""))
				if need != "" and actions.has(need) and not tool_for.has(rid):
					tool_for.append(rid)
		var cooks: Array[String] = []
		var boils: Array[String] = []
		var fires: Array[String] = []
		var shoots: Array[String] = []
		for other: String in its:
			var d: Dictionary = its[other]
			if str(d.get("cooks_into", "")) == iid:
				cooks.append(other)
			if str(d.get("boils_into", "")) == iid:
				boils.append(other)
			if str((d.get("greenware", {}) as Dictionary).get("fires_into", "")) == iid:
				fires.append(other)
			if str((ToolDefs.tool_data(other).get("shoot", {}) as Dictionary).get("ammo", "")) == iid:
				shoots.append(other)
		var pairs := [
			["making", DataLookups.making(iid), making], ["for_input", DataLookups.for_input(iid), input],
			["using", DataLookups.using(iid), using], ["touching", DataLookups.touching(iid), touching],
			["needing_tool", DataLookups.needing_tool(actions), tool_for],
			["cooked_from", DataLookups.cooked_from(iid), cooks], ["boiled_from", DataLookups.boiled_from(iid), boils],
			["fired_from", DataLookups.fired_from(iid), fires], ["shot_by", DataLookups.shot_by(iid), shoots],
			["recipes_making", GameData.recipes_making(iid), making], ["recipes_for_input", GameData.recipes_for_input(iid), input],
			["pages_naming_item", DataLookups.pages_naming_item(iid), _scan_item_pages(iid)],
			["pages_naming_recipes", DataLookups.pages_naming_recipes(touching), _scan_recipe_pages(touching, joined)],
		]
		for pr: Array in pairs:
			asked += 1
			if pr[1] != pr[2] and wrong.size() < 5:
				wrong.append("%s(%s): %s, read through: %s" % [pr[0], iid, str(pr[1]), str(pr[2])])
	t.check(wrong.is_empty(), "every look-up table says what reading through the data says, in the same order (%d questions over %d items)%s"
		% [asked, its.size(), "" if wrong.is_empty() else ": " + "; ".join(wrong)])
	t.check(not DataLookups.making("stick").is_empty() or not DataLookups.for_input("stick").is_empty(),
		"the tables are not empty: a stick is made or worked by some recipe")
	# A token names the id it ends at, as the guide's helpers always read it.
	t.check(Array(DataLookups.named_in("Take {item:bark_bucket} and {item:bark|some bark}.", "{item:")) == ["bark_bucket"],
		"a line that names the bark bucket first doesn't name bark (the way pages were always matched)")
	t.check(Array(DataLookups.named_in("Use {item:bark} in a {item:bark_bucket}, or {item:bark} again.", "{item:")) == ["bark", "bark_bucket"],
		"a line names each item once, the shorter id first when it comes first")
	# The caller of GameData's two look-ups gets its own list.
	var mine := GameData.recipes_for_input("stick")
	var size := mine.size()
	mine.append("not_a_recipe")
	t.check(GameData.recipes_for_input("stick").size() == size, "changing the list GameData.recipes_for_input gave doesn't change the table")
	# A recipe list that changes drops the tables.
	var extra := "smoke_guide_page_cost_recipe"
	rs[extra] = {"kind": "pattern", "input": "stick", "output": "stick", "extras": {}}
	var seen := DataLookups.for_input("stick").has(extra) and DataLookups.making("stick").has(extra)
	rs.erase(extra)
	t.check(seen and not DataLookups.for_input("stick").has(extra) and DataLookups.for_input("stick").size() == size,
		"a recipe added to the loaded data shows in the tables, and is gone from them when it is taken out again")
	# What a page costs to index: its title and its plain text, as
	# GuideBook.index_some reads them. The best of two tries, so one stall of
	# the machine isn't taken for a slow page.
	MaterialAdvice.warm()   # as the loading screen does
	var worst := 0.0
	var worst_page := ""
	var total := 0.0
	var pages := GuideBook.all_pages()
	for p in pages:
		var best := 1.0e9
		for k in 2:
			var t0 := Time.get_ticks_usec()
			GuideBook.title(p)
			GuideBook.plain(p)
			best = minf(best, (Time.get_ticks_usec() - t0) / 1000.0)
		total += best
		if best > worst:
			worst = best
			worst_page = p
	print("     %d pages index in %.2f s; the slowest is %s, %.1f ms" % [pages.size(), total / 1000.0, worst_page, worst])
	t.check(worst <= PAGE_LIMIT_MS, "no guide page takes more than %d ms to index (the slowest, %s, took %.1f ms)" % [int(PAGE_LIMIT_MS), worst_page, worst])
	t.check(total / 1000.0 <= ALL_LIMIT_S, "all %d guide pages index in under %d s (%.2f s)" % [pages.size(), int(ALL_LIMIT_S), total / 1000.0])
