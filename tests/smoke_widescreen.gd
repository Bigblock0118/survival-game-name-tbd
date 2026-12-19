extends RefCounted
## Smoke checks for wide and big screens (asked for by Block, 2026-12-19:
## "make the game display better on widescreen"): the interface grows with
## the screen's height, the HUD width option keeps the edge panels near the
## middle of an ultrawide screen, the starting window grows on a big screen,
## and the field of view row says how wide the view is. Never writes the
## player's settings file (persist = false throughout).


static func run(t) -> void:
	print("-- wide and big screens")
	var saved: Dictionary = (GameSettings._values() as Dictionary).duplicate()
	var was_scale := UiScale.value()
	_screen_factor(t)
	_window_size(t)
	_fov(t)
	_hud_width(t)
	Engine.set_meta(GameSettings.META, saved)
	UiScale.set_value(was_scale, false)
	UiScale.apply(t.get_root())


static func _screen_factor(t) -> void:
	t.check(UiScale.screen_factor(900.0) == 1.0 and UiScale.screen_factor(1080.0) == 1.0,
		"screens up to 1080 pixels high keep the interface at its HUD size")
	t.check(t._approx(UiScale.screen_factor(1440.0), 1.35) and t._approx(UiScale.screen_factor(2160.0), 2.0)
		and t._approx(UiScale.screen_factor(2161.0), 2.0),
		"taller screens grow it in 5%% steps (1440p %.2f, 4K %.2f, Block's 5160x2161 %.2f)" % [UiScale.screen_factor(1440.0), UiScale.screen_factor(2160.0), UiScale.screen_factor(2161.0)])
	t.check(UiScale.screen_factor(8640.0) == UiScale.MAX_SCREEN, "the screen alone grows it at most %dx" % int(UiScale.MAX_SCREEN))
	GameSettings.set_value("accessibility", "hud_auto", false, false)
	t.check(not UiScale.follows_screen(), "the screen growth can be turned off")
	GameSettings.set_value("accessibility", "hud_auto", true, false)
	UiScale.set_value(1.3, false)
	UiScale.apply(t.get_root())
	t.check(t._approx(t.get_root().content_scale_factor, 1.3) and t.get_root().has_meta(UiScale.WATCH_META),
		"the scale is applied to the window and follows it when it is resized")
	# A resize re-applies it (and never loops on its own change).
	t.get_root().size_changed.emit()
	t.check(t._approx(t.get_root().content_scale_factor, 1.3), "a resize keeps the HUD size")


static func _window_size(t) -> void:
	var base := Vector2(1600, 900)
	t.check(UiScale.fit_size(base, Vector2(1920, 1040)) == Vector2i(1600, 900), "on a 1080p screen the window starts at 1600x900")
	var big := UiScale.fit_size(base, Vector2(5160, 2101))
	t.check(big.y > 1700 and big.y <= int(2101 * 0.85) + 1 and absf(float(big.x) / float(big.y) - 16.0 / 9.0) < 0.01,
		"on a 5160x2161 screen it starts bigger and 16:9, inside the screen (%s)" % big)
	var uhd := UiScale.fit_size(base, Vector2(3840, 2100))
	t.check(uhd.x <= int(3840 * 0.85) + 1 and uhd.y <= int(2100 * 0.85) + 1, "it never fills more than 85%% of the screen (%s)" % uhd)


static func _fov(t) -> void:
	t.check(roundi(GameSettings.fov_wide(75.0, 16.0 / 9.0)) == 108 and roundi(GameSettings.fov_wide(75.0, 21.0 / 9.0)) == 122,
		"75 degrees high is 108 wide on 16:9 and 122 on 21:9")
	GameSettings.set_value("graphics", "fov", 75, false)
	t.check(GameSettings.value_text("graphics", "fov").contains("wide"), "the field of view row says how wide the view is (%s)" % GameSettings.value_text("graphics", "fov"))


static func _hud_width(t) -> void:
	GameSettings.set_value("accessibility", "hud_width", "full", false)
	t.check(GameSettings.hud_inset(Vector2(3440, 1440)) == 0.0, "full width: the edge panels sit at the screen edges")
	GameSettings.set_value("accessibility", "hud_width", "16:9", false)
	t.check(GameSettings.hud_inset(Vector2(3440, 1440)) == 440.0 and GameSettings.hud_inset(Vector2(1600, 900)) == 0.0,
		"16:9 on a 3440x1440 screen pulls them 440 pixels in from each side, and does nothing on 16:9")
	# The HUD itself on an ultrawide 2520x900 view.
	var vp := SubViewport.new()
	vp.size = Vector2i(2520, 900)
	t.get_root().add_child(vp)
	var hud := HUD.new()
	vp.add_child(hud)
	hud.set_hint("Fallen sticks lie around the tree trunks.")
	hud.set_minimap({"tier": 1, "side": 64.0})
	hud._process(0.0)
	var inset := GameSettings.hud_inset(Vector2(2520, 900))
	t.check(inset == 460.0, "a 2520x900 view at 16:9 HUD width has a 460 pixel inset (%s)" % inset)
	t.check(hud._clock_panel.position.x >= inset and hud._vitals_panel.position.x >= inset and hud._msg_box.position.x >= inset,
		"the clock, meters and messages keep inside the 16:9 box")
	t.check(hud._minimap.position.x + hud._minimap.size.x <= 2520.0 - inset and hud._tips_box.position.x + hud._tips_box.size.x <= 2520.0 - inset
		and hud._tips_box.position.y >= hud._minimap.position.y + hud._minimap.size.y,
		"the minimap and tips keep inside it too, tips still under the minimap")
	var hot: float = hud._bottom.position.x + hud._bottom.size.x * 0.5
	t.check(absf(hot - 1260.0) <= 1.0, "the hotbar stays centred")
	GameSettings.set_value("accessibility", "hud_width", "full", false)
	hud._process(0.0)
	t.check(hud._clock_panel.position.x < 20.0 and hud._minimap.position.x + hud._minimap.size.x > 2500.0,
		"back at full width they return to the screen edges")
	vp.free()
