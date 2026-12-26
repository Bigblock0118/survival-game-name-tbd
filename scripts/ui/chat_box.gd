class_name ChatBox
extends Control
## The co-op text chat on screen (Chat; asked for by Block, 2026-12-23):
## lines at the bottom left, beside the hotbar, with the sender's name; each
## stays SHOW_S and then fades while the chat is shut. T opens the chat line
## (question 3230; main's `_open_chat`, online only): Enter sends, Esc shuts
## it, and while it is open the whole history shows on a leather plate and
## scrolls back with Page Up/Down or the mouse wheel. Typing never moves the
## player: main turns the player's input off while it is open, and the
## typed keys go to the line, not to the game's keys.
##
## Typed commands work on this screen only and are never sent: /mute Name
## hides that player's lines here for the session, /unmute Name shows them
## again (question 3233: a mute, no word filter), /help says how it works.
## Nothing is saved (question 3231).

signal opened
signal closed

## How long a line shows while the chat is shut, and its fade at the end.
const SHOW_S := 12.0
const FADE_S := 2.0
## Lines shown while the chat is shut, and kept for scrolling back.
const SHOWN_SHUT := 6
const HISTORY := 100
const WIDTH := 520.0
const MIN_WIDTH := 260.0
const OPEN_HEIGHT := 260.0
const FONT_SIZE := 14
const NAME_COLOR := "e8b25a"
const TEXT_COLOR := "f2ece0"
const SYSTEM_COLOR := "d8c38a"
const NOTE_COLOR := "b8b0a0"

## The local player (main sets it when a co-op client joins).
var pid: int:
	get:
		return authority.ui_pid if authority != null else 0
var authority: GameAuthority
## The HUD whose bottom left corner it sits in (HUD.chat_rect, chat_height).
var hud: HUD
## Each line: {"pid", "name", "text", "age"}; pid 0 is a system line, -1 a
## note for this screen only.
var lines: Array = []
## Lower-case names muted on this screen.
var muted := {}
var _open := false
var _back: PanelContainer
var _log: RichTextLabel
var _line: LineEdit
var _dirty := true
var _shown_alpha := []   # the alpha each shown line was drawn at (redraw only when it changes)


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)   # not set_anchors_preset alone (emote wheel, 2026-12-21)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS   # the host can talk while the world is paused
	_back = PanelContainer.new()
	_back.add_theme_stylebox_override("panel", HUD.panel_style())
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.visible = false
	add_child(_back)
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_active = false
	_log.scroll_following = true
	_log.fit_content = true
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log.add_theme_font_size_override("normal_font_size", FONT_SIZE)
	_log.add_theme_font_size_override("italics_font_size", FONT_SIZE)
	_log.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_log.add_theme_constant_override("outline_size", 4)
	add_child(_log)
	_line = LineEdit.new()
	_line.max_length = Chat.MAX_CHARS
	_line.placeholder_text = "Say something to everyone (Enter sends, Esc closes)"
	_line.add_theme_font_size_override("font_size", FONT_SIZE)
	_line.context_menu_enabled = false
	_line.visible = false
	_line.text_submitted.connect(_submit)
	add_child(_line)


func setup(a: GameAuthority, h: HUD) -> void:
	authority = a
	hud = h
	ShotPrivacy.mark(self)   # chat is left out of bug report screenshots
	if not a.chat_said.is_connected(add_line):
		a.chat_said.connect(add_line)


func is_open() -> bool:
	return _open


## Open the chat line: the history shows whole and the line takes the keys.
func open() -> void:
	if _open:
		_line.grab_focus()
		return
	_open = true
	_line.text = ""
	_line.visible = true
	_back.visible = true
	_log.fit_content = false
	_log.scroll_active = true
	_log.mouse_filter = Control.MOUSE_FILTER_STOP
	_dirty = true
	_place()
	_line.grab_focus()
	opened.emit()


func close() -> void:
	if not _open:
		return
	_open = false
	_line.release_focus()
	_line.visible = false
	_back.visible = false
	_log.fit_content = true
	_log.scroll_active = false
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dirty = true
	closed.emit()


## A line said through the authority (Chat.request, a join or a leave), or a
## note for this screen only (pid -1).
func add_line(from_pid: int, p_name: String, text: String) -> void:
	if text == "":
		return
	lines.append({"pid": from_pid, "name": p_name, "text": text, "age": 0.0})
	while lines.size() > HISTORY:
		lines.pop_front()
	_dirty = true


func note(text: String) -> void:
	add_line(-1, "", text)


## The host's answer to a line this client sent (main passes it on from
## NetSession.result_arrived): say why it wasn't sent.
func on_result(method: String, res: Dictionary) -> void:
	if method == "request_chat":
		note(Chat.refusal_text(res))


func _submit(typed: String) -> void:
	var cmd := Chat.command(typed)
	if not cmd.is_empty():
		_command(str(cmd[0]), str(cmd[1]))
	elif Chat.clean(Chat.outgoing(typed)) != "" and authority != null:
		var res := authority.request_chat(pid, Chat.outgoing(typed))
		if not res.get("pending", false):
			note(Chat.refusal_text(res))
	close()


func _command(cmd: String, arg: String) -> void:
	match cmd:
		"mute", "unmute":
			if arg == "":
				note("Muted: %s." % (", ".join(PackedStringArray(muted.values())) if not muted.is_empty() else "nobody"))
				return
			var who := _known_name(arg)
			if who == "":
				note("No player called %s." % arg)
			elif cmd == "mute" and _is_me(who):
				note("You can't mute yourself.")
			elif cmd == "mute":
				muted[who.to_lower()] = who
				note("%s is muted on your screen (/unmute %s shows them again)." % [who, who])
			else:
				muted.erase(who.to_lower())
				note("%s is no longer muted." % who)
			_dirty = true
		_:
			note(Chat.help_text())


## The name of a player in this world (here or away) that matches, any case.
func _known_name(typed: String) -> String:
	if authority == null:
		return ""
	var want := typed.strip_edges().to_lower()
	for group in [authority.players, authority.away]:
		for id in group:
			var n := Chat.name_of(authority, int(id)) if authority.players.has(id) else str((group[id] as Dictionary).get("name", ""))
			if n.to_lower() == want:
				return n
	return ""


func _is_me(who: String) -> bool:
	return authority != null and authority.players.has(pid) and Chat.name_of(authority, pid).to_lower() == who.to_lower()


func is_muted(p_name: String) -> bool:
	return p_name != "" and muted.has(p_name.to_lower())


func _input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventKey and event.pressed:
		var k: int = (event as InputEventKey).keycode
		if k == KEY_ESCAPE:
			close()
			get_viewport().set_input_as_handled()
		elif k == KEY_PAGEUP or k == KEY_PAGEDOWN:
			_scroll(-1 if k == KEY_PAGEUP else 1, OPEN_HEIGHT * 0.8)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		var b: int = (event as InputEventMouseButton).button_index
		if b == MOUSE_BUTTON_WHEEL_UP or b == MOUSE_BUTTON_WHEEL_DOWN:
			_scroll(-1 if b == MOUSE_BUTTON_WHEEL_UP else 1, 40.0)
			get_viewport().set_input_as_handled()


func _scroll(dir: int, px: float) -> void:
	var bar := _log.get_v_scroll_bar()
	bar.value = clampf(bar.value + dir * px, bar.min_value, bar.max_value)


func _process(delta: float) -> void:
	for l in lines:
		l["age"] = float(l["age"]) + delta
	var alphas := _alphas()
	if _dirty or alphas != _shown_alpha:
		_dirty = false
		_shown_alpha = alphas
		_log.text = _bbcode(alphas)
	_place()


## The lines to draw and how strongly: all of them while open, else the last
## few still young enough, fading out over FADE_S.
func _visible_lines() -> Array:
	var out := []
	for l in lines:
		if not is_muted(str(l["name"])):
			out.append(l)
	if _open:
		return out
	var young := []
	for l in out:
		if float(l["age"]) < SHOW_S:
			young.append(l)
	return young.slice(maxi(0, young.size() - SHOWN_SHUT))


func _alphas() -> Array:
	var out := []
	for l in _visible_lines():
		var a := 1.0 if _open else clampf((SHOW_S - float(l["age"])) / FADE_S, 0.0, 1.0)
		out.append(snappedf(a, 0.05))
	return out


func _bbcode(alphas: Array) -> String:
	var shown := _visible_lines()
	var rows: Array[String] = []
	for i in shown.size():
		var l: Dictionary = shown[i]
		var a := int(round(float(alphas[i]) * 255.0))
		var aa := "%02x" % a
		var ol := "[outline_color=#000000%02x]" % int(round(a * 0.85))
		var text := esc(str(l["text"]))
		var row: String
		match int(l["pid"]):
			0:
				row = "[color=#%s%s][i]%s[/i][/color]" % [SYSTEM_COLOR, aa, text]
			-1:
				row = "[color=#%s%s]%s[/color]" % [NOTE_COLOR, aa, text]
			_:
				row = "[color=#%s%s]%s:[/color] [color=#%s%s]%s[/color]" % [NAME_COLOR, aa, esc(str(l["name"])), TEXT_COLOR, aa, text]
		rows.append(ol + row + "[/outline_color]")
	return "\n".join(rows)


## A player's words shown as they typed them: no BBCode of theirs is read.
static func esc(s: String) -> String:
	return s.replace("[", "[lb]")


## Bottom left, beside the hotbar (HUD.chat_rect); tells the HUD how tall it
## is so the messages sit above it.
func _place() -> void:
	var r := Rect2(14.0, get_viewport_rect().size.y - 12.0, WIDTH, 0.0)
	if hud != null and hud.chat_rect.size.x > 0.0:
		r = hud.chat_rect
	var w := clampf(r.size.x, MIN_WIDTH, WIDTH)
	var bottom := r.position.y
	var used := 0.0
	if _open:
		var lh := _line.get_combined_minimum_size().y
		_line.position = Vector2(r.position.x, bottom - lh)
		_line.size = Vector2(w, lh)
		_back.position = Vector2(r.position.x - 6.0, bottom - lh - 8.0 - OPEN_HEIGHT - 6.0)
		_back.size = Vector2(w + 12.0, OPEN_HEIGHT + 12.0)
		_log.position = Vector2(r.position.x, bottom - lh - 8.0 - OPEN_HEIGHT)
		_log.size = Vector2(w, OPEN_HEIGHT)
		used = lh + 8.0 + OPEN_HEIGHT + 6.0
	elif _shown_alpha.is_empty():
		_log.visible = false
	else:
		_log.visible = true
		_log.size = Vector2(w, 0.0)
		var h := _log.get_content_height()
		_log.size = Vector2(w, h)
		_log.position = Vector2(r.position.x, bottom - h)
		used = h
	if _open:
		_log.visible = true
	if hud != null:
		hud.chat_height = used
