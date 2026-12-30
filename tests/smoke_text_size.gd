extends RefCounted
## Smoke checks for the text size option (asked for by Block, 2026-12-19):
## Esc → Options... → Accessibility → Text size, beside HUD size. Kept in its
## own file so parallel branches don't collide in smoke_test.gd. Never writes
## the player's settings file (persist = false throughout).


static func run(t) -> void:
	print("-- text size")
	var saved: Dictionary = (GameSettings._values() as Dictionary).duplicate()
	_setting(t)
	_scaling(t)
	_menu(t)
	# Put the player's settings back as they were.
	Engine.set_meta(GameSettings.META, saved)
	TextSize.apply(t.get_root())


static func _setting(t) -> void:
	GameSettings.reset(false)
	t.check(int(GameSettings.get_value("accessibility", "text_size")) == 100 and t._approx(TextSize.factor(), 1.0)
		and GameSettings.value_text("accessibility", "text_size") == "100%", "text size starts at 100%")
	GameSettings.set_value("accessibility", "text_size", 400, false)
	t.check(int(GameSettings.get_value("accessibility", "text_size")) == 150, "text size is held to its range (at most 150%)")
	GameSettings.set_value("accessibility", "text_size", 10, false)
	t.check(int(GameSettings.get_value("accessibility", "text_size")) == 75, "and at least 75%")
	GameSettings.set_value("accessibility", "text_size", 150, false)
	t.check(TextSize.px(20) == 30 and TextSize.px(12) == 18, "at 150% a drawn 20 px title is 30 px and a 12 px mark 18 px")
	var th := UiStyle.theme()
	var paper := UiStyle.paper_theme()
	t.check(th.default_font_size == TextSize.shown(15) and paper.default_font_size == TextSize.shown(15) and th.default_font_size > 17,
		"the HUD's and the field guide's Themes are made at the text size")
	GameSettings.set_value("accessibility", "text_size", 100, false)
	TextSize.apply(_holder(th))
	t.check(th.default_font_size == 17, "and go back to 17 px (small text's 15 and its lift) when the text size is set back to 100%")


## A Control carrying a Theme, so `apply` can find it.
static func _holder(th: Theme) -> Control:
	var c := Control.new()
	c.theme = th
	return c


static func _scaling(t) -> void:
	GameSettings.set_value("accessibility", "text_size", 100, false)
	var box := VBoxContainer.new()
	var title := Label.new()
	title.add_theme_font_size_override("font_size", 20)
	box.add_child(title)
	var plain := Label.new()
	box.add_child(plain)
	var rich := RichTextLabel.new()
	rich.add_theme_font_size_override("normal_font_size", 14)
	rich.add_theme_font_size_override("bold_font_size", 14)
	box.add_child(rich)
	var model := Node3D.new()
	var inner := Label.new()   # a Control inside a 3D branch is left alone
	inner.add_theme_font_size_override("font_size", 20)
	model.add_child(inner)
	box.add_child(model)
	t.get_root().add_child(box)
	TextSize.apply(box)
	t.check(title.get_theme_font_size("font_size") == 20, "at 100% a panel's own sizes are unchanged")
	GameSettings.set_value("accessibility", "text_size", 150, false)
	TextSize.apply(box)
	t.check(title.get_theme_font_size("font_size") == 30 and rich.get_theme_font_size("normal_font_size") == 24
		and rich.get_theme_font_size("bold_font_size") == 24, "changing the text size resizes labels and page text that set their own size")
	t.check(not plain.has_theme_font_size_override("font_size"), "a label without its own size is left to the Theme")
	t.check(inner.get_theme_font_size("font_size") == 20, "3D branches are skipped")
	TextSize.apply(box)
	t.check(title.get_theme_font_size("font_size") == 30, "applying twice doesn't grow the text again")
	title.add_theme_font_size_override("font_size", 12)
	TextSize.apply(box)
	t.check(title.get_theme_font_size("font_size") == 21, "a size the code sets again later is taken as the new base (12 px, lifted to 14, shows at 21 px)")
	GameSettings.set_value("accessibility", "text_size", 100, false)
	TextSize.apply(box)
	t.check(title.get_theme_font_size("font_size") == 14 and rich.get_theme_font_size("normal_font_size") == 16,
		"setting it back to 100% puts every size back, small text still lifted")
	# New panels are scaled as they're added (deferred one call, run here by hand).
	GameSettings.set_value("accessibility", "text_size", 125, false)
	TextSize.watch(t.get_root().get_tree())
	t.check(t.get_root().get_tree().node_added.is_connected(TextSize._added), "text size watches for new interface nodes")
	var late := Label.new()
	late.add_theme_font_size_override("font_size", 16)
	box.add_child(late)
	TextSize._fit_later(weakref(late))
	t.check(late.get_theme_font_size("font_size") == 20, "a label added later shows at the text size (16 px at 125%)")
	var gone := Label.new()
	var r: WeakRef = weakref(gone)
	gone.free()
	TextSize._fit_later(r)   # a label freed before its turn is skipped quietly
	GameSettings.set_value("accessibility", "text_size", 100, false)
	box.free()


static func _menu(t) -> void:
	GameSettings.reset(false)
	var hud := HUD.new()
	t.get_root().add_child(hud)
	hud.options.persist = false
	hud.set_paused(true)
	hud.open_options()
	var op := hud.options
	var acc: GridContainer = null
	for c in op._tabs.get_children():
		if String(c.name) == "Accessibility":
			acc = c
	var slider := op.control("accessibility", "text_size") as HSlider
	var kids := acc.get_children()
	t.check(slider != null and kids.find(slider) > kids.find(op._hud_size),
		"the Accessibility tab has a Text size slider just below HUD size")
	# The heading is UiStyle.title's row: its words are the Label "Words" (22 px).
	var title := (op.get_child(0) as Node).find_child("Words", true, false) as Label
	var was_w := op.size.x
	slider.drag_started.emit()
	slider.value = 150
	t.check(int(GameSettings.get_value("accessibility", "text_size")) == 150 and title.get_theme_font_size("font_size") == 22,
		"while the slider is dragged the value changes but the text waits")
	slider.drag_ended.emit(true)
	t.check(title.get_theme_font_size("font_size") == 33 and op.get_theme_default_font_size() == TextSize.shown(15),
		"letting go resizes the menu's text (title 22 → 33 px) and the Theme's")
	t.check(String((op._rows["accessibility/text_size"] as Array)[1].text) == "150%", "the slider shows 150%")
	op._center()
	var vs := op.get_viewport_rect().size
	var mid := op.position + op.size * op.scale * 0.5
	t.check(op.size.x >= was_w and absf(mid.x - vs.x * 0.5) <= 1.0, "the bigger menu stays centred")
	slider.value = 100   # a click or arrow key (no drag) applies at once
	t.check(title.get_theme_font_size("font_size") == 22, "a click on the slider applies at once")
	slider.value = 130
	op.reset_all()
	t.check(int(GameSettings.get_value("accessibility", "text_size")) == 100 and title.get_theme_font_size("font_size") == 22,
		"Reset to defaults puts the text size back to 100%")
	op.close()
	hud.free()
