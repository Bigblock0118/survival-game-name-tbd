class_name GlanceBar
extends GridContainer
## The top of the inventory screen: time, season, weather, wind, temperature and
## shelter, each a small picture with the short answer large and the exact
## figures small under it (Block, 2026-12-28).

const ICON := 32.0
## Longer words wrap, so a long forecast can't widen the whole inventory.
const WORDS_WIDTH := 184.0
const NAMES: Array[String] = ["time", "season", "weather", "wind", "temperature", "shelter"]

var _icons := {}    # tile name -> TextureRect
var _big := {}      # tile name -> Label
var _small := {}    # tile name -> Label


func _init() -> void:
	columns = 3
	add_theme_constant_override("h_separation", 24)
	add_theme_constant_override("v_separation", 8)
	for n in NAMES:
		var tile := HBoxContainer.new()
		tile.add_theme_constant_override("separation", 10)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_child(tile)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(ICON, ICON)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tile.add_child(icon)
		var words := VBoxContainer.new()
		words.add_theme_constant_override("separation", 0)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.add_child(words)
		var big := Label.new()
		big.add_theme_font_override("font", UiStyle.heading_font())
		big.add_theme_font_size_override("font_size", 17)
		big.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		big.custom_minimum_size.x = WORDS_WIDTH
		words.add_child(big)
		var small := Label.new()
		small.add_theme_font_size_override("font_size", 13)
		small.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
		small.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		small.custom_minimum_size.x = WORDS_WIDTH
		words.add_child(small)
		_icons[n] = icon
		_big[n] = big
		_small[n] = small


## `need_c` is the air temperature the player needs; `hot` marks body heat running up.
func show_report(r: Dictionary, need_c: float, hot: bool) -> void:
	var hours := float(r["clock_h"])
	var lat := float(r["lat"])
	var h := fposmod(hours, 24.0)
	var night := h < float(r["sunrise_h"]) or h >= float(r["sunset_h"])
	var sun := "Sunrise %s" % Surroundings.clock(float(r["sunrise_h"])) if night \
		else "Sunset %s" % Surroundings.clock(float(r["sunset_h"]))
	_tile("time", GlanceIcons.time_name(hours, lat), str(r["time"]), "Day %d  ·  %s" % [int(r["day"]), sun])
	_tile("season", GlanceIcons.season_name(hours), str(r["season"]), str(r["date"]))
	var ground := str(r.get("ground", ""))
	_tile("weather", GlanceIcons.weather_name(r["sky"], hours, lat), str(r["weather"]), ground if ground != "" else str(r["region"]))
	var wind: Dictionary = r["wind"]
	_tile("wind", "wind", Units.speed(float(wind["mean_ms"])), Wind.describe(wind))
	var felt := float(r["felt_c"])
	_tile("temperature", "air", "Feels %s" % Units.temp(felt, 0),
		"Air %s  ·  you need %s" % [Units.temp(float(r["air_c"]), 0), Units.temp(need_c, 0)])
	var colour := UiStyle.TEXT
	if felt < need_c - 0.05:
		colour = HudStatus.COLD
	elif hot:
		colour = HudStatus.WARM
	(_big["temperature"] as Label).add_theme_color_override("font_color", colour)
	var st: Dictionary = r["structure"]
	_tile("shelter", "shelter", str(st["name"]), str(st["effect"]))


## Everything written in the tiles, for tests.
func words() -> String:
	var out := PackedStringArray()
	for n in NAMES:
		out.append("%s: %s / %s" % [n, (_big[n] as Label).text, (_small[n] as Label).text])
	return "\n".join(out)


func _tile(n: String, icon: String, big: String, small: String) -> void:
	(_icons[n] as TextureRect).texture = GlanceIcons.icon(icon)
	(_big[n] as Label).text = big
	(_small[n] as Label).text = small
