class_name HeatGauge
extends VBoxContainer
## The heat of the metal being forged, in the target box: its temperature in
## the colour it glows, and a bar from cold to burning with the stretch it can
## be hammered in marked and a pointer at its heat now (Block, 2026-12-28:
## "a temperature shown in the tip"). Filled from Smithing.gauge.

const BAR_H := 14.0
const DIM := 0.32     # how bright the heats it can't be worked at are drawn

var _what: Label
var _number: Label
var _bar: Control
var _g := {}


func _init() -> void:
	add_theme_constant_override("separation", 1)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_what = _line(12)
	_what.modulate = Color(1, 1, 1, 0.75)
	_what.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))   # the box is see-through
	_what.add_theme_constant_override("outline_size", 4)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_number = Label.new()
	_number.add_theme_font_size_override("font_size", 18)
	_number.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_number.add_theme_constant_override("outline_size", 4)
	_number.custom_minimum_size = Vector2(84, 0)
	_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_number)
	_bar = Control.new()
	_bar.custom_minimum_size = Vector2(200, BAR_H + 6.0)
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_bar)
	row.add_child(_bar)


func _line(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


## `g`: {"t", "work", "burn", "top", "what"} (Smithing.gauge); {} hides it.
func show_heat(g: Dictionary) -> void:
	visible = not g.is_empty()
	if g.is_empty() or str(g) == str(_g):
		return
	_g = g
	_what.text = str(g["what"])
	_what.visible = _what.text != ""
	_number.text = Units.temp(FireHeat.rounded(float(g["t"])), 0)
	var c := HeatLook.colour(float(g["t"]))
	_number.add_theme_color_override("font_color", c.lerp(Color.WHITE, clampf(0.75 - c.get_luminance(), 0.15, 0.6)))   # a dull red still reads on the dark box
	_bar.queue_redraw()


func text() -> String:
	return _number.text if visible else ""


func _x(t: float, w: float) -> float:
	return clampf(t / float(_g["top"]), 0.0, 1.0) * w


func _draw_bar() -> void:
	if _g.is_empty():
		return
	var w := _bar.size.x
	var y := 3.0
	var work := float(_g["work"])
	var burn := float(_g["burn"])
	var top := float(_g["top"])
	const PIECES := 50
	for i in PIECES:
		var t := (float(i) + 0.5) / PIECES * top
		var c := HeatLook.colour(t)
		if t < work or t > burn:
			c = c.darkened(1.0 - DIM)
		_bar.draw_rect(Rect2(floorf(w * i / PIECES), y, ceilf(w / PIECES) + 1.0, BAR_H), c)
	_bar.draw_rect(Rect2(0, y, w, BAR_H), Color(0, 0, 0, 0.7), false, 1.0)
	var x0 := _x(work, w)
	_bar.draw_rect(Rect2(x0, y - 1.0, _x(burn, w) - x0, BAR_H + 2.0), Color(0.93, 0.8, 0.45), false, 1.5)   # where it can be hammered
	var x := _x(float(_g["t"]), w)
	_bar.draw_rect(Rect2(x - 2.5, y - 3.0, 5.0, BAR_H + 6.0), Color(0, 0, 0, 0.85))
	_bar.draw_rect(Rect2(x - 1.0, y - 2.0, 2.0, BAR_H + 4.0), Color.WHITE)
