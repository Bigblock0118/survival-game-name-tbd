extends RefCounted
## Smoke checks for the UI look (style B, chosen by Block 2026-12-17): leather
## HUD and menus, a parchment field guide. Kept in its own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the test.


static func run(t) -> void:
	print("-- UI style: leather HUD and menus, parchment guide")
	t.check(UiStyle.font() is FontFile and UiStyle.font(true) is FontFile and UiStyle.font() != UiStyle.font(true),
		"the UI's serif fonts load (regular and bold)")
	var sb := HUD.panel_style()
	t.check(sb.bg_color == UiStyle.LEATHER and sb.border_width_left > 0 and sb.border_color == UiStyle.LEATHER_EDGE,
		"HUD panels are leather with a worn edge")
	var th := UiStyle.theme()
	t.check(th.default_font == UiStyle.font() and th.get_stylebox("normal", "Button") is StyleBoxFlat
		and th.get_color("font_color", "Label") == UiStyle.TEXT and th.has_stylebox("panel", "TabContainer"),
		"the window Theme styles buttons, labels and tabs (so menus share the look)")
	t.check((th.get_stylebox("hover", "Button") as StyleBoxFlat).border_color == UiStyle.ACCENT,
		"a hovered button shows the ochre accent")
	var pt := UiStyle.paper_theme()
	t.check(pt.get_color("default_color", "RichTextLabel") == UiStyle.INK and pt.get_color("font_color", "LineEdit") == UiStyle.INK,
		"the field guide's Theme writes ink on parchment")
	# Ink must stand out on parchment, and text on leather.
	t.check(_contrast(UiStyle.INK, UiStyle.PAPER) >= 7.0 and _contrast(UiStyle.TEXT, UiStyle.LEATHER_SOLID) >= 7.0,
		"page and HUD text keep strong contrast (%.1f on paper, %.1f on leather)" % [_contrast(UiStyle.INK, UiStyle.PAPER), _contrast(UiStyle.TEXT, UiStyle.LEATHER_SOLID)])
	t.check(_contrast(Color(UiStyle.INK_LINK), UiStyle.PAPER) >= 4.5,
		"guide links are readable on parchment (%.1f)" % _contrast(Color(UiStyle.INK_LINK), UiStyle.PAPER))
	var gp := GuidePanel.new()
	gp.setup()
	t.check(gp.theme != null and gp.theme.get_color("default_color", "RichTextLabel") == UiStyle.INK
		and (gp.get_theme_stylebox("panel") as StyleBoxFlat).bg_color == UiStyle.PAPER,
		"the field guide opens as a parchment book")
	gp.open_page(GuideBook.search("fire")[0])
	t.check(gp.shown_text().contains(UiStyle.INK_LINK) and not gp.shown_text().contains("#8cc4ff"),
		"guide links are inked red-brown, not screen blue")
	gp.free()


## WCAG contrast ratio of two colours (alpha ignored).
static func _contrast(a: Color, b: Color) -> float:
	var la := _lum(a)
	var lb := _lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _lum(c: Color) -> float:
	var ch := func(v: float) -> float: return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * ch.call(c.r) + 0.7152 * ch.call(c.g) + 0.0722 * ch.call(c.b)
