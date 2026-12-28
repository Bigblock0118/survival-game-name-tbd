class_name HudPin
extends PanelContainer
## The pinned project in the bottom right corner (Block, 2026-12-28): its
## picture and name and the next one or two steps (`TechPin`). Hidden while
## nothing is pinned. `HUD` places it.

const WIDTH := 250.0
const LOOK_EVERY := 1.0   # seconds between looks at what the player has

## Gives what to show: `TechPin.view` for the local player ({} for no pin).
var source := Callable()

var _icon: TextureRect
var _title: Label
var _lines: Label
var _wait := 0.0


func _init() -> void:
	name = "HudPin"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDTH, 0)
	add_theme_stylebox_override("panel", UiStyle.leather(HUD.PANEL_BG))
	visible = false
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top)
	_icon = TextureRect.new()
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_icon.custom_minimum_size = Vector2(22, 22)
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_icon)
	_title = _label(14, Color(0.95, 0.88, 0.68))
	_title.add_theme_font_override("font", UiStyle.font(true))
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	_lines = _label(13, Color(0.86, 0.8, 0.62))
	col.add_child(_lines)


func _label(px: int, ink: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", ink)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(WIDTH - 60.0, 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or not source.is_valid():
		return
	_wait = LOOK_EVERY
	show_view(source.call())


## Show a pin ({"title", "lines", "icon"}), or nothing for {}.
func show_view(v: Dictionary) -> void:
	visible = not v.is_empty()
	if v.is_empty():
		return
	_title.text = str(v["title"])
	_lines.text = "\n".join(v["lines"])
	_icon.texture = BlockTextures.icon(str(v["icon"]))
