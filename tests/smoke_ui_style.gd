extends RefCounted
## Smoke checks for the UI look (style B, chosen by Block 2026-12-17): leather
## HUD and menus, a parchment field guide. Kept in its own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the test.


static func run(t) -> void:
	print("-- UI style: leather HUD and menus, parchment guide")
	t.check(UiStyle.font() is FontFile and UiStyle.font(true) is FontFile and UiStyle.heading_font() is FontFile
		and UiStyle.font() != UiStyle.heading_font(), "the UI fonts from Block's art pack load (Open Sans text, Merriweather headings)")
	var missing := []
	for piece in UiStyle.MARGINS:
		var tex := UiStyle.art(piece)
		var m: Array = UiStyle.MARGINS[piece]
		if tex == null or tex.get_width() <= int(m[0]) + int(m[2]) or tex.get_height() <= int(m[1]) + int(m[3]):
			missing.append(piece)
	for key in UiStyle.METER_ART:
		if UiStyle.art("bar_" + str(UiStyle.METER_ART[key])) == null or UiStyle.icon(str(UiStyle.METER_ART[key])) == null:
			missing.append(key)
	t.check(missing.is_empty(), "every piece of UI art is in assets/ui and bigger than its nine-patch corners %s" % str(missing))
	var sb := HUD.panel_style()
	t.check(sb is StyleBoxTexture and (sb as StyleBoxTexture).texture == UiStyle.art("panel"),
		"HUD panels are Block's leather panel")
	t.check(HUD.panel_style(Color(0.35, 0.12, 0.08, 0.45)) is StyleBoxFlat, "a tinted warning panel keeps its colour")
	var th := UiStyle.theme()
	t.check(th.default_font == UiStyle.font() and th.get_stylebox("normal", "Button") is StyleBoxTexture
		and th.get_color("font_color", "Label") == UiStyle.TEXT and th.has_stylebox("panel", "TabContainer"),
		"the window Theme styles buttons, labels and tabs (so menus share the look)")
	t.check(th.get_stylebox("pressed", "Button") is StyleBoxTexture and th.get_color("font_pressed_color", "Button").get_luminance() < 0.3,
		"buttons are keycaps, with dark text on the light pressed keycap")
	var pt := UiStyle.paper_theme()
	t.check(pt.get_color("default_color", "RichTextLabel") == UiStyle.INK and pt.get_color("font_color", "LineEdit") == UiStyle.INK,
		"the field guide's Theme writes ink on parchment")
	# Ink must stand out on parchment, and text on leather.
	t.check(_contrast(UiStyle.INK, UiStyle.PAPER) >= 7.0 and _contrast(UiStyle.TEXT, UiStyle.LEATHER_SOLID) >= 7.0
		and _contrast(UiStyle.INK_DIM, UiStyle.PAPER) >= 4.5,
		"page and HUD text keep strong contrast (%.1f on paper, %.1f on leather)" % [_contrast(UiStyle.INK, UiStyle.PAPER), _contrast(UiStyle.TEXT, UiStyle.LEATHER_SOLID)])
	t.check(_contrast(Color(UiStyle.INK_LINK), UiStyle.PAPER) >= 4.5,
		"guide links are readable on parchment (%.1f)" % _contrast(Color(UiStyle.INK_LINK), UiStyle.PAPER))
	var gp := GuidePanel.new()
	gp.setup()
	var sheet: Control = gp.get_child(0)
	t.check(gp.theme != null and gp.theme.get_color("default_color", "RichTextLabel") == UiStyle.INK
		and (gp.get_theme_stylebox("panel") as StyleBoxTexture).texture == UiStyle.art("guide_frame")
		and (sheet.get_theme_stylebox("panel") as StyleBoxTexture).texture == UiStyle.art("guide_page"),
		"the field guide opens as a parchment page in a leather binding")
	gp.open_page(GuideBook.search("fire")[0])
	t.check(gp.shown_text().contains(UiStyle.INK_LINK) and not gp.shown_text().contains("#8cc4ff"),
		"guide links are inked brown, not screen blue")
	var plates := []
	for page in ["entry:smokehouses", "entry:wild_foods", "entry:wild_plants", "entry:tool_forms"]:
		plates.append(GuideBook.images(page).size())
	t.check(plates == [1, 1, 1, 1], "Block's four plates show on the smokehouse, wild food, wild plant and tool pages %s" % str(plates))
	var drawn := []
	for page in ["entry:felling", "entry:shelter", "entry:hide_work"]:
		drawn.append(GuideBook.images(page).size())
	t.check(drawn == [1, 1, 1], "the felling, shelter and hide work pages show their pictures %s" % str(drawn))
	# Preview v2 (2026-12-18): one picture per mechanic page, each file present
	# (traps has the pit trap and, since 2026-12-19, the deadfall; Block, question 803).
	var v2 := {"digging": 2, "pattern_work": 1, "fire": 1, "beams": 1, "roofs": 1, "weaving": 1,
		"pottery": 1, "traps": 2, "cellars": 1, "husbandry": 1, "climate": 1, "hunting": 1, "discovery": 1}
	var v2_bad := []
	for id in v2:
		var imgs: Array = GuideBook.images("entry:" + id)
		if imgs.size() != int(v2[id]):
			v2_bad.append("%s %d" % [id, imgs.size()])
		for path in imgs:
			if not ResourceLoader.exists(str(path)):
				v2_bad.append(str(path))
	t.check(v2_bad.is_empty(), "every mechanic page with a v2 picture shows it, and the files load %s" % str(v2_bad))
	# Preview v3 (2026-12-18): healing plants on the remedies page, water carriers on the water page.
	var v3_bad := []
	for id in ["remedies", "water", "birch_sap"]:
		var imgs3: Array = GuideBook.images("entry:" + id)
		if imgs3.size() != 1 or not ResourceLoader.exists(str(imgs3[0])):
			v3_bad.append("%s %s" % [id, str(imgs3)])
	t.check(v3_bad.is_empty(), "the remedies, water and birch sap pages show their v3 pictures %s" % str(v3_bad))
	gp.free()

	# Inventory (Block: use the panel's whole width for its reading text).
	var ip := InventoryPanel.new()
	ip.persist_goals = false
	ip.goals = ProgressGoals.new()
	t.get_root().add_child(ip)
	ip.setup(t.authority, null)
	# Camera-less inventory views (used by UI checks) must still show gear
	# but cannot offer an aimed world placement. Use a real wearable basket.
	var inv: Dictionary = t.authority.inventory(1)
	var old_back = inv["back"][0]
	inv["back"][0] = Quality.make_stack("grass_basket")
	ip.open()
	t.check(not ip._set_back_down.visible and not ip._back_placement.visible,
		"inventory without a world camera has no aimed basket placement action")
	ip._on_set_back_down()
	t.check(inv["back"][0] != null and inv["back"][0]["item"] == "grass_basket",
		"camera-less placement cannot consume the worn basket")
	inv["back"][0] = old_back
	ip.refresh()
	var outer: Control = ip._scroll.body
	var cols: Node = ip._surround.get_parent().get_parent()
	t.check(cols.get_parent() == outer and ip._goals.get_parent().get_parent() == cols
		and ip._goals.get_parent() == ip._you.get_parent() and cols.get_child(cols.get_child_count() - 1).is_ancestor_of(ip._details),
		"the goals sit under your figure, what is acting on you over your slots, the details to the right")
	t.check(ip._surround.get_theme_font_size("normal_font_size") >= 14 and ip._details.get_theme_font_size("font_size") >= 14
		and ip._details.vertical_alignment == VERTICAL_ALIGNMENT_TOP, "inventory reading text is 14 px or more, details from the top")
	t.check(ip.position.y >= 0.0, "the inventory opens with its title on screen")
	ip.queue_free()


## WCAG contrast ratio of two colours (alpha ignored).
static func _contrast(a: Color, b: Color) -> float:
	var la := _lum(a)
	var lb := _lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _lum(c: Color) -> float:
	var ch := func(v: float) -> float: return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * ch.call(c.r) + 0.7152 * ch.call(c.g) + 0.0722 * ch.call(c.b)
