class_name OneLifeHud
extends Control
## The HUD's one-life parts (Block): a small "One life" badge beside the
## clock and its day bar in a one-life world (question 1392; the ember icon
## is drawn by tools/ui/one_life_badge.py in the voxel style), and, while the
## local player is out and watching (Spectator, question 1700) or looking
## round an ended world (question 1391), a line saying what they're doing
## and which keys do what. Watching hides the meters and the hotbar: a player
## who is out has neither.
## Main feeds it (`set_state`); HUD only gives the clock's place.

const ICON := "res://assets/ui/icons/one_life.png"
const ICON_PX := 22

var hud: HUD
var _badge: PanelContainer
var _badge_label: Label
var _watch: Label
var _watching := false


func setup(h: HUD) -> void:
	hud = h
	name = "OneLifeHud"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge = PanelContainer.new()
	_badge.name = "OneLifeBadge"
	_badge.add_theme_stylebox_override("panel", UiStyle.chip())
	_badge.mouse_filter = Control.MOUSE_FILTER_PASS
	_badge.tooltip_text = "This world is one life only: a death is for good."
	_badge.visible = false
	add_child(_badge)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.add_child(row)
	if ResourceLoader.exists(ICON):
		var ic := TextureRect.new()
		ic.texture = load(ICON)
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(ICON_PX, ICON_PX)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(ic)
	_badge_label = Label.new()
	_badge_label.text = "One life"
	_badge_label.add_theme_font_size_override("font_size", 13)
	_badge_label.add_theme_color_override("font_color", UiStyle.ACCENT)
	_badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_badge_label)
	_watch = Label.new()
	_watch.name = "Watching"
	_watch.add_theme_font_size_override("font_size", 16)
	_watch.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_watch.add_theme_constant_override("outline_size", 4)
	_watch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_watch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_watch.visible = false
	add_child(_watch)


## `one_life`: the world is one life only (the badge shows); `ended` once it
## has ended; `watching`: the Spectator's line, "" when playing.
func set_state(one_life: bool, ended: bool, watching: String) -> void:
	_badge.visible = one_life
	_badge_label.text = "One life: ended" if ended else "One life"
	_watch.text = watching
	_watch.visible = watching != ""
	if (watching != "") != _watching:
		_watching = watching != ""
		hud.set_play_parts_visible(not _watching)


func badge_visible() -> bool:
	return _badge.visible


func watch_text() -> String:
	return _watch.text if _watch.visible else ""


func _process(_delta: float) -> void:
	if hud == null:
		return
	var r := hud.clock_rect()
	_badge.size = _badge.get_combined_minimum_size()
	_badge.position = Vector2(r.position.x + r.size.x + 6.0, r.position.y)
	if _watch.visible:
		var vs := get_viewport_rect().size
		_watch.size = Vector2(vs.x * 0.8, _watch.get_combined_minimum_size().y)
		_watch.position = Vector2(vs.x * 0.1, vs.y - _watch.size.y - 40.0)
