extends RefCounted
## Co-op and save guards (Block, 2026-12-25): pools behind dams are read back
## in only the shapes they are saved in, the F6 debug calls are the host's
## unless the host allows joined players them (ClientDebug), and a joined
## player's second hello is ignored.

const PORT := 17797


static func run(t) -> void:
	_dam_text(t)
	_coop(t)


static func _dam_text(t) -> void:
	t.check(Dams.parse_cell("Vector2i(12, -40)") == Vector2i(12, -40) and Dams.parse_cell(var_to_str(Vector2i(-3, 7))) == Vector2i(-3, 7),
		"net guards: a pool's column reads back from its saved text")
	t.check(Dams.parse_flow(var_to_str(Vector2(0.5, -1.25))) == Vector2(0.5, -1.25) and Dams.parse_flow("Vector2(0, 0)") == Vector2.ZERO,
		"net guards: a pool's flow reads back from its saved text")
	var bad := ["", "Vector2i(1.5, 2)", "Vector2i(1, 2, 3)", "Vector2(1, 2)", "Object(RefCounted)",
		"Resource(\"res://project.godot\")", "Vector2i(1, Object(RefCounted))", "[1, 2]"]
	var none := true
	for s in bad:
		if Dams.parse_cell(s) != null:
			none = false
	t.check(none and Dams.parse_flow("Vector2i(1, 2)") == null and Dams.parse_flow("Object(RefCounted)") == null
		and Dams.parse_flow("Vector2(inf, 0)") == null, "net guards: anything else is refused, never read as a value")
	# A saved pool round-trips, and an entry that isn't a pool's shape is left out.
	var a: GameAuthority = t.authority
	var saved_dams: Dictionary = a.dams.duplicate(true)
	var saved_next := int(a.dam_next)
	var site: Vector3 = a.players[1]["pos"]
	var c := Vector2i(int(site.x), int(site.z))
	var one := {7: {"seed": c, "base": 10, "level": 11, "q": 0.2, "due": INF,
		"cols": {c: [11, Vector2(0.5, 0.0), 9]}, "spill": [c + Vector2i(1, 0)]}}
	var data := Dams.to_save(one)
	data["8"] = {"seed": "Object(RefCounted)", "base": 1, "level": 2, "cols": {}, "spill": []}
	(data["7"]["cols"] as Dictionary)["Object(RefCounted)"] = [1, "Vector2(0, 0)", 1]
	(data["7"]["spill"] as Array).append("Resource(\"res://project.godot\")")
	Dams.from_save(a, data)
	var d: Dictionary = a.dams.get(7, {})
	t.check(a.dams.size() == 1 and d.get("seed") == c and (d.get("cols", {}) as Dictionary).size() == 1
		and (d["cols"] as Dictionary).has(c) and (d["cols"][c] as Array)[1] == Vector2(0.5, 0.0),
		"net guards: a saved pool loads as it was, and entries in another shape are left out (%s)" % str(a.dams.keys()))
	for k in a.dams:
		for cc in (a.dams[k]["cols"] as Dictionary):
			a.world.clear_water_over(cc.x, cc.y, int(a.dams[k]["cols"][cc][0]), a.dams[k]["cols"][cc][1])
	Dams.from_save(a, Dams.to_save(saved_dams))
	a.dam_next = saved_next


## Over real ENet on loopback.
static func _coop(t) -> void:
	var a: GameAuthority = t.authority
	var stand: Vector3 = a.players[1]["pos"]
	var hroot := Node.new()
	hroot.name = "GuardHost"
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
	croot.name = "GuardClient"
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
	var got := {"pid": 0, "results": [], "said": []}
	cnet.joined.connect(func(pid): got["pid"] = pid)
	cnet.result_arrived.connect(func(m, _a, r): (got["results"] as Array).append([m, r]))
	cauth.feedback.connect(func(_p, txt): (got["said"] as Array).append(str(txt)))
	var hname := str(a.players[1].get("name", ""))
	Cheats.set_on(a, true)   # the world's cheats on: this is the host's per-game gate
	ClientDebug.set_allowed(a, true)   # hosting must switch it off again
	t.check(hnet.host(PORT, "Block") == OK and cnet.join("127.0.0.1", PORT, "Guard") == OK, "net guards: host and client start")
	t.check(not ClientDebug.allowed(a), "net guards: hosting starts with joined players' debug tools off")
	var ok: bool = t._coop_pump(nets, apis, func(): return int(got["pid"]) != 0, 8000)
	t.check(ok, "net guards: the client joins")
	if ok:
		var pid := int(got["pid"])
		var hours := float(t.clock.hours)
		cauth.debug_skip_hours(pid, 1000.0)
		cauth.debug_set_god(pid, true)
		t._coop_pump(nets, apis, func(): return (got["results"] as Array).size() >= 2, 3000)
		var res: Array = got["results"]
		t.check(res.size() >= 2 and str((res[0][1] as Dictionary).get("reason", "")) == "debug" and str((res[1][1] as Dictionary).get("reason", "")) == "debug"
			and absf(float(t.clock.hours) - hours) < 1.0 and not GodMode.is_on(a, pid),
			"net guards: the host refuses a joined player's debug calls (%s)" % str(res))
		t.check((got["said"] as Array).has(ClientDebug.REFUSED), "net guards: and tells them only the host can use the debug tools")
		t.check(ClientDebug.refusal(a, "debug_strand_whale") == ClientDebug.REFUSED,
			"net guards: stranding a whale is also refused while debug tools are off")
		ClientDebug.set_allowed(a, true)
		cauth.debug_set_god(pid, true)
		t._coop_pump(nets, apis, func(): return GodMode.is_on(a, pid), 3000)
		t.check(GodMode.is_on(a, pid), "net guards: with the host's switch on, a joined player's god mode works as before")
		a.debug_set_god(pid, false)
		ClientDebug.set_allowed(a, false)
		# A second hello from a peer that has joined changes nothing.
		var players_before := a.players.size() + a.away.size()
		cnet._c_hello.rpc_id(1, "Someone else", NetSession.PROTOCOL, SaveSystem.VERSION, CoopBuild.info())
		t._coop_settle(nets, apis, 6)
		t.check(a.players.size() + a.away.size() == players_before and str(a.players[pid].get("name", "")) == "Guard",
			"net guards: a joined player's second hello is ignored")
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
	ClientDebug.set_allowed(a, false)
	Cheats.set_on(a, false)
	if hname == "":
		a.players[1].erase("name")
	else:
		a.players[1]["name"] = hname
	if a.has_meta(Chat.META):
		a.remove_meta(Chat.META)
