class_name WoodpilePanel
extends PanelContainer
## The woodpile list (E on a woodpile holding more than one kind of wood;
## asked for by Block after the 2026-12-19 playtest, "a way to choose what
## to pull from a woodpile"). One row per kind, driest first, with how dry
## it is: "Take 1" or "Take all" (as many as fit). The world keeps running;
## E or Esc closes. Every take goes through GameAuthority.

signal finished

var authority: GameAuthority
var pid: int:
	get:
		return authority.ui_pid if authority != null else 0
var pile_id := -1
var _title: Label
var _rows: VBoxContainer
var _shown := ""          # what the rows were built for (rebuilt on change)
var _accum := 0.0


func setup(a: GameAuthority) -> void:
	authority = a
	authority.inventory_changed.connect(func(_p: int) -> void:
		if visible:
			refresh())
	add_theme_stylebox_override("panel", HUD.panel_style(Color(0.07, 0.07, 0.06, 0.92)))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.custom_minimum_size = Vector2(460, 0)
	add_child(box)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 20)
	_title.add_theme_font_override("font", UiStyle.heading_font())
	box.add_child(_title)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	box.add_child(_rows)
	var all := Button.new()
	all.text = "Take the whole pile"
	all.tooltip_text = "As much as you can carry, driest first (or hold E on the pile)."
	all.focus_mode = Control.FOCUS_NONE
	all.pressed.connect(func() -> void:
		authority.request_take_up(pid, {"kind": "entity", "id": pile_id})
		refresh())
	box.add_child(all)
	var hint := Label.new()
	hint.text = "Driest first  ·  Hold E on a woodpile takes the whole pile  ·  E / Esc closes"
	hint.add_theme_font_size_override("font_size", 12)
	hint.modulate = Color(1, 1, 1, 0.65)
	box.add_child(hint)
	visible = false


func open_on(id: int) -> void:
	pile_id = id
	_shown = "?"
	visible = true
	refresh()
	if not visible:
		return
	size = get_combined_minimum_size()
	position = ((get_viewport_rect().size - size) * 0.5).round()


func close() -> void:
	visible = false
	pile_id = -1


## The pile's rows, rebuilt when what is on it changes. Closes when the pile
## is gone or out of reach.
func refresh() -> void:
	var e := authority.entities.get_entity(pile_id)
	if e.get("type", "") != "woodpile" or Charcoal.is_clamp(e) or (e["stacks"] as Array).is_empty() \
			or (authority.players[pid]["pos"] as Vector3).distance_to(e["pos"]) > ToolDefs.reach_m():
		finished.emit()
		return
	var lines := Woodpiles.describe(e)
	_title.text = lines[0].trim_suffix(".")
	var stacks: Array = e["stacks"]
	var order := Woodpiles.by_dryness(e)
	# Rows store indices into the actual pile, not the sorted display.
	var key := JSON.stringify(stacks, "", true, true)
	if key == _shown:
		return
	_shown = key
	for c in _rows.get_children():
		c.free()
	for st in order:
		var i := stacks.find(st)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_rows.add_child(row)
		var icon := ItemSlot.new().setup("pile:%d" % i, false)
		icon.show_stack(st)
		row.add_child(icon)
		var l := Label.new()
		l.text = row_text(st)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 14)
		row.add_child(l)
		var selection := Woodpiles.selection_key(st)
		for n in [1, -1]:
			var b := Button.new()
			b.text = "Take 1" if n == 1 else "Take all"
			b.focus_mode = Control.FOCUS_NONE
			b.pressed.connect(func() -> void:
				authority.request_woodpile_take(pid, pile_id, i, selection, n)
				refresh())
			row.add_child(b)
	size = get_combined_minimum_size()


## "4 seasoned birch firewood: dry" style line for one stack.
static func row_text(st: Dictionary) -> String:
	var parts: Array = st.get("state", {}).get("parts", [])
	var cond := str(parts[0]["condition"]) if not parts.is_empty() else ""
	var wood := str(parts[0]["material"]) if not parts.is_empty() else ""
	var line := Curing.describe_line(st)
	return "%d %s %s %s\n%s" % [int(st["count"]), GameData.condition("wood", cond).get("name", cond).to_lower(),
		GameData.material(wood).get("name", wood).to_lower() if wood != "" else "", ItemDefs.item_name(st["item"]).to_lower(),
		line if line != "" else "dry"]


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		finished.emit()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return
	_accum += delta
	if _accum >= 0.5:   # seasoning and other players change the pile
		_accum = 0.0
		refresh()
