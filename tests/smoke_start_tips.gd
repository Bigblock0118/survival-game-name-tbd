extends RefCounted
## Smoke checks for the start tips (StartTips; Block, 2026-12-25: the tips
## follow his outline straight to the first night, controls first). Found by
## tests/step_finder.gd.


static func run(t) -> void:
	print("-- start tips: controls, then the steps to the first night")
	var pages: Array = StartTips.PAGES
	var fits := true
	var later := true
	var text := ""
	for i in pages.size():
		var tips: Array = pages[i]["tips"]
		fits = fits and tips.size() <= HUD.MAX_TIPS
		if i > 0:
			# A page shows only once the one before it has faded.
			var longest := 0.0
			for tp in pages[i - 1]["tips"]:
				longest = maxf(longest, float(tp[1]))
			later = later and float(pages[i]["at"]) >= float(pages[i - 1]["at"]) + longest - 0.01
		for tp in tips:
			text += str(tp[0]) + "\n"
	t.check(fits, "no page holds more tips than the tips box shows at once (%d)" % HUD.MAX_TIPS)
	t.check(later, "each page shows as the one before it fades")
	var first := str(pages[0]["tips"][0][0])
	t.check(first.contains("WASD") and first.contains("Tab") and first.contains("F1") and float(pages[0]["tips"][0][1]) == 45.0,
		"the first page is the basic controls, shown for 45 seconds (Block)")
	# The steps name what the first night needs, in Block's order.
	var at := -1
	var in_order := true
	for w in ["granite, quartzite or basalt", "chert stones", "Hammerstone", "Stone hand axe", "Sharp flakes", "tinder", "Fire drill (2 dry sticks)", "raw timber", "sleep"]:
		var i := text.find(w, maxi(at, 0))
		if i < 0:
			in_order = false
			print("   missing or out of order: ", w)
		at = maxi(at, i)
	t.check(in_order, "the steps go stones, hammerstone, hand axe and flakes, tinder and drill, fire, timber, sleep")
	# The recipe names the tips quote are the ones the pick list shows.
	t.check(str(GameData.recipe("strike_hammerstone").get("name", "")).begins_with("Hammerstone")
		and str(GameData.recipe("hand_axe").get("name", "")) == "Stone hand axe"
		and str(GameData.recipe("sharp_flakes").get("name", "")).begins_with("Sharp flakes")
		and str(GameData.recipe("fire_drill_sticks").get("name", "")) == "Fire drill (2 dry sticks)",
		"the tips quote the pick list's recipe names")
	var hud := HUD.new()
	t.get_root().add_child(hud)
	StartTips.show(hud, false)
	t.check(hud.tip_count() == 1 and str(hud._tips[0][2]) == first, "with Tips at the start off only the controls show")
	for i in range(1, pages.size()):
		hud._process(float(pages[i]["at"]) - float(pages[i - 1]["at"]) + 0.1)
		StartTips.show_page(hud, i)
		t.check(hud.tip_count() == (pages[i]["tips"] as Array).size(), "page %d shows alone once the page before it fades" % (i + 1))
	hud.queue_free()
