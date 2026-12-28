extends RefCounted
## Smoke checks for a joined player turning up in land the host hasn't made
## (2026-12-28, the co-op jump freezes): Kyle's F6 jump to the sea froze
## Block's hosting game for 9 to 19 s, the host making the land round Kyle's
## new place in one frame as soon as it took the move. The host now holds
## such a move where it last had the player (Arrivals), makes that land in
## the background, and takes the move once it is made. Own file, found by
## the step finder; `t` = the smoke test.


static func run(t) -> void:
	print("-- Co-op: the host holds a joined player's jump until the land there is made")
	var net := (load("res://scripts/net/net_session.gd") as GDScript).source_code
	var mv := net.get_slice("func _c_move", 1).get_slice("\nfunc ", 0)
	t.check(mv.contains("if not Arrivals.hold(authority, pid, pos):")
		and mv.find("Arrivals.hold(") < mv.find("authority.update_player_position(pid, pos)"),
		"a joined player's move goes through Arrivals.hold before the host takes it")
	var seed: int = t.world.world_seed
	var here := Vector3(100, 40, 100)
	var far := Vector3(760, 40, 760)   # a region the start doesn't make
	var w := VoxelWorld.new()
	w.set_span(1, 1, 2, 2)
	w.generate(seed, true, [here])
	w.keep_m = 100.0
	var ents := EntityManager.new()
	t.get_root().add_child(ents)
	var a := GameAuthority.new()
	t.get_root().add_child(a)
	a.setup(w, ents, t.clock)
	a.add_player(1, here)
	a.add_player(2, here)
	w.prefill(w.columns_near(here, 24.0))
	var rf := WorldGenerator.region_of_column(Vector2i(floori(far.x / 16.0), floori(far.z / 16.0)))
	var near_step := here + Vector3(1.5, 0, 0)
	t.check(not Arrivals.hold(a, 1, near_step), "a move in land the host has is taken at once")
	t.check(w.gen.region_in_map(rf) and not w.gen.is_built(rf), "the far place's region isn't made yet")
	var t0 := Time.get_ticks_msec()
	var held := Arrivals.hold(a, 2, far)
	var hold_ms := Time.get_ticks_msec() - t0
	t.check(held and Arrivals.is_held(a, 2) and (a.players[2]["pos"] as Vector3).distance_to(here) < 0.01
		and not w.gen.is_built(rf) and hold_ms < 200,
		"a jump into land not made is held where the host had the player, nothing made at once (%d ms)" % hold_ms)
	t.check(Arrivals.points(a).size() == 1 and Arrivals.points(a)[0] == far, "the held place is listed for the background")
	# The host's frames go on, the land there made a little each frame.
	var frames := 0
	var worst := 0
	var t_all := Time.get_ticks_msec()
	while Arrivals.is_held(a, 2) and frames < 20000:
		var tf := Time.get_ticks_usec()
		a.tick(0.016)
		worst = maxi(worst, Time.get_ticks_usec() - tf)
		frames += 1
	var all_ms := Time.get_ticks_msec() - t_all
	var cols := w.columns_near(far, Arrivals.FILL_M)
	t.check(not Arrivals.is_held(a, 2) and (a.players[2]["pos"] as Vector3).distance_to(far) < 0.01
		and w.gen.is_built(rf) and Arrivals.filled_all(w, cols),
		"once its region is made and the columns round it filled, the move is taken (%d frames, %d ms)" % [frames, all_ms])
	t.check(worst < 1500000, "no host frame on the way took long (worst %d ms; making the region at once took seconds)" % (worst / 1000))
	# The first frames after the move read the land round the player: all made.
	var t1 := Time.get_ticks_usec()
	for i in 5:
		a.tick(GameAuthority.UNLOAD_INTERVAL)
	var after := Time.get_ticks_usec() - t1
	t.check(after < 1500000, "the host's first frames with the player there make nothing at once (%d ms)" % (after / 1000))
	# A held player who leaves is let go.
	var other := Vector3.INF
	for rz in range(-1, 2):
		for rx in range(-1, 2):
			var r := Vector2i(rx, rz)
			if other == Vector3.INF and w.gen.region_in_map(r) and not w.gen.is_built(r) and not w.gen.is_building(r):
				other = Vector3((rx + 0.5) * WorldGenerator.REGION, 40, (rz + 0.5) * WorldGenerator.REGION)
	t.check(other != Vector3.INF and Arrivals.hold(a, 2, other), "a second jump into land not made is held (%s)" % other)
	a.players.erase(2)
	a.tick(0.016)
	t.check(not Arrivals.is_held(a, 2) and Arrivals.points(a).is_empty(), "a held player who leaves is let go")
	if w.gen.job_region() != null:
		w.gen.step_job(-1.0)
	w.prefill_poll(true)
	a.free()
	ents.free()
	w.free()
