class_name OptionsPanel
extends PanelContainer
## Esc → Options... (asked for by Block, playtest notes 2026-12-17; first
## draft): tabs for graphics, sound, accessibility and gameplay, built from
## GameSettings.OPTIONS, and one for the keys (KeysTab; Block, 2026-12-28). Every change is saved at once and announced with
## `changed`; main applies it. Units and HUD size (their own classes) sit
## under Accessibility, with text size (TextSize) just below HUD size, which
## this panel applies itself when the slider is let go. Centred on the screen
## whatever its size, the HUD size or the text size.
## Graphics changes wait until Apply is pressed or the menu is left (asked
## for by Kyle, 2026-12-22), so dragging a slider or stepping through a
## drop-down rebuilds the world once, not on every step; GameSettings.stage
## holds them. Sound, accessibility and gameplay still change at once, since
## they cost nothing and a volume is set by ear.

signal changed(section: String, key: String)
signal closed

const TABS := [["graphics", "Graphics"], ["sound", "Sound"], ["accessibility", "Accessibility"], ["gameplay", "Gameplay"]]
## Options shown after their tab's buttons rather than in table order.
const AFTER_BUTTONS := ["accessibility/hud_auto", "accessibility/hud_width", "accessibility/text_size", "accessibility/outline_colours", "accessibility/menu_look"]

var persist := true:      # tests set false so the settings file is never touched
	set(v):
		persist = v
		if keys != null:
			keys.persist = v
var _tabs: TabContainer
var _rows := {}           # "section/key" -> [control, value Label or null]
var _units: Button
var _hud_size: Button
var _dragging := false    # a slider is held: text size waits until it's let go
var _apply: Button        # puts staged graphics changes in effect
var keys: KeysTab         # the Keys tab (KeyBinds)
var _note: Label          # "Graphics changes wait for Apply" while some do


func _init() -> void:
	name = "OptionsPanel"
	process_mode = Node.PROCESS_MODE_ALWAYS
	MenuSkin.dress(self, Color(0.07, 0.07, 0.06, 0.95))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.custom_minimum_size = Vector2(520, 0)
	add_child(box)
	box.add_child(UiStyle.title("Options", "options"))
	_tabs = TabContainer.new()
	_tabs.custom_minimum_size = Vector2(520, 360)
	box.add_child(_tabs)
	for t in TABS:
		var grid := GridContainer.new()
		grid.name = t[1]
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 5)
		_tabs.add_child(grid)
		for o in GameSettings.OPTIONS:
			if o[0] == t[0] and not AFTER_BUTTONS.has("%s/%s" % [o[0], o[1]]):
				_add_row(grid, o)
		if t[0] == "accessibility":
			_units = _button_row(grid, "Units", func():
				Units.set_imperial(not Units.imperial(), persist)
				refresh()
				changed.emit("accessibility", "units"))
			_hud_size = _button_row(grid, "HUD size", func():
				UiScale.set_value(UiScale.next_step(), persist)
				UiScale.apply(get_tree().root if is_inside_tree() else null)
				refresh()
				changed.emit("accessibility", "hud_size"))
		for o in GameSettings.OPTIONS:
			if o[0] == t[0] and AFTER_BUTTONS.has("%s/%s" % [o[0], o[1]]):
				_add_row(grid, o)
	keys = KeysTab.new()
	keys.changed.connect(_keys_changed)
	_tabs.add_child(keys)
	_note = Label.new()
	_note.text = "Graphics changes take effect when you press Apply or leave Options."
	_note.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	_note.visible = false
	box.add_child(_note)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 8)
	box.add_child(brow)
	var reset := Button.new()
	reset.text = "Reset to defaults"
	reset.pressed.connect(reset_all)
	brow.add_child(reset)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brow.add_child(spacer)
	_apply = Button.new()
	_apply.text = "Apply"
	_apply.disabled = true
	_apply.pressed.connect(apply_pending)
	brow.add_child(_apply)
	var back := Button.new()
	back.text = "Back"
	back.pressed.connect(close)
	brow.add_child(back)
	visible = false


func _add_row(grid: GridContainer, o: Array) -> void:
	var k := "%s/%s" % [o[0], o[1]]
	var l := Label.new()
	l.text = o[5]
	l.custom_minimum_size = Vector2(190, 0)
	l.tooltip_text = str(GameSettings.TIPS.get(k, ""))
	l.mouse_filter = Control.MOUSE_FILTER_STOP if l.tooltip_text != "" else l.mouse_filter
	grid.add_child(l)
	var ctl: Control
	var val: Label = null
	match String(o[3]):
		"bool":
			var cb := CheckButton.new()
			cb.toggled.connect(func(on): _apply_option(o, on))
			ctl = cb
		"choice":
			var ob := OptionButton.new()
			ob.item_selected.connect(func(i): _apply_option(o, o[4][i]))
			ctl = ob
		"range":
			var s := HSlider.new()
			var r: Array = o[4]
			s.min_value = float(r[0])
			s.max_value = float(r[1])
			s.step = float(r[2])
			s.custom_minimum_size = Vector2(200, 0)
			s.value_changed.connect(func(v): _apply_option(o, v))
			s.drag_started.connect(func(): _dragging = true)
			s.drag_ended.connect(func(_moved): _drag_ended(o))
			ctl = s
	ctl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctl.tooltip_text = str(GameSettings.TIPS.get(k, ""))
	grid.add_child(ctl)
	val = Label.new()
	val.custom_minimum_size = Vector2(90, 0)
	grid.add_child(val)
	_rows[k] = [ctl, val]


func _button_row(grid: GridContainer, text: String, on_press: Callable) -> Button:
	var l := Label.new()
	l.text = text
	grid.add_child(l)
	var b := Button.new()
	b.pressed.connect(on_press)
	grid.add_child(b)
	grid.add_child(Control.new())
	return b


var _refreshing := false


func _apply_option(o: Array, v: Variant) -> void:
	if _refreshing:
		return
	if o[0] == "graphics":
		if o[1] != "preset" or int(v) >= 0:
			GameSettings.stage(o[0], o[1], v)
		refresh()
		return
	GameSettings.set_value(o[0], o[1], v, persist)
	if o[0] == "accessibility" and o[1] == "text_size" and not _dragging:
		_apply_text_size()
	if o[0] == "accessibility" and o[1] == "hud_auto":
		UiScale.apply(get_tree().root if is_inside_tree() else null)
	refresh()
	changed.emit(o[0], o[1])


## A key was changed (KeysTab): every label that names keys follows.
func _keys_changed() -> void:
	if is_inside_tree():
		KeyBinds.refresh(get_tree())
	changed.emit("keys", "")


## Text size resizes this panel too, so while its slider is dragged only the
## value shows; the text changes when the slider is let go.
func _drag_ended(o: Array) -> void:
	_dragging = false
	if o[0] == "accessibility" and o[1] == "text_size":
		_apply_text_size()


func _apply_text_size() -> void:
	TextSize.apply(get_tree().root if is_inside_tree() else self)


## Show every control at its stored value.
func refresh() -> void:
	_refreshing = true
	for o in GameSettings.OPTIONS:
		var row: Array = _rows["%s/%s" % [o[0], o[1]]]
		var v: Variant = GameSettings.shown_value(o[0], o[1])
		var ctl: Control = row[0]
		if ctl is CheckButton:
			(ctl as CheckButton).set_pressed_no_signal(bool(v))
		elif ctl is OptionButton:
			var ob := ctl as OptionButton
			if ob.item_count == 0:
				for c in o[4]:
					ob.add_item(_choice_text(o, c))
			var idx: int = (o[4] as Array).find(v)
			ob.select(idx)
		elif ctl is HSlider:
			(ctl as HSlider).set_value_no_signal(float(v))
		(row[1] as Label).text = "" if ctl is OptionButton else GameSettings.value_text(o[0], o[1], true)
	var waiting := GameSettings.has_staged()
	_apply.disabled = not waiting
	_note.visible = waiting
	_units.text = Units.setting_name()
	_hud_size.text = UiScale.setting_name()
	if is_inside_tree():
		MenuSkin.apply_all(get_tree())   # a no-op unless the menu look changed
	_refreshing = false


## How one choice reads in its drop-down.
static func _choice_text(o: Array, c: Variant) -> String:
	match "%s/%s" % [o[0], o[1]]:
		"graphics/preset":
			return GameSettings.PRESET_NAMES[int(c)] if int(c) >= 0 else "Custom"
		"graphics/tree_m", "graphics/animal_m", "graphics/grass_detail_m":
			return Units.length(float(c), 0)
		"graphics/grass_m":
			return "Off" if float(c) <= 0.0 else Units.length(float(c), 0)
		"graphics/msaa":
			return "Off" if int(c) == 0 else "%dx" % int(c)
		"graphics/scaling_mode":
			return {"bilinear": "Bilinear", "fsr": "FSR 1.0 (AMD)"}[c]
		"accessibility/outline_colours":
			return str(OutlineColours.named(str(c))["label"])
		"graphics/window":
			return {"windowed": "Windowed", "fullscreen": "Fullscreen", "borderless": "Borderless fullscreen"}[c]
		"graphics/max_fps":
			return "No limit" if int(c) == 0 else "%d fps" % int(c)
		"graphics/frame_target":
			return "%d fps" % int(c)
		"gameplay/autosave_min":
			return "Off" if int(c) == 0 else "Every %d min" % int(c)
		"accessibility/menu_look":
			return {"leather": "Dark leather", "parchment": "Parchment"}[c]
		"accessibility/hud_width":
			return {"full": "Full screen", "21:9": "21:9 (ultrawide)", "16:9": "16:9"}[c]
	return str(c)


## Put the staged graphics changes in effect: main applies them once.
func apply_pending() -> void:
	var keys := GameSettings.apply_staged(persist)
	refresh()
	if not keys.is_empty():
		# One signal: main puts every graphics value in effect at once.
		changed.emit("graphics", String(keys[0]).get_slice("/", 1))


## Whether graphics changes wait for Apply.
func has_pending() -> bool:
	return GameSettings.has_staged()


func reset_all() -> void:
	GameSettings.reset(persist)
	keys.reset_keys()
	_apply_text_size()
	UiScale.apply(get_tree().root if is_inside_tree() else null)
	refresh()
	for o in GameSettings.OPTIONS:
		changed.emit(o[0], o[1])


func open() -> void:
	GameSettings.discard_staged()
	refresh()
	visible = true
	_center()


## Leaving Options is being done with it: waiting graphics changes apply.
func close() -> void:
	apply_pending()
	visible = false
	closed.emit()


## The control for an option (tests drive the menu through it).
func control(section: String, key: String) -> Control:
	return _rows["%s/%s" % [section, key]][0]


func _process(_delta: float) -> void:
	if visible:
		_center()


func _center() -> void:
	size = get_combined_minimum_size()
	var vs := get_viewport_rect().size if is_inside_tree() else Vector2(1280, 720)
	var k := PanelFit.factor(size, vs - Vector2(8, 8))   # smaller, never off the screen
	scale = Vector2(k, k)
	position = ((vs - size * k) * 0.5).round()
