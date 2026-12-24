extends RefCounted
## Smoke checks for the personal journal (Block's progression aid 4,
## 2026-12-17; Journal, the guide's "Your journal" page). Run from
## smoke_test.gd with `t` = the smoke test.


static func run(t) -> void:
	print("-- progression aids: journal")
	var a: GameAuthority = t.authority
	var p: Dictionary = a.players[1]
	var saved_j = p.get("journal", null)
	var saved_pos: Vector3 = p["pos"]
	p["journal"] = []
	t.check(Journal.page_text(a, 1).contains("Nothing written yet"), "an empty journal says nothing is written yet")
	t.check(Journal.note(a, 1, "fire") and not Journal.note(a, 1, "fire") and Journal.entries(a, 1).size() == 1,
		"an event is written once, the first time")
	var day := int(a.clock.hours / 24.0) + 1
	t.check(Journal.line(Journal.entries(a, 1)[0]) == "First fire, day %d" % day, "an entry reads like \"First fire, day 1\"")
	Journal.made(a, 1, "stone_axe_head")
	Journal.found(a, 1, "stone_axe_head")
	t.check(not Journal.has(a, 1, "found:stone_axe_head"), "something already made isn't also written as found")
	t.check(Journal.suggestion(a, 1).contains("hafted stone axe"),
		"the next step comes from your own history: an axe head made could become a hafted axe (%s)" % Journal.suggestion(a, 1))
	Journal.made(a, 1, "hafted_stone_axe")
	t.check(not Journal.suggestion(a, 1).contains("hafted stone axe"), "a step already done isn't suggested again")
	var page := Journal.page_text(a, 1)
	t.check(page.find("hafted stone axe, day") < page.find("First fire"), "the journal lists the newest first")
	# A side find never hides the road's next step (the night-3 path review, 2026-12-24).
	Journal.found(a, 1, "birch_bark")
	var road := Journal.ladder_suggestion(a, 1)
	var side := Journal.history_suggestion(a, 1)
	page = Journal.page_text(a, 1)
	t.check(road != "" and side != "" and page.begins_with("[i]%s[/i] %s\n" % [str(Journal.cfg().get("next", "")), road]) and page.find(side) > page.find(road),
		"the journal leads with the road's next step and puts the newest find's use after it")
	# Picking something up for the first time writes it down (the authority hook).
	t._clear_inv()
	var id := a.entities.add(WorldGenerator._item(Quality.make_stack("chert_nodule"), saved_pos + Vector3(0.6, 0, 0)), true)
	a.request_interact(1, {"kind": "entity", "id": id})
	t.check(Journal.has(a, 1, "found:chert_nodule"), "picking up a chert nodule notes it as found")
	t._clear_inv()
	# Walking into an old camp.
	var sites := Camps.sites_of(a.world)
	if not sites.is_empty():
		p["pos"] = sites[0]["pos"]
		Journal.step(a, 1)
		t.check(Journal.has(a, 1, "camp") and Journal.line({"k": "camp", "h": 0.0}) == "Came upon an old camp, day 1",
			"coming upon an old camp is written down")
	p["pos"] = saved_pos
	# The guide's journal page.
	var gp := GuidePanel.new()
	gp.setup()
	gp.journal_text = func() -> String: return Journal.page_text(a, 1)
	gp._fill_tree()
	gp.open_page(GuidePanel.JOURNAL)
	t.check(gp.current_page() == GuidePanel.JOURNAL and gp.shown_text().contains("First fire"), "the field guide shows the journal page")
	gp.free()
	t.check(Journal.line({"k": "kill:hare", "h": 30.0}) == "Brought down a hare, day 2", "a kill reads with the animal's name")
	if saved_j == null:
		p.erase("journal")
	else:
		p["journal"] = saved_j
