class_name VitalsSheet
extends VBoxContainer
## Your body in exact figures on the inventory screen: the numbers the HUD only
## hints at (Block, 2026-12-28: "all important information needs to be easy to
## read and understand quickly from the hud, more precise data can be on an
## inventory screen"). A number turns amber or red with its stage.

const ICON := 22.0
## Row name -> the picture beside it.
const ROWS := {"health": "health", "body": "body", "water": "water", "food": "food",
	"awake": "rest", "wet": "rain", "breath": "wind"}

var _values := {}   # row name -> Label
var _diet: Label


func _init() -> void:
	add_theme_constant_override("separation", 4)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 4)
	add_child(grid)
	for n in ROWS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(row)
		var icon := TextureRect.new()
		icon.texture = GlanceIcons.icon(ROWS[n])
		icon.custom_minimum_size = Vector2(ICON, ICON)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(icon)
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 14)
		row.add_child(l)
		_values[n] = l
	_diet = Label.new()
	_diet.add_theme_font_size_override("font_size", 13)
	_diet.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	add_child(_diet)


## `v`: the player's vitals.
func show_vitals(v: Dictionary) -> void:
	var nu := Survival.cfg("nutrition")
	_row("health", "Health %d  ·  %s" % [roundi(Survival.health(v)), Survival.health_name(v)], Survival.health_stage(v))
	_row("body", "Body %s  ·  %s" % [Units.temp(float(v["core"]), 1), Survival.temp_name(v)], Survival.temp_stage(v))
	_row("water", "Water %d%%  ·  %s" % [roundi(float(v["water"])), Survival.water_name(v)], Survival.water_stage(v))
	var full := " (full)" if float(v["stomach"]) > float(nu["stomach_size"]) - 10.0 else ""
	# The HUD shows food as a percentage only; the calories are here (Block, 2026-12-28).
	_row("food", "Food %d%%  ·  %d kcal  ·  %s%s" % [roundi(100.0 * float(v["kcal"]) / float(nu["max_kcal"])),
		roundi(float(v["kcal"])), Survival.food_name(v), full], Survival.food_stage(v))
	_row("awake", "Awake %.0f h  ·  %s" % [float(v["awake"]), Survival.rest_name(v)], Survival.rest_stage(v))
	_row("wet", "Wet %d%%  ·  %s" % [roundi(float(v["wet"])), Survival.wet_name(v)], Survival.wet_stage(v))
	_row("breath", "Breath %d%%" % roundi(float(v.get("breath", 100.0))), {})
	var groups: Dictionary = nu["groups"]
	var low := Survival.low_groups(v)
	var parts := PackedStringArray()
	for g in Survival.GROUPS:
		parts.append("%s %d%s" % [groups[g]["name"], roundi(float(v["groups"][g])), " (low)" if low.has(g) else ""])
	_diet.text = "Nutrition:  " + "   ".join(parts)


## Everything written here, for tests.
func words() -> String:
	var out := PackedStringArray()
	for n in ROWS:
		out.append((_values[n] as Label).text)
	out.append(_diet.text)
	return "\n".join(out)


func _row(n: String, text: String, stage: Dictionary) -> void:
	var l := _values[n] as Label
	l.text = text
	var colour := UiStyle.TEXT
	if not stage.is_empty():
		colour = HudStatus.BAD if not bool(stage.get("sprint", true)) else HudStatus.WARN
	l.add_theme_color_override("font_color", colour)
