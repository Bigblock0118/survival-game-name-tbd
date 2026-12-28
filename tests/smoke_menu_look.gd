extends RefCounted
## Smoke checks for the Menu look setting (Block, 2026-12-28: dark leather,
## with a switch for parchment): MenuSkin dresses each menu and follows it.


static func run(t) -> void:
	print("-- Menu look: dark leather by default, parchment as a choice")
	var before := str(GameSettings.get_value("accessibility", "menu_look"))
	t.check(GameSettings.option("accessibility", "menu_look")[2] == "leather", "menus are dark leather unless a player picks otherwise")
	GameSettings.set_value("accessibility", "menu_look", "leather", false)
	var panel := PanelContainer.new()
	MenuSkin.dress(panel, Color(0.07, 0.07, 0.06, 0.95))
	var box := VBoxContainer.new()
	panel.add_child(box)
	var dim := Label.new()
	dim.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	box.add_child(dim)
	box.add_child(UiStyle.title("Options", "options"))
	var hint := Label.new()
	hint.modulate = Color(1, 1, 1, 0.65)
	box.add_child(hint)
	var card := PanelContainer.new()
	MenuSkin.card(card)
	box.add_child(card)
	var skin: MenuSkin = panel.get_child(panel.get_child_count(true) - 1, true)
	var words: Label = box.find_child("Words", true, false)
	t.check(panel.get_child_count() == 1 and panel.theme == null
		and (panel.get_theme_stylebox("panel") as StyleBoxTexture).texture == UiStyle.art("panel"),
		"a leather menu is the leather panel, with nothing added to its children")
	GameSettings.set_value("accessibility", "menu_look", "parchment", false)
	skin.apply()
	t.check(panel.theme != null and (panel.get_theme_stylebox("panel") as StyleBoxTexture).texture == UiStyle.art("menu/sheet"),
		"parchment sets the menu on a page in a leather cover")
	t.check(dim.get_theme_color("font_color") == UiStyle.INK_DIM and words.get_theme_color("font_color") == UiStyle.INK_HEAD,
		"its own light colours become inks")
	t.check(card.get_theme_stylebox("panel") is StyleBoxFlat and hint.modulate.a > 0.9, "a saved world's card turns light too, and faint hints darken")
	GameSettings.set_value("accessibility", "menu_look", "leather", false)
	skin.apply()
	t.check(panel.theme == null and dim.get_theme_color("font_color") == UiStyle.TEXT_DIM and words.get_theme_color("font_color") == UiStyle.ACCENT
		and card.get_theme_stylebox("panel") is StyleBoxTexture and is_equal_approx(hint.modulate.a, 0.65), "and back to leather as it was")
	t.check(MenuSkin.ink(Color(0.86, 0.36, 0.26)) == MenuSkin.RED_INK and MenuSkin.ink(Color(0.95, 0.8, 0.45)) == UiStyle.INK
		and MenuSkin.ink(Color(0.16, 0.12, 0.07)) == Color(0.16, 0.12, 0.07), "warnings stay red, dark words stay dark")
	for n in ["resume", "new", "load", "coop", "options", "bug", "update", "quit", "save", "reload", "home", "death"]:
		if UiStyle.menu_art(n) == null:
			t.check(false, "the menu medallion %s is missing" % n)
	panel.free()
	GameSettings.set_value("accessibility", "menu_look", before, false)
