extends RefCounted
## Smoke checks for the start tips (StartTips; Block, 2026-12-25: the tips
## lead straight to the first night). Found by tests/step_finder.gd.


static func run(t) -> void:
	print("-- start tips: a plan for the first night")
	var all: Array = [StartTips.INTRO] + StartTips.STEPS
	t.check(all.size() <= HUD.MAX_TIPS, "the intro and every step fit the tips box at once (%d of %d)" % [all.size(), HUD.MAX_TIPS])
	var text := ""
	for s in all:
		text += str(s[0]) + "\n"
	t.check(str(StartTips.INTRO[0]).contains("fire before dark"), "the first tip says the first job is a fire before dark")
	# The steps name what the first fire needs, in the order it is made.
	var at := -1
	var in_order := true
	for w in ["sticks", "hammerstone", "chert stone", "Sharp flakes", "birch bark", "tinder", "Fire drill (2 dry sticks)", "drill", "raw timber"]:
		var i := text.find(w, maxi(at, 0))
		if i < 0 or i < at:
			in_order = false
			print("   missing or out of order: ", w)
		at = maxi(at, i)
	t.check(in_order, "the steps go sticks, stones, flakes, tinder, fire drill, fire, timber")
	# The recipe names the tips quote are the ones the pick list shows.
	t.check(str(GameData.recipe("sharp_flakes").get("name", "")).begins_with("Sharp flakes")
		and str(GameData.recipe("fire_drill_sticks").get("name", "")) == "Fire drill (2 dry sticks)",
		"the tips quote the pick list's recipe names")
	var longer := true
	for i in range(1, all.size()):
		longer = longer and float(all[i][1]) > float(all[i - 1][1])
	t.check(longer, "each tip stays longer than the one before, so they leave in order")
	var hud := HUD.new()
	t.get_root().add_child(hud)
	StartTips.show(hud, true)
	t.check(hud.tip_count() == all.size() and str(hud._tips[0][2]) == str(StartTips.INTRO[0]),
		"all the start tips show together, the intro first")
	hud.queue_free()
	var hud2 := HUD.new()
	t.get_root().add_child(hud2)
	StartTips.show(hud2, false)
	t.check(hud2.tip_count() == 1, "with Tips at the start off only the intro shows")
	hud2.queue_free()
