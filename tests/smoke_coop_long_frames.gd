extends RefCounted
## Smoke checks for a long frame while playing co-op (Kyle, 2026-12-28: an
## F6 jump of 3 km froze his game 64 s making the land, past the 60 s a link
## waits, and the link to Block's host dropped). The side that is about to
## make land at once says so first, and both ends of the link wait as long
## as they do for a join. Over real ENet on loopback. Own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test.

const PORT := 17789


static func run(t) -> void:
	print("-- Co-op: a long frame while playing")
	var a: GameAuthority = t.authority
	var stand: Vector3 = a.players[1]["pos"]
	var hroot := Node.new()
	hroot.name = "LongFrameHost"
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
	croot.name = "LongFrameClient"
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
	var got := {"pid": 0}
	cnet.joined.connect(func(pid): got["pid"] = pid)
	var hname := str(a.players[1].get("name", ""))
	t.check(hnet.host(PORT, "Block") == OK and cnet.join("127.0.0.1", PORT, "Ada") == OK, "long frames: host and client start")
	var ok: bool = t._coop_pump(nets, apis, func(): return int(got["pid"]) != 0, 8000)
	t.check(ok, "long frames: the client joins")
	if ok:
		var pid: int = got["pid"]
		var peer := -1
		for p in hnet._peer_pid:
			peer = int(p)
		# Both sides playing with the usual wait, as after the first half minute.
		hnet._patient(peer)
		cnet._patient(1)
		t.check(not hnet._joining.has(peer) and not cnet._joining.has(1), "long frames: a link that has played a while waits the usual time")
		# The client is about to make land at once. Only the host is polled
		# from here: the word must already be on the wire, since the client's
		# next poll comes after its long frame.
		cnet.long_frame_ahead()
		t.check(cnet._joining.has(1), "long frames: a client about to make land at once has its link to the host wait as for a join")
		var t0 := Time.get_ticks_msec()
		while not hnet._joining.has(peer) and Time.get_ticks_msec() - t0 < 3000:
			hapi.poll()
			OS.delay_msec(3)
		t.check(hnet._joining.has(peer), "long frames: the host hears of it before the client's long frame, and waits too")
		t._coop_settle(nets, apis, 3)
		# The host is about to (its own jump, a save loaded, a longer view).
		hnet._patient(peer)
		cnet._patient(1)
		hnet.long_frame_ahead()
		t.check(hnet._joining.has(peer), "long frames: a host about to make land at once has its links wait as for a join")
		t0 = Time.get_ticks_msec()
		while not cnet._joining.has(1) and Time.get_ticks_msec() - t0 < 3000:
			capi.poll()
			OS.delay_msec(3)
		t.check(cnet._joining.has(1), "long frames: its clients hear of it before the host's long frame, and wait too")
		# A client's word makes the host tell its clients to wait as well: the
		# host makes the land round the client's new place next.
		hnet._patient(peer)
		cnet.long_frame_ahead()
		cnet._patient(1)   # as if it were another client, which said nothing itself
		t._coop_pump(nets, apis, func(): return cnet._joining.has(1), 3000)
		t.check(hnet._joining.has(peer) and cnet._joining.has(1), "long frames: when a client says it is jumping far the host has every link wait, and tells its clients")
		# Going back to the usual wait: not while this side's frames are long,
		# and on a client not while the host is silent.
		var now := Time.get_ticks_msec()
		hnet._joining[peer] = now - NetSession.SETTLE_MS - 1000
		hnet._poll_ms = now - 2 * NetSession.LONG_FRAME_MS
		hnet._watch_link(0.1)
		t.check(int(hnet._joining.get(peer, -1)) == 0, "long frames: a long frame on the host starts a waiting link's count again")
		now = Time.get_ticks_msec()
		cnet._joining[1] = now - NetSession.SETTLE_MS - 1000
		cnet._heard_ms[1] = now - 2 * NetSession.LONG_FRAME_MS
		cnet._poll_ms = now - 16
		cnet._watch_link(0.016)
		t.check(cnet._joining.has(1), "long frames: a client keeps waiting while the host is silent")
		now = Time.get_ticks_msec()
		cnet._joining[1] = now - NetSession.SETTLE_MS - 1000
		cnet._heard_ms[1] = now
		cnet._poll_ms = now - 16
		cnet._watch_link(0.016)
		t.check(not cnet._joining.has(1), "long frames: and goes back to the usual wait once it has played %d s hearing from the host" % (NetSession.SETTLE_MS / 1000))
		a.away.erase(pid)
	var main_src := FileAccess.get_file_as_string("res://scripts/main.gd")
	var at := main_src.find("func _ready_regions(")
	t.check(at >= 0 and main_src.substr(at, 300).find("net.long_frame_ahead()") < main_src.substr(at, 300).find("WorldStart.ready_regions(")
		and main_src.substr(at, 300).contains("net.long_frame_ahead()"),
		"long frames: the game says so before it makes land at once (a far jump, a save loaded, a longer view)")
	cnet.stop()
	hnet.stop()
	t._coop_settle(nets, apis, 3)
	t.set_multiplayer(null, hroot.get_path())
	t.set_multiplayer(null, croot.get_path())
	hroot.queue_free()
	croot.queue_free()
	if hname == "":
		a.players[1].erase("name")
	else:
		a.players[1]["name"] = hname
