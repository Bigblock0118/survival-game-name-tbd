extends RefCounted
## "Allow debug / cheats" (Cheats; Block, 2026-12-28): off unless the world
## says so, what it turns off, the co-op gate and the host putting back a
## joined player who flies (FlightGuard).

const PORT := 17813


static func run(t) -> void:
	print("-- Cheats: the world's switch for the testing tools")
	var a: GameAuthority = t.authority
	var had := Cheats.is_on(a)
	_switch(t)
	_world_file(t)
	_guard_rule(t)
	_coop(t)
	Cheats.set_on(a, had)


static func _switch(t) -> void:
	var a: GameAuthority = t.authority
	a.remove_meta(Cheats.META)
	t.check(not Cheats.is_on(a), "cheats: off until a world says otherwise")
	t.check(Cheats.for_world("", false) and not Cheats.for_world("", true),
		"cheats: on without the start screen (editor, boot test), never a client's own choice")
	var saved: Dictionary = (a.players[1]["vitals"] as Dictionary).duplicate(true)
	Cheats.switch(a, true)
	a.debug_set_god(1, true)
	a.debug_warmth_c = 10.0
	a.debug_set_weather(1, "rain")
	a.debug_set_block_prank(1, true)
	ClientDebug.set_allowed(a, true)
	Cheats.switch(a, false)
	t.check(not GodMode.is_on(a, 1) and a.debug_warmth_c == 0.0 and Climate.weather_override() == ""
		and not BlockPrank.is_on(a) and not ClientDebug.allowed(a),
		"cheats: switching them off turns off god mode, warmth, held weather, the prank and co-op debug")
	a.players[1]["vitals"] = saved
	t.check(ClientDebug.refusal(a, "debug_skip_hours") == Cheats.HOST_OFF and ClientDebug.refusal(a, "give_test_kit") == Cheats.HOST_OFF
		and ClientDebug.refusal(a, "debug_set_block_prank") == Cheats.HOST_OFF and ClientDebug.refusal(a, "request_chat") == "",
		"cheats: off, a joined player's debug calls are refused and ordinary calls aren't")
	Cheats.set_on(a, true)
	t.check(ClientDebug.refusal(a, "debug_set_block_prank") == "" and ClientDebug.refusal(a, "debug_skip_hours") == ClientDebug.REFUSED,
		"cheats: on, the co-op rules are as before")


static func _world_file(t) -> void:
	var had_root: Variant = Engine.get_meta(SaveSlots.ROOT_META) if Engine.has_meta(SaveSlots.ROOT_META) else null
	Engine.set_meta(SaveSlots.ROOT_META, "user://test_cheats_saves")
	var w := SaveSlots.create("Cheats off", 5)
	var w2 := SaveSlots.create("Cheats on", 6, false, true)
	t.check(not bool(w["cheats"]) and bool(w2["cheats"]), "cheats: a new world has them only when ticked")
	SaveSlots.set_cheats(w["id"], true)
	SaveSlots.note_saved(w["id"], 30.0, 5.0)
	t.check(bool(SaveSlots.info(w["id"])["cheats"]) and Cheats.for_world(w["id"], false), "cheats: the switch is kept with the world, through a save")
	SaveSlots.set_cheats(w["id"], false)
	t.check(not Cheats.for_world(w["id"], false), "cheats: and switches off again")
	SaveSlots.delete(w["id"])
	SaveSlots.delete(w2["id"])
	if had_root == null:
		Engine.remove_meta(SaveSlots.ROOT_META)
	else:
		Engine.set_meta(SaveSlots.ROOT_META, had_root)


static func _guard_rule(t) -> void:
	var st := {}
	var ground := Vector3(10, 20, 10)
	FlightGuard.check(st, ground, 0, true)
	# A jump: up 1.2 m and down again, in the air for under a second.
	var ok := true
	var ms := 0
	for y in [0.4, 0.8, 1.1, 1.2, 1.1, 0.8, 0.4, 0.0]:
		ms += 100
		ok = ok and FlightGuard.check(st, ground + Vector3(0, y, 0), ms, false) == null
	t.check(ok, "cheats: a jump is left alone")
	# A long fall: far longer than any hover, but dropping fast all the way.
	st = {}
	FlightGuard.check(st, Vector3(0, 100, 0), 0, true)
	ok = true
	for i in range(1, 60):
		ok = ok and FlightGuard.check(st, Vector3(0, 100 - i * 1.5, 0), i * 100, false) == null
	t.check(ok, "cheats: a long fall is left alone")
	# Hanging level in the air.
	st = {}
	FlightGuard.check(st, ground, 0, true)
	var back: Variant = null
	var at_ms := 0
	for i in range(1, 40):
		back = FlightGuard.check(st, ground + Vector3(i * 0.9, 2.0, 0), i * 100, false)
		if back != null:
			at_ms = i * 100
			break
	t.check(back == ground and at_ms >= 2000, "cheats: hanging in the air is put back to the ground (%s after %d ms)" % [str(back), at_ms])
	# Rising.
	st = {}
	FlightGuard.check(st, ground, 0, true)
	t.check(FlightGuard.check(st, ground + Vector3(0, 6, 0), 100, false) == ground, "cheats: rising far above the ground is put back")
	# A late report counts for a quarter second at most.
	st = {}
	FlightGuard.check(st, ground, 0, true)
	t.check(FlightGuard.check(st, ground + Vector3(0, 1.0, 0), 30000, false) == null, "cheats: a report after a long gap isn't a long hover")


## Over real ENet on loopback: a joined player reporting a place high in the
## air is put back with the cheats off, and left there with them on.
static func _coop(t) -> void:
	var a: GameAuthority = t.authority
	var keep_stand: Vector3 = a.players[1]["pos"]
	var bx := floori(keep_stand.x)
	var bz := floori(keep_stand.z)
	var stand := Vector3(bx + 0.5, t.world.ground_height_at(bx + 0.5, bz + 0.5, VoxelWorld.ceiling_y()), bz + 0.5)
	var hroot := Node.new()
	hroot.name = "CheatHost"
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
	croot.name = "CheatClient"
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
	var got := {"pid": 0, "back": []}
	cnet.joined.connect(func(pid): got["pid"] = pid)
	cnet.put_back.connect(func(p): (got["back"] as Array).append(p))
	var hname := str(a.players[1].get("name", ""))
	Cheats.set_on(a, false)
	t.check(hnet.host(PORT, "Block") == OK and cnet.join("127.0.0.1", PORT, "Flyer") == OK, "cheats: host and client start")
	var ok: bool = t._coop_pump(nets, apis, func(): return int(got["pid"]) != 0, 8000)
	t.check(ok, "cheats: the client joins")
	if ok:
		var pid := int(got["pid"])
		t.check(not Cheats.is_on(cauth), "cheats: the client is told they are off")
		hnet._ignore_moves_until.erase(pid)
		cauth.local_pos = stand
		cnet._c_move.rpc_id(1, stand, 0.0)
		t._coop_settle(nets, apis, 4)
		var up := stand + Vector3(0, 30, 0)
		cauth.local_pos = up   # the client's own reports go on saying so
		cnet._c_move.rpc_id(1, up, 0.0)
		t._coop_pump(nets, apis, func(): return not (got["back"] as Array).is_empty(), 3000)
		var back: Array = got["back"]
		t.check(not back.is_empty() and (back[0] as Vector3).distance_to(stand) < 1.0
			and (a.players[pid]["pos"] as Vector3).y < stand.y + 1.0,
			"cheats: the host puts a flying joined player back (%s)" % str(back))
		back.clear()
		Cheats.switch(a, true)
		hnet._ignore_moves_until.erase(pid)
		cauth.local_pos = up
		cnet._c_move.rpc_id(1, up, 0.0)
		t._coop_settle(nets, apis, 6)
		t.check(back.is_empty() and (a.players[pid]["pos"] as Vector3).distance_to(up) < 1.0,
			"cheats: with them on, the host lets them fly")
		cnet.stop()
		t._coop_pump(nets, apis, func(): return a.away.has(pid), 4000)
		a.away.erase(pid)
	cnet.stop()
	hnet.stop()
	t._coop_settle(nets, apis, 3)
	t.set_multiplayer(null, hroot.get_path())
	t.set_multiplayer(null, croot.get_path())
	hroot.queue_free()
	croot.queue_free()
	a.players[1]["pos"] = keep_stand
	if hname == "":
		a.players[1].erase("name")
	else:
		a.players[1]["name"] = hname
	if a.has_meta(Chat.META):
		a.remove_meta(Chat.META)
