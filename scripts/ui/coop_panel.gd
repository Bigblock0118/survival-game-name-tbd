class_name CoopPanel
extends PanelContainer
## Co-op menu (Esc → Co-op..., M6 playtest): host this game for others on
## the LAN or over a forwarded port, or join someone's game by address. Joining
## restarts into the host's world; the host keeps playing their own. Shows
## who is connected. The networking itself is NetSession.
##
## Easier joining (Block, questions 2080 to 2082, 2026-12-22): the Host address
## box starts with the last address joined (CoopPrefs), never 127.0.0.1, and
## Join with it empty asks for it; an address typed with its port joins on
## that port (NetSession.join); the "Let my router open the way in for players (UPnP)" switch
## (on by default, remembered) makes hosting ask the router (RouterPort), and
## the panel says what the router answered.
##
## Copy invite (Block, 2026-12-23): while hosting, a button puts a ready to
## send invite on the clipboard (CoopInvite: the address and port to type and
## how to join), and the panel says which address it used. Hosting copies it
## once by itself and says so in a message (`invite_status`; question 2601),
## and the public IP is looked up online when the router gave none
## (InviteMaker, question 2600).
##
## Password (Block, 2026-12-25): typed by the host before Host this game,
## and by a joiner before Join; blank lets anyone join (JoinGuard). It is
## never saved, and the invite only says the game has one.
##
## Steam (trial on Valve's test game; only where SteamLink is on): "Host
## through Steam" picks a session friends are invited into, in place of one
## they join by address, and Invite Steam friend opens Steam's invite window
## or, where its overlay isn't in the game, lists friends here (SteamFriends).
##
## PvP (Kyle, 2026-12-28): "Players can hurt each other (PvP)" is the host's
## switch for this world (Pvp), off by default and saved with the world; a
## joined player sees the host's choice greyed.

signal host_requested(port: int, player_name: String, open_port: bool)
signal join_requested(address: String, port: int, player_name: String)
signal leave_requested
signal closed
## Hosting copied the invite by itself: the line for the HUD's messages.
signal invite_status(text: String)

var net: NetSession
var _name: LineEdit
var _address: LineEdit
var _port: SpinBox
var _upnp: CheckBox
var _pvp: CheckBox
var _password: LineEdit
var _host_btn: Button
var _join_btn: Button
var _leave_btn: Button
var _invite_btn: Button
var _steam_box: CheckBox
var _friend_btn: Button
var _friends: SteamFriends
var _invite_note := ""   # what the last Copy invite used, shown while hosting
## The last invite copied (tests read it; the clipboard has none headless).
var invite_text := ""
## Makes the invite once the router's answer and the public IP are in.
var maker: InviteMaker
var _who: Label
var _state: Label
var _accum := 0.0
var _asked := false   # Join was pressed with no address: the state line says so until one is typed
## Write the switch to the settings file (tests set it false).
var persist := true


func setup(n: NetSession, launch: Dictionary) -> void:
	net = n
	maker = InviteMaker.new()
	maker.process_mode = Node.PROCESS_MODE_ALWAYS
	maker.setup(n)
	maker.made.connect(_on_invite)
	add_child(maker)
	MenuSkin.dress(self, Color(0.07, 0.07, 0.06, 0.94))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.custom_minimum_size = Vector2(420, 0)
	add_child(box)
	box.add_child(UiStyle.title("Co-op (playtest)", "coop"))
	_name = _row(box, "Your name", str(launch.get("name", CoopPrefs.last_name())))
	_name.max_length = 24
	_address = _row(box, "Host address", str(launch.get("address", CoopPrefs.last_address())))
	_address.placeholder_text = "the host's IP address"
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
	_password = _row(box, "Password", "")
	_password.name = "Password"
	_password.secret = true
	_password.max_length = 64
	_password.placeholder_text = "blank: anyone can join"
	_password.tooltip_text = "Hosting: players must type this password to join (blank lets anyone join). Joining: the password the host gave you."
	_upnp = CheckBox.new()
	_upnp.text = "Let my router open the way in for players (UPnP)"
	_upnp.tooltip_text = "When you host, ask your home router to forward the port to this PC, so players over the internet can join without router settings. Many routers allow it; some have it turned off."
	_upnp.button_pressed = bool(launch.get("upnp", CoopPrefs.upnp()))
	_upnp.toggled.connect(func(on: bool): CoopPrefs.set_upnp(on, persist))
	box.add_child(_upnp)
	_steam_box = CheckBox.new()
	_steam_box.name = "SteamHost"
	_steam_box.text = "Host through Steam (invite friends; no address)"
	_steam_box.tooltip_text = "Friends you invite in Steam join over Steam, with no address and no router setting. Off: they join by address, as without Steam."
	_steam_box.button_pressed = CoopPrefs.steam_host()
	_steam_box.visible = net.steam != null
	_steam_box.toggled.connect(func(on: bool):
		CoopPrefs.set_steam_host(on, persist)
		refresh())
	box.add_child(_steam_box)
	_pvp = CheckBox.new()
	_pvp.name = "Pvp"
	_pvp.text = "Players can hurt each other (PvP)"
	_pvp.tooltip_text = "For this world, saved with it. On: strikes, thrown spears and arrows hurt other players as they hurt animals, and a player killed drops what they carried. Off: they pass harmlessly. Only the host can change it."
	_pvp.toggled.connect(set_pvp)
	box.add_child(_pvp)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 8)
	box.add_child(brow)
	_host_btn = Button.new()
	_host_btn.text = "Host this game"
	_host_btn.pressed.connect(func(): host_requested.emit(int(_port.value), _clean_name(), _upnp.button_pressed))
	brow.add_child(_host_btn)
	_join_btn = Button.new()
	_join_btn.text = "Join"
	_join_btn.pressed.connect(_join)
	brow.add_child(_join_btn)
	_invite_btn = Button.new()
	_invite_btn.text = "Copy invite"
	_invite_btn.tooltip_text = "Copy a message with your address and how to join, to paste to your friends."
	_invite_btn.pressed.connect(_copy_invite)
	brow.add_child(_invite_btn)
	_friend_btn = Button.new()
	_friend_btn.name = "InviteSteam"
	_friend_btn.text = "Invite Steam friend"
	_friend_btn.pressed.connect(_invite_friend)
	brow.add_child(_friend_btn)
	_leave_btn = Button.new()
	_leave_btn.pressed.connect(func(): leave_requested.emit())
	brow.add_child(_leave_btn)
	_friends = SteamFriends.new()
	_friends.name = "SteamFriends"
	_friends.visible = false
	box.add_child(_friends)
	_state = Label.new()
	_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_state.add_theme_font_size_override("font_size", 13)
	box.add_child(_state)
	_who = Label.new()
	_who.add_theme_font_size_override("font_size", 13)
	box.add_child(_who)
	var hint := Label.new()
	hint.text = "Joining saves your own world first, then loads the host's.\nThe host's game is the save: it autosaves with everyone in it (Options → Gameplay sets how often).\nEsc closes"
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


## Hosting now would go through Steam.
func through_steam() -> bool:
	return net != null and net.steam != null and _steam_box.button_pressed


func player_name() -> String:
	return _clean_name()


func _invite_friend() -> void:
	if net.mode != "host" or not net.via_steam:
		return
	if not net.steam.open_overlay_invite():
		_friends.show_for(net.steam)
	refresh()


## The password typed in the panel ("" for none).
## The PvP box pressed (or a test): the host's switch for this world.
func set_pvp(on: bool) -> void:
	if net == null or net.authority == null:
		return
	net.authority.set_pvp(net.local_pid, on)
	refresh()


func password() -> String:
	return _password.text.strip_edges()


## Join: an empty address asks for one instead of joining nowhere.
func _join() -> void:
	var a := _address.text.strip_edges()
	if a == "":
		_asked = true
		_state.text = JoinHelp.failed("", int(_port.value))
		if _address.is_inside_tree():
			_address.grab_focus()
		return
	join_requested.emit(a, int(_port.value), _clean_name())


## Copy invite: the invite for this hosting session onto the clipboard, as
## soon as the router has answered and the public IP is known.
func _copy_invite() -> void:
	if net.mode != "host":
		return
	maker.ask()
	match maker.waiting_for():
		"router":
			_invite_note = "Making the invite: waiting for your router's answer..."
		"lookup":
			_invite_note = "Making the invite: looking up your public IP online..."
	refresh()


func _on_invite(inv: Dictionary, by_itself: bool) -> void:
	invite_text = str(inv["text"])
	var copied := CoopInvite.copy(invite_text)
	if by_itself:
		if copied:   # none in headless runs: nothing to say then
			_invite_note = str(inv["note"])
			invite_status.emit("Hosting at %s. %s Esc → Co-op... → Copy invite copies it again." % [inv["address"], inv["note"]])
		return
	if copied:
		_invite_note = str(inv["note"])
	else:
		_invite_note = "This computer has no clipboard. The invite:\n" + invite_text
	refresh()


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
	_upnp.disabled = online
	_leave_btn.visible = online
	if net.authority != null:
		_pvp.set_pressed_no_signal(Pvp.is_on(net.authority))
	_pvp.disabled = net.is_client()
	_invite_btn.visible = net.mode == "host" and not net.via_steam
	_friend_btn.visible = net.mode == "host" and net.via_steam
	if not _friend_btn.visible:
		_friends.visible = false
	_steam_box.disabled = online
	_upnp.visible = not (net.via_steam if online else through_steam())
	if not _invite_btn.visible:
		_invite_note = ""
	_leave_btn.text = "Leave" if net.is_client() else "Stop hosting"
	if not online:
		if not _asked or _address.text.strip_edges() != "":   # else keep asking for the address
			_asked = false
			_state.text = "Playing solo."
	elif net.is_client():
		_state.text = "Joined as player %d." % net.local_pid
	elif net.via_steam:
		_state.text = "Hosting through Steam: %d connected (up to %d). Steam friends can be invited; no router setting needed." % [net.client_count(), NetSession.MAX_CLIENTS]
	else:
		_state.text = "Hosting on UDP port %d: %d connected (up to %d)." % [net.net_port, net.client_count(), NetSession.MAX_CLIENTS]
		if not net.lan_addresses.is_empty():
			_state.text += "\nYour address on your home network: %s." % " or ".join(net.lan_addresses)
		var rt := net.router.text()
		if rt != "":
			_state.text += "\n" + rt
		else:
			_state.text += "\nOver the internet, players use your public IP and UDP port %d must be forwarded on your router to this PC." % net.net_port
		if _invite_note != "":
			_state.text += "\n" + _invite_note
	var names := PackedStringArray()
	if online:
		for r in net.roster():
			names.append("  %s%s" % [r[1], "  (you)" if r[0] == net.local_pid else ""])
	_who.text = ("Players:\n" + "\n".join(names)) if not names.is_empty() else ""
	if visible:
		_center()
