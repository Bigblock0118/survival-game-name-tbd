class_name HudBottom
extends RefCounted
## Places the bottom of the HUD: the item boxes on their own leather plate, the
## message about what you hold in a box of its own above them (Block,
## 2026-12-29: "all item boxes of the hotbar be seperate part then the tooltip
## whats in your hand messssage"), and the date box beside the plate ("the box
## on the bottom left should land next to the hotbar not above it").
## A wide window centres the row of boxes, with the date box in the corner. A
## narrower one slides the row right past the date box and, if it would still
## run off the screen (a belt's slots), shrinks it a little. Only a window too
## narrow for even that puts the date box above.

const PLATE := Vector2(14, 8)   # how far the leather plate reaches past the row
const GAP := 6.0                # between the parts
const EDGE := 4.0               # between a part and the side of the screen
const MIN_SCALE := 0.85
const STEP := 20.0              # the date box's room is kept in steps, so a new minute never nudges the hotbar
const TEXT_MAX := 640.0         # a longer line about the held item wraps

var _reserved := 0.0
var _seen := Vector2.ZERO
var _plate_top := 0.0
var _message := Rect2()


## Places `row`, `message` and `date`; returns where the row is drawn. The
## message is centred over `slots`, the row's numbered slots.
func place(vs: Vector2, left: float, row: Control, slots: Control, message: Control, date: Control) -> Rect2:
	if vs != _seen:
		_seen = vs
		_reserved = 0.0
	date.size = date.get_combined_minimum_size()
	_reserved = maxf(_reserved, ceilf(date.size.x / STEP) * STEP)
	var min_x := left + _reserved + GAP + PLATE.x
	row.size = row.get_combined_minimum_size()
	var narrow := (vs.x - row.size.x) * 0.5 < min_x
	var s := 1.0
	var beside := true
	if narrow:
		s = minf(1.0, (vs.x - EDGE - PLATE.x - min_x) / row.size.x)
		beside = s >= MIN_SCALE
		if not beside:
			s = 1.0
	row.scale = Vector2(s, s)
	var shown := row.size * s
	var x := roundf((vs.x - shown.x) * 0.5)
	if narrow and beside:
		x = maxf(x, min_x)
	row.position = Vector2(x, roundf(vs.y - shown.y - 12.0))
	_plate_top = row.position.y - PLATE.y
	# Over the numbered slots, whatever stands before them in the row.
	var before := 0.0
	for c in row.get_children():
		if c == slots:
			break
		if (c as Control).visible:
			before += (c as Control).get_combined_minimum_size().x + row.get_theme_constant("separation")
	var middle := x + (before + slots.get_combined_minimum_size().x * 0.5) * s
	message.size = message.get_combined_minimum_size()
	message.position = Vector2(roundf(clampf(middle - message.size.x * 0.5, EDGE, maxf(EDGE, vs.x - message.size.x - EDGE))),
		roundf(_plate_top - GAP - message.size.y))
	_message = message.get_rect() if message.visible else Rect2()
	var floor_y := vs.y - 12.0
	if not beside:
		floor_y = message.position.y - GAP
	date.position = Vector2(left, floor_y - date.size.y)
	return Rect2(row.position, shown)


## The lowest something whose left side is at `x` may reach without covering
## the item boxes or the message above them.
func top_at(x: float) -> float:
	if _message.size.x > 0.0 and x < _message.end.x + GAP:
		return _message.position.y - GAP
	return _plate_top - 8.0


## Writes the line about the held item, wrapping a very long one.
static func write(l: Label, text: String) -> void:
	if l.text == text:
		return
	l.text = text
	var long := l.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		l.get_theme_font_size("font_size")).x > TEXT_MAX
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if long else TextServer.AUTOWRAP_OFF
	l.custom_minimum_size.x = TEXT_MAX if long else 0.0
