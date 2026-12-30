class_name CraftKeyStrip
extends PanelContainer
## The strip of craft keys above the item boxes (Block, 2026-12-28): one home
## for every key that works a piece, on a see-through dark pill. It only draws
## the rows it is handed (CraftKeys); the hint helpers decide what they say.
## docs/design/craft-key-strip.md.

const MAX_W := 1160.0
const ALPHA := 0.55          # the pill (Block picked see-through over leather)
const GAP := 6.0             # to what is under and over it
const SIDE := 18.0           # kept clear of the date box and the tip card
const BAR_H := 6.0
const FLASH_S := 0.25
const FLASH := Color(0.91, 0.74, 0.39)   # the gold pulse round a key that just changed

var hud: HUD

var _lines: VBoxContainer
var _key := ""
var _craft := ""             # which piece the rows are about: a new one never flashes
var _max_w := MAX_W
var _rows: Array = []
var _cells: Array = []       # [{key, ok, panel, bar}]
var _flash: Array = []       # [panel, seconds left]


func setup(p_hud: HUD) -> void:
	hud = p_hud
	name = "CraftKeyStrip"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UiStyle.pill(ALPHA))
	_lines = VBoxContainer.new()
	_lines.add_theme_constant_override("separation", 6)
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_lines)
	visible = false


## Shows `rows` ([] hides the strip). `craft` names what is being worked.
func show_rows(rows: Array, craft: String) -> void:
	var pad := PadPrompts.active()
	if pad:
		rows = rows.filter(func(r: Array) -> bool: return not bool(_extra(r).get("no_pad", false)))
	var key := "%s|%s%s%s|%d" % [rows, pad, PadPrompts.style(), KeyBinds.stamp(), int(_max_w)]
	visible = not rows.is_empty()
	if rows.is_empty():
		_craft = ""
		_cells = []
		_flash = []
		_key = ""
		return
	if key == _key:
		return
	_key = key
	var lit := changed_keys(_cells, rows) if craft == _craft else []
	_craft = craft
	_rows = rows
	_build(lit)


## The keys to flash: when one leaves the strip (knapping's move and turn after
## the first strike), the first that stays; when one goes dim as another
## lights (clay laid, now smoothed), the one that lit. A key that only dims
## and lights with the aim never flashes.
static func changed_keys(old: Array, rows: Array) -> Array:
	var now := {}
	for r in rows:
		now[str(r[0])] = bool(r[2])
	var gone := false
	var dimmed := false
	var woke := []
	for c in old:
		var k := str(c["key"])
		if not now.has(k):
			gone = true
		elif bool(c["ok"]) and not bool(now[k]):
			dimmed = true
		elif not bool(c["ok"]) and bool(now[k]):
			woke.append(k)
	if dimmed and not woke.is_empty():
		return woke
	if gone and not rows.is_empty():
		return [str(rows[0][0])]
	return []


## Fills the hold bar of the first `key` row ("Hold LMB", "Hold R") and
## empties the others. False when no such row is showing.
func set_progress(value: float, key: String) -> bool:
	var found := false
	for c in _cells:
		var bar: ProgressBar = c["bar"]
		if bar == null:
			continue
		var mine := not found and str(c["key"]) == key
		found = found or mine
		bar.value = value if mine else 0.0
	return found and visible


## The widest the strip may be in a window `vs`, between the date box (its
## right edge at `date_right`) and the tip card (`card_w` wide at the right).
static func width_for(vs: Vector2, date_right: float, card_w: float) -> float:
	var half := minf(vs.x * 0.5 - date_right - SIDE, vs.x * 0.5 - card_w - SIDE)
	return clampf(half * 2.0, minf(420.0, vs.x - SIDE), MAX_W)


func set_max_width(w: float) -> void:
	w = roundf(w / 20.0) * 20.0
	if w == _max_w:
		return
	_max_w = w
	if visible:
		_key = ""
		show_rows(_rows, _craft)


## Centred, its bottom just above the item boxes and the message about what is
## held (kept above that even while it has faded, so the strip never jumps).
func place(vs: Vector2, bottom: HudBottom) -> void:
	size = get_combined_minimum_size()
	var x := roundf((vs.x - size.x) * 0.5)
	position = Vector2(x, roundf(bottom.top_at(x) - size.y - GAP))


## The rows as drawn: [key, possible] each, for tests.
func shown() -> Array:
	return _cells.map(func(c: Dictionary) -> Array: return [c["key"], c["ok"]])


func _process(delta: float) -> void:
	var i := 0
	while i < _flash.size():
		_flash[i][1] -= delta
		var panel: PanelContainer = _flash[i][0]
		if _flash[i][1] <= 0.0 or not is_instance_valid(panel):
			if is_instance_valid(panel):
				panel.add_theme_stylebox_override("panel", _cell_style(0.0))
			_flash.remove_at(i)
			continue
		panel.add_theme_stylebox_override("panel", _cell_style(float(_flash[i][1]) / FLASH_S))
		i += 1


static func _extra(r: Array) -> Dictionary:
	return r[3] if r.size() > 3 else {}


static func _cell_style(glow: float) -> StyleBox:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(FLASH.r, FLASH.g, FLASH.b, 0.18 * glow)
	sb.border_color = Color(FLASH.r, FLASH.g, FLASH.b, glow)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	return sb


func _build(lit: Array) -> void:
	for c in _lines.get_children():
		_lines.remove_child(c)
		c.queue_free()
	_cells = []
	_flash = []
	var line: HBoxContainer = null
	var used := 0.0
	for r in _rows:
		var cell := _cell(r)
		var panel: PanelContainer = cell["panel"]
		if line == null:
			line = _line()
			used = 0.0
		line.add_child(panel)
		var w := panel.get_combined_minimum_size().x
		if used > 0.0 and used + w + 17.0 > _max_w - 20.0:
			line.remove_child(panel)
			line = _line()
			line.add_child(panel)
			used = 0.0
		if used > 0.0:
			var rule := ColorRect.new()   # a brass hairline between keys
			rule.color = Color(UiStyle.LEATHER_EDGE, 0.8)
			rule.custom_minimum_size = Vector2(1, 18)
			rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.add_child(rule)
			line.move_child(rule, panel.get_index())
		used += w + (17.0 if used > 0.0 else 0.0)
		_cells.append(cell)
		if str(r[0]) in lit:
			_flash.append([panel, FLASH_S])
			panel.add_theme_stylebox_override("panel", _cell_style(1.0))


func _line() -> HBoxContainer:
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 8)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines.add_child(line)
	return line


## One key: its badge and words, and a bar under a key that is held.
func _cell(r: Array) -> Dictionary:
	var key := str(r[0])
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _cell_style(0.0))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	var row := hud._action_row(key, str(r[1]), bool(r[2]))
	box.add_child(row)
	var dot: Variant = _extra(r).get("dot")
	if dot != null:
		var d := ColorRect.new()
		d.color = dot if bool(r[2]) else Color(dot, 0.5)
		d.custom_minimum_size = Vector2(8, 8)
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(d)
		row.move_child(d, 1)
	var bar: ProgressBar = null
	if key.begins_with("Hold "):
		bar = ProgressBar.new()
		bar.custom_minimum_size = Vector2(0, BAR_H)
		bar.max_value = 1.0
		bar.show_percentage = false
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_theme_stylebox_override("fill", UiStyle.meter_fill("Food"))   # the gold fill
		bar.add_theme_stylebox_override("background", UiStyle.meter_track())
		box.add_child(bar)
	return {"key": key, "ok": bool(r[2]), "panel": panel, "bar": bar}
