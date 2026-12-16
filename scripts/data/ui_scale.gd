class_name UiScale
## HUD and panel size (Block, Q43): a player setting like Units, stored in
## user://settings.cfg (not in the save), applied as the window's 2D content
## scale so every HUD element and panel grows or shrinks together; the 3D
## view is unaffected. Lives in Engine metadata (see CLAUDE.md on static vars).

const META := "ui_scale"
const STEPS := [0.75, 0.9, 1.0, 1.15, 1.3, 1.5]


static func value() -> float:
	if not Engine.has_meta(META):
		var cf := ConfigFile.new()
		var v := 1.0
		if cf.load(Units.SETTINGS_PATH) == OK:
			v = float(cf.get_value("display", "ui_scale", 1.0))
		Engine.set_meta(META, clampf(v, STEPS[0], STEPS[-1]))
	return float(Engine.get_meta(META))


## Set the size; `persist` writes it to the settings file (tests pass false).
static func set_value(v: float, persist := true) -> void:
	Engine.set_meta(META, clampf(v, STEPS[0], STEPS[-1]))
	if persist:
		var cf := ConfigFile.new()
		cf.load(Units.SETTINGS_PATH)
		cf.set_value("display", "ui_scale", value())
		cf.save(Units.SETTINGS_PATH)


## The next size in STEPS (wrapping round).
static func next_step() -> float:
	var cur := value()
	for s in STEPS:
		if float(s) > cur + 0.001:
			return float(s)
	return float(STEPS[0])


## Apply the size to a window (the game's root window).
static func apply(w: Window) -> void:
	if w != null:
		w.content_scale_factor = value()


static func setting_name() -> String:
	return "%d%%" % roundi(value() * 100.0)
