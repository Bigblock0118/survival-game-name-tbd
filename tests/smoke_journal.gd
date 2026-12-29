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
	t.check(Journal.line({"k": "bronze", "h": 30.0}) == "Poured the first bronze, day 2" and Journal.line({"k": "tin_smelted", "h": 0.0}).begins_with("Smelted tin")
		and Journal.line({"k": "casting", "h": 0.0}).begins_with("Poured a first casting"), "the casting, tin and bronze journal entries read as lines")
	# A side find never hides the road's next step (the night-3 path review, 2026-12-24).
	Journal.found(a, 1, "birch_bark")
	var road := Journal.ladder_suggestion(a, 1)
	var side := Journal.history_suggestion(a, 1)
	page = Journal.page_text(a, 1)
	t.check(road != "" and side != "" and page.begins_with("[i]%s[/i] %s\n" % [str(Journal.cfg().get("next", "")), road]) and page.find(side) > page.find(road),
		"the journal leads with the road's next step and puts the newest find's use after it")
	# The journal shares the hints' steps reached this session: a hafted axe
	# made and then stored doesn't put the hafted step back on top.
	t._clear_inv()
	a.give(1, "billet", 1)
	var fire := Fires.make_fire(saved_pos + Vector3(2, 0, 0))
	fire["stage"] = "fuel"
	var fid: int = t.entities.add(fire, true)
	var hints := ProgressHints.new(false)
	a.debug_give_stack(1, Quality.make_stack("hafted_stone_axe"))
	var then := ProgressHints.facts(a, 1, {}, {})
	then["hour"] = 12.0   # by day, so no first-night line comes before the ladder
	hints.hint(then)
	t._clear_inv()
	a.give(1, "billet", 1)
	var now := ProgressHints.facts(a, 1, {}, {})
	now["hour"] = 12.0
	var in_journal := Journal.ladder_suggestion(a, 1, hints.reached)
	t.check(hints.hint(now).get("id", "") != "shelter_poles" and in_journal == str(ProgressHints.shelter_hint(now["have"])[1])
		and Journal.page_text(a, 1, hints.reached).contains(in_journal),
		"a hafted axe made then put away: the journal goes on to the shelter (%s)" % in_journal)
	var with_goals := Journal.page_text(a, 1, hints.reached, "Make a hafted tool")
	t.check(with_goals.contains("Early goals") and with_goals.contains("Make a hafted tool") and with_goals.find(in_journal) < with_goals.find("Early goals"),
		"the journal lists the early goals under the next step (Block, 2026-12-28)")
	# Without the session's steps the journal would fall back to the hafted
	# step (unless a hafted tool is still carried somewhere, such as the belt,
	# left there by an earlier step in the same shard).
	if not bool(ProgressHints.done_steps(now).get("hafted", false)):
		t.check(Journal.ladder_suggestion(a, 1).contains("ordage"), "without the session's steps the journal would ask for cordage again")
	t.entities.remove(fid)
	t._clear_inv()
	# Picking something up for the first time writes it down (the authority hook).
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
	# Butchery writes what it gives as found, so the journal points at the pelt's
	# next step (the pelt-to-clothes review, 2026-12-24: it wrote nothing).
	var carc := Butchery.make(Animals.make("hare", saved_pos + Vector3(1.2, 0, 0)))
	var cid: int = t.entities.add(carc, true)
	carc["work"] = Butchery.swings_needed(carc, "chert_flake") - 1
	t.tick(5000)
	var skinned := Butchery.swing(a, 1, cid, carc, "chert_flake", 50.0)
	t.check(bool(skinned.get("ok", false)) and Journal.has(a, 1, "found:hare_pelt") and Journal.history_suggestion(a, 1).contains("scraped"),
		"skinning a hare writes the pelt in the journal, and the journal says it could be scraped (%s)" % Journal.history_suggestion(a, 1))
	t.entities.remove(cid)
	t._clear_inv()
	if saved_j == null:
		p.erase("journal")
	else:
		p["journal"] = saved_j
