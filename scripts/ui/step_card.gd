class_name StepCard
extends VBoxContainer
## The start step in the card: its number and name, pictures of what it takes
## and makes, and the keys to press (Block, 2026-12-28: "each step shows the
## item's picture and the key to press, so there's less to read"; what is on it
## is StepNeeds.card's and StartTips'). The sentence shows only when the card
## has no pictures and keys to say it, or once the player is stuck, with the
## exact line or where to switch that help on (Block, 2026-12-28). With a gamepad in use the keys are drawn
## as its buttons (PadPrompts), otherwise as the keys the player chose (KeyBinds).

const PIC := 40.0
const TITLE := Color(0.98, 0.91, 0.7)
const BODY := Color(0.86, 0.8, 0.62)
const MORE := Color(0.75, 0.9, 1.0)
const NOTE := Color(1, 1, 1, 0.55)
const DONE := Color(0.62, 0.85, 0.5)
## How keys read on the card with keyboard and mouse.
const KEY_NAMES := {"RMB": "Right-click", "LMB": "Left-click", "Hold LMB": "Hold left click"}

var text := ""        # the step's short line as set ("" hides the card)
var _width := 320.0
var _sig := ""


func _init(width := 320.0) -> void:
	_width = width
	add_theme_constant_override("separation", 5)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## `line`: the step's text, "N. " first ("" hides the card). `card`:
## StepNeeds.card. `number`/`total`: which step. `more`: the stuck line.
func show_step(line: String, card: Dictionary, number: int, total: int, more: String) -> void:
	text = line
	visible = line != ""
	if line == "":
		_sig = ""
		return
	var pad := PadPrompts.active()
	var sig := str([line, card, number, total, more, pad, PadPrompts.style() if pad else "", KeyBinds.stamp()])
	if sig == _sig:
		return
	_sig = sig
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var head := _row(8)
	var title := _words(head, 14, TITLE, str(card.get("title", "")))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.custom_minimum_size.x = _width - 90.0
	var skip := _words(head, 11, Color(1, 1, 1, 0.45), PadPrompts.words(("%d/%d  H skips" % [number, total]) if total > 0 else "H skips"))
	skip.autowrap_mode = TextServer.AUTOWRAP_OFF
	_pictures(card.get("pics", []))
	for k: Array in card.get("keys", []):
		_key_row(str(k[0]), str(k[1]))
	if more != "" or (card.get("pics", []) as Array).is_empty() or (card.get("keys", []) as Array).is_empty():
		_words(self, 13, BODY, PadPrompts.words(body(line)))
	if more != "":
		_words(self, 13, MORE, PadPrompts.words(more))
	var note := str(card.get("note", ""))
	if note != "":
		_words(self, 11, NOTE, PadPrompts.words(note))


## The step's text without its number.
static func body(line: String) -> String:
	var at := line.find(". ")
	return line.substr(at + 2) if at > 0 and line.substr(0, at).is_valid_int() else line


func _row(gap: int) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(h)
	return h


func _words(parent: Control, size: int, color: Color, s: String) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)   # TextSize scales it
	l.add_theme_color_override("font_color", color)
	l.text = s
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if parent == self:
		l.custom_minimum_size.x = _width - 20.0
	parent.add_child(l)
	return l


func _pictures(pics: Array) -> void:
	if pics.is_empty():
		return
	var row := _row(6)
	for p: Dictionary in pics:
		if p.has("then") or p.has("or"):
			var arrow := _words(row, 18 if p.has("then") else 13, Color(1, 1, 1, 0.5), "→" if p.has("then") else "or")
			arrow.autowrap_mode = TextServer.AUTOWRAP_OFF
			arrow.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			arrow.custom_minimum_size.y = PIC
			arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			continue
		var tile := VBoxContainer.new()
		tile.add_theme_constant_override("separation", 1)
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(tile)
		var pic := TextureRect.new()
		pic.texture = picture(str(p["item"]), str(p.get("stone", "")))
		pic.custom_minimum_size = Vector2(PIC, PIC)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(pic)
		var need := int(p.get("need", 0))
		var label := str(p.get("label", ""))
		var color := BODY
		if need > 0:
			var have := mini(int(p.get("have", 0)), need)
			label += "\n%d / %d" % [have, need]
			if have >= need:
				color = DONE
		var l := _words(tile, 11, color, label)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF   # a long name widens its tile
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size.x = 56.0


static func picture(item: String, stone: String) -> Texture2D:
	var tex: Texture2D = null
	if stone != "":   # as the inventory draws that stone's piece (a granite cobble, not a chert stone)
		tex = BlockTextures.icon(ItemDefs.look_id({"item": item, "state": {"parts": [{"material": stone}]}}))
	return tex if tex != null else BlockTextures.icon(item)


func _key_row(key: String, what: String) -> void:
	var row := _row(8)
	var chip: Control = PadPrompts.badge(key, TextSize.px(11), true) if PadPrompts.active() else null
	if chip == null:
		var cap := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.95, 0.9, 0.75, 0.92)
		sb.set_corner_radius_all(4)
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		sb.content_margin_top = 1
		sb.content_margin_bottom = 1
		cap.add_theme_stylebox_override("panel", sb)
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := _words(cap, 11, Color(0.16, 0.12, 0.07), str(KEY_NAMES.get(key, KeyBinds.badge(key))))
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.custom_minimum_size.x = 24
		chip = cap
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(chip)
	var w := _words(row, 12, BODY, what)
	w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w.custom_minimum_size.x = 120.0


## Every word on the card, for tests.
func all_text() -> String:
	var out := []
	for l in find_children("*", "Label", true, false):
		out.append((l as Label).text)
	return "\n".join(out)
