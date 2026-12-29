class_name GameSettings
## Player options (asked for by Block, playtest notes 2026-12-17; first
## draft): graphics, sound, accessibility and gameplay. Like Units and UiScale
## they are player settings in user://settings.cfg, never in the save, so they
## carry across worlds and don't touch co-op state. Values live in Engine
## metadata (see CLAUDE.md on static vars). Units and HUD size keep their own
## classes (Units, UiScale); the options menu shows them under Accessibility.
## Text size is an option here; TextSize applies it to the interface.
##
## Reading: GameSettings.get_value("sound", "master"). Writing:
## set_value(section, key, v, persist) clamps to the option's range; tests
## pass persist = false so they never touch the player's settings file.

const META := "game_settings"

## The graphics presets (F2 cycles them). Choosing one sets every graphics
## value below; changing any one afterwards makes the settings "Custom".
const PRESET_NAMES := ["Low", "Medium", "High"]
const PRESETS := [
	{"view_m": 96, "grass_m": 24, "grass_detail_m": 6, "tree_m": 30, "animal_m": 96, "shadows": false, "msaa": 0, "render_scale": 75, "ssao": false, "shadow_m": 40, "bloom": false, "light_shadows": false},
	{"view_m": 160, "grass_m": 92, "grass_detail_m": 12, "tree_m": 60, "animal_m": 128, "shadows": true, "msaa": 2, "render_scale": 100, "ssao": true, "shadow_m": 60, "bloom": true, "light_shadows": false},
	{"view_m": 300, "grass_m": 92, "grass_detail_m": 12, "tree_m": 60, "animal_m": 160, "shadows": true, "msaa": 4, "render_scale": 100, "ssao": true, "shadow_m": 100, "bloom": true, "light_shadows": true},
]

const GRASS_MIN_M := 24.0   # the shortest Grass distance after Off (TallGrassView.MIN_REACH_M; Block, question 1611)

## Every option: [section, key, default, kind, choices or [min, max, step], label].
## kind: "bool", "choice" (one of the listed values) or "range".
const OPTIONS := [
	["graphics", "preset", 1, "choice", [0, 1, 2, -1], "Preset"],
	["graphics", "view_m", 160, "range", [64, 400, 16], "View distance"],
	["graphics", "grass_m", 92, "range", [0, 256, 2], "Grass distance"],   # how far tall grass is drawn (Block, question 1274; 128 m added by Kyle, 2026-12-21, out to 256 m for fast cards and a slider instead of a drop-down, Kyle, 2026-12-22 and 23; under TallGrassView.MIN_REACH_M it snaps to Off or 24 m, _fit; TallGrassView.reach_for)
	["graphics", "grass_detail_m", 12, "choice", [6, 12], "Full grass detail distance"],   # where near grass hands over to its lighter copies (Low 6 m; Block, question 1711; TallGrassView.bands_for)
	["graphics", "tree_m", 60, "choice", [30, 45, 60], "Full tree detail distance"],   # where built trees hand over to their far view (Block, question 1612; EntityViews.set_tree_distance)
	["graphics", "animal_m", 128, "choice", [64, 96, 128, 160, 224, 320], "Animal distance"],   # how far animals are drawn (Block, 2026-12-23: not too far, to save cost; EntityViews.set_animal_distance)
	["graphics", "shadows", true, "bool", [], "Shadows"],
	["graphics", "shadow_m", 60, "range", [20, 160, 10], "Shadow distance"],
	["graphics", "msaa", 2, "choice", [0, 2, 4, 8], "Anti-aliasing"],
	["graphics", "render_scale", 100, "range", [50, 100, 5], "Render scale"],
	["graphics", "scaling_mode", "bilinear", "choice", ["bilinear", "fsr"], "Upscaling"],   # how a render scale under 100% is stretched to the screen: plain bilinear, or AMD FSR 1.0, sharper and a little slower; not part of the presets, so no preset changes (docs/questions/q82400-fsr-scaling.md; Godot falls back to bilinear where the renderer has no FSR)
	["graphics", "ssao", false, "bool", [], "Ambient occlusion"],
	["graphics", "bloom", true, "bool", [], "Bloom and heat shimmer (glow round fire and sun)"],   # the shimmer over a hot fire follows it (question 3740; FireHeat)
	["graphics", "light_shadows", false, "bool", [], "Firelight shadows"],
	["graphics", "night_brightness", 50, "range", [0, 100, 10], "Night brightness"],
	["graphics", "eye_adaptation", true, "bool", [], "Eye adaptation"],
	["graphics", "fov", 75, "range", [60, 100, 5], "Field of view"],
	["graphics", "window", "windowed", "choice", ["windowed", "fullscreen", "borderless"], "Window"],
	["graphics", "vsync", true, "bool", [], "V-Sync"],
	["graphics", "frame_target", 60, "choice", [30, 45, 60, 90, 120, 144], "Loading speed (frame rate kept while loading)"],   # the frame rate new land, models and grass fill up to when there is no frame limit (Block, question 903; FrameBudget.target_us)
	["graphics", "max_fps", 0, "choice", [0, 30, 60, 90, 120, 144, 165, 240], "Frame limit"],
	["sound", "master", 80, "range", [0, 100, 5], "Master volume"],
	["sound", "effects", 100, "range", [0, 100, 5], "Effects"],
	["sound", "footsteps", 10, "range", [0, 100, 5], "Footsteps"],   # default 10%, not 100: footsteps sound more realistic quieter (Block, 2026-12-22)
	["sound", "ambient", 70, "range", [0, 100, 5], "Ambient"],
	["sound", "animals", 70, "range", [0, 100, 5], "Animals"],
	["sound", "wind", 100, "range", [0, 100, 5], "Wind"],   # wind and rustling leaves, on top of Ambient, so gale-force wind can be turned down on its own (asked for by Kyle, 2026-12-24)
	["sound", "music", 50, "range", [0, 100, 5], "Music"],
	["sound", "music_often", 50, "range", [0, 100, 10], "Music frequency"],
	["sound", "mute_unfocused", true, "bool", [], "Mute when in the background"],
	["accessibility", "mouse_sens", 100, "range", [20, 300, 10], "Mouse sensitivity"],
	["accessibility", "invert_y", false, "bool", [], "Invert mouse Y"],
	["accessibility", "captions", false, "bool", [], "Sound captions"],
	["accessibility", "message_s", 100, "range", [50, 300, 25], "Message time on screen"],
	["accessibility", "hud_auto", true, "bool", [], "Bigger HUD on big screens"],
	["accessibility", "hud_width", "full", "choice", ["full", "21:9", "16:9"], "HUD width"],
	["accessibility", "text_size", 100, "range", [75, 150, 5], "Text size"],
	["accessibility", "outline_colours", "standard", "choice", ["standard", "blue_vermillion", "cyan_magenta"], "Outline colours"],   # the aim and place outlines for colour-blind players (OutlineColours; docs/design/aim-outlines.md)
	["accessibility", "menu_look", "leather", "choice", ["leather", "parchment"], "Menu look"],   # the menus' panels: dark leather, or a parchment page in a leather cover (Block, 2026-12-28; MenuSkin)
	["accessibility", "hold_toggle", false, "bool", [], "Toggle hold actions"],   # click once to keep working, sprinting or sneaking, click again to stop (Block, 2026-12-28; HoldToggle)
	["accessibility", "camera_motion", 100, "range", [0, 100, 10], "Camera motion"],   # how much the view moves by itself: hits, knocks, landings, dizziness (Block, 2026-12-28; camera_motion)
	["gameplay", "autosave_min", 5, "choice", [0, 2, 5, 10, 15], "Autosave"],
	["gameplay", "start_tips", true, "bool", [], "Tips at the start"],
	["gameplay", "step_help", false, "bool", [], "Tip help (outlines and directions)"],
	["gameplay", "hints", true, "bool", [], "Warnings and new-thing tips"],
	["gameplay", "coordinates", false, "bool", [], "Block coordinates on screen"],
	["gameplay", "playtest_log", true, "bool", [], "Playtest log"],
]

## One line on what a graphics option does, shown as its tooltip in the
## options menu (Block, question 2708, 2026-12-23).
const TIPS := {
	"gameplay/step_help": "Outlines what a start tip asks for and the part a piece needs next, marks where to strike rock, and after a few minutes on a tip says which way to look",
	"accessibility/menu_look": "Dark leather panels, or parchment pages like the field guide. The HUD and inventory stay leather",
	"gameplay/playtest_log": "Writes deaths, hints, stuck spots and slow frames to a text file in the game's folder. Nothing is sent anywhere",
	"accessibility/hold_toggle": "Press once to keep chopping, mining, drinking, turning a wheel, sprinting or sneaking, and press again to stop. Work also stops when it is done",
	"accessibility/camera_motion": "How much the view moves by itself, such as jolts from hits and landings, the dizzy sway, the wider view at a sprint and your hands' walking bob (0% holds them still)",
	"accessibility/outline_colours": "The colours of the lines round what you aim at and where a piece goes: the other sets use blue and orange or cyan and magenta, and draw a place that won't work twice, for colour-blind players",
	"graphics/preset": "Sets every graphics option at once: Low for older computers, High for strong graphics cards",
	"graphics/view_m": "How far the land is drawn (further costs speed)",
	"graphics/grass_m": "How far tall grass is drawn (further costs speed)",
	"graphics/grass_detail_m": "How far grass keeps every blade before it thins out",
	"graphics/tree_m": "How far trees are drawn in full before they turn into simpler far trees (voxel trees do at under half of this)",
	"graphics/animal_m": "How far animals are drawn (further costs speed)",
	"graphics/shadows": "Shadows from the sun and moon (costs speed)",
	"graphics/shadow_m": "How far sun shadows reach (further costs speed)",
	"graphics/msaa": "Smooths jagged edges (higher costs speed)",
	"graphics/render_scale": "Draws fewer pixels and stretches them to fit the screen (lower is faster but blurrier)",
	"graphics/scaling_mode": "How the smaller picture is stretched when Render scale is under 100%: Bilinear is plain and cheap, FSR (AMD FidelityFX Super Resolution 1.0) is sharper and costs a little more (no effect at 100%)",
	"graphics/ssao": "Darker corners and creases where things meet (costs speed)",
	"graphics/bloom": "A soft glow round bright things such as fire and the sun, and the air shimmering over a hot fire",
	"graphics/light_shadows": "Torches and fires cast shadows too (costs speed)",
	"graphics/night_brightness": "How dark nights are (lower is darker and more real)",
	"graphics/eye_adaptation": "Your eyes slowly get used to the dark and to bright light",
	"graphics/fov": "How wide you see",
	"graphics/vsync": "Waits for the screen so pictures don't tear across (can add a little delay)",
	"graphics/frame_target": "While new land and trees load, the game keeps at least this frame rate; lower loads faster",
	"graphics/max_fps": "The most frames a second the game draws (lower saves power and heat)",
}


## Audio buses made at startup (under Master): effects (swings, hits),
## footsteps (their own slider; question 1301, decided by Block), ambient,
## animals (their own slider, since a hunter listens for them; question 791,
## decided by Kyle) and music (MusicPlayer).
const BUS_EFFECTS := "Effects"
const BUS_FOOTSTEPS := "Footsteps"
const BUS_AMBIENT := "Ambient"
const BUS_WIND := "Wind"
const BUS_ANIMALS := "Animals"
const BUS_MUSIC := "Music"


## The preset a new player starts on (Block, question 1912, 2026-12-22):
## Low on integrated graphics (the M8's Radeon 660M ran Medium at about 22
## FPS, held by the card), Medium on anything else; the player can change it
## as before. `kind` is a RenderingDevice.DeviceType, read from the card when
## left out; tests pass one.
static func first_preset(kind := -1) -> int:
	if kind < 0:
		kind = RenderingServer.get_video_adapter_type()
	return 0 if kind == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU else 1


static func option(section: String, key: String) -> Array:
	for o in OPTIONS:
		if o[0] == section and o[1] == key:
			return o
	return []


static func _values() -> Dictionary:
	if not Engine.has_meta(META):
		var cf := ConfigFile.new()
		var loaded := cf.load(Units.SETTINGS_PATH) == OK
		Engine.set_meta(META, start_values(cf if loaded else null))
	return Engine.get_meta(META)


## Every option's value from a settings file (null: none yet), defaults for
## the rest. On the first start (no preset saved yet) the graphics values
## are those of the preset this computer's card starts on (first_preset;
## Block, question 1912). `kind` as in first_preset.
static func start_values(cf: ConfigFile, kind := -1) -> Dictionary:
	var vals := {}
	var first := cf == null or not cf.has_section_key("graphics", "preset")
	var p := first_preset(kind) if first else -1
	var start: Dictionary = PRESETS[p] if first else {}
	for o in OPTIONS:
		var k := "%s/%s" % [o[0], o[1]]
		vals[k] = o[2]
		if o[0] == "graphics" and start.has(o[1]):
			vals[k] = start[o[1]]
		if cf != null and cf.has_section_key(o[0], o[1]):
			vals[k] = _fit(o, cf.get_value(o[0], o[1]))
	if first:
		vals["graphics/preset"] = p
	return vals


## A value brought into the option's type and range (unknown choices fall
## back to the default).
static func _fit(o: Array, v: Variant) -> Variant:
	match String(o[3]):
		"bool":
			return bool(v)
		"range":
			var r: Array = o[4]
			var step := float(r[2])
			var x := clampf(float(v), float(r[0]), float(r[1]))
			if o[1] == "grass_m" and x > 0.0 and x < GRASS_MIN_M:
				x = 0.0 if x < GRASS_MIN_M * 0.5 else GRASS_MIN_M   # the grass is Off or reaches at least 24 m (TallGrassView.MIN_REACH_M), so the slider shows nothing between
			return int(roundf(x / step) * step) if step >= 1.0 else x
		"choice":
			for c in o[4]:
				if typeof(c) == typeof(v) and c == v:
					return c
				if typeof(c) == TYPE_INT and (typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT) and int(v) == int(c):
					return c
			return o[2]
	return v


static func get_value(section: String, key: String) -> Variant:
	var k := "%s/%s" % [section, key]
	var vals := _values()
	if vals.has(k):
		return vals[k]
	var o := option(section, key)
	return o[2] if not o.is_empty() else null


static func set_value(section: String, key: String, v: Variant, persist := true) -> void:
	if option(section, key).is_empty():
		return
	_set_in(_values(), section, key, v)
	if persist:
		save()


## set_value's work on any table of values (the stored one or the staged one).
static func _set_in(vals: Dictionary, section: String, key: String, v: Variant) -> void:
	var o := option(section, key)
	vals["%s/%s" % [section, key]] = _fit(o, v)
	# Changing a graphics value by hand makes the preset "Custom".
	if section == "graphics" and key != "preset" and PRESETS[0].has(key):
		var p := int(vals["graphics/preset"])
		if p >= 0 and PRESETS[p].get(key) != vals["graphics/%s" % key]:
			vals["graphics/preset"] = -1


# --- staged graphics changes (asked for by Kyle, 2026-12-22) -----------------
# Graphics options changed in the menu wait here until the player presses
# Apply or leaves the menu, so dragging the view distance or stepping through
# grass distances doesn't rebuild the world on every step. The game keeps
# reading get_value (what is in effect); the menu shows shown_value.

const STAGED_META := "game_settings_staged"


## The staged table (a whole copy of the values), or {} when nothing waits.
static func _staged() -> Dictionary:
	return Engine.get_meta(STAGED_META) if Engine.has_meta(STAGED_META) else {}


## Change a graphics option without putting it in effect yet (graphics/preset
## takes a preset number, as use_preset does).
static func stage(section: String, key: String, v: Variant) -> void:
	if section != "graphics" or option(section, key).is_empty():
		return
	var st := _staged()
	if st.is_empty():
		st = _values().duplicate()
		Engine.set_meta(STAGED_META, st)
	if section == "graphics" and key == "preset":
		_preset_in(st, int(v))
	else:
		_set_in(st, section, key, v)


## Whether a staged value differs from the one in effect.
static func has_staged() -> bool:
	return not staged_keys().is_empty()


## The "section/key" names whose staged value differs from the one in effect.
static func staged_keys() -> Array:
	var st := _staged()
	var vals := _values()
	var out := []
	for k in st:
		# Only graphics are staged; other options change at once and the copy's
		# old values for them must never be put back.
		if String(k).begins_with("graphics/") and st[k] != vals.get(k):
			out.append(k)
	return out


## Put every staged value in effect; returns the "section/key" names that changed.
static func apply_staged(persist := true) -> Array:
	var keys := staged_keys()
	var st := _staged()
	var vals := _values()
	for k in keys:
		vals[k] = st[k]
	discard_staged()
	if persist and not keys.is_empty():
		save()
	return keys


static func discard_staged() -> void:
	if Engine.has_meta(STAGED_META):
		Engine.remove_meta(STAGED_META)


## What the menu shows: the staged value if one waits, else the one in effect.
static func shown_value(section: String, key: String) -> Variant:
	var st := _staged()
	var k := "%s/%s" % [section, key]
	return st[k] if section == "graphics" and st.has(k) else get_value(section, key)


## Write every option to the settings file (keeping Units and HUD size).
static func save() -> void:
	var cf := ConfigFile.new()
	cf.load(Units.SETTINGS_PATH)
	var vals := _values()
	for o in OPTIONS:
		cf.set_value(o[0], o[1], vals["%s/%s" % [o[0], o[1]]])
	cf.save(Units.SETTINGS_PATH)


## Choose a graphics preset: sets every value it holds.
static func use_preset(p: int, persist := true) -> void:
	if p < 0 or p >= PRESETS.size():
		return
	_preset_in(_values(), p)
	if persist:
		save()


static func _preset_in(vals: Dictionary, p: int) -> void:
	if p < 0 or p >= PRESETS.size():
		return
	for k in PRESETS[p]:
		vals["graphics/%s" % k] = PRESETS[p][k]
	vals["graphics/preset"] = p


## The preset in effect (shown: the one the menu shows, staged changes included).
static func preset_name(shown := false) -> String:
	var p := int(shown_value("graphics", "preset") if shown else get_value("graphics", "preset"))
	return PRESET_NAMES[p] if p >= 0 and p < PRESET_NAMES.size() else "Custom"


## Back to every default (tests use this with persist = false).
static func reset(persist := true) -> void:
	discard_staged()
	var vals := _values()
	for o in OPTIONS:
		vals["%s/%s" % [o[0], o[1]]] = o[2]
	if persist:
		save()


## The text a value shows in the menu: "80%", "160 m", "On", "4x".
## shown: the value the menu shows, staged changes included.
static func value_text(section: String, key: String, shown := false) -> String:
	var v: Variant = shown_value(section, key) if shown else get_value(section, key)
	match "%s/%s" % [section, key]:
		"graphics/preset":
			return preset_name(shown)
		"graphics/grass_m":
			return "Off" if float(v) <= 0.0 else Units.length(float(v), 0)
		"graphics/view_m", "graphics/shadow_m", "graphics/tree_m", "graphics/animal_m", "graphics/grass_detail_m":
			return Units.length(float(v), 0)
		"graphics/msaa":
			return "Off" if int(v) == 0 else "%dx" % int(v)
		"graphics/render_scale", "sound/master", "sound/effects", "sound/footsteps", "sound/ambient", "sound/wind", "sound/animals", "sound/music", "accessibility/mouse_sens", "accessibility/message_s":
			return "%d%%" % int(v)
		"accessibility/text_size", "accessibility/camera_motion":
			return "%d%%" % int(v)
		"accessibility/outline_colours":
			return str(OutlineColours.named(str(v))["label"])
		"graphics/fov":
			return "%d° (%d° wide)" % [int(v), roundi(fov_wide(float(v), screen_aspect()))]
		"graphics/window":
			return String(v).capitalize()
		"accessibility/menu_look":
			return "Parchment" if String(v) == "parchment" else "Dark leather"
		"graphics/scaling_mode":
			return "FSR" if String(v) == "fsr" else "Bilinear"
		"graphics/max_fps":
			return "Off" if int(v) == 0 else "%d fps" % int(v)
		"graphics/frame_target":
			return "%d fps" % int(v)
		"gameplay/autosave_min":
			return "Off" if int(v) == 0 else "Every %d min" % int(v)
	if typeof(v) == TYPE_BOOL:
		return "On" if v else "Off"
	return str(v)


# --- sound -------------------------------------------------------------------

## Linear 0-100 to decibels (0 is silent).
static func volume_db(pct: float) -> float:
	return -80.0 if pct <= 0.0 else linear_to_db(pct / 100.0)


## Make the Effects, Footsteps, Ambient, Animals and Music buses if they're missing, then set every
## bus volume from the settings. `focused` false mutes all when the window is
## in the background and that option is on.
static func apply_audio(focused := true) -> void:
	for nm in [BUS_EFFECTS, BUS_FOOTSTEPS, BUS_AMBIENT, BUS_WIND, BUS_ANIMALS, BUS_MUSIC]:
		if AudioServer.get_bus_index(nm) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, nm)
			AudioServer.set_bus_send(i, "Master")
	var mute := not focused and bool(get_value("sound", "mute_unfocused"))
	AudioServer.set_bus_volume_db(0, volume_db(float(get_value("sound", "master"))))
	AudioServer.set_bus_mute(0, mute)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS_EFFECTS), volume_db(float(get_value("sound", "effects"))))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS_FOOTSTEPS), volume_db(float(get_value("sound", "footsteps"))))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS_AMBIENT), volume_db(float(get_value("sound", "ambient"))))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS_WIND), volume_db(float(get_value("sound", "wind"))))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS_ANIMALS), volume_db(float(get_value("sound", "animals"))))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS_MUSIC), volume_db(float(get_value("sound", "music"))))


# --- graphics (the window part; main applies the rest to its scene) --------------

static func apply_window(w: Window) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(get_value("graphics", "vsync")) else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(get_value("graphics", "max_fps"))
	if w == null or DisplayServer.get_name() == "headless":
		return
	match String(get_value("graphics", "window")):
		"fullscreen":
			w.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
		"borderless":
			w.mode = Window.MODE_FULLSCREEN
		_:
			if w.mode == Window.MODE_FULLSCREEN or w.mode == Window.MODE_EXCLUSIVE_FULLSCREEN:
				w.mode = Window.MODE_WINDOWED
			UiScale.fit_window(w)


## The viewport's 3D scaling mode for an Upscaling choice ("fsr" or "bilinear").
## FSR 1.0 needs the Forward+ or Mobile renderer; Godot itself falls back to
## bilinear where it isn't there (the Compatibility renderer, headless runs).
static func scaling_mode_for(choice: String) -> Viewport.Scaling3DMode:
	return Viewport.SCALING_3D_MODE_FSR if choice == "fsr" else Viewport.SCALING_3D_MODE_BILINEAR


static func msaa_mode(x: int) -> Viewport.MSAA:
	match x:
		2:
			return Viewport.MSAA_2X
		4:
			return Viewport.MSAA_4X
		8:
			return Viewport.MSAA_8X
	return Viewport.MSAA_DISABLED


## The field of view slider is the camera's vertical angle (Godot keeps the
## height, so a wider screen sees more to the sides). How wide that is across
## a screen of `aspect` (width / height): 75° is 108° on 16:9, 122° on 21:9.
static func fov_wide(v_deg: float, aspect: float) -> float:
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(v_deg) * 0.5) * aspect))


## The game window's width / height (16:9 when there is no window).
static func screen_aspect() -> float:
	if DisplayServer.get_name() == "headless":
		return 16.0 / 9.0
	var sz := DisplayServer.window_get_size()
	return 16.0 / 9.0 if sz.y <= 0 else float(sz.x) / float(sz.y)


# --- accessibility and gameplay ------------------------------------------------

## Mouse look scale (1.0 = the old fixed sensitivity).
static func mouse_scale() -> float:
	return float(get_value("accessibility", "mouse_sens")) / 100.0


static func invert_y() -> bool:
	return bool(get_value("accessibility", "invert_y"))


## Whether held work is switched on and off by a press instead (HoldToggle).
static func hold_toggle() -> bool:
	return bool(get_value("accessibility", "hold_toggle"))


## How much the view moves by itself, 0 to 1 (Block, 2026-12-28, for players
## who get motion sick). Every effect that turns, dips, bobs or widens the
## camera without the player asking multiplies itself by this.
static func camera_motion() -> float:
	return float(get_value("accessibility", "camera_motion")) / 100.0


## HUD width (asked for by Block, 2026-12-19, widescreen): on a screen wider
## than the chosen shape, the panels that sit at the left and right edges
## (clock, meters, messages, minimap, tips, captions) keep inside a centred
## box that shape wide, so they stay near where you look. 0 = full width.
static func hud_aspect() -> float:
	match String(get_value("accessibility", "hud_width")):
		"21:9":
			return 21.0 / 9.0
		"16:9":
			return 16.0 / 9.0
	return 0.0


## How far in from each side the edge panels sit on a screen `vs` big.
static func hud_inset(vs: Vector2) -> float:
	var a := hud_aspect()
	if a <= 0.0:
		return 0.0
	return maxf(0.0, roundf((vs.x - vs.y * a) * 0.5))


## How long HUD messages stay, as a multiplier.
static func message_mult() -> float:
	return float(get_value("accessibility", "message_s")) / 100.0


## Autosave interval in seconds (0 = off).
static func autosave_s() -> float:
	return float(get_value("gameplay", "autosave_min")) * 60.0
