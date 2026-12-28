class_name DebugMenu
extends PanelContainer
## Debug menu (F6): the playtest tools in one place. Items (spawn anything,
## the test kit), time skips, weather and seasons, player helpers, and saves,
## graphics and the benchmark. Every debug hotkey still works without opening it.
## Changes go through GameAuthority. Actions that need the scene (saves,
## graphics, benchmark, teleport) go to main through the `action` signal.

signal action(what: String)

## The F6 jumps into the climate bands (the far world, Block, 2026-12-26):
## action -> [degrees of latitude there, what the button and message call it].
const BAND_JUMPS := {
	"to_north_mid": [10.0, "the middle band north"],
	"to_north_far": [25.0, "the far north"],
	"to_south_mid": [-10.0, "the middle band south"],
	"to_south_far": [-25.0, "the far south"],
}
const SKIPS := [["+1 hour", 1.0], ["+6 hours", 6.0], ["+1 day", 24.0], ["+2 days", 48.0]]
const SKIP_TO := [["Next dawn (06:00)", 6.0], ["Next noon (12:00)", 12.0],
	["Next dusk (18:00)", 18.0], ["Next midnight (00:00)", 0.0]]

var authority: GameAuthority
var clock: GameClock
var pid: int:
	get:
		return authority.ui_pid if authority != null else 0
var spawn: SpawnPanel
var _tabs: TabContainer
var _status: Label
var _clock_stop: CheckButton
var _weather_now: Label
var _weather_buttons := {}
var _god: CheckButton
var _fog: CheckButton
var _jimbo: CheckButton
var _jimbo_who: Label
var _block: CheckButton
var _block_who: Label
var _client_debug: CheckButton
var _open_size := Vector2.ZERO
var _settle := 0   # frames left to re-fit after opening, while wrapped rows find their height
var _cycled := false
var _cycle_from := -1   # the tab to go back to after the first open has shown every page once
var _title: Label
var _scroll: ScrollContainer
var _wide: Array[Label] = []   # the long wrapped notes; their width follows the screen

## Widest a wrapped note gets, and the share of the screen the menu may fill
## (Block's screenshot, 2026-12-28: the Player page ran off both sides of a
## 2576 x 1080 screen, since its rows of buttons never wrapped).
const TEXT_W := 900.0
const SCREEN_FILL := 0.94
const SETTLE_FRAMES := 6


func setup(a: GameAuthority, c: GameClock) -> void:
	authority = a
	clock = c
	add_theme_stylebox_override("panel", HUD.panel_style(Color(0.07, 0.07, 0.06, 0.94)))
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	add_child(outer)
	_title = Label.new()
	_title.text = "DEBUG MENU   (F6 or Esc closes)"
	outer.add_child(_title)
	_status = Label.new()
	_status.modulate = Color(1, 1, 1, 0.7)
	outer.add_child(_status)
	_tabs = TabContainer.new()
	# Every page counts toward the size, so the panel keeps one size and place
	# from tab to tab (the second Stone Age playtest, 2026-12-24: its buttons moved).
	_tabs.use_hidden_tabs_for_min_size = true
	_tabs.tab_changed.connect(func(_i: int): _settle = maxi(_settle, 2))
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# The pages sit in a scroll box, so a screen smaller than a page scrolls it
	# instead of letting the menu run off the edge.
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	outer.add_child(_scroll)
	_scroll.add_child(_tabs)
	spawn = SpawnPanel.new()
	spawn.name = "Items"
	spawn.setup(a)
	_tabs.add_child(spawn)
	_tabs.add_child(_time_page())
	_tabs.add_child(_weather_page())
	_tabs.add_child(_player_page())
	_tabs.add_child(_game_page())
	visible = false


## A wrapped note whose width follows the screen (`_fit`).
func _wide_label(text: String = "") -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(TEXT_W, 0)
	_wide.append(l)
	return l


func _page(title: String, note: String) -> VBoxContainer:
	var p := VBoxContainer.new()
	p.name = title
	p.add_theme_constant_override("separation", 8)
	var l := _wide_label(note)
	l.modulate = Color(1, 1, 1, 0.75)
	p.add_child(l)
	return p


## A caption and its buttons; the buttons wrap onto the next line when the
## screen is narrower than the row.
func _row(parent: Control, caption: String) -> HFlowContainer:
	var r := HFlowContainer.new()
	r.add_theme_constant_override("h_separation", 8)
	r.add_theme_constant_override("v_separation", 6)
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


## Weather and seasons (asked for by Block, 2026-12-18): hold the weather at
## a preset (data/climate.json "debug_weather") or jump ahead to a season.
func _weather_page() -> VBoxContainer:
	var p := _page("Weather", "Hold the weather at a preset until you pick Natural again (everyone in "
		+ "co-op gets it; it isn't saved). Snow and Thunderstorm also set the air temperature they need. "
		+ "Season jumps move the clock forward to the first day of that season at the same time of day, "
		+ "so like any skip, everything cures for those days (it can take a moment) and your meters run "
		+ "through up to 48 hours of it: tick Freeze meters on the Items page first.")
	_weather_now = _wide_label()
	p.add_child(_weather_now)
	var r1 := _row(p, "Weather")
	_weather_buttons[""] = _button(r1, "Natural", set_weather.bind(""))
	var dw: Dictionary = Climate.cfg("debug_weather")
	for k in dw["order"]:
		_weather_buttons[str(k)] = _button(r1, str(dw["presets"][k]["name"]), set_weather.bind(str(k)))
	for b in _weather_buttons.values():
		(b as Button).toggle_mode = true
	var r2 := _row(p, "Skip to")
	var ids: Array = Calendar.cfg()["seasons"]
	var names: Dictionary = Calendar.cfg()["season_names"]
	for i in 4:
		_button(r2, "Next %s" % str(names.get(ids[i], ids[i])).to_lower(), _skip_to_season.bind(i))
	return p


func set_weather(kind: String) -> void:
	authority.debug_set_weather(pid, kind)
	_update_status()


## Hours from `hours` to the same time of day on the first day of season
## `idx` (0 spring .. 3 winter), always ahead (a whole year when already there).
static func hours_to_season(hours: float, idx: int) -> float:
	var d := Calendar.day_of_year(hours)
	var ahead := fposmod(float(idx) * Calendar.season_days() - d, Calendar.year_days())
	var days := ceilf(ahead - 0.0001)
	if days < 1.0:
		days += Calendar.year_days()
	return days * 24.0


func _skip_to_season(idx: int) -> void:
	skip_hours(hours_to_season(clock.hours, idx))


func _weather_text() -> String:
	if Climate.is_fixed():
		return "The climate is fixed (no seasons or weather)."
	var where := Weather.place(authority.world, authority.players[pid]["pos"])
	var lat := float(where["lat"])
	var w := Weather.report(clock.hours, lat, where)
	var o := Climate.weather_override()
	return "%s, %s.   Weather: %s%s, %s.   Wind: %s." % [Calendar.date_text(clock.hours),
		Calendar.month_name(clock.hours), str(w["name"]), " (held)" if o != "" else "",
		Units.temp(float(w["air_c"])), Wind.describe(Wind.at(clock.hours, where))]


## Where an F6 band jump lands: `x` kept, 2,000 blocks past where the band's
## climate is first reached, due north or south of the start.
static func band_spot(what: String, x: float) -> Vector3:
	var lat: float = BAND_JUMPS[what][0]
	return Vector3(x, 0.0, WorldGenerator.z_of_latitude(lat) + (-2000.0 if lat > 0.0 else 2000.0))


func _player_page() -> VBoxContainer:
	var p := _page("Player", "Fly with V too: Space up, Ctrl down, Shift faster. The test kit is on the Items page.")
	var r1 := _row(p, "Move")
	_button(r1, "Fly on / off (V)", func(): action.emit("fly"))
	_button(r1, "Back to the spawn point", func(): action.emit("to_spawn"))
	_button(r1, "To the nearest granite moor (flying)", func(): action.emit("to_moor"))
	_button(r1, "To the nearest sea shore", func(): action.emit("to_sea"))
	_button(r1, "To the nearest island", func(): action.emit("to_island"))
	var r1b := _row(p, "Sea")
	_button(r1b, "To a fishing bank", func(): action.emit("to_bank"))
	_button(r1b, "To a boulder reef", func(): action.emit("to_boulders"))
	_button(r1b, "To a lagoon", func(): action.emit("to_lagoon"))
	_button(r1, "To the nearest floodplain", func(): action.emit("to_floodplain"))
	_button(r1, "To the nearest taiga (flying)", func(): action.emit("to_taiga"))
	var r2 := _row(p, "Sea")
	_button(r2, "Wash a whale up on the nearest beach", func(): authority.debug_strand_whale(pid))
	var rb := _row(p, "Enemies")
	_button(rb, "Bring the ash-marked (bandits) now", func(): authority.debug_bandits(pid))
	_button(rb, "Make a bandit camp near me", func(): authority.debug_bandit_camp(pid))
	_button(rb, "To the nearest bandit camp", func(): action.emit("to_bandit_camp"))
	_button(r2, "A crab near me (in the sea)", func(): authority.debug_spawn_crab(pid))
	var r3 := _row(p, "Climate bands (flying)")
	for what in BAND_JUMPS:
		_button(r3, str(BAND_JUMPS[what][1]).capitalize(), func(): action.emit(what))
	_god_row(p)
	_fog_row(p)
	_jimbo_row(p)
	_client_debug_row(p)
	return p


## Whether joined co-op players may use these debug tools (Block,
## 2026-12-25; ClientDebug): the host's switch, off each time hosting starts.
func _client_debug_row(p: VBoxContainer) -> void:
	var r := _row(p, "Co-op")
	_client_debug = CheckButton.new()
	_client_debug.text = "Let joined players use the debug tools (off each time you host)"
	_client_debug.focus_mode = Control.FOCUS_NONE
	_client_debug.toggled.connect(func(on: bool): ClientDebug.set_allowed(authority, on))
	r.add_child(_client_debug)


## Fog off and on (asked for by Kyle, 2026-12-26), to see far land and sea
## without the haze when looking for drawing faults. Only this player's view:
## not saved, and every new session starts with fog on.
func _fog_row(p: VBoxContainer) -> void:
	var r := _row(p, "Fog")
	_fog = CheckButton.new()
	_fog.text = "Fog (switch off to see far land and sea clearly)"
	_fog.button_pressed = true
	_fog.focus_mode = Control.FOCUS_NONE
	_fog.toggled.connect(func(on: bool): action.emit("fog_on" if on else "fog_off"))
	r.add_child(_fog)


## God mode (asked for by Kyle, 2026-12-24): nothing hurts you and every meter
## stays full while it's on. Not saved; in co-op each player has their own.
func _god_row(p: VBoxContainer) -> void:
	var r := _row(p, "God mode")
	_god = CheckButton.new()
	_god.text = "God mode (nothing hurts you, meters stay full)"
	_god.focus_mode = Control.FOCUS_NONE
	_god.toggled.connect(func(on: bool): authority.debug_set_god(pid, on))
	r.add_child(_god)


## The Jimbo debuff (Block, 2026-12-23, a playtest joke; Jimbo): off by
## default, the host's switch in co-op, not saved.
func _jimbo_row(p: VBoxContainer) -> void:
	var r := _row(p, "Jimbo")
	_jimbo = CheckButton.new()
	_jimbo.text = "Jimbo debuff (a playtest joke, off by default)"
	_jimbo.focus_mode = Control.FOCUS_NONE
	_jimbo.toggled.connect(func(on: bool):
		authority.debug_set_jimbo(pid, on)
		_jimbo_refresh())
	r.add_child(_jimbo)
	_block_toggle(r)   # the Block prank sits beside it (Kyle, 2026-12-24)
	var l := _wide_label()
	l.text = "When it's on, anyone with \"jimbo\" in their player name (any capitals) %s. " % Jimbo.effects_text() \
		+ "It never takes items or health away by itself. In co-op only the host can switch it, and it counts for everyone. " \
		+ "It isn't saved: every world starts with it off."
	l.modulate = Color(1, 1, 1, 0.75)
	p.add_child(l)
	_jimbo_who = Label.new()
	p.add_child(_jimbo_who)
	var bl := _wide_label("Calm Seas: when on, the sea gets rough for some players. Any player can switch it, the last change wins; not saved.")
	bl.modulate = Color(1, 1, 1, 0.75)
	p.add_child(bl)
	_block_who = Label.new()
	p.add_child(_block_who)


## The Block prank (Kyle, 2026-12-24, a friendly joke): off by default, the
## host's switch in co-op, not saved.
# PRANK: remove before release (Kyle, 2026-12-24): this toggle, _block / _block_who, their refresh in _jimbo_refresh and the "Calm Seas" label
func _block_toggle(r: Control) -> void:
	_block = CheckButton.new()
	_block.text = "Calm Seas (a playtest joke, off by default)"   # PRANK: remove before release (Kyle, 2026-12-24); the Block lightning prank, named for the sea as a joke
	_block.focus_mode = Control.FOCUS_NONE
	_block.toggled.connect(func(on: bool):
		authority.debug_set_block_prank(pid, on)
		_jimbo_refresh())
	r.add_child(_block)


func _jimbo_refresh() -> void:
	if _block != null:   # PRANK: remove before release (Kyle, 2026-12-24)
		_block.set_pressed_no_signal(BlockPrank.is_on(authority))
		_block_who.text = BlockPrank.affected_text(authority)   # any player can flip it, the last change wins (Kyle, 2026-12-24)
	if _jimbo == null:
		return
	var client := authority is ReplicaAuthority
	_jimbo.set_pressed_no_signal(Jimbo.is_on(authority))
	_jimbo.disabled = client
	_jimbo_who.text = Jimbo.affected_text(authority) + ("   (Only the host can switch it.)" if client else "")


func _game_page() -> VBoxContainer:
	var p := _page("Game", "Hotkeys: F1 controls · F2 graphics · F3 performance · F5 save · "
		+ "F9 load last save · F10 benchmark · Shift+T +1 hour · V fly")
	var r1 := _row(p, "Save")
	_button(r1, "Save (F5)", func(): action.emit("save"))
	_button(r1, "Load last save (F9)", func(): action.emit("load"))
	var r2 := _row(p, "Display")
	_button(r2, "Next graphics preset (F2)", func(): action.emit("quality"))
	_button(r2, "Performance overlay (F3)", func(): action.emit("perf"))
	_button(r2, "Controls (F1)", func(): action.emit("help"))
	var r3 := _row(p, "Benchmark")
	_button(r3, "Run benchmark (F10, about 3 to 5 minutes)", func(): action.emit("benchmark"))
	return p


## Move the clock forward through the authority and say where it landed.
func skip_hours(h: float) -> void:
	authority.debug_skip_hours(pid, h)
	PlaytestLog.event("debug", {"skip_h": snappedf(h, 0.01)})
	authority.feedback.emit(pid, "Time skipped to %s." % clock.label())
	_update_status()


func _skip_to(hour: float) -> void:
	skip_hours(clock.hours_until(hour))


func _update_status() -> void:
	var p: Vector3 = authority.players[pid]["pos"]
	_status.text = "%s%s   ·   position %d, %d, %d   ·   %d FPS" % [clock.label(),
		" (clock stopped)" if clock.paused else "", roundi(p.x), roundi(p.y), roundi(p.z),
		roundi(Engine.get_frames_per_second())]
	if _weather_now != null and _weather_now.is_visible_in_tree():
		_weather_now.text = _weather_text()
		var o := Climate.weather_override()
		for k in _weather_buttons:
			(_weather_buttons[k] as Button).set_pressed_no_signal(k == o)


func _process(_delta: float) -> void:
	if visible:
		_update_status()
		if _settle > 0:
			_settle -= 1
			var n := _tabs.get_tab_count()
			if _cycle_from >= 0:
				# First open: a page on a hidden tab never lays out, so its wrapped
				# rows would report too little height and the menu would grow when
				# the tab was first shown; show each page once, unseen.
				var step := SETTLE_FRAMES + n - _settle - 1
				if step < n:
					_tabs.current_tab = step
				elif _settle == 0:
					_tabs.current_tab = _cycle_from
					_cycle_from = -1
					modulate.a = 1.0
			_fit()


func open() -> void:
	spawn.refresh()
	_clock_stop.set_pressed_no_signal(clock.paused)
	_jimbo_refresh()
	if _client_debug != null:
		_client_debug.set_pressed_no_signal(ClientDebug.allowed(authority))
		_client_debug.disabled = authority is ReplicaAuthority
	if _god != null:
		_god.set_pressed_no_signal(GodMode.shown_on(authority, pid))
	_update_status()
	visible = true
	if not get_viewport().size_changed.is_connected(_refit):
		get_viewport().size_changed.connect(_refit)   # a resized window re-fits the open menu
	_fit()
	# A wrapped row's height depends on the width it gets, and settles only over
	# the first few layouts, so fit again for a few frames.
	_settle = SETTLE_FRAMES
	if _cycle_from < 0 and not _cycled:
		_cycled = true
		_cycle_from = _tabs.current_tab
		_settle += _tabs.get_tab_count()
		modulate.a = 0.0


func _refit() -> void:
	if visible:
		_fit()


## Size and place the menu: as big as its pages need, never bigger than the
## screen (the pages scroll when it is smaller), and never smaller than when it
## last opened, so it opens in the same place.
func _fit() -> void:
	var screen := get_viewport_rect().size
	var note_w := clampf(screen.x * SCREEN_FILL - 64.0, 280.0, TEXT_W)
	for l in _wide:
		l.custom_minimum_size = Vector2(note_w, 0)
	var chrome := Vector2(0.0, _title.get_combined_minimum_size().y + _status.get_combined_minimum_size().y + 12.0)
	chrome += get_theme_stylebox("panel").get_minimum_size()
	chrome += Vector2(_scroll.get_v_scroll_bar().get_combined_minimum_size().x, _scroll.get_h_scroll_bar().get_combined_minimum_size().y)
	_open_size = _open_size.max(_tabs.get_combined_minimum_size() + chrome)
	size = _open_size.min((screen * SCREEN_FILL).floor())
	position = ((screen - size) * 0.5).round().max(Vector2.ZERO)


func close() -> void:
	if _cycle_from >= 0:   # closed while the first-open pass was still running
		_tabs.current_tab = _cycle_from
		_cycle_from = -1
		modulate.a = 1.0
	_settle = 0
	visible = false
