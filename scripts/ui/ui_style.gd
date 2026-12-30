class_name UiStyle
extends RefCounted
## The game's UI look (Block chose style B after the M6 playtest, 2026-12-17):
## dark leather panels with a stitched, brass-cornered edge for the HUD and
## menus, and an ink-on-parchment book for the field guide, drawn from Block's
## UI art pack (assets/ui, brought in by tools/ui/import_ui_art.py at the sizes
## the game draws it). Colours, fonts, nine-patch boxes and two Themes live
## here, so panels ask for a style instead of building their own.
## Themes are built when asked for and held by the window or panel that uses
## them, never in Engine metadata: a font kept there outlives the renderer and
## crashes headless runs at exit.

const ART := "res://assets/ui/"
const FONT := "res://assets/fonts/OpenSans-Regular.ttf"           # live text
const FONT_BOLD := "res://assets/fonts/OpenSans-Bold.ttf"
const FONT_HEAD := "res://assets/fonts/Merriweather_700Bold.ttf"   # headings
const FONT_SERIF := "res://assets/fonts/Merriweather_400Regular.ttf"

## Nine-patch margins (left, top, right, bottom) of each piece, in pixels of
## the imported file: the pack's SPRITE_MANIFEST margins times its scale.
const MARGINS := {
	"panel": [20, 20, 20, 20], "panel_wide": [20, 18, 20, 18], "chip": [9, 9, 9, 9],
	"slot_normal": [8, 8, 8, 8], "slot_hover": [8, 8, 8, 8], "slot_selected": [8, 8, 8, 8],
	"slot_disabled": [8, 8, 8, 8], "keycap": [8, 8, 8, 8], "keycap_dark": [8, 8, 8, 8],
	"keycap_disabled": [8, 8, 8, 8], "bar_track": [4, 4, 4, 4], "guide_frame": [25, 25, 25, 25],
	"guide_page": [14, 14, 14, 14], "index_hover": [7, 7, 7, 7], "index_selected": [7, 7, 7, 7],
	"search_field": [7, 7, 7, 7], "tab_normal": [7, 7, 7, 7], "tab_selected": [7, 7, 7, 7],
	"scroll_track": [4, 5, 4, 5], "scroll_thumb": [4, 5, 4, 5], "menu/sheet": [28, 28, 28, 28],
}
## Each survival meter's fill (assets/ui/bar_*.png) and icon (assets/ui/icons).
const METER_ART := {"Health": "health", "Body": "body", "Water": "water", "Food": "food",
	"Exhaustion": "rest", "Clothes": "clothes"}

# Leather (HUD and menus); the pack's palette.
const LEATHER := Color(0.125, 0.117, 0.103, 0.92)   # #201E1A, sooty (docs/art_mood.md)
const LEATHER_SOLID := Color(0.125, 0.117, 0.103, 0.98)
const WARN_EDGE := Color(0.85, 0.45, 0.26)   # terracotta, down a warning's left side
const LEATHER_EDGE := Color(0.34, 0.29, 0.22)
const TEXT := Color(0.945, 0.925, 0.878)            # #F1ECE0
const TEXT_DIM := Color(0.812, 0.788, 0.729)        # #CFC9BA
const ACCENT := Color(0.800, 0.680, 0.440)          # #CCAD70, selected dull brass
const SLOT := Color(0.2, 0.18, 0.15, 0.85)          # flat fallbacks
const SLOT_EDGE := Color(0.47, 0.408, 0.306, 0.85)

# Parchment (field guide).
const PAPER := Color(0.898, 0.839, 0.714)           # #E5D6B6
const PAPER_EDGE := Color(0.549, 0.463, 0.337)
const INK := Color(0.200, 0.145, 0.095)             # #332518, article text
const INK_DIM := Color(0.280, 0.220, 0.160)
const INK_HEAD := Color(0.240, 0.150, 0.080)        # #3D2614
const INK_LINK := "#744a22"                         # the pack's #855B30, a shade darker to read at small sizes
const INK_MARK := "#e2c27a"                         # search highlight behind the words
const INK_NOTE := "#8a5a10"                         # "not in the game yet" banner


static func font(bold := false) -> Font:
	return _font(FONT_BOLD if bold else FONT)


## Merriweather, for titles and headings.
static func heading_font(bold := true) -> Font:
	return _font(FONT_HEAD if bold else FONT_SERIF)


static func _font(path: String) -> Font:
	var f = load(path)   # the resource cache keeps it
	return f if f is Font else ThemeDB.fallback_font


static func art(name: String) -> Texture2D:
	var path := ART + name + ".png"
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


## A nine-patch box from a piece of the art pack, with `pad` room inside
## (left, top, right, bottom; negative = from the margins).
static func art_box(name: String, pad := Vector4(-1, -1, -1, -1)) -> StyleBox:
	var t := art(name)
	var m: Array = MARGINS.get(name, [8, 8, 8, 8])
	if t == null:
		var flat := StyleBoxFlat.new()
		flat.bg_color = LEATHER
		return flat
	var sb := StyleBoxTexture.new()
	sb.texture = t
	sb.texture_margin_left = m[0]
	sb.texture_margin_top = m[1]
	sb.texture_margin_right = m[2]
	sb.texture_margin_bottom = m[3]
	sb.content_margin_left = m[0] * 0.7 if pad.x < 0 else pad.x
	sb.content_margin_top = m[1] * 0.5 if pad.y < 0 else pad.y
	sb.content_margin_right = m[2] * 0.7 if pad.z < 0 else pad.z
	sb.content_margin_bottom = m[3] * 0.5 if pad.w < 0 else pad.w
	return sb


## A leather panel. The game's old near-black panel colours all become the
## pack's leather at their own see-through; a coloured `bg` (a warning tint)
## or a faint one stays a flat box in that colour with a leather edge.
static func leather(bg := LEATHER, edge := true) -> StyleBox:
	var neutral := maxf(bg.r, maxf(bg.g, bg.b)) < 0.2 and absf(bg.r - bg.b) < 0.06
	if neutral and edge and bg.a >= 0.5:
		var sb := art_box("panel", Vector4(14, 10, 14, 10))
		if sb is StyleBoxTexture:
			(sb as StyleBoxTexture).modulate_color = Color(1, 1, 1, clampf(bg.a + 0.05, 0.85, 1.0))
		return sb
	var flat := StyleBoxFlat.new()
	flat.bg_color = bg
	flat.set_corner_radius_all(4)
	if edge:
		flat.border_color = LEATHER_EDGE
		flat.set_border_width_all(2)
	flat.content_margin_left = 10
	flat.content_margin_right = 10
	flat.content_margin_top = 6
	flat.content_margin_bottom = 6
	return flat


## A small leather plate: status badges and messages.
static func chip(alpha := 0.92) -> StyleBox:
	var sb := art_box("chip", Vector4(9, 3, 9, 3))
	if sb is StyleBoxTexture:
		(sb as StyleBoxTexture).modulate_color = Color(1, 1, 1, alpha)
	return sb


## A soft see-through box for words over the world, the crosshair prompt
## (Block, 2026-12-28): no frame, `alpha` of near-black brown.
static func pill(alpha := 0.5) -> StyleBox:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.07, 0.04, alpha)
	sb.set_corner_radius_all(9)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 5
	return sb


## A refusal or warning message: a dark box with a terracotta bar down its left
## edge (Block, 2026-12-28).
static func warn_chip() -> StyleBox:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.09, 0.06, 0.85)
	sb.border_color = WARN_EDGE
	sb.border_width_left = 4
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 11
	sb.content_margin_right = 9
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	return sb


## A key badge in the action list ("E", "Hold left click"): light when it can be
## done now, dark when it can't.
static func keycap(possible: bool) -> StyleBox:
	return art_box("keycap" if possible else "keycap_disabled", Vector4(8, 1, 8, 1))


## The words on a key badge. Hints name the mouse buttons "LMB" and "RMB";
## the badge spells them out ("Hold left click", "Right-click", "Shift+right-click";
## Block, question 2704).
static func key_words(key: String) -> String:
	var s := key.replace("LMB", "left click").replace("RMB", "right-click")
	return s.substr(0, 1).to_upper() + s.substr(1) if s != "" else s


## A meter: the dark track and the meter's own coloured fill.
static func meter_track() -> StyleBox:
	return art_box("bar_track", Vector4(0, 0, 0, 0))


static func meter_fill(key: String) -> StyleBox:
	var t := art("bar_" + str(METER_ART.get(key, "durability")))
	if t == null:
		var flat := StyleBoxFlat.new()
		flat.bg_color = ACCENT
		return flat
	var sb := StyleBoxTexture.new()
	sb.texture = t
	sb.texture_margin_left = 4
	sb.texture_margin_right = 4
	sb.texture_margin_top = 4
	sb.texture_margin_bottom = 4
	return sb


static func icon(name: String) -> Texture2D:
	return art("icons/" + name)


## The field guide's leather binding (outer) and its page (inner).
static func binding() -> StyleBox:
	return art_box("guide_frame", Vector4(20, 18, 20, 18))


static func page() -> StyleBox:
	return art_box("guide_page", Vector4(18, 14, 18, 14))


## The Theme for the HUD and every menu: Open Sans, leather keycap buttons,
## fields, lists, tabs and popups.
static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	TextSize.theme_size(t, 15)
	var normal := art_box("keycap_dark", Vector4(10, 4, 10, 4))
	var hover := art_box("keycap_dark", Vector4(10, 4, 10, 4))
	if hover is StyleBoxTexture:
		(hover as StyleBoxTexture).modulate_color = Color(1.35, 1.25, 1.1)
	var pressed := art_box("keycap", Vector4(10, 4, 10, 4))
	var disabled := art_box("keycap_disabled", Vector4(10, 4, 10, 4))
	var dark_text := Color(0.16, 0.12, 0.07)
	for cls in ["Button", "OptionButton", "CheckButton", "CheckBox", "MenuButton"]:
		t.set_stylebox("normal", cls, normal)
		t.set_stylebox("hover", cls, hover)
		t.set_stylebox("pressed", cls, pressed)
		t.set_stylebox("hover_pressed", cls, pressed)
		t.set_stylebox("disabled", cls, disabled)
		t.set_stylebox("focus", cls, StyleBoxEmpty.new())
		t.set_color("font_color", cls, TEXT)
		t.set_color("font_hover_color", cls, Color(1, 0.96, 0.88))
		t.set_color("font_pressed_color", cls, dark_text)
		t.set_color("font_hover_pressed_color", cls, dark_text)
		t.set_color("font_disabled_color", cls, TEXT_DIM * Color(1, 1, 1, 0.7))
	t.set_stylebox("normal", "LineEdit", art_box("slot_normal", Vector4(8, 4, 8, 4)))
	t.set_stylebox("focus", "LineEdit", art_box("slot_hover", Vector4(8, 4, 8, 4)))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", TEXT_DIM * Color(1, 1, 1, 0.8))
	t.set_color("caret_color", "LineEdit", ACCENT)
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("panel", "PanelContainer", leather(LEATHER_SOLID))
	t.set_stylebox("panel", "PopupMenu", leather(LEATHER_SOLID))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", ACCENT)
	t.set_stylebox("panel", "Tree", art_box("slot_normal", Vector4(6, 6, 6, 6)))
	t.set_color("font_color", "Tree", TEXT)
	t.set_color("font_selected_color", "Tree", Color(1, 0.96, 0.88))
	var sel := art_box("slot_selected", Vector4(4, 2, 4, 2))
	t.set_stylebox("selected", "Tree", sel)
	t.set_stylebox("selected_focus", "Tree", sel)
	t.set_stylebox("panel", "TabContainer", leather(LEATHER_SOLID))
	var tab := art_box("keycap_dark", Vector4(14, 4, 14, 4))
	var tab_sel := art_box("slot_selected", Vector4(14, 4, 14, 4))
	t.set_stylebox("tab_unselected", "TabContainer", tab)
	t.set_stylebox("tab_hovered", "TabContainer", tab)
	t.set_stylebox("tab_selected", "TabContainer", tab_sel)
	t.set_color("font_selected_color", "TabContainer", ACCENT)
	t.set_color("font_unselected_color", "TabContainer", TEXT_DIM)
	t.set_color("default_color", "RichTextLabel", TEXT)
	t.set_font("bold_font", "RichTextLabel", font(true))
	t.set_font("normal_font", "RichTextLabel", font())
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_stylebox("panel", "TooltipPanel", leather(LEATHER_SOLID))
	_controls(t)
	return t


## The leather theme's own switches, tick boxes, sliders, arrows, scroll bars
## and rules, in place of the engine's grey ones (Block's audit, 2026-12-28).
static func _controls(t: Theme) -> void:
	# A switch or tick box is its own picture; the row behind it stays leather.
	# The rows are as tall as the engine's (24 px), so a long menu still fits.
	for pair in [["CheckButton", "switch", 1], ["CheckBox", "tick", 2]]:
		var cls: String = pair[0]
		var row := StyleBoxEmpty.new()
		var lit := StyleBoxFlat.new()
		lit.bg_color = Color(ACCENT, 0.1)
		lit.set_corner_radius_all(4)
		for sb in [row, lit]:
			sb.content_margin_left = 6
			sb.content_margin_right = 6
			sb.content_margin_top = int(pair[2])
			sb.content_margin_bottom = int(pair[2])
		for state in ["normal", "pressed", "disabled"]:
			t.set_stylebox(state, cls, row)
		t.set_stylebox("hover", cls, lit)
		t.set_stylebox("hover_pressed", cls, lit)
		t.set_color("font_pressed_color", cls, TEXT)
		t.set_color("font_hover_pressed_color", cls, Color(1, 0.96, 0.88))
		for on in [["checked", "_on"], ["unchecked", "_off"]]:
			var pic := menu_art(str(pair[1]) + str(on[1]))
			var dim := menu_art(str(pair[1]) + str(on[1]) + "_dim")
			t.set_icon(str(on[0]), cls, pic)
			t.set_icon(str(on[0]) + "_disabled", cls, dim)
			if cls == "CheckButton":
				t.set_icon(str(on[0]) + "_mirrored", cls, pic)
				t.set_icon(str(on[0]) + "_disabled_mirrored", cls, dim)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.07, 0.06, 0.045)
	track.border_color = LEATHER_EDGE
	track.set_border_width_all(1)
	track.set_corner_radius_all(3)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	var filled := track.duplicate() as StyleBoxFlat
	filled.bg_color = Color(0.62, 0.47, 0.22)
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	t.set_icon("grabber", "HSlider", menu_art("knob"))
	t.set_icon("grabber_highlight", "HSlider", menu_art("knob_hover"))
	t.set_icon("grabber_disabled", "HSlider", menu_art("knob_dim"))
	t.set_icon("arrow", "OptionButton", menu_art("arrow"))
	for state in ["", "_hover", "_pressed", "_disabled"]:
		t.set_icon("up" + state, "SpinBox", menu_art("up"))
		t.set_icon("down" + state, "SpinBox", menu_art("down"))
	t.set_stylebox("hover", "PopupMenu", art_box("slot_selected", Vector4(4, 2, 4, 2)))
	for cls in ["VScrollBar", "HScrollBar"]:
		var groove := StyleBoxFlat.new()
		groove.bg_color = Color(0, 0, 0, 0.35)
		groove.set_corner_radius_all(3)
		groove.set_content_margin_all(3)
		var grip := StyleBoxFlat.new()
		grip.bg_color = LEATHER_EDGE
		grip.set_corner_radius_all(3)
		var grip_lit := grip.duplicate() as StyleBoxFlat
		grip_lit.bg_color = ACCENT.darkened(0.15)
		t.set_stylebox("scroll", cls, groove)
		t.set_stylebox("grabber", cls, grip)
		t.set_stylebox("grabber_highlight", cls, grip_lit)
		t.set_stylebox("grabber_pressed", cls, grip_lit)
	t.set_stylebox("separator", "HSeparator", _rule_box())


static func _rule_box() -> StyleBoxLine:
	var line := StyleBoxLine.new()
	line.color = Color(LEATHER_EDGE, 0.9)
	line.thickness = 2
	line.grow_begin = -6
	line.grow_end = -6
	return line


## A menu as a parchment page in a leather cover (Menu look: Parchment).
static func sheet() -> StyleBox:
	return art_box("menu/sheet", Vector4(28, 24, 28, 24))


## The Theme inside such a page: the field guide's ink and paper, with the
## menus' switches and sliders, and tabs, lists and fields to match.
static func sheet_theme() -> Theme:
	var t := paper_theme()
	_controls(t)
	var dark := Color(0.13, 0.08, 0.04)
	var btn := art_box("tab_normal", Vector4(10, 4, 10, 4))
	var lit := art_box("tab_selected", Vector4(10, 4, 10, 4))
	# A chosen or held button turns to dark leather, so it stands out on the page.
	var held := art_box("keycap_dark", Vector4(10, 4, 10, 4))
	for cls in ["Button", "OptionButton", "MenuButton"]:
		t.set_stylebox("normal", cls, btn)
		t.set_stylebox("hover", cls, lit)
		t.set_stylebox("pressed", cls, held)
		t.set_stylebox("hover_pressed", cls, held)
		t.set_stylebox("disabled", cls, btn)
		t.set_stylebox("focus", cls, StyleBoxEmpty.new())
		for c in ["font_color", "font_hover_color", "font_focus_color"]:
			t.set_color(c, cls, dark)
		for c in ["font_pressed_color", "font_hover_pressed_color"]:
			t.set_color(c, cls, TEXT)
		t.set_color("font_disabled_color", cls, Color(dark, 0.45))
	for cls in ["CheckButton", "CheckBox"]:
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			t.set_color(c, cls, INK)
		t.set_color("font_disabled_color", cls, Color(INK, 0.5))
	var field := art_box("search_field", Vector4(10, 4, 10, 4))
	t.set_stylebox("normal", "TextEdit", field)
	t.set_stylebox("focus", "TextEdit", StyleBoxEmpty.new())
	t.set_color("font_color", "TextEdit", INK)
	t.set_color("font_placeholder_color", "TextEdit", INK_DIM)
	t.set_color("caret_color", "TextEdit", INK_HEAD)
	t.set_stylebox("panel", "TabContainer", StyleBoxEmpty.new())
	t.set_stylebox("tab_unselected", "TabContainer", art_box("tab_normal", Vector4(14, 4, 14, 4)))
	t.set_stylebox("tab_hovered", "TabContainer", art_box("tab_selected", Vector4(14, 4, 14, 4)))
	t.set_stylebox("tab_selected", "TabContainer", art_box("keycap_dark", Vector4(14, 4, 14, 4)))
	t.set_stylebox("tab_focus", "TabContainer", StyleBoxEmpty.new())
	t.set_color("font_selected_color", "TabContainer", TEXT)
	t.set_color("font_hovered_color", "TabContainer", dark)
	t.set_color("font_unselected_color", "TabContainer", dark)
	for state in ["", "_hover", "_pressed", "_disabled"]:
		t.set_color("up" + state + "_icon_modulate", "SpinBox", Color(0.5, 0.4, 0.3))
		t.set_color("down" + state + "_icon_modulate", "SpinBox", Color(0.5, 0.4, 0.3))
	t.set_stylebox("panel", "PopupMenu", page())
	t.set_stylebox("hover", "PopupMenu", art_box("index_selected", Vector4(4, 2, 4, 2)))
	t.set_color("font_color", "PopupMenu", INK)
	t.set_color("font_hover_color", "PopupMenu", INK_HEAD)
	return t


## The menus' own art (tools/ui/make_menu_art.py): the dark icon medallions
## (an item slot's inset with a glyph on it) and the small controls.
static func menu_art(name: String) -> Texture2D:
	return art("menu/" + name)


## A panel's name, for the label it writes itself: the headings' font in gold.
static func heading(l: Label, size := 20) -> void:
	l.add_theme_font_override("font", heading_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", ACCENT)


## A menu's heading: its medallion and its name in the headings' font, over a
## brass rule. Every menu starts with one, so they read as one set.
static func title(text: String, medallion := "", size := 22) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = "Title"
	box.add_theme_constant_override("separation", 4)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	if medallion != "":
		var pic := TextureRect.new()
		pic.texture = menu_art(medallion)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(size + 14, size + 14)
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(pic)
	var l := Label.new()
	l.name = "Words"
	l.text = text
	heading(l, size)
	row.add_child(l)
	var rule := HSeparator.new()
	rule.add_theme_stylebox_override("separator", _rule_box())
	box.add_child(rule)
	return box


## A menu's main button: taller, with its medallion at the left end.
static func menu_button(b: Button, medallion: String) -> void:
	b.icon = menu_art(medallion)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.add_theme_constant_override("icon_max_width", 34)
	b.add_theme_constant_override("h_separation", 8)
	b.add_theme_font_size_override("font_size", 16)
	b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, 42.0)


## Use the look across the whole window.
static func apply(root: Window) -> void:
	root.theme = theme()


## A Theme set on a Window doesn't reach Controls under a CanvasLayer (the
## HUD), so the layer's top Controls get it too, now and as they are added.
## A Control that already has its own Theme (the field guide) keeps it.
static func apply_layer(layer: CanvasLayer) -> void:
	var t := theme()
	for c in layer.get_children():
		_give(c, t)
	layer.child_entered_tree.connect(func(c: Node): _give(c, t))


static func _give(c: Node, t: Theme) -> void:
	if c is Control and (c as Control).theme == null:
		(c as Control).theme = t


## The field guide's own Theme: ink on parchment for labels, the page text,
## the page list, the search box and the buttons. Set on the guide panel, so
## it overrides the leather Theme inside the book.
static func paper_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	TextSize.theme_size(t, 15)
	t.set_color("font_color", "Label", INK)
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_font("bold_font", "RichTextLabel", font(true))
	t.set_font("normal_font", "RichTextLabel", font())
	var box := art_box("search_field", Vector4(10, 4, 10, 4))
	t.set_stylebox("normal", "LineEdit", box)
	t.set_stylebox("focus", "LineEdit", box)
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("font_placeholder_color", "LineEdit", INK_DIM)
	t.set_color("caret_color", "LineEdit", INK_HEAD)
	t.set_color("clear_button_color", "LineEdit", INK_DIM)
	t.set_color("clear_button_color_pressed", "LineEdit", INK_HEAD)
	t.set_stylebox("panel", "Tree", StyleBoxEmpty.new())
	t.set_stylebox("focus", "Tree", StyleBoxEmpty.new())
	t.set_color("font_color", "Tree", INK)
	t.set_color("font_selected_color", "Tree", INK_HEAD)
	t.set_color("font_hovered_color", "Tree", INK_HEAD)
	t.set_icon("arrow", "Tree", menu_art("ink_arrow_open"))
	t.set_icon("arrow_collapsed", "Tree", menu_art("ink_arrow"))
	t.set_color("guide_color", "Tree", Color(INK_DIM, 0.2))
	t.set_color("relationship_line_color", "Tree", Color(INK_DIM, 0.3))
	t.set_constant("v_separation", "Tree", 6)
	var sel := art_box("index_selected", Vector4(8, 2, 8, 2))
	t.set_stylebox("selected", "Tree", sel)
	t.set_stylebox("selected_focus", "Tree", sel)
	t.set_stylebox("hovered", "Tree", art_box("index_hover", Vector4(8, 2, 8, 2)))
	var btn := art_box("tab_normal", Vector4(10, 3, 10, 3))
	var hover := art_box("tab_selected", Vector4(10, 3, 10, 3))
	t.set_stylebox("normal", "Button", btn)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", hover)
	t.set_stylebox("disabled", "Button", btn)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", INK_HEAD)
	t.set_color("font_pressed_color", "Button", INK_HEAD)
	t.set_color("font_disabled_color", "Button", INK_DIM)
	# The guide's tabs (Block, 2026-12-25) use the same tab art as the buttons.
	var flat := StyleBoxEmpty.new()
	flat.content_margin_left = 12
	flat.content_margin_right = 12
	flat.content_margin_top = 4
	flat.content_margin_bottom = 4
	t.set_stylebox("tab_unselected", "TabBar", flat)
	t.set_stylebox("tab_hovered", "TabBar", art_box("tab_normal", Vector4(12, 4, 12, 4)))
	t.set_stylebox("tab_selected", "TabBar", art_box("tab_selected", Vector4(12, 4, 12, 4)))
	t.set_stylebox("tab_focus", "TabBar", StyleBoxEmpty.new())
	t.set_color("font_unselected_color", "TabBar", INK_DIM)
	t.set_color("font_hovered_color", "TabBar", INK_HEAD)
	t.set_color("font_selected_color", "TabBar", INK_HEAD)
	t.set_constant("h_separation", "TabBar", 4)
	for cls in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", cls, art_box("scroll_track", Vector4(0, 0, 0, 0)))
		t.set_stylebox("grabber", cls, art_box("scroll_thumb", Vector4(0, 0, 0, 0)))
		t.set_stylebox("grabber_highlight", cls, art_box("scroll_thumb", Vector4(0, 0, 0, 0)))
		t.set_stylebox("grabber_pressed", cls, art_box("scroll_thumb", Vector4(0, 0, 0, 0)))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_stylebox("panel", "TooltipPanel", leather(LEATHER_SOLID))
	return t
