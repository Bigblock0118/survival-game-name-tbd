extends RefCounted
## Steam invites on Valve's test game (the trial in
## docs/roadmap/coop-full.md): SteamLink reads Steam's answers, a hosted game
## and an invited friend join over the Steam link (stood in for by ENet on
## loopback), a world too big for one Steam message arrives in pieces, and
## the menus offer it only where Steam is on. No Steam and no add-on here.

const PORT := 17811


## The add-on's singleton, as far as SteamLink calls it.
# gdlint: disable=function-name
class FakeApi:
	extends Object
	signal lobby_created(result: int, id: int)
	signal lobby_joined(id: int, permissions: int, locked: bool, response: int)
	signal join_requested(id: int, friend: int)
	var calls: Array = []
	var overlay := false
	var friends := {11: ["Wren", 1], 12: ["Ash", 3], 13: ["Gone", 0]}

	func initRelayNetworkAccess() -> void: pass
	func createLobby(kind: int, members: int) -> void: calls.append(["create", kind, members])
	func joinLobby(id: int) -> void: calls.append(["join", id])
	func leaveLobby(id: int) -> void: calls.append(["leave", id])
	func getLobbyOwner(_id: int) -> int: return 4242
	func getFriendPersonaName(id: int) -> String: return str((friends.get(id, ["Somebody", 0]) as Array)[0])
	func getFriendCount(_flags: int) -> int: return friends.size()
	func getFriendByIndex(i: int, _flags: int) -> int: return int(friends.keys()[i])
	func getFriendPersonaState(id: int) -> int: return int((friends[id] as Array)[1])
	func isOverlayEnabled() -> bool: return overlay
	func activateGameOverlayInviteDialog(id: int) -> void: calls.append(["overlay", id])
	func inviteUserToLobby(lobby: int, friend: int) -> bool:
		calls.append(["invite", lobby, friend])
		return true


# gdlint: enable=function-name


## A link whose connection is ENet on this machine, where Steam's would be.
class LoopLink:
	extends SteamLink
	var waits: Array = []
	var left_lobbies := 0
	var refuse := false

	func create_lobby(_members: int) -> void:
		lobby = 99
		lobby_ready.emit(true)

	func join_lobby(id: int) -> void:
		lobby = id
		entered.emit(not refuse, 4242)

	func leave_lobby() -> void:
		if lobby != 0:
			left_lobbies += 1
			lobby = 0

	func host_peer() -> MultiplayerPeer:
		var p := ENetMultiplayerPeer.new()
		return p if p.create_server(PORT, 3) == OK else null

	func client_peer(_host_id: int) -> MultiplayerPeer:
		var p := ENetMultiplayerPeer.new()
		return p if p.create_client("127.0.0.1", PORT) == OK else null

	func peer_key(_peer: MultiplayerPeer, id: int) -> String:
		return "friend %d" % id

	func set_link_wait(ms: int) -> void:
		waits.append(ms)


static func run(t) -> void:
	print("-- Co-op: Steam invites (test game)")
	_app_id(t)
	_link(t)
	_off(t)
	_join(t)
	_menus(t)


static func _app_id(t) -> void:
	var dir := "user://steam_appid_test"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join(SteamLink.APPID_FILE)
	DirAccess.remove_absolute(path)
	t.check(SteamLink.app_id_in([dir, ""]) == 0, "steam: with no app id file beside the game, Steam stays off")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("480\n")
	f.close()
	t.check(SteamLink.app_id_in(["", dir]) == 480, "steam: the file beside the game names the app id")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(dir)


## What SteamLink does with the add-on's answers.
static func _link(t) -> void:
	var api := FakeApi.new()
	var link := SteamLink.new()
	link.use(api)
	var got := {"ready": [], "entered": [], "invited": 0}
	link.lobby_ready.connect(func(ok): (got["ready"] as Array).append(ok))
	link.entered.connect(func(ok, host): (got["entered"] as Array).append([ok, host]))
	link.invited.connect(func(): got["invited"] += 1)
	link.create_lobby(4)
	api.lobby_created.emit(1, 7)
	api.lobby_joined.emit(7, 0, false, 1)   # the host hears itself come in
	t.check(api.calls[0] == ["create", SteamLink.LOBBY_INVITE_ONLY, 4] and got["ready"] == [true] and (got["entered"] as Array).is_empty() and link.lobby == 7,
		"steam: hosting opens an invite-only lobby, and its own entry is not a join")
	t.check(not link.open_overlay_invite(), "steam: with no overlay in the game, the panel lists friends instead")
	api.overlay = true
	t.check(link.open_overlay_invite() and api.calls.back() == ["overlay", 7], "steam: with one, Steam's invite window opens")
	var names := []
	for f in link.friends_online():
		names.append(f[1])
	t.check(names == ["Ash", "Wren"], "steam: friends online are listed by name, offline ones left out (%s)" % str(names))
	t.check(link.invite(11) and api.calls.back() == ["invite", 7, 11], "steam: Invite asks Steam for that friend")
	link.join_lobby(8)
	t.check(api.calls.has(["leave", 7]) and api.calls.back() == ["join", 8], "steam: joining leaves the lobby held before")
	api.lobby_joined.emit(8, 0, false, 1)
	link.join_lobby(9)
	api.lobby_joined.emit(9, 0, false, 2)   # gone
	t.check(got["entered"] == [[true, 4242], [false, 0]] and link.lobby == 0, "steam: an entry names the host; a lobby that is gone says so (%s)" % str(got["entered"]))
	api.join_requested.emit(5, 11)
	var invite := link.take_invite()
	t.check(got["invited"] == 1 and invite == {"lobby": 5, "from": "Wren"} and link.take_invite().is_empty(),
		"steam: an accepted invite is handed over once")
	var l := SteamLink.join_launch(invite, "Kyle", "stone")
	t.check(l["mode"] == "join" and l["lobby"] == 5 and l["from"] == "Wren" and l["name"] == "Kyle" and l["password"] == "stone",
		"steam: the launch that joins it carries the lobby, the name and the password")
	link.free()
	api.free()


## With Steam off, hosting is by address and an invite can't be joined.
static func _off(t) -> void:
	var net := NetSession.new()
	var why := {"text": ""}
	net.left.connect(func(r): why["text"] = r)
	net.steam = null
	t.check(net.join_steam(5, "Kyle") == ERR_UNAVAILABLE and str(why["text"]).contains("Steam") and not net.online(),
		"steam: with Steam off, an invite says Steam isn't running")
	net.free()


## A host and an invited friend over the stand-in link.
static func _join(t) -> void:
	var a: GameAuthority = t.authority
	var stand: Vector3 = a.players[1]["pos"]
	var hname := str(a.players[1].get("name", ""))
	var hroot := Node.new()
	hroot.name = "SteamHost"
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
	croot.name = "SteamClient"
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
	var hlink := LoopLink.new()
	var clink := LoopLink.new()
	hnet.steam = hlink
	cnet.steam = clink
	hnet.part_bytes = 700   # so the world and the changes go in pieces
	var nets := [hnet, cnet]
	var apis := [hapi, capi]
	var got := {"pid": 0, "left": "", "said": []}
	cnet.joined.connect(func(pid): got["pid"] = pid)
	cnet.left.connect(func(r): got["left"] = r)
	hnet.status.connect(func(s): (got["said"] as Array).append(s))
	t.check(hnet.host(PORT + 1, "Block", true, "", true) == OK and hnet.via_steam and hlink.lobby == 99 and hnet.lan_addresses.is_empty()
		and hnet.router.state != "asking", "steam: hosting through Steam opens a lobby and asks no router")
	t.check(str(got["said"]).contains("Invite Steam friend"), "steam: and says where to invite (%s)" % str(got["said"]))
	clink.refuse = true
	cnet.join_steam(99, "Kyle")
	t.check(str(got["left"]).contains("invite") and not cnet.online() and not cnet.via_steam,
		"steam: an invite to a lobby that is gone says to ask again (%s)" % str(got["left"]))
	clink.refuse = false
	t.check(cnet.join_steam(99, "Kyle") == OK, "steam: the friend starts joining")
	var ok: bool = t._coop_pump(nets, apis, func(): return int(got["pid"]) != 0, 8000)
	t.check(ok, "steam: the friend joins, the world arriving in pieces (%s)" % str(got["left"]))
	if ok:
		var pid := int(got["pid"])
		t.check(cnet._parts.is_empty() and str(a.players[pid].get("name", "")) == "Kyle", "steam: the pieces are used up and Kyle has a character")
		t.check(hlink.waits.has(NetSession.JOIN_WAIT_MS) and clink.waits.has(NetSession.JOIN_WAIT_MS),
			"steam: both ends give the join its long wait")
		# A change big enough to go in pieces still lands.
		hnet.part_bytes = 16
		var site := stand + Vector3(2, 0, 0)
		var id: int = t.entities.add({"type": "item", "item": "stick", "count": 1, "pos": site, "yaw": 0.0})
		var seen: bool = t._coop_pump(nets, apis, func(): return not cents.get_entity(id).is_empty(), 4000)
		t.check(seen, "steam: a change in pieces reaches the friend")
		t.entities.remove(id)
		t._coop_pump(nets, apis, func(): return cents.get_entity(id).is_empty(), 4000)
		cnet.stop()
		t._coop_pump(nets, apis, func(): return a.away.has(pid), 4000)
		a.away.erase(pid)
		t.check(clink.lobby == 0 and not cnet.via_steam, "steam: leaving lets go of the lobby")
	cnet.stop()
	hnet.stop()
	t.check(hlink.lobby == 0 and hlink.left_lobbies >= 1, "steam: stopping hosting closes it")
	t._coop_settle(nets, apis, 3)
	t.set_multiplayer(null, hroot.get_path())
	t.set_multiplayer(null, croot.get_path())
	hroot.queue_free()
	croot.queue_free()
	hlink.free()
	clink.free()
	if hname == "":
		a.players[1].erase("name")
	else:
		a.players[1]["name"] = hname
	if a.has_meta(Chat.META):
		a.remove_meta(Chat.META)


## The Co-op panel offers Steam only where it is on.
static func _menus(t) -> void:
	var was := CoopPrefs.steam_host()
	CoopPrefs.set_steam_host(true, false)
	var net := NetSession.new()
	t.get_root().add_child(net)
	net.set_process(false)
	net.authority = t.authority
	var panel := CoopPanel.new()
	panel.persist = false
	t.get_root().add_child(panel)
	panel.setup(net, {"name": "Block", "address": ""})
	panel.maker.by_itself = false
	panel.open()
	t.check(not panel._steam_box.visible and not panel._friend_btn.visible and panel._upnp.visible and not panel.through_steam(),
		"steam: with Steam off the panel is as before")
	panel.queue_free()
	var link := LoopLink.new()
	net.steam = link
	var with := CoopPanel.new()
	with.persist = false
	t.get_root().add_child(with)
	with.setup(net, {"name": "Block", "address": ""})
	with.maker.by_itself = false
	with.open()
	t.check(with._steam_box.visible and with.through_steam() and not with._upnp.visible, "steam: with Steam on, hosting goes through it and the router switch hides")
	net.mode = "host"
	net.via_steam = true
	with.refresh()
	t.check(with._friend_btn.visible and not with._invite_btn.visible and with._state.text.contains("Steam"),
		"steam: while hosting through Steam, Invite Steam friend stands where Copy invite was")
	net.mode = ""
	net.via_steam = false
	with.refresh()
	with._steam_box.button_pressed = false
	t.check(not with.through_steam() and with._upnp.visible, "steam: switched off, hosting is by address again")
	with.queue_free()
	net.queue_free()
	link.free()
	CoopPrefs.set_steam_host(was, false)
