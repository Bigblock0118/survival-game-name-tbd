class_name Units
## Display units for every number the player reads: metric (°C, kg, m, cm)
## or US customary (°F, lb, ft, in). Only text changes; the game always
## computes in metric, and the save file holds no units.
##
## The choice is a player setting stored in user://settings.cfg, not in the
## save, so it carries across worlds. It lives in Engine metadata (see
## CLAUDE.md: static vars on class_name scripts can be re-initialised).

const SETTINGS_PATH := "user://settings.cfg"
const META := "units_imperial"


static func imperial() -> bool:
	if not Engine.has_meta(META):
		var cf := ConfigFile.new()
		var on := false
		if cf.load(SETTINGS_PATH) == OK:
			on = str(cf.get_value("display", "units", "metric")) == "us"
		Engine.set_meta(META, on)
	return bool(Engine.get_meta(META))


## Switch units. `persist` writes the choice to the settings file (tests pass
## false so they never touch the player's settings).
static func set_imperial(on: bool, persist := true) -> void:
	Engine.set_meta(META, on)
	if persist:
		var cf := ConfigFile.new()
		cf.load(SETTINGS_PATH)
		cf.set_value("display", "units", "us" if on else "metric")
		cf.save(SETTINGS_PATH)


static func toggle() -> void:
	set_imperial(not imperial())


## "Metric (°C, kg, m)" or "US (°F, lb, ft)".
static func setting_name() -> String:
	return "US (°F, lb, ft)" if imperial() else "Metric (°C, kg, m)"


## A temperature: "37.0 °C" / "98.6 °F". decimals -1 (the default) shows a
## whole number when the value is whole, else one decimal: 36 °C is "96.8 °F".
static func temp(c: float, decimals := -1) -> String:
	if imperial():
		return "%s °F" % _fmt(c * 1.8 + 32.0, decimals)
	return "%s °C" % _fmt(c, decimals)


## A temperature difference: 10 °C more warmth is 18 °F more.
## `signed` puts + in front of positive values.
static func temp_diff(dc: float, decimals := -1, signed := false) -> String:
	var v := dc * 1.8 if imperial() else dc
	var s := _fmt(v, decimals)
	if signed and v >= 0.0:
		s = "+" + s
	return "%s %s" % [s, "°F" if imperial() else "°C"]


## A weight: "6.5 kg" / "14.3 lb".
static func mass(kg: float, decimals := 1) -> String:
	if imperial():
		return "%s lb" % _fmt(kg * 2.20462, decimals)
	return "%s kg" % _fmt(kg, decimals)


## A speed (wind): "8 m/s" / "18 mph".
static func speed(ms: float, decimals := 0) -> String:
	if imperial():
		return "%s mph" % _fmt(ms * 2.23694, decimals)
	return "%s m/s" % _fmt(ms, decimals)


## A length or distance: "1.3 m" / "4.3 ft".
static func length(m: float, decimals := 1) -> String:
	if imperial():
		return "%s ft" % _fmt(m * 3.28084, decimals)
	return "%s m" % _fmt(m, decimals)


## A volume of liquid: "1.0 l" / "1.1 qt" (US liquid quarts).
static func volume(litres: float, decimals := 1) -> String:
	if imperial():
		return "%s qt" % _fmt(litres * 1.05669, decimals)
	return "%s l" % _fmt(litres, decimals)


## Power, for mills (Mills): "45 W" or "1.2 kW" / "0.06 hp" or "1.6 hp".
static func power(watts: float) -> String:
	if imperial():
		var hp := watts / 745.7
		return "%s hp" % _fmt(hp, 2 if hp < 0.1 else -1)
	if watts >= 1000.0:
		return "%s kW" % _fmt(watts / 1000.0, 1)
	return "%s W" % _fmt(watts, 0)


## A short length given in centimetres: "24 cm" / "9 in".
static func small(cm: float, decimals := 0) -> String:
	if imperial():
		return "%s in" % _fmt(cm / 2.54, decimals)
	return "%s cm" % _fmt(cm, decimals)


static func _fmt(x: float, decimals: int) -> String:
	if decimals < 0:
		decimals = 0 if absf(x - roundf(x)) < 0.05 else 1
	if decimals == 0:
		return "%d" % roundi(x)
	# Round here, half away from zero, before formatting: "%.1f" leaves an
	# exact tie such as 2.25 to the platform's C library, which gives 2.2 on
	# Linux and 2.3 on Windows (Codex's Windows smoke runs, 2026-12-25).
	var scale := pow(10.0, decimals)
	return ("%." + str(decimals) + "f") % (roundf(x * scale) / scale)
