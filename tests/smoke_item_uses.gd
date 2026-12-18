extends RefCounted
## Smoke checks for item uses with field guide links in the inventory's details
## (ItemUses; asked for by Block, 2026-12-18). Run from smoke_test.gd's _steps()
## with `t` = the test.


static func run(t) -> void:
	print("-- Item uses: what an item is for, linked to its field guide pages")
	var gold := "#" + UiStyle.ACCENT.to_html(false)
	# Every item gets a uses block whose links all open real guide pages.
	var dead := []
	var no_own := []
	for iid in GameData.items():
		var txt := "\n".join(ItemUses.describe(str(iid), gold))
		if not txt.contains("[url=item:%s]" % iid):
			no_own.append(iid)
		var at := 0
		while true:
			var i := txt.find("[url=", at)
			if i < 0:
				break
			var j := txt.find("]", i)
			var page := txt.substr(i + 5, j - i - 5)
			if not GuideBook.exists(page):
				dead.append(page)
			at = j
	t.check(no_own.is_empty(), "every item's uses link to its own guide page %s" % str(no_own.slice(0, 5)))
	t.check(dead.is_empty(), "every guide link in item uses opens a real page %s" % str(dead.slice(0, 5)))

	# The hammerstone: a tool with written pages and recipes it goes into.
	var hs := "\n".join(ItemUses.describe("hammerstone", gold))
	t.check(hs.contains("Uses:") and hs.contains("In the field guide:") and not ItemUses.guide_pages("hammerstone").is_empty(),
		"the hammerstone says what it does and links the guide pages that name it")
	t.check(hs.contains("[color=%s]" % gold), "inventory links use the leather HUD's gold")
	var st := "\n".join(ItemUses.describe("stick", gold))
	t.check(st.contains("Goes into:") and st.contains("[url=recipe:"), "a stick lists recipes it goes into, linked")

	# An id that is the start of another id never matches the longer one.
	var ids: Array = GameData.items().keys()
	var pair := []
	for a in ids:
		for b in ids:
			if a != b and str(b).begins_with(str(a) + "_") and not ItemUses.entries_mentioning(str(b)).is_empty():
				pair = [a, b]
				break
		if not pair.is_empty():
			break
	if not pair.is_empty():
		var wrong := []
		for p in ItemUses.entries_mentioning(str(pair[0])):
			var en_text := GuideBook.text(p)
			if not (en_text.contains("[url=item:%s]" % pair[0])):
				wrong.append(p)
		t.check(wrong.is_empty(), "%s isn't matched by pages that only name %s %s" % [pair[0], pair[1], str(wrong)])

	# Planned systems are never offered.
	var planned := []
	for iid in ids:
		for p in ItemUses.guide_pages(str(iid)):
			if GuideBook.planned(p):
				planned.append(p)
	t.check(planned.is_empty() and ItemUses.guide_pages("hammerstone").size() <= ItemUses.PAGES_SHOWN,
		"item uses link at most %d built pages" % ItemUses.PAGES_SHOWN)

	# The guide's own item page points back to the written pages.
	t.check(GuideBook.text("item:hammerstone").contains("Read more:"), "the guide's hammerstone page links the pages that mention it")

	# The inventory shows the block under the details; a link asks for the guide.
	var ip := InventoryPanel.new()
	ip.persist_goals = false
	ip.goals = ProgressGoals.new()
	t.get_root().add_child(ip)
	ip.setup(t.authority, null)
	ip.open()
	t.check(not ip._uses.visible and ip._details.text == InventoryPanel.empty_help(), "with nothing hovered the inventory shows no uses")
	ip._set_uses("hammerstone")
	t.check(ip._uses.visible and ip._uses.get_parsed_text().contains("In the field guide"), "hovering an item shows its uses with guide links")
	var asked := []
	ip.guide_requested.connect(func(p): asked.append(p))
	ip._uses.meta_clicked.emit("entry:fire")
	t.check(asked == ["entry:fire"], "clicking a link in the details asks to open that guide page")
	ip.queue_free()
