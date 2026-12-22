class_name CoopPanel
extends PanelContainer
## Co-op menu (Esc → Co-op..., M6 playtest): host this game for others on
## the LAN or over a forwarded port, or join someone's game by address. Joining
## restarts into the host's world; the host keeps playing their own. Shows
## who is connected. The networking itself is NetSession.

signal host_requested(port: int, player_name: String)
signal join_requested(address: String, port: int, player_name: String)
signal leave_requested
signal closed

var net: NetSession
var _name: LineEdit
var _address: LineEdit
var _port: SpinBox
var _host_btn: Button
var _join_btn: Button
var _leave_btn: Button
var _who: Label
var _state: Label
var _accum := 0.0


func setup(n: NetSession, launch: Dictionary) -> void:
	net = n
	add_theme_stylebox_override("panel", HUD.panel_style(Color(0.07, 0.07, 0.06, 0.94)))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.custom_minimum_size = Vector2(420, 0)
	add_child(box)
	var title := Label.new()
	title.text = "Co-op (playtest)"
	title.add_theme_font_size_override("font_size", 20)
	box.add_child(title)
	_name = _row(box, "Your name", str(launch.get("name", "Player")))
	_name.max_length = 24
	_address = _row(box, "Host address", str(launch.get("address", "127.0.0.1")))
	var prow := HBoxContainer.new()
	box.add_child(prow)
	var pl := Label.new()
	pl.text = "Port"
	pl.custom_minimum_size = Vector2(120, 0)
	prow.add_child(pl)
	_port = SpinBox.new()
	_port.min_value = 1024
	_port.max_value = 65535
	_port.value = int(launch.get("port", NetSession.DEFAULT_PORT))
	prow.add_child(_port)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 8)
	box.add_child(brow)
	_host_btn = Button.new()
	_host_btn.text = "Host this game"
	_host_btn.pressed.connect(func(): host_requested.emit(net.net_port, _clean_name()))
	brow.add_child(_host_btn)
	_join_btn = Button.new()
	_join_btn.text = "Join"
	_join_btn.pressed.connect(func(): join_requested.emit(_address.text.strip_edges(), net.net_port, _clean_name()))
	brow.add_child(_join_btn)
	_leave_btn = Button.new()
	_leave_btn.pressed.connect(func(): leave_requested.emit())
	brow.add_child(_leave_btn)
	_state = Label.new()
	_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_state.add_theme_font_size_override("font_size", 13)
	box.add_child(_state)
	_who = Label.new()
	_who.add_theme_font_size_override("font_size", 13)
	box.add_child(_who)
	var hint := Label.new()
	hint.text = "Joining loads the host's world (your solo game is not saved first: F5 before you join).\nThe host's game is the save: it autosaves with everyone in it (Options → Gameplay sets how often).\nEsc closes"
	hint.add_theme_font_size_override("font_size", 12)
	hint.modulate = Color(1, 1, 1, 0.65)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hint)
	visible = false


func _row(box: VBoxContainer, label: String, value: String) -> LineEdit:
	var row := HBoxContainer.new()
	box.add_child(row)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(120, 0)
	row.add_child(l)
	var e := LineEdit.new()
	e.text = value
	e.custom_minimum_size = Vector2(260, 0)
	row.add_child(e)
	return e


func _clean_name() -> String:
	var n := _name.text.strip_edges()
	return n if n != "" else "Player"


func open() -> void:
	refresh()
	visible = true
	_center()


## Centre on screen, like the other panels. (It used to set a fixed offset
## from a centre anchor after it was already in the tree, which put it off the
## top-left corner instead: M6 playtest bug.)
func _center() -> void:
	size = get_combined_minimum_size()
	position = ((get_viewport_rect().size - size) * 0.5).round()


func close() -> void:
	visible = false
	closed.emit()


func _process(delta: float) -> void:
	if not visible:
		return
	_accum += delta
	if _accum >= 0.5:
		_accum = 0.0
		refresh()


func refresh() -> void:
	var online := net.online()
	_host_btn.disabled = online
	_join_btn.disabled = online
	_leave_btn.visible = online
	_leave_btn.text = "Leave" if net.is_client() else "Stop hosting"
	if not online:
		_state.text = "Playing solo."
	elif net.is_client():
		_state.text = "Joined as player %d." % net.local_pid
	else:
		_state.text = "Hosting on UDP port %d: %d connected (up to %d)." % [net.net_port, net.client_count(), NetSession.MAX_CLIENTS]
		if not net.lan_addresses.is_empty():
			_state.text += "\nYour address on your home network: %s. Over the internet, players use your public IP and UDP port %d must be forwarded on your router to this PC." % [" or ".join(net.lan_addresses), net.net_port]
	var names := PackedStringArray()
	if online:
		for r in net.roster():
			names.append("  %s%s" % [r[1], "  (you)" if r[0] == net.local_pid else ""])
	_who.text = ("Players:\n" + "\n".join(names)) if not names.is_empty() else ""
	if visible:
		_center()
