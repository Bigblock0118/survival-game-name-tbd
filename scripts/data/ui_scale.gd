class_name UiScale
## HUD and panel size (Block, Q43): a player setting like Units, stored in
## user://settings.cfg (not in the save), applied as the window's 2D content
## scale so every HUD element and panel grows or shrinks together; the 3D
## view is unaffected. Lives in Engine metadata (see CLAUDE.md on static vars).
##
## On big screens the interface also grows with the window's height (asked
## for by Block, 2026-12-19, "make the game display better on widescreen"):
## it is laid out for a 1080-pixel-high screen, so a 1440p ultrawide shows it
## at 133% and a 4K screen at 200%, before HUD size. Windows up to 1080 high
## keep the plain HUD size. GameSettings "accessibility/hud_auto" turns this
## off. `apply` also follows the window when it is resized or goes fullscreen.

const META := "ui_scale"
const STEPS := [0.75, 0.9, 1.0, 1.15, 1.3, 1.5]
## The window height the interface is laid out for: taller windows grow it.
const BASE_HEIGHT := 1080.0
## The most the screen size alone may grow it (an 8K screen stops here).
const MAX_SCREEN := 3.0
## Window metadata: set once the window's resize signal re-applies the size.
const WATCH_META := "ui_scale_watch"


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


## How much a window `height` pixels high grows the interface: 1.0 up to
## BASE_HEIGHT, then in proportion (1440 -> 1.33, 2160 -> 2.0), in 5% steps.
static func screen_factor(height: float) -> float:
	if height <= BASE_HEIGHT:
		return 1.0
	return minf(MAX_SCREEN, snappedf(height / BASE_HEIGHT, 0.05))


## Whether the interface grows with the screen (GameSettings, on by default).
static func follows_screen() -> bool:
	return bool(GameSettings.get_value("accessibility", "hud_auto"))


## The whole scale for a window: HUD size times its screen factor.
static func factor_for(w: Window) -> float:
	var f := value()
	if w != null and follows_screen() and DisplayServer.get_name() != "headless":
		f *= screen_factor(float(w.size.y))
	return f


## Apply the size to a window (the game's root window), and keep it applied
## when the window changes size.
static func apply(w: Window) -> void:
	if w == null:
		return
	var f := factor_for(w)
	if not is_equal_approx(w.content_scale_factor, f):
		w.content_scale_factor = f
	if not w.has_meta(WATCH_META):
		w.set_meta(WATCH_META, true)
		w.size_changed.connect(_resized.bind(w))


## A window still at the project's starting size (1600×900) on a big screen
## grows by the same screen factor, so it isn't a small box in the middle of a
## 1440p or 4K screen; it stays 16:9, inside 85% of the screen, centred. A
## window the player has resized is left alone.
static func fit_window(w: Window) -> void:
	if w == null or w.mode != Window.MODE_WINDOWED or DisplayServer.get_name() == "headless":
		return
	var base := Vector2i(int(ProjectSettings.get_setting("display/window/size/viewport_width", 1600)), int(ProjectSettings.get_setting("display/window/size/viewport_height", 900)))
	if w.size != base:
		return
	var screen := DisplayServer.screen_get_usable_rect(w.current_screen)
	var want := fit_size(Vector2(base), Vector2(screen.size))
	if want == base:
		return
	w.size = want
	w.position = screen.position + (screen.size - want) / 2


## The starting window size for a screen: `base` grown by the screen factor
## of the screen's height, kept inside 85% of the screen and never smaller.
static func fit_size(base: Vector2, screen: Vector2) -> Vector2i:
	var f := screen_factor(screen.y)
	f = minf(f, minf(screen.x * 0.85 / base.x, screen.y * 0.85 / base.y))
	f = maxf(1.0, f)
	return Vector2i(roundi(base.x * f), roundi(base.y * f))


static func _resized(w: Window) -> void:
	if is_instance_valid(w):
		apply(w)


static func setting_name() -> String:
	return "%d%%" % roundi(value() * 100.0)
