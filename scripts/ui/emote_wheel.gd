class_name EmoteWheel
extends Control
## The emote wheel (co-op emotes, Emotes; asked for by Block, 2026-12-18):
## hold B and it opens round the crosshair; move the mouse toward an emote
## and let go of B to do it, or press its number. Letting go in the middle,
## or Esc, does nothing. The camera stays still while it is open. Reads only
## the emote list: the pick goes out through `picked` (main hands it to the
## player, which calls GameAuthority.request_emote).

signal picked(id: String)

const RADIUS := 170.0
const INNER := 46.0        # the middle: letting go here cancels
const REACH := 120.0       # how far the pointer can drift from the middle

## Callable() -> bool: whether the wheel may open now (main: no panel or menu
## open, mouse captured, the player awake).
var can_open: Callable
var _open := false
var _aim := Vector2.ZERO
var _sel := -1


func _ready() -> void:
	# Anchors AND offsets: `set_anchors_preset` alone keeps the rect the control
	# has now (nothing yet), so a wheel added when the window was another size
	# stayed off-centre, towards the top left, once the UI scale grew the view
	# (Block's 5160x2161 screen, 2026-12-21).
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = _open


func is_open() -> bool:
	return _open


func selected_id() -> String:
	var list := Emotes.all()
	return str((list[_sel] as Dictionary)["id"]) if _sel >= 0 and _sel < list.size() else ""


## Which of `n` wedges (clockwise from the top) the pointer offset `v` is in,
## or -1 in the middle.
static func pick_at(v: Vector2, n: int, dead := INNER) -> int:
	if n <= 0 or v.length() < dead:
		return -1
	var ang := atan2(v.x, -v.y)   # 0 straight up, clockwise (screen y points down)
	return posmod(int(round(ang / (TAU / float(n)))), n)


func open() -> void:
	_open = true
	_aim = Vector2.ZERO
	_sel = -1
	visible = true
	queue_redraw()


## Close it; the emote pointed at is sent out unless `cancel`.
func close(cancel := false) -> void:
	if not _open:
		return
	var id := "" if cancel else selected_id()
	_open = false
	visible = _open
	if id != "":
		picked.emit(id)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_B and not event.echo:
		if event.pressed and not _open and (not can_open.is_valid() or bool(can_open.call())):
			open()
			get_viewport().set_input_as_handled()
		elif not event.pressed and _open:
			close()
			get_viewport().set_input_as_handled()
		return
	if not _open:
		return
	if event is InputEventMouseMotion:
		_aim = (_aim + (event as InputEventMouseMotion).relative).limit_length(REACH)
		var s := pick_at(_aim, Emotes.all().size())
		if s != _sel:
			_sel = s
			queue_redraw()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			close()
		elif (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
			close(true)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var k: int = (event as InputEventKey).keycode
		if k >= KEY_1 and k <= KEY_9 and k - KEY_1 < Emotes.all().size():
			_sel = k - KEY_1
			close()
		elif k == KEY_ESCAPE:
			close(true)
		get_viewport().set_input_as_handled()


func _draw() -> void:
	if not _open:
		return
	var list := Emotes.all()
	var n := list.size()
	if n == 0:
		return
	var c := size * 0.5
	var font := get_theme_default_font()   # the root Theme's (UiStyle)
	draw_circle(c, RADIUS, UiStyle.LEATHER)
	draw_arc(c, RADIUS, 0.0, TAU, 64, UiStyle.LEATHER_EDGE, 3.0, true)
	var wedge := TAU / float(n)
	for i in n:
		# Wedge i is centred straight up for i = 0, clockwise after.
		var mid := -PI * 0.5 + wedge * float(i)
		if i == _sel:
			var pts := PackedVector2Array()
			for j in 13:
				var a := mid - wedge * 0.5 + wedge * float(j) / 12.0
				pts.append(c + Vector2(cos(a), sin(a)) * (RADIUS - 4.0))
			for j in 13:
				var a2 := mid + wedge * 0.5 - wedge * float(j) / 12.0
				pts.append(c + Vector2(cos(a2), sin(a2)) * (INNER + 2.0))
			draw_colored_polygon(pts, Color(UiStyle.ACCENT, 0.32))
		var edge := mid - wedge * 0.5
		draw_line(c + Vector2(cos(edge), sin(edge)) * INNER, c + Vector2(cos(edge), sin(edge)) * RADIUS,
			Color(UiStyle.LEATHER_EDGE, 0.7), 1.5, true)
		var at := c + Vector2(cos(mid), sin(mid)) * (RADIUS + INNER) * 0.5
		var label := str((list[i] as Dictionary)["name"])
		var col := UiStyle.ACCENT if i == _sel else UiStyle.TEXT
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		draw_string(font, at + Vector2(-w * 0.5, 4.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, col)
		var num := str(i + 1)
		var nw := font.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(font, at + Vector2(-nw * 0.5, 20.0), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiStyle.TEXT_DIM)
	draw_arc(c, INNER, 0.0, TAU, 40, UiStyle.LEATHER_EDGE, 2.0, true)
	var hint := "Cancel" if _sel < 0 else ""
	var hw := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string(font, c + Vector2(-hw * 0.5, 22.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiStyle.TEXT_DIM)
	# Which way the pointer leans, inside the middle ring.
	draw_circle(c + _aim.limit_length(INNER - 10.0), 4.0, UiStyle.ACCENT)
