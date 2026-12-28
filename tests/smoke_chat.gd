extends RefCounted
## Smoke checks for the co-op text chat (asked for by Block, 2026-12-23;
## questions 3230 to 3233): cleaning a line, the authority's limits (gap,
## burst, the same line again), the chat box on screen (names, no BBCode of
## the player's read, fading, history, mute), the keys in main, and a real
## host and client on loopback: a client's line reaches everyone through the
## host in one order, the host's reaches the client, a refusal comes back,
## joins and leaves are system lines, and talking works while the host has
## paused the world. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.

const PORT := 17793


static func run(t) -> void:
	print("-- Co-op text chat")
	_clean(t)
	_limits(t)
	_commands(t)
	_box(t)
	_keys(t)
	_coop(t)


static func _clean(t) -> void:
	t.check(Chat.clean("  hello   there \n\tfriend\u0007 ") == "hello there friend", "chat: line breaks, tabs, control codes and runs of spaces are cleaned (%s)" % Chat.clean("  hello   there \n\tfriend\u0007 "))
	t.check(Chat.clean("x".repeat(500)).length() == Chat.MAX_CHARS, "chat: a line is cut to %d characters" % Chat.MAX_CHARS)
	t.check(Chat.clean(" \n ") == "", "chat: a line of only spaces is empty")


static func _limits(t) -> void:
	var a: GameAuthority = t.authority
	var held := {"ms": 500000}
	var saved_ms: Callable = a.now_ms
	a.now_ms = func() -> int: return int(held["ms"])
	if a.has_meta(Chat.META):
		a.remove_meta(Chat.META)
	var heard := []
	var on_said := func(p, n, txt): heard.append([p, n, txt])
	a.chat_said.connect(on_said)
	var r := a.request_chat(1, "  Fire is lit by the river ")
	t.check(r.get("ok", false) and str(r.get("text", "")) == "Fire is lit by the river" and str(r.get("action", "")) == "chat",
		"chat: request_chat accepts a line and cleans it")
	t.check(heard.size() == 1 and int(heard[0][0]) == 1 and str(heard[0][1]) == Chat.name_of(a, 1) and str(heard[0][2]) == "Fire is lit by the river",
		"chat: the line is said with the player's name (%s)" % str(heard))
	t.check(str(a.request_chat(1, "again").get("reason", "")) == "rate", "chat: a second line straight after is refused as too fast")
	held["ms"] = int(held["ms"]) + Chat.GAP_MS
	t.check(str(a.request_chat(1, "fire is lit BY the river").get("reason", "")) == "repeat", "chat: the same line again soon is refused (any case)")
	t.check(str(a.request_chat(1, "   ").get("reason", "")) == "empty" and Chat.refusal_text({"ok": false, "reason": "empty"}) == "",
		"chat: an empty line is refused without a word")
	var sent := 1
	for i in 10:
		held["ms"] = int(held["ms"]) + Chat.GAP_MS
		if a.request_chat(1, "line %d" % i).get("ok", false):
			sent += 1
	t.check(sent == Chat.BURST, "chat: at most %d lines go in %d s, however they are spaced (%d went)" % [Chat.BURST, Chat.WINDOW_MS / 1000, sent])
	held["ms"] = int(held["ms"]) + Chat.WINDOW_MS
	t.check(a.request_chat(1, "back again").get("ok", false), "chat: after a quiet spell the next line goes")
	held["ms"] = int(held["ms"]) + Chat.REPEAT_MS
	t.check(a.request_chat(1, "back again").get("ok", false), "chat: the same line goes again after %d s" % (Chat.REPEAT_MS / 1000))
	t.check(not a.request_chat(99, "who am I").get("ok", true), "chat: an unknown player can't talk")
	a.chat_said.disconnect(on_said)
	a.now_ms = saved_ms
	t.check(not (a.players[1] as Dictionary).has(Chat.META) and not SaveSystem.snapshot(t.world, t.entities, a, t.clock).has("chat"),
		"chat: nothing of it is saved (live only, question 3231)")
	a.remove_meta(Chat.META)
	t.check(ReplicaAuthority.FORWARDED.has("request_chat") and ReplicaAuthority.args_ok("request_chat", ["hi"]) and not ReplicaAuthority.args_ok("request_chat", [3]),
		"chat: co-op clients forward request_chat (a string) to the host")
	t.check(not NetSession.ACTIONS.has("request_chat"), "chat: a line is not a body motion (it travels as its own message)")


static func _commands(t) -> void:
	t.check(Chat.command("/mute Kyle") == ["mute", "Kyle"] and Chat.command("/UNMUTE  Kyle ") == ["unmute", "Kyle"] and Chat.command("/help") == ["help", ""],
		"chat: /mute, /unmute and /help are read as commands")
	t.check(Chat.command("hello /mute") == [] and Chat.command("//shrug") == [] and Chat.outgoing("//shrug") == "/shrug",
		"chat: a plain line isn't a command, and // sends a line starting with /")


static func _box(t) -> void:
	var a: GameAuthority = t.authority
	a.add_player(7, a.players[1]["pos"])
	a.players[7]["name"] = "Kyle"
	var host_name := Chat.name_of(a, 1)
	var hud := HUD.new()
	t.get_root().add_child(hud)
	var box := ChatBox.new()
	hud.add_child(box)
	box.setup(a, hud)
	hud._process(0.016)
	t.check(hud.chat_rect.position.x > 0.0 and hud.chat_rect.position.y > 0.0, "chat: the HUD keeps a corner for the chat beside the hotbar (%s)" % str(hud.chat_rect))
	a.chat_said.emit(7, "Kyle", "Look [b]here[/b] [color=red]now[/color]")
	box._process(0.016)
	var shown := box._log.get_parsed_text()
	t.check(shown.contains("Kyle: Look [b]here[/b] [color=red]now[/color]"), "chat: the line shows with its sender's name, and BBCode they type shows as typed (%s)" % shown)
	t.check(not shown.contains("outline_color") and not shown.contains("[lb]"), "chat: the box's own tags are read, not shown")
	t.check(hud.chat_height > 0.0, "chat: a shown line lifts the messages above it")
	Chat.system(a, "Ada joined the game.")
	box._process(0.016)
	t.check(box._log.get_parsed_text().contains("Ada joined the game."), "chat: a system line shows")
	box._process(Chat.MAX_CHARS)   # long past SHOW_S
	t.check(box._log.get_parsed_text().strip_edges() == "" and hud.chat_height == 0.0, "chat: with the chat shut, lines fade away")
	var opened := [0]
	box.opened.connect(func(): opened[0] += 1)
	box.open()
	box._process(0.016)
	t.check(box.is_open() and opened[0] == 1 and box._log.get_parsed_text().contains("Kyle: Look") and box._log.get_parsed_text().contains("Ada joined"),
		"chat: opening it shows the history to scroll back through")
	box._line.text = "/mute kyle"
	box._submit(box._line.text)
	box._process(0.016)
	t.check(box.is_muted("Kyle") and not box.is_open(), "chat: /mute Kyle mutes Kyle on this screen (any case) and the line shuts")
	box.open()
	box._process(0.016)
	t.check(not box._log.get_parsed_text().contains("Kyle: Look"), "chat: a muted player's lines are hidden")
	box._submit("/mute " + host_name)
	box._submit("/mute Nobody")
	box._process(0.016)
	t.check(not box.is_muted(host_name) and box._log.get_parsed_text().contains("No player called Nobody"), "chat: you can't mute yourself, or a name nobody has")
	box._submit("/unmute KYLE")
	box.open()
	box._process(0.016)
	t.check(not box.is_muted("Kyle") and box._log.get_parsed_text().contains("Kyle: Look"), "chat: /unmute shows their lines again")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	box._input(esc)
	t.check(not box.is_open(), "chat: Esc shuts the chat line")
	if a.has_meta(Chat.META):
		a.remove_meta(Chat.META)
	box.open()
	box._submit("we need more stones")
	box._process(0.016)
	t.check(box._log.get_parsed_text().contains("%s: we need more stones" % host_name) and not box.is_open(),
		"chat: Enter sends the line through the authority and it shows (%s)" % box._log.get_parsed_text().right(80))
	box.open()
	box._submit("we need more stones")
	box._process(0.016)
	t.check(box._log.get_parsed_text().contains(Chat.REFUSALS["rate"]) or box._log.get_parsed_text().contains(Chat.REFUSALS["repeat"]),
		"chat: a refused line says why")
	box.on_result("request_chat", {"ok": false, "reason": "repeat"})
	box.on_result("request_swing", {"ok": false, "reason": "repeat"})
	box._process(0.016)
	t.check(box._log.get_parsed_text().count(Chat.REFUSALS["repeat"]) >= 1, "chat: the host's refusal of a client's line shows on its screen")
	for i in ChatBox.HISTORY + 20:
		box.add_line(7, "Kyle", "n %d" % i)
	t.check(box.lines.size() == ChatBox.HISTORY, "chat: the history keeps the last %d lines" % ChatBox.HISTORY)
	hud.queue_free()
	a.players.erase(7)
	if a.has_meta(Chat.META):
		a.remove_meta(Chat.META)


static func _keys(t) -> void:
	var src := FileAccess.get_file_as_string("res://scripts/main.gd")
	t.check(src.contains("\"chat\":") and src.contains("event.shift_pressed") and src.contains("_open_chat()") and src.contains("chat_box.close()"),
		"chat: T opens the chat line, Shift+T is the debug hour skip, and opening a panel shuts the chat (question 3230)")
	t.check(src.contains("player.input_enabled = false\n\tchat_box.open()"), "chat: the player stands still while typing")
	t.check(HUD.HELP.contains("Chat ") and HUD.HELP.contains("Shift+T +1 hour"), "chat: the F1 help lists the chat and the moved debug key")
	var spec := FileAccess.get_file_as_string("res://scripts/player/spectator.gd")
	t.check(spec.count("gui_get_focus_owner() is LineEdit") >= 2, "chat: a player watching after a one-life death can type without the keys moving the view")


## Over real ENet on loopback.
static func _coop(t) -> void:
	var a: GameAuthority = t.authority
	var stand: Vector3 = a.players[1]["pos"]
	var hroot := Node.new()
	hroot.name = "ChatHost"
	t.get_root().add_child(hroot)
	var hapi := SceneMultiplayer.new()
	t.set_multiplayer(hapi, hroot.get_path())
	var hnet := NetSession.new()
	hnet.name = "Net"
	hroot.add_child(hnet)
	hnet.set_process(false)
	hnet.setup(t.world, t.entities, a, t.clock)
	hnet.spawn_point = stand
	var croot := Node.new()
	croot.name = "ChatClient"
	t.get_root().add_child(croot)
	var capi := SceneMultiplayer.new()
	t.set_multiplayer(capi, croot.get_path())
	var cworld := VoxelWorld.new()
	croot.add_child(cworld)
	cworld.generate(t.SEED, true)
	var cents := EntityManager.new()
	croot.add_child(cents)
	GeneratedEntities.spawn_all(cworld, cents)
	var cclock := GameClock.new()
	cclock.paused = true
	croot.add_child(cclock)
	var cauth := ReplicaAuthority.new()
	croot.add_child(cauth)
	cauth.setup(cworld, cents, cclock)
	cauth.add_player(1, stand)
	var cnet := NetSession.new()
	cnet.name = "Net"
	croot.add_child(cnet)
	cnet.set_process(false)
	cnet.setup(cworld, cents, cauth, cclock)
	var nets := [hnet, cnet]
	var apis := [hapi, capi]
	var got := {"pid": 0, "results": []}
	var heard := {"host": [], "client": []}
	var on_host := func(p, n, txt): (heard["host"] as Array).append([p, n, txt])
	a.chat_said.connect(on_host)
	cauth.chat_said.connect(func(p, n, txt): (heard["client"] as Array).append([p, n, txt]))
	cnet.joined.connect(func(pid): got["pid"] = pid)
	cnet.result_arrived.connect(func(m, _a, r): (got["results"] as Array).append([m, r]))
	var hname := str(a.players[1].get("name", ""))
	var held := {"ms": 900000}   # the authority's clock for the limits, moved on by hand
	var saved_ms: Callable = a.now_ms
	a.now_ms = func() -> int: return int(held["ms"])
	t.check(hnet.host(PORT, "Block") == OK and cnet.join("127.0.0.1", PORT, "Ada") == OK, "chat co-op: host and client start")
	var ok: bool = t._coop_pump(nets, apis, func(): return int(got["pid"]) != 0, 8000)
	t.check(ok, "chat co-op: the client joins")
	if ok:
		var pid: int = got["pid"]
		t._coop_pump(nets, apis, func(): return _has(heard["client"], "Ada joined the game."), 3000)
		t.check(_has(heard["host"], "Ada joined the game.") and _has(heard["client"], "Ada joined the game.")
			and int((heard["host"] as Array).back()[0]) == 0, "chat co-op: a join is a system line for everyone")
		if a.has_meta(Chat.META):
			a.remove_meta(Chat.META)
		var r := cauth.request_chat(pid, "  meet at the ford ")
		t.check(r.get("pending", false) and not _has(heard["client"], "meet at the ford"), "chat co-op: a client's line waits for the host before it shows")
		t._coop_pump(nets, apis, func(): return _has(heard["client"], "meet at the ford"), 3000)
		var hl: Array = _line(heard["host"], "meet at the ford")
		var cl: Array = _line(heard["client"], "meet at the ford")
		t.check(not hl.is_empty() and not cl.is_empty() and int(hl[0]) == pid and str(hl[1]) == "Ada" and str(cl[1]) == "Ada",
			"chat co-op: the client's line reaches the host and comes back to the client, with its name")
		a.request_chat(1, "on my way")
		t._coop_pump(nets, apis, func(): return _has(heard["client"], "on my way"), 3000)
		var order: Array = []
		for l in heard["client"]:
			order.append(str(l[2]))
		t.check(order.find("on my way") > order.find("meet at the ford") and int(_line(heard["client"], "on my way")[0]) == 1,
			"chat co-op: the host's line reaches the client after it, in the same order")
		got["results"] = []
		cauth.request_chat(pid, "spam")
		cauth.request_chat(pid, "spam spam")
		t._coop_pump(nets, apis, func(): return (got["results"] as Array).size() >= 2, 3000)
		var res: Array = got["results"]
		t.check(res.size() >= 2 and str(res[1][0]) == "request_chat" and str((res[1][1] as Dictionary).get("reason", "")) == "rate"
			and not _has(heard["client"], "spam spam"), "chat co-op: the host refuses a client's line sent too fast, and says so (%s)" % str(res))
		hnet.set_world_paused(true)
		t._coop_pump(nets, apis, func(): return cnet.world_paused, 3000)
		held["ms"] = int(held["ms"]) + Chat.GAP_MS + 1
		cauth.request_chat(pid, "paused, still talking")
		t._coop_pump(nets, apis, func(): return _has(heard["client"], "paused, still talking"), 3000)
		t.check(_has(heard["host"], "paused, still talking"), "chat co-op: players can talk while the host has paused the world")
		hnet.set_world_paused(false)
		cnet.stop()
		t._coop_pump(nets, apis, func(): return _has(heard["host"], "Ada left the game."), 4000)
		t.check(_has(heard["host"], "Ada left the game."), "chat co-op: a leave is a system line")
		a.away.erase(pid)
	cnet.stop()
	hnet.stop()
	t._coop_settle(nets, apis, 3)
	t.set_multiplayer(null, hroot.get_path())
	t.set_multiplayer(null, croot.get_path())
	hroot.queue_free()
	croot.queue_free()
	a.chat_said.disconnect(on_host)
	a.now_ms = saved_ms
	if hname == "":
		a.players[1].erase("name")
	else:
		a.players[1]["name"] = hname
	if a.has_meta(Chat.META):
		a.remove_meta(Chat.META)


static func _has(list: Array, text: String) -> bool:
	return not _line(list, text).is_empty()


static func _line(list: Array, text: String) -> Array:
	for l in list:
		if str(l[2]) == text:
			return l
	return []
