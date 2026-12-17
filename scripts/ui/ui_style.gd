class_name UiStyle
extends RefCounted
## The game's UI look (Block chose style B after the M6 playtest, 2026-12-17):
## dark leather panels with a worn brown edge for the HUD and menus, and an
## ink-on-parchment book for the field guide. Colours, the serif font and a
## Theme for the root window live here, so panels ask for a style instead of
## building their own. Themes are built when asked for and held by the window
## or panel that uses them, never in Engine metadata: a font kept there
## outlives the renderer and crashes headless runs at exit.

const FONT := "res://assets/fonts/DejaVuSerif.ttf"
const FONT_BOLD := "res://assets/fonts/DejaVuSerif-Bold.ttf"

# Leather (HUD and menus).
const LEATHER := Color(0.133, 0.118, 0.094, 0.76)
const LEATHER_SOLID := Color(0.125, 0.11, 0.085, 0.95)
const LEATHER_EDGE := Color(0.376, 0.322, 0.235)
const LEATHER_LIGHT := Color(0.2, 0.172, 0.13, 0.95)
const TEXT := Color(0.91, 0.878, 0.8)
const TEXT_DIM := Color(0.667, 0.627, 0.549)
const ACCENT := Color(0.784, 0.627, 0.33)      # ochre: selection, key badges, headings
const SLOT := Color(0.118, 0.102, 0.078, 0.8)
const SLOT_EDGE := Color(0.47, 0.408, 0.306, 0.85)

# Parchment (field guide).
const PAPER := Color(0.871, 0.816, 0.698, 0.98)
const PAPER_EDGE := Color(0.549, 0.463, 0.337)
const PAPER_DARK := Color(0.82, 0.76, 0.63)
const INK := Color(0.227, 0.18, 0.133)
const INK_DIM := Color(0.47, 0.408, 0.33)
const INK_HEAD := Color(0.47, 0.235, 0.141)
const INK_LINK := "#86321e"
const INK_MARK := "#d6b260"                    # search highlight behind the words
const INK_NOTE := "#8a5a10"                    # "not in the game yet" banner


static func font(bold := false) -> Font:
	var f = load(FONT_BOLD if bold else FONT)   # the resource cache keeps it
	return f if f is Font else ThemeDB.fallback_font


## A leather panel: dark, slightly see-through, with a worn brown edge.
static func leather(bg := LEATHER, edge := true) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(4)
	if edge:
		sb.border_color = LEATHER_EDGE
		sb.set_border_width_all(2)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


## The field guide's page: parchment with a ruled inner edge look.
static func parchment(bg := PAPER) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(3)
	sb.border_color = PAPER_EDGE
	sb.set_border_width_all(3)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb


## A box on parchment (search field, page list).
static func paper_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.94, 0.9, 0.81)
	sb.border_color = PAPER_EDGE
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	return sb


## The Theme for the root window: serif font, leather buttons, fields,
## lists, tabs and popups, so every menu shares the look.
static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 15
	var normal := leather(LEATHER_LIGHT)
	normal.content_margin_top = 4
	normal.content_margin_bottom = 4
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.27, 0.225, 0.16, 0.97)
	hover.border_color = ACCENT
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.35, 0.27, 0.16, 0.97)
	pressed.border_color = ACCENT
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.12, 0.105, 0.08, 0.7)
	disabled.border_color = Color(0.25, 0.22, 0.17)
	for cls in ["Button", "OptionButton", "CheckButton", "CheckBox", "MenuButton"]:
		t.set_stylebox("normal", cls, normal)
		t.set_stylebox("hover", cls, hover)
		t.set_stylebox("pressed", cls, pressed)
		t.set_stylebox("hover_pressed", cls, pressed)
		t.set_stylebox("disabled", cls, disabled)
		t.set_stylebox("focus", cls, StyleBoxEmpty.new())
		t.set_color("font_color", cls, TEXT)
		t.set_color("font_hover_color", cls, Color(1, 0.95, 0.85))
		t.set_color("font_pressed_color", cls, ACCENT)
		t.set_color("font_disabled_color", cls, TEXT_DIM * Color(1, 1, 1, 0.7))
	var field := leather(Color(0.08, 0.07, 0.055, 0.9))
	field.content_margin_top = 4
	field.content_margin_bottom = 4
	var focus := field.duplicate() as StyleBoxFlat
	focus.border_color = ACCENT
	focus.draw_center = false
	t.set_stylebox("normal", "LineEdit", field)
	t.set_stylebox("focus", "LineEdit", focus)
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", TEXT_DIM * Color(1, 1, 1, 0.8))
	t.set_color("caret_color", "LineEdit", ACCENT)
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("panel", "PanelContainer", leather(LEATHER_SOLID))
	t.set_stylebox("panel", "PopupMenu", leather(LEATHER_SOLID))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", ACCENT)
	t.set_stylebox("panel", "Tree", leather(Color(0.08, 0.07, 0.055, 0.85)))
	t.set_color("font_color", "Tree", TEXT)
	t.set_color("font_selected_color", "Tree", Color(1, 0.95, 0.85))
	var sel := StyleBoxFlat.new()
	sel.bg_color = Color(0.47, 0.35, 0.16, 0.9)
	t.set_stylebox("selected", "Tree", sel)
	t.set_stylebox("selected_focus", "Tree", sel)
	t.set_stylebox("panel", "TabContainer", leather(LEATHER_SOLID))
	var tab := leather(LEATHER_LIGHT)
	tab.content_margin_left = 14
	tab.content_margin_right = 14
	var tab_sel := tab.duplicate() as StyleBoxFlat
	tab_sel.bg_color = Color(0.3, 0.24, 0.16, 0.98)
	tab_sel.border_color = ACCENT
	t.set_stylebox("tab_unselected", "TabContainer", tab)
	t.set_stylebox("tab_hovered", "TabContainer", tab)
	t.set_stylebox("tab_selected", "TabContainer", tab_sel)
	t.set_color("font_selected_color", "TabContainer", ACCENT)
	t.set_color("font_unselected_color", "TabContainer", TEXT_DIM)
	t.set_color("default_color", "RichTextLabel", TEXT)
	t.set_font("bold_font", "RichTextLabel", font(true))
	t.set_font("normal_font", "RichTextLabel", font())
	return t


## Use the look across the whole window.
static func apply(root: Window) -> void:
	root.theme = theme()


## The field guide's own Theme: ink on parchment for labels, the page text,
## the page list, the search box and the buttons. Set on the guide panel, so
## it overrides the leather root Theme only inside the book.
static func paper_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 15
	t.set_color("font_color", "Label", INK)
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_font("bold_font", "RichTextLabel", font(true))
	t.set_font("normal_font", "RichTextLabel", font())
	var box := paper_box()
	var focus := box.duplicate() as StyleBoxFlat
	focus.border_color = INK_HEAD
	focus.draw_center = false
	t.set_stylebox("normal", "LineEdit", box)
	t.set_stylebox("focus", "LineEdit", focus)
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("font_placeholder_color", "LineEdit", INK_DIM)
	t.set_color("caret_color", "LineEdit", INK_HEAD)
	t.set_color("clear_button_color", "LineEdit", INK_DIM)
	t.set_color("clear_button_color_pressed", "LineEdit", INK_HEAD)
	var list := paper_box()
	list.bg_color = Color(0.9, 0.85, 0.74)
	t.set_stylebox("panel", "Tree", list)
	t.set_stylebox("focus", "Tree", StyleBoxEmpty.new())
	t.set_color("font_color", "Tree", INK)
	t.set_color("font_selected_color", "Tree", Color(0.18, 0.1, 0.05))
	t.set_color("guide_color", "Tree", Color(INK_DIM, 0.3))
	var sel := StyleBoxFlat.new()
	sel.bg_color = Color(0.78, 0.66, 0.45)
	t.set_stylebox("selected", "Tree", sel)
	t.set_stylebox("selected_focus", "Tree", sel)
	var btn := paper_box()
	btn.bg_color = PAPER_DARK
	var hover := btn.duplicate() as StyleBoxFlat
	hover.border_color = INK_HEAD
	t.set_stylebox("normal", "Button", btn)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", hover)
	t.set_stylebox("disabled", "Button", btn)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", INK_HEAD)
	t.set_color("font_pressed_color", "Button", INK_HEAD)
	t.set_color("font_disabled_color", "Button", INK_DIM)
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_stylebox("panel", "TooltipPanel", leather(LEATHER_SOLID))
	return t
