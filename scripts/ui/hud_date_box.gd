class_name HudDateBox
extends PanelContainer
## The date and time box, bottom left (Block, 2026-12-28): time, day and
## season with their pictures, the day bar, the sky, how warm the air feels
## (blue while you are losing heat to it) and what shelter you stand in.

var day_bar: HUD.DayBar
var _time_icon: TextureRect
var _time: Label
var _day: Label
var _season_icon: TextureRect
var _season: Label
var _sky_icon: TextureRect
var _sky: Label
var _temp: Label
var _shelter_icon: TextureRect
var _shelter: Label


func _init() -> void:
	add_theme_stylebox_override("panel", UiStyle.leather(HUD.PANEL_BG))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)

	var top := _row(box)
	_time_icon = HudMeters._picture(top, GlanceIcons.icon("day"), 30)
	_time = HudMeters._label(top, 24)
	_time.add_theme_font_override("font", UiStyle.heading_font())
	_day = HudMeters._label(top, 14)
	_day.modulate = Color(1, 1, 1, 0.7)
	_day.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_day.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_season_icon = HudMeters._picture(top, GlanceIcons.icon("spring"), 28)
	_season = HudMeters._label(top, 16)

	day_bar = HUD.DayBar.new()
	day_bar.custom_minimum_size = Vector2(150, 7)
	box.add_child(day_bar)

	var sky := _row(box)
	_sky_icon = HudMeters._picture(sky, GlanceIcons.icon("cloud"), 30)
	_sky = HudMeters._label(sky, 16)
	_sky.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	HudMeters._picture(sky, GlanceIcons.icon("air"), 28)
	_temp = HudMeters._label(sky, 20)

	var here := _row(box)
	here.mouse_filter = Control.MOUSE_FILTER_PASS
	KeyBinds.tooltip(here, "How sheltered you are here (Tab shows what would make it better)")
	_shelter_icon = HudMeters._picture(here, GlanceIcons.icon("shelter"), 28)
	_shelter = HudMeters._label(here, 15)


static func _row(parent: Control) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


## `text` is GameClock.label() ("Day 1  13:17"); `hour` the hour of the day.
func set_clock(text: String, hour: float) -> void:
	var parts := text.split("  ", false)
	_day.text = parts[0] if parts.size() > 1 else ""
	_time.text = parts[parts.size() - 1] if parts.size() > 0 else ""
	day_bar.visible = hour >= 0.0
	if hour >= 0.0 and absf(hour - day_bar.hour) > 0.01:
		day_bar.hour = hour
		day_bar.queue_redraw()


## `w` is Weather.report; `hours` the game hours (a.clock.hours).
func set_sky(w: Dictionary, hours: float, lat := 0.0) -> void:
	_time_icon.texture = GlanceIcons.time_icon(hours, lat)
	_season_icon.texture = GlanceIcons.season_icon(hours)
	_season.text = GlanceIcons.season_name(hours).capitalize()
	_sky_icon.texture = GlanceIcons.weather_icon(w, hours, lat)
	_sky.text = str(w.get("name", ""))


func set_temp(felt_c: float, comfort_c: float) -> void:
	_temp.text = Units.temp(felt_c, 0)
	_temp.add_theme_color_override("font_color", HudMeters.COLD if felt_c < comfort_c - 0.05 else UiStyle.TEXT)


## Shelters.evaluate result.
func set_structure(st: Dictionary) -> void:
	_shelter.text = str(st.get("name", "Open air"))
	var open := str(st.get("class", "none")) == "none"
	_shelter.modulate = Color(1, 1, 1, 0.6 if open else 1.0)
	_shelter_icon.modulate = Color(1, 1, 1, 0.45 if open else 1.0)


func shelter_text() -> String:
	return _shelter.text


func temp_text() -> String:
	return _temp.text


func sky_text() -> String:
	return _sky.text


func season_text() -> String:
	return _season.text


func time_text() -> String:
	return _time.text
