class_name HudBottom
extends RefCounted
## Places the hotbar row and the date box (Block, 2026-12-29: "the box on the
## bottom left should land next to the hotbar not above it"). A wide window
## centres the row, with the box in the corner. A narrower one wraps the line
## about the held item, slides the row right past the box and, if it would
## still run off the screen (a belt's slots), shrinks it a little. Only a
## window too narrow for even that puts the box above the row.

const PLATE := Vector2(14, 8)   # how far the leather plate reaches past the row
const GAP := 6.0                # between the date box and the plate
const EDGE := 4.0               # between the plate and the right of the screen
const MIN_SCALE := 0.85
const USE_SPILL := 100.0        # how much wider the unwrapped line can make the row
const STEP := 20.0              # the box's room is kept in steps, so a new minute never nudges the hotbar

var _reserved := 0.0
var _seen := Vector2.ZERO


## Places `row` and `date`; returns where the row is drawn.
func place(vs: Vector2, left: float, row: Control, use_line: Label, slots: Control, date: Control) -> Rect2:
	if vs != _seen:
		_seen = vs
		_reserved = 0.0
	date.size = date.get_combined_minimum_size()
	_reserved = maxf(_reserved, ceilf(date.size.x / STEP) * STEP)
	var min_x := left + _reserved + GAP + PLATE.x
	var mid := use_line.get_parent() as Control
	var slots_w := slots.get_combined_minimum_size().x
	var compact := row.get_combined_minimum_size().x - mid.get_combined_minimum_size().x + slots_w
	var narrow := (vs.x - compact - USE_SPILL) * 0.5 < min_x
	_wrap(use_line, slots_w if narrow else 0.0)
	row.size = row.get_combined_minimum_size()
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
	var floor_y := vs.y - 12.0
	if not beside:
		floor_y = row.position.y - PLATE.y - GAP
	date.position = Vector2(left, floor_y - date.size.y)
	return Rect2(row.position, shown)


## Wrap the held item's line to `width`, or not at all for 0.
static func _wrap(l: Label, width: float) -> void:
	var mode := TextServer.AUTOWRAP_WORD_SMART if width > 0.0 else TextServer.AUTOWRAP_OFF
	if l.autowrap_mode != mode:
		l.autowrap_mode = mode
	l.custom_minimum_size.x = width
