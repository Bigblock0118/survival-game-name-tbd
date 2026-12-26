extends RefCounted
## Smoke checks for easier co-op joining (Block, questions 2080 to 2082,
## 2026-12-22): an address typed with its port joins on that port, the Host
## address box starts with the last address joined (never 127.0.0.1) and
## Join with it empty asks for one, and hosting can ask the home router to
## open the port (RouterPort, UPnP) and says what it answered. Own file so
## parallel branches don't collide in smoke_test.gd; run from there with
## `t` = the smoke test.


static func run(t) -> void:
	print("-- Co-op: easier joining")
	var client := ReplicaAuthority.new()
	var panels := [InventoryPanel.new(), DebugMenu.new(), WoodpilePanel.new(), TradePanel.new(),
		MapPanel.new(), CraftPicker.new(), ChatBox.new(), SpawnPanel.new()]
	for panel in panels:
		panel.authority = client
	client.ui_pid = 7
	for panel in panels:
		t.check(panel.pid == 7, "an already open panel follows the joined player: %s" % panel.get_script().resource_path)
		panel.free()
	client.free()
	_split(t)
	_prefs(t)
	_name(t)
	_router_words(t)
	_router_thread(t)
	_panel(t)
	_empty_join(t)


## Question 2082: the port after the address.
static func _split(t) -> void:
	var cases := {
		"203.0.113.5:7800": ["203.0.113.5", 7800], " 203.0.113.5 ": ["203.0.113.5", 7777],
		"host.example:7801": ["host.example", 7801], "[::1]:7802": ["::1", 7802], "[fe80::1]": ["fe80::1", 7777],
		"fe80::1": ["fe80::1", 7777], "203.0.113.5:99999": ["203.0.113.5:99999", 7777],
		"203.0.113.5:abc": ["203.0.113.5:abc", 7777], ":7800": [":7800", 7777], "": ["", 7777]}
	var wrong := []
	for typed in cases:
		var got := JoinHelp.split_address(typed, 7777)
		if got != cases[typed]:
			wrong.append("%s -> %s" % [typed, str(got)])
	t.check(wrong.is_empty(), "joining: a port typed after the address is read from it, anything else is left as typed (%s)" % str(wrong))


## Question 2081: what the address box starts with; question 2080: the
## switch is on by default. Nothing is written to the player's settings.
static func _prefs(t) -> void:
	var saved_launch: Variant = Engine.get_meta("net_launch") if Engine.has_meta("net_launch") else null
	if Engine.has_meta("net_launch"):
		Engine.remove_meta("net_launch")
	var before := CoopPrefs.last_address()
	var was_upnp := CoopPrefs.upnp()
	CoopPrefs.remember_join("", 7777, false)
	var l := NetSession.launch()
	t.check(str(l["address"]) == "" and str(l["address"]) != "127.0.0.1",
		"joining: with no join yet the Host address starts empty, not 127.0.0.1 (question 2081)")
	CoopPrefs.remember_join("203.0.113.5", 7777, false)
	t.check(str(NetSession.launch()["address"]) == "203.0.113.5", "joining: it starts with the last address joined")
	CoopPrefs.remember_join("203.0.113.5", 7800, false)
	t.check(CoopPrefs.last_address() == "203.0.113.5:7800", "joining: a join on another port is remembered with its port after the address")
	CoopPrefs.remember_join("203.0.113.5:7801", 7777, false)
	t.check(CoopPrefs.last_address() == "203.0.113.5:7801", "joining: an address typed with its port is kept as typed")
	CoopPrefs.reset_cache()
	var cf := ConfigFile.new()
	var no_file := cf.load(Units.SETTINGS_PATH) != OK or not cf.has_section_key(CoopPrefs.SECTION, "upnp")
	t.check(not no_file or CoopPrefs.upnp(), "joining: the router switch (UPnP) is on by default (question 2080)")
	CoopPrefs.remember_join(before, 7777, false)
	CoopPrefs.set_upnp(was_upnp, false)
	if saved_launch != null:
		Engine.set_meta("net_launch", saved_launch)
	elif Engine.has_meta("net_launch"):
		Engine.remove_meta("net_launch")


## Question 2431: "Your name" starts with the last name used for joining or
## hosting. Nothing is written to the player's settings.
static func _name(t) -> void:
	var saved_launch: Variant = Engine.get_meta("net_launch") if Engine.has_meta("net_launch") else null
	if Engine.has_meta("net_launch"):
		Engine.remove_meta("net_launch")
	var vals: Dictionary = CoopPrefs._values()
	var before := str(vals["name"])
	vals["name"] = ""
	t.check(CoopPrefs.last_name() == "Player" and str(NetSession.launch()["name"]) == "Player",
		"co-op name: before any join or host, Your name starts as Player (question 2431)")
	CoopPrefs.remember_name("  Ada  ", false)
	t.check(CoopPrefs.last_name() == "Ada" and str(NetSession.launch()["name"]) == "Ada",
		"co-op name: the last name used starts Your name next time, trimmed")
	CoopPrefs.remember_name("   ", false)
	t.check(CoopPrefs.last_name() == "Ada", "co-op name: an empty name doesn't wipe the remembered one")
	CoopPrefs.remember_name("A".repeat(40), false)
	t.check(CoopPrefs.last_name().length() == CoopPrefs.NAME_MAX, "co-op name: a long name is kept as the host keeps it, 24 letters")
	# A run already holding a launch (hosted as Ada from the start screen) that
	# then hosts again as Kyle from Esc → Co-op: going back to the start
	# screen shows Kyle, not the stale Ada (Codex's review of pull request 649).
	NetSession.set_launch({"mode": "", "address": "", "port": NetSession.DEFAULT_PORT, "name": "Ada"})
	NetSession.remember_name("Kyle", false)
	t.check(CoopPrefs.last_name() == "Kyle" and str(NetSession.launch()["name"]) == "Kyle",
		"co-op name: a name remembered mid-run replaces the one in this run's launch too")
	var m := StartMenu.new()
	m.change_scene = false
	t.get_root().add_child(m)
	m.options.persist = false
	t.check(m.host_name == "Kyle", "co-op name: the start screen's Host name starts with the remembered name")
	m.show_page("join")
	var jn := m._box.find_child("JoinName", true, false) as LineEdit
	t.check(jn != null and jn.text == "Kyle", "co-op name: and so does the Join page's Your name")
	m.queue_free()
	NetSession.remember_name("", false)
	t.check(str(NetSession.launch()["name"]) == "Kyle", "co-op name: an empty name leaves this run's launch alone too")
	vals["name"] = before
	if saved_launch != null:
		Engine.set_meta("net_launch", saved_launch)
	elif Engine.has_meta("net_launch"):
		Engine.remove_meta("net_launch")


## Question 2080: what the panel and message say for each router answer.
static func _router_words(t) -> void:
	t.check(RouterPort.words("", 7777, {}) == "", "router: nothing is said when the port wasn't asked for")
	t.check(RouterPort.words("asking", 7777, {}).contains("UDP port 7777"), "router: asking names the UDP port")
	var open := RouterPort.words("open", 7777, {"external": "203.0.113.5"})
	t.check(open.contains("opened") and open.contains("203.0.113.5:7777"), "router: an opened port gives the address players type (%s)" % open)
	var shared := RouterPort.words("open", 7777, {"external": "100.72.1.9"})
	t.check(shared.contains("not a public one") and shared.contains("Tailscale"),
		"router: an opened port behind a shared provider address says players still can't reach it")
	t.check(RouterPort.words("open", 7777, {}).contains("public IP"), "router: an opened port with no address read still reads cleanly")
	var no := RouterPort.words("refused", 7777, {"result": UPNP.UPNP_RESULT_NOT_AUTHORIZED})
	t.check(no.contains("would not open") and no.contains("turned off") and no.contains("forward it"),
		"router: a router that says no says why and to forward the port by hand")
	t.check(RouterPort.words("refused", 7777, {"result": UPNP.UPNP_RESULT_CONFLICT_WITH_OTHER_MAPPING}).contains("already forwarded"),
		"router: a port already forwarded is named")
	t.check(RouterPort.words("none", 7777, {}).contains("No router answered"), "router: no answer says the router may have UPnP off")
	var rp := RouterPort.new()
	rp.port = 7777
	rp.take({"result": UPNP.UPNP_RESULT_SUCCESS, "step": "map", "external": "203.0.113.5"})
	t.check(rp.state == "open", "router: a forward that was made is open")
	rp.take({"result": UPNP.UPNP_RESULT_NOT_AUTHORIZED, "step": "map"})
	t.check(rp.state == "refused", "router: a forward the router refused is refused")
	rp.take({"result": UPNP.UPNP_RESULT_NO_GATEWAY, "step": "discover"})
	t.check(rp.state == "none", "router: no router found is none")
	rp.close()
	t.check(rp.state == "closed" and rp.text() == "", "router: closing says nothing more")


## The thread really asks the network: here (no router that answers UPnP)
## it ends in a state with words, without holding up the frame that started it.
static func _router_thread(t) -> void:
	var rp := RouterPort.new()
	var t0 := Time.get_ticks_msec()
	rp.start(7777)
	var started_ms := Time.get_ticks_msec() - t0
	t.check(rp.state == "asking" and started_ms < 200, "router: asking starts on a thread (%d ms on the main thread)" % started_ms)
	var done := false
	var until := Time.get_ticks_msec() + RouterPort.DISCOVER_MS + 8000
	while Time.get_ticks_msec() < until:
		if rp.poll():
			done = true
			break
		OS.delay_msec(50)
	t.check(done and rp.state in ["open", "refused", "none"] and rp.text() != "",
		"router: the answer comes back to the main thread after %d ms (%s: %s)" % [Time.get_ticks_msec() - t0, rp.state, rp.text()])
	rp.finish()
	t.check(rp.state in ["closed", "none", "refused"], "router: finishing takes a forward away again")
	var quick := RouterPort.new()   # no second real ask: it waits as long as the first
	quick.state = "asking"
	quick.close()
	t.check(quick.state == "closed" and quick._close_when_done, "router: stopping while still asking closes it once the answer comes")


## The Co-op panel: the Port box is used, the switch is passed on, Join
## reads the address as typed and asks for one when it is empty.
static func _panel(t) -> void:
	var net := NetSession.new()
	var p := CoopPanel.new()
	p.persist = false
	p.setup(net, {"name": "Ada", "address": "", "port": 7790, "upnp": true})
	var got := {}
	p.host_requested.connect(func(port, nm, up): got["host"] = [port, nm, up])
	p.join_requested.connect(func(a, port, nm): got["join"] = [a, port, nm])
	t.check(p._address.text == "" and p._upnp.button_pressed, "co-op panel: the address starts empty and the router switch on")
	p._join_btn.pressed.emit()
	t.check(not got.has("join") and p._state.text.contains("Type the host's address"), "co-op panel: Join with no address asks for it")
	p.refresh()
	t.check(p._state.text.contains("Type the host's address"), "co-op panel: and keeps asking until one is typed")
	p._address.text = "203.0.113.5:7800"
	p._join_btn.pressed.emit()
	t.check(got.get("join", []) == ["203.0.113.5:7800", 7790, "Ada"], "co-op panel: Join passes the address as typed and the Port box (%s)" % str(got.get("join")))
	p._upnp.button_pressed = false
	p._host_btn.pressed.emit()
	t.check(got.get("host", []) == [7790, "Ada", false], "co-op panel: Host uses the Port box and the router switch (%s)" % str(got.get("host")))
	p.free()
	net.free()


## NetSession.join with no address goes back with the question, and joins
## on the port typed after the address.
static func _empty_join(t) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var net := NetSession.new()
	net.name = "JoinProbe"
	tree.root.add_child(net)
	net.authority = ReplicaAuthority.new()
	var why := []
	net.left.connect(func(r): why.append(r))
	t.check(net.join("  ", 7777, "Ada") != OK and not net.online() and why.size() == 1 and str(why[0]).contains("Type the host's address"),
		"joining: an empty address doesn't try to connect and asks for the host's address")
	t.check(net.join("127.0.0.1:7803", 7777, "Ada") == OK and net.net_port == 7803, "joining: an address with its port joins on that port")
	net.stop()
	net.authority.free()
	tree.root.remove_child(net)
	net.free()
