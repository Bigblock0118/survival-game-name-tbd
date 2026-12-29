class_name LoadingScreen
extends CanvasLayer
## The screen for loading into a world (asked for by Kyle, 2026-12-22: "like
## the main menu"): the main menu's burning campfire and logo, the world's
## name, what is being made, an ember-lit bar that fills as it goes, and a
## tip that changes every few seconds.
##
## Loading holds the main thread, so Controls can't redraw themselves. The
## screen paints straight onto its canvas items (`_paint`) and has the engine
## draw a frame whenever LoadProgress says one is due, from inside the
## loading loops. Between them (waiting for a co-op host, fading out) it
## paints from `_process` like anything else.
##
## The start screen opens it over the whole window and main takes it over
## (`take`), so the fire keeps burning through the change of scene.

signal cancelled   # Esc while waiting for a co-op host

const NODE := "LoadingScreen"
const TIP_S := 9.0          # how long a tip stays
const TIP_FADE_S := 0.6
const FADE_S := 0.7         # fading out into the world
const SETTLE_FRAMES := 3    # frames the world is drawn under the screen first: the first ones are long
const BAR_W := 620.0
const BAR_H := 14.0
const SPARKS := 16

## What each stage of a load says, and its weight (about its seconds on a
## 4-core machine; only their proportions matter).
const STAGES := {
	"land": ["Shaping the land", 11.5],
	"things": ["Scattering sticks and stones", 0.7],
	"around": ["Raising the hills around you", 3.0],   # nothing more at a start (the view's land is made in "land"); the land at an F6 jump
	"ground": ["Laying the ground", 3.3],
	"models": ["Growing the trees and plants", 3.2],
	"views": ["Filling the woods", 0.9],
	"guide": ["Opening the field guide", 2.8],
	"save": ["Remembering where you left off", 4.0],
	"host": ["Walking into the host's world", 10.0],
	"camp": ["Lighting the fire", 1.5],
}
const START := ["land", "things", "around", "ground", "models", "views", "guide"]
const RELOAD := ["save", "camp"]   # Load last save, with the world already running

## True of the game as it is: check a tip when its mechanic changes.
const TIPS: Array[String] = [
	"Nights are close to freezing. Light a fire before dark and sleep beside it.",
	"Sticks lie under trees, cobbles along stream banks. Strike a granite, quartzite or basalt cobble on rock to make a hammerstone.",
	"Look for chert stones on stream banks and gravel bars. Wet chert glints.",
	"Boil pond water before drinking it. Water from springs and running streams is safer.",
	"Look at something and press I to think about what you could use it for.",
	"Press G to open the field guide. Its first page is your journal.",
	"Shift+right-click to lay a material on a rock or stump, then press E on it to choose what to make.",
	"Knap on a stone surface and carve on a wooden one for the best results.",
	"Before your first strike, right-click to move the outline so it misses any flaws in the material.",
	"Leave nettle stalks on the ground for a day to ret before twisting them into cordage.",
	"Meat keeps much longer if you smoke it over a fire or dry it on a rack.",
	"You can always pick things up, but a heavy load slows you down.",
	"Follow water downhill and you will reach a lake or the sea.",
	"Wet clothes make you cold. Dry off by a fire before you head out again.",
	"Fire burns. Don't stand in the flames.",
	"The more you practise something, the better you get. You keep your skills when you die.",
]

var title := ""      # the world's name, or the host being joined
var detail := ""     # a line under it: the date in the world, time played
var note := ""       # said instead of the stage's words (co-op)
var stage := ""
var share := -1.0    # 0..1, below 0 when there's nothing to measure (waiting for a host)
var can_cancel := false
var frames_drawn := 0   # frames asked for from inside a load (tests)

var _root: Control
var _video: VideoStreamPlayer = null
var _still: Texture2D
var _logo: Texture2D
var _shade: Texture2D
var _glow: Texture2D
var _coals: Texture2D   # the bar's fill, dull red to bright at the burning end
var _font: Font
var _head: Font
var _back := RID()    # the picture and its shading
var _front := RID()   # the words
var _embers := RID()  # the bar and its sparks
var _words_key := []  # what the words were last painted from: shaping text is the dear part, so only when it changes
var _t := 0.0         # seconds the screen has been up
var _pan_t := 0.0     # where the menu's slow camera pan had got to
var _last_us := 0
var _shown := 0.0     # the bar as drawn: it glides after `share`
var _tip0 := 0
var _leaving := -1.0
var _settle := 0


## Open the screen under `parent` (the root window from the start screen, so
## it lives through the change of scene). `pan_t` and `video_at` carry on
## from the menu's picture.
static func open(parent: Node, p_title := "", p_detail := "", pan_t := 0.0, video_at := 0.0) -> LoadingScreen:
	var s := LoadingScreen.new()
	s.title = p_title
	s.detail = p_detail
	s._pan_t = pan_t
	parent.add_child(s)
	if s._video != null and video_at > 0.0:
		s._video.stream_position = video_at
	s._paint()
	return s


## The screen the start screen left open, or a new one under `parent`.
static func take(parent: Node, p_title := "", p_detail := "") -> LoadingScreen:
	var s := parent.get_tree().root.get_node_or_null(NODE) as LoadingScreen
	return s if s != null and s._leaving < 0.0 else open(parent, p_title, p_detail)


## Stage ids as LoadProgress wants them: [[id, weight], ...].
static func stages(ids: Array) -> Array:
	var out: Array = []
	for id in ids:
		out.append([id, STAGES[id][1]])
	return out


func _init() -> void:
	name = NODE
	layer = 100   # over the HUD and every panel
	process_mode = Node.PROCESS_MODE_ALWAYS
	_tip0 = randi() % TIPS.size()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)


func _ready() -> void:
	_font = UiStyle.font()
	_head = UiStyle.heading_font()
	if ResourceLoader.exists(StartMenu.TITLE_ART):
		_still = load(StartMenu.TITLE_ART)
	if ResourceLoader.exists(StartMenu.TITLE_LOGO):
		_logo = load(StartMenu.TITLE_LOGO)
	_shade = StartMenu.shade_texture()
	_glow = _glow_texture()
	_coals = _coals_texture()
	# The video only decodes: its picture is painted with the rest.
	if ResourceLoader.exists(StartMenu.TITLE_VIDEO) and DisplayServer.get_name() != "headless":
		_video = VideoStreamPlayer.new()
		_video.stream = load(StartMenu.TITLE_VIDEO)
		_video.loop = true
		_video.modulate.a = 0.0
		_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_video)
		_video.play()
	_back = RenderingServer.canvas_item_create()
	_front = RenderingServer.canvas_item_create()
	_embers = RenderingServer.canvas_item_create()
	for item in [_back, _front, _embers]:
		RenderingServer.canvas_item_set_parent(item, _root.get_canvas_item())
	_last_us = Time.get_ticks_usec()


func _exit_tree() -> void:
	for item in [_back, _front, _embers]:
		if item.is_valid():
			RenderingServer.free_rid(item)
	_back = RID()
	_front = RID()
	_embers = RID()


## Start (or go on) following a load (LoadProgress): the world's 3D view isn't drawn
## until `finish`, so a frame costs only this picture.
func follow(stage_ids: Array) -> void:
	get_tree().root.disable_3d = true
	note = ""
	can_cancel = false
	share = 0.0
	_shown = 0.0
	LoadProgress.begin(stages(stage_ids), _progress)


func _progress(id: String, f: float) -> void:
	stage = id
	share = f
	draw_now()


## Paint and show a frame now, in the middle of whatever the main thread is
## doing, and answer the window system so the window isn't taken for hung.
## Keys and clicks made meanwhile are dropped.
func draw_now() -> void:
	frames_drawn += 1
	if DisplayServer.get_name() != "headless":
		DisplayServer.force_process_and_drop_events()
		if _video != null:
			_video.notification(NOTIFICATION_INTERNAL_PROCESS)   # the next picture of the fire
	_paint()
	if DisplayServer.get_name() != "headless":
		RenderingServer.force_draw(true, 0.033)


## The load is done, but a co-op host still has to answer: keep the screen up
## with `text`, and let Esc give up.
func wait_for(text: String) -> void:
	LoadProgress.end()
	note = text
	share = -1.0
	can_cancel = true


## Done: let the world draw a few frames underneath, then fade into it.
func finish() -> void:
	LoadProgress.end()
	get_tree().root.disable_3d = false
	can_cancel = false
	if share >= 0.0:
		share = 1.0
		note = "Waking up"
	_leaving = 0.0
	_settle = SETTLE_FRAMES
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE


## Gone at once (back to the start screen).
func drop() -> void:
	LoadProgress.end()
	get_tree().root.disable_3d = false
	name = "LoadingScreenGone"   # `take` must not find it while it waits to be freed
	queue_free()


func _process(delta: float) -> void:
	_paint()
	if _leaving < 0.0:
		return
	if _settle > 0:
		_settle -= 1
		return
	_leaving += minf(delta, 0.05)   # a long first frame must not skip the fade
	var a := 1.0 - smoothstep(0.0, FADE_S, _leaving)
	RenderingServer.canvas_item_set_modulate(_root.get_canvas_item(), Color(1, 1, 1, a))
	if _leaving >= FADE_S:
		queue_free()


func _input(event: InputEvent) -> void:
	if _leaving >= 0.0:
		return
	get_viewport().set_input_as_handled()   # nothing behind the screen hears keys
	if can_cancel and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		can_cancel = false
		cancelled.emit()


## The words above the bar.
func stage_text() -> String:
	if note != "":
		return note
	return str(STAGES[stage][0]) if STAGES.has(stage) else "Loading"


## The tip showing `t` seconds in, and how solid it is (it fades between tips).
static func tip_at(first: int, t: float) -> Array:
	var k := floori(t / TIP_S)
	var into := t - k * TIP_S
	var a := minf(clampf(into / TIP_FADE_S, 0.0, 1.0), clampf((TIP_S - into) / TIP_FADE_S, 0.0, 1.0))
	return [TIPS[(first + k) % TIPS.size()], a]


# --- painting -------------------------------------------------------------------

func _paint() -> void:
	if not _back.is_valid():
		return
	var now := Time.get_ticks_usec()
	var dt := (now - _last_us) / 1e6
	_last_us = now
	_t += dt
	_pan_t += minf(dt, 0.1)   # a pause glides on instead of jumping
	_shown = lerpf(_shown, maxf(share, 0.0), 1.0 - exp(-dt * 6.0))
	var view := _root.get_viewport().get_visible_rect().size
	_paint_back(view)
	_paint_front(view)


func _paint_back(view: Vector2) -> void:
	RenderingServer.canvas_item_clear(_back)
	var all := Rect2(Vector2.ZERO, view)
	RenderingServer.canvas_item_add_rect(_back, all, Color(0.07, 0.06, 0.045))
	var pic: Texture2D = _still
	if _video != null and _video.stream_position > 0.0 and _video.get_video_texture() != null:
		pic = _video.get_video_texture()
	if pic != null and pic.get_height() > 0:
		pic.draw_rect(_back, StartMenu.pan_rect(view, float(pic.get_width()) / pic.get_height(), _pan_t), false)
	_shade.draw_rect(_back, all, false)


func _paint_front(view: Vector2) -> void:
	var u := minf(1.0, view.y / 900.0)   # a low window draws it all smaller
	# From the bottom up: the tip, the bar, what is being made.
	var by := view.y - 104.0 * u
	var bw := minf(BAR_W * u, view.x - 60.0)
	RenderingServer.canvas_item_clear(_embers)
	_paint_bar(Rect2((view.x - bw) * 0.5, by, bw, BAR_H * u), u)
	var words := stage_text()
	if share >= 0.0:
		words += "   %d%%" % roundi(_shown * 100.0)
	else:
		words += ".".repeat(1 + int(_t * 2.0) % 3)
	var tip := tip_at(_tip0, _t)
	var key := [view, title, detail, words, tip, can_cancel, _root.get_viewport().get_oversampling()]
	if key == _words_key:
		return
	_words_key = key
	RenderingServer.canvas_item_clear(_front)
	var y := view.y * 0.07
	if _logo != null:
		var h := StartMenu.LOGO_H * u
		var w := h * _logo.get_width() / _logo.get_height()
		_logo.draw_rect(_front, Rect2((view.x - w) * 0.5, y, w, h), false)
		y += h + 14.0 * u
	else:
		y = _text(_head, StartMenu.game_title(), y, view, 54, u, UiStyle.ACCENT)
	y = _text(_font, "From the Stone Age onward.", y, view, 15, u, UiStyle.TEXT_DIM)
	if title != "":
		y = _text(_head, title, y + 26.0 * u, view, 28, u, UiStyle.TEXT)
	if detail != "":
		_text(_font, detail, y + 2.0 * u, view, 15, u, UiStyle.TEXT_DIM)
	_text(_font, words, by - 32.0 * u, view, 17, u, UiStyle.TEXT)
	if can_cancel:
		_text(_font, PadPrompts.words("Esc goes back to the main menu."), by + 28.0 * u, view, 15, u, UiStyle.TEXT_DIM)
	else:
		_text(_font, PadPrompts.words(str(tip[0])), by + 28.0 * u, view, 16, u, Color(UiStyle.ACCENT, float(tip[1])))


## A line in the middle of the window with its top at `y`; returns the next
## line's top. Long lines wrap.
func _text(f: Font, s: String, y: float, view: Vector2, px: int, u: float, c: Color) -> float:
	var size := maxi(8, roundi(TextSize.px(px) * u))
	var w := view.x - 80.0
	var over := _root.get_viewport().get_oversampling()
	var at := Vector2(40.0, y + f.get_ascent(size))
	f.draw_multiline_string_outline(_front, at, s, HORIZONTAL_ALIGNMENT_CENTER, w, size, -1, maxi(4, size / 4),
		Color(0, 0, 0, 0.8 * c.a), 3, 3, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, over)
	f.draw_multiline_string(_front, at, s, HORIZONTAL_ALIGNMENT_CENTER, w, size, -1, c, 3, 3,
		TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, over)
	return y + f.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_CENTER, w, size).y


## A dark groove that fills with glowing coals; the end that is burning
## flickers and throws sparks. With nothing to measure the glow wanders.
func _paint_bar(r: Rect2, u: float) -> void:
	UiStyle.meter_track().draw(_embers, r)
	var inside := r.grow(-3.0 * u)
	var flick := 0.85 + 0.15 * sin(_t * 11.0) * sin(_t * 7.3 + 1.0)
	var tip_x := inside.position.x + inside.size.x * _shown
	if share < 0.0:
		tip_x = inside.position.x + inside.size.x * (0.5 - 0.5 * cos(_t * 1.6))
	else:
		_coals.draw_rect(_embers, Rect2(inside.position, Vector2(tip_x - inside.position.x, inside.size.y)), false, Color(flick, flick, flick))
	var mid := Vector2(tip_x, inside.get_center().y)
	var g := 110.0 * u * flick
	_glow.draw_rect(_embers, Rect2(mid - Vector2(g, g) * 0.5, Vector2(g, g)), false, Color(1.0, 0.5, 0.15, 0.9))
	for i in SPARKS:
		var life := 0.9 + 0.7 * fposmod(i * 0.618, 1.0)
		var born := _t / life + i * 0.377
		var age := fposmod(born, 1.0)
		var seed_f := fposmod(sin(floorf(born) * 12.99 + i * 78.2) * 43758.5, 1.0)
		var p := mid + Vector2((seed_f - 0.5) * 46.0 * age + sin(_t * 4.0 + i) * 3.0, -age * (30.0 + 60.0 * seed_f)) * u
		var s := (3.8 - 2.0 * age) * u
		RenderingServer.canvas_item_add_rect(_embers, Rect2(p, Vector2(s, s)), Color(1.0, 0.62 - 0.3 * age, 0.2, (1.0 - age) * 0.9))


## The bar's fill: dull red coals, brighter toward the burning end.
static func _coals_texture() -> Texture2D:
	var im := Image.create_empty(128, 8, false, Image.FORMAT_RGBA8)
	for x in 128:
		var k := x / 127.0
		var c := Color(0.38, 0.07, 0.02).lerp(Color(1.0, 0.6, 0.16), k * k)
		for y in 8:
			im.set_pixel(x, y, c.darkened(0.3 * absf(y - 2.5) / 5.5))
	return ImageTexture.create_from_image(im)


## A soft round glow, made once.
static func _glow_texture() -> Texture2D:
	var n := 64
	var im := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(n, n) * 0.5) / (n * 0.5)
			im.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1.0 - d, 0.0, 1.0), 2.2)))
	return ImageTexture.create_from_image(im)
