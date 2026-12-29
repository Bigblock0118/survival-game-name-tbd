class_name MenuSkin
extends Node
## Dresses one menu in the look the player picked (Options → Accessibility →
## Menu look; Block, 2026-12-28): dark leather, the default, or a parchment
## page in a leather cover. It hides inside the menu's panel, swaps the
## panel's box and Theme, and turns the light colours a menu gave its own
## labels into inks, and back. Words a menu adds later are caught as they
## enter it.

const GROUP := "menu_skin"
const OWN := "menu_skin_colour"   # a label's own colour, kept while it wears ink
const CARD := "menu_card"
const FAINT := "menu_skin_faint"   # a hint's own see-through, kept likewise
const RED_INK := Color(0.55, 0.16, 0.1)

var _bg: Color
var _parchment := false
var _queued := false


static func parchment() -> bool:
	return str(GameSettings.get_value("accessibility", "menu_look")) == "parchment"


## Give `panel` the menu look; `bg` is its leather box's colour.
static func dress(panel: Control, bg: Color) -> void:
	var skin := MenuSkin.new()
	skin.name = "MenuSkin"
	skin._bg = bg
	panel.add_child(skin, false, Node.INTERNAL_MODE_BACK)
	skin.add_to_group(GROUP)
	skin._parchment = parchment()
	skin._box()
	skin._watch(panel)


## A box inside a menu (a saved world on the Load page).
static func card(box: PanelContainer) -> void:
	box.set_meta(CARD, true)
	box.add_theme_stylebox_override("panel", _card_box(parchment()))


## Re-dress every menu, if the setting changed.
static func apply_all(tree: SceneTree) -> void:
	tree.call_group(GROUP, "apply")


func apply() -> void:
	if parchment() == _parchment:
		return
	_parchment = not _parchment
	_box()
	_ink(get_parent())


func _box() -> void:
	var panel := get_parent() as Control
	panel.add_theme_stylebox_override("panel", UiStyle.sheet() if _parchment else UiStyle.leather(_bg))
	panel.theme = UiStyle.sheet_theme() if _parchment else null


static func _card_box(paper: bool) -> StyleBox:
	if not paper:
		return UiStyle.art_box("slot_normal", Vector4(10, 8, 10, 8))
	var flat := StyleBoxFlat.new()
	flat.bg_color = Color(UiStyle.PAPER_EDGE, 0.16)
	flat.border_color = Color(UiStyle.PAPER_EDGE, 0.8)
	flat.set_border_width_all(1)
	flat.set_corner_radius_all(4)
	flat.content_margin_left = 10
	flat.content_margin_right = 10
	flat.content_margin_top = 8
	flat.content_margin_bottom = 8
	return flat


func _watch(n: Node) -> void:
	if not n.child_entered_tree.is_connected(_entered):
		n.child_entered_tree.connect(_entered)
	for c in n.get_children():
		_watch(c)


func _entered(c: Node) -> void:
	_watch(c)
	_queue()


## Ink what was added, once, after its maker has finished setting it up.
func _queue() -> void:
	if _parchment and not _queued:
		_queued = true
		_late.call_deferred()


func _late() -> void:
	_queued = false
	_ink(get_parent())


func _ink(n: Node) -> void:
	if n is Control:
		var c := n as Control
		if c.has_meta(CARD):
			c.add_theme_stylebox_override("panel", _card_box(_parchment))
		var key := "default_color" if c is RichTextLabel else "font_color"
		if _parchment:
			if not c.has_meta(OWN) and c.has_theme_color_override(key):
				var own := c.get_theme_color(key)
				c.set_meta(OWN, own)
				c.add_theme_color_override(key, ink(own))
		elif c.has_meta(OWN):
			c.add_theme_color_override(key, c.get_meta(OWN))
			c.remove_meta(OWN)
	if n is Label:
		_faint(n as Label)
	for child in n.get_children():
		_ink(child)


## A faint hint is readable over dark leather but not as ink on paper.
func _faint(l: Label) -> void:
	if _parchment:
		if not l.has_meta(FAINT) and l.modulate.a < 0.9:
			l.set_meta(FAINT, l.modulate.a)
			l.modulate.a = 0.95
	elif l.has_meta(FAINT):
		l.modulate.a = float(l.get_meta(FAINT))
		l.remove_meta(FAINT)


## The ink a leather menu's text colour is written in on parchment.
static func ink(c: Color) -> Color:
	if c.get_luminance() < 0.45:
		return c
	if c.is_equal_approx(UiStyle.TEXT_DIM):
		return UiStyle.INK_DIM
	if c.is_equal_approx(UiStyle.ACCENT):
		return UiStyle.INK_HEAD
	if c.r > 0.8 and c.g < 0.68:
		return RED_INK
	return UiStyle.INK
