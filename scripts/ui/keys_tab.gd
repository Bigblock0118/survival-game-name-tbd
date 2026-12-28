class_name KeysTab
extends VBoxContainer
## Esc → Options... → Keys (asked for by Block, 2026-12-28): every action and
## the key on it. Click one, then press the new key or an extra mouse button;
## Esc or a left or right click leaves it as it was. A key another action uses
## swaps the two, and a line at the bottom says so. The keys themselves are
## KeyBinds'; this only shows and changes them.

signal changed

const WAITING := "Press a key..."
const NOTE := "Click a key, then press the new one. A key already in use swaps places."

var persist := true       # tests set false so the settings file is never touched
var waiting := ""         # the action whose new key is being waited for
var _buttons := {}        # action id -> Button
var _note: Label


func _init() -> void:
	name = "Keys"
	add_theme_constant_override("separation", 6)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	var group := ""
	for a in KeyBinds.ACTIONS:
		if a[1] != group:
			group = a[1]
			var h := Label.new()
			h.text = group
			h.add_theme_color_override("font_color", UiStyle.ACCENT)
			list.add_child(h)
		list.add_child(_row(a[0], a[2]))
	_note = Label.new()
	_note.add_theme_font_size_override("font_size", 12)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(500, 34)
	add_child(_note)
	var reset := Button.new()
	reset.text = "Reset keys"
	reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	reset.pressed.connect(reset_keys)
	add_child(reset)
	visibility_changed.connect(_on_visibility)
	refresh()


func _row(id: String, what: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var l := Label.new()
	l.text = what
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var b := Button.new()
	b.custom_minimum_size = Vector2(150, 0)
	b.pressed.connect(wait_for.bind(id))
	row.add_child(b)
	var gap := Control.new()   # keeps the buttons clear of the scroll bar
	gap.custom_minimum_size = Vector2(6, 0)
	row.add_child(gap)
	_buttons[id] = b
	return row


## Show every key as it is now.
func refresh() -> void:
	for id in _buttons:
		var b: Button = _buttons[id]
		b.text = WAITING if id == waiting else KeyBinds.shown(id)
		var moved: bool = KeyBinds.code(id) != int(KeyBinds.row(id)[3])
		b.tooltip_text = "Was %s" % KeyBinds.name_of(int(KeyBinds.row(id)[3])) if moved else ""


func button(id: String) -> Button:
	return _buttons[id]


func note() -> String:
	return _note.text


func wait_for(id: String) -> void:
	waiting = id
	_note.text = "Press the new key for \"%s\". Esc leaves it as it is." % KeyBinds.label_of(id)
	refresh()


func stop(text := NOTE) -> void:
	waiting = ""
	_note.text = text
	refresh()


## A key arrives before anything else on the screen acts on it (Esc would
## close the menu, Tab would move on to the next button).
func _input(event: InputEvent) -> void:
	if waiting != "" and is_visible_in_tree() and take(event):
		get_viewport().set_input_as_handled()


## The event while a key is waited for; true when it was meant for this.
func take(event: InputEvent) -> bool:
	if event is InputEventKey and (event as InputEventKey).keycode == KEY_ESCAPE:
		if event.is_pressed():
			stop()
		return true
	if event is InputEventMouseButton and KeyBinds.event_code(event) == KeyBinds.NONE:
		if event.is_pressed():
			stop()
		return false   # the click goes on to what it was aimed at
	if KeyBinds.event_code(event) == KeyBinds.NONE:
		return false
	if not KeyBinds.is_press(event) or PadPrompts.active():
		return true   # a key coming up, or a gamepad's button: the keyboard's keys are chosen on the keyboard
	var id := waiting
	var c := KeyBinds.event_code(event)
	var res := KeyBinds.bind(id, c, persist)
	if not bool(res["ok"]):
		_note.text = str(res["why"]) + " Press another key, or Esc."
		return true
	var other := str(res["swapped"])
	if other == "":
		stop("\"%s\" is now on %s." % [KeyBinds.label_of(id), KeyBinds.name_of(c)])
	else:
		stop("\"%s\" is now on %s, and \"%s\" on %s." % [KeyBinds.label_of(id), KeyBinds.name_of(c), KeyBinds.label_of(other), KeyBinds.shown(other)])
	changed.emit()
	return true


func reset_keys() -> void:
	KeyBinds.reset(persist)
	stop("Every key is back where it was.")
	changed.emit()


func _on_visibility() -> void:
	if waiting != "" or is_visible_in_tree():
		stop()
