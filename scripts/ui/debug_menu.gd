class_name DebugMenu
extends PanelContainer
## Debug menu (F6): the playtest tools in one place. Items (spawn anything,
## the test kit), time skips, player helpers, and saves, graphics and the
## benchmark. Every debug hotkey still works without opening it.
## Changes go through GameAuthority. Actions that need the scene (saves,
## graphics, benchmark, teleport) go to main through the `action` signal.

signal action(what: String)

const SKIPS := [["+1 hour", 1.0], ["+6 hours", 6.0], ["+1 day", 24.0], ["+2 days", 48.0]]
const SKIP_TO := [["Next dawn (06:00)", 6.0], ["Next noon (12:00)", 12.0],
	["Next dusk (18:00)", 18.0], ["Next midnight (00:00)", 0.0]]

var authority: GameAuthority
var clock: GameClock
var pid := 1
var spawn: SpawnPanel
var _tabs: TabContainer
var _status: Label
var _clock_stop: CheckButton


func setup(a: GameAuthority, c: GameClock) -> void:
	authority = a
	clock = c
	add_theme_stylebox_override("panel", HUD.panel_style(Color(0.07, 0.07, 0.06, 0.94)))
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	add_child(outer)
	var title := Label.new()
	title.text = "DEBUG MENU   (F6 or Esc closes)"
	outer.add_child(title)
	_status = Label.new()
	_status.modulate = Color(1, 1, 1, 0.7)
	outer.add_child(_status)
	_tabs = TabContainer.new()
	outer.add_child(_tabs)
	spawn = SpawnPanel.new()
	spawn.name = "Items"
	spawn.setup(a)
	_tabs.add_child(spawn)
	_tabs.add_child(_time_page())
	_tabs.add_child(_player_page())
	_tabs.add_child(_game_page())
	visible = false


func _page(title: String, note: String) -> VBoxContainer:
	var p := VBoxContainer.new()
	p.name = title
	p.add_theme_constant_override("separation", 8)
	var l := Label.new()
	l.text = note
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(860, 0)
	l.modulate = Color(1, 1, 1, 0.75)
	p.add_child(l)
	return p


func _row(parent: Control, caption: String) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	var l := Label.new()
	l.text = caption
	l.custom_minimum_size = Vector2(120, 0)
	r.add_child(l)
	parent.add_child(r)
	return r


func _button(parent: Control, text: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(f)
	parent.add_child(b)
	return b


func _time_page() -> VBoxContainer:
	var p := _page("Time", "Time only moves forward, so drying and retting stay correct. "
		+ "Everything cures for the skipped hours at once. T on its own skips 1 hour.\n"
		+ "Your survival meters also run through the skipped time (up to 48 hours), so a long skip "
		+ "can leave you cold, thirsty or hungry. To skip without that, tick Freeze meters on the Items page first.")
	var r1 := _row(p, "Skip")
	for s in SKIPS:
		_button(r1, s[0], skip_hours.bind(float(s[1])))
	var r2 := _row(p, "Skip to")
	for s in SKIP_TO:
		_button(r2, s[0], _skip_to.bind(float(s[1])))
	var r3 := _row(p, "Clock")
	_clock_stop = CheckButton.new()
	_clock_stop.text = "Stop the clock (nothing dries, no day and night)"
	_clock_stop.focus_mode = Control.FOCUS_NONE
	_clock_stop.toggled.connect(func(on: bool): clock.paused = on)
	r3.add_child(_clock_stop)
	return p


func _player_page() -> VBoxContainer:
	var p := _page("Player", "Fly with V too: Space up, Ctrl down, Shift faster. The test kit is on the Items page.")
	var r1 := _row(p, "Move")
	_button(r1, "Fly on / off (V)", func(): action.emit("fly"))
	_button(r1, "Back to the spawn point", func(): action.emit("to_spawn"))
	return p


func _game_page() -> VBoxContainer:
	var p := _page("Game", "Hotkeys: F1 controls · F2 graphics · F3 performance · F5 quicksave · "
		+ "F9 quickload · F10 benchmark · T +1 hour · V fly")
	var r1 := _row(p, "Save")
	_button(r1, "Quicksave (F5)", func(): action.emit("save"))
	_button(r1, "Quickload (F9)", func(): action.emit("load"))
	var r2 := _row(p, "Display")
	_button(r2, "Next graphics preset (F2)", func(): action.emit("quality"))
	_button(r2, "Performance overlay (F3)", func(): action.emit("perf"))
	_button(r2, "Controls (F1)", func(): action.emit("help"))
	var r3 := _row(p, "Benchmark")
	_button(r3, "Run benchmark (F10, about 25 s)", func(): action.emit("benchmark"))
	return p


## Move the clock forward through the authority and say where it landed.
func skip_hours(h: float) -> void:
	authority.debug_skip_hours(pid, h)
	authority.feedback.emit(pid, "Time skipped to %s." % clock.label())
	_update_status()


func _skip_to(hour: float) -> void:
	skip_hours(clock.hours_until(hour))


func _update_status() -> void:
	var p: Vector3 = authority.players[pid]["pos"]
	_status.text = "%s%s   ·   position %d, %d, %d   ·   %d FPS" % [clock.label(),
		" (clock stopped)" if clock.paused else "", roundi(p.x), roundi(p.y), roundi(p.z),
		roundi(Engine.get_frames_per_second())]


func _process(_delta: float) -> void:
	if visible:
		_update_status()


func open() -> void:
	spawn.refresh()
	_clock_stop.set_pressed_no_signal(clock.paused)
	_update_status()
	visible = true
	size = get_combined_minimum_size()
	position = ((get_viewport_rect().size - size) * 0.5).round()


func close() -> void:
	visible = false
