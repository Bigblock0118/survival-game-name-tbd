extends RefCounted
## Smoke checks for the third group of fixes from Gemini's review (Block,
## 2026-12-28; docs/roadmap/code-review-fixes.md): a player who comes back to
## a co-op game can act at once, the save's absent players wait aside after
## any load, a damaged save changes nothing, a load leaves nothing of the
## world before it, and what a joined game sends is looked at before the host
## uses it. Own file, found by the step finder; `t` = the smoke test.


static func run(t) -> void:
	print("-- co-op joins, damaged saves and what a load leaves behind (from Gemini's review)")
	_joins(t)
	_requests(t)
	_damaged(t)
	_reload(t)


static func _authority(t) -> GameAuthority:
	var a := GameAuthority.new()
	t.get_root().add_child(a)
	var filled: Callable = t.world.on_filled   # setup hooks this authority to the shared world, and it is freed here
	a.setup(t.world, t.entities, t.clock)
	t.world.on_filled = filled
	var at: Vector3 = t.authority.players[1]["pos"]
	a.add_player(1, at)
	a.players[1]["name"] = "Block"
	return a


static func _joins(t) -> void:
	var filled: Callable = t.world.on_filled
	var a := _authority(t)
	t.check(t.world.on_filled == filled, "this step's own authority leaves the shared world's fill hook to the test's")
	var at: Vector3 = a.players[1]["pos"]
	var pid := NetSync.join_player(a, "Ada", at)
	a.players[pid]["last_swing"] = int(a.now_ms.call()) + 3600000   # the host's computer had run an hour longer then
	GodMode.switch(a, pid, true)
	NetSync.leave_player(a, pid)
	t.check(a.away.has(pid) and not (a.away[pid]["vitals"] as Dictionary).has(GodMode.KEY) and not GodMode.is_on(a, pid),
		"a player who leaves takes no god mode along")
	a.away[pid]["vitals"][GodMode.KEY] = true
	t.check(not ((a.to_save()["away"] as Dictionary)[pid]["vitals"] as Dictionary).has(GodMode.KEY), "nor does a save keep it for someone away")
	var again := NetSync.join_player(a, "Ada", at)
	t.check(again == pid and a._rate_ok(pid, 0.5), "a player who comes back can swing at once, whenever the host's game was started")
	# Names: the " 2" after the host's name counts too.
	t.check(NetSession.join_name(a, " Block ") == "Block 2" and NetSession.join_name(a, "") == "Player" and NetSession.join_name(a, "Ada") == "Ada",
		"a joiner with the host's name gets a 2 after it")
	a.players[pid]["name"] = "Block 2"
	t.check(NetSession.name_taken(a, NetSession.join_name(a, "Block"), [pid]) and not NetSession.name_taken(a, "Ada", [pid]),
		"and a second one with that name is asked for another")
	# One life: out under any name.
	OneLife.set_on(a, true)
	var key := "0123456789abcdef0123456789abcdef"
	JoinGuard.claim(a, pid, key)
	a.players[pid]["out"] = {"cause": "thirst"}
	t.check(OneLife.join_refusal(a, "Someone else", key) != "" and OneLife.join_refusal(a, "Someone else", key + "f") == "",
		"a player who is out of a one-life world can't come back under another name")
	NetSync.leave_player(a, pid)
	t.check(OneLife.join_refusal(a, "Someone else", key) != "", "nor after leaving")
	OneLife.set_on(a, false)
	# Hosting stopped with a join still waiting for its land.
	var net := NetSession.new()
	net.name = "StopProbe"
	t.get_root().add_child(net)
	net.set_process(false)
	net.setup(t.world, t.entities, a, t.clock)
	net.mode = "host"
	net._hellos[77] = ["Ada", 0, 0, {}, {}]
	net._joining[77] = 0
	a.set_meta(Arrivals.JOINS, {77: {"pos": at, "since": 0, "ready": true}})
	a.set_meta(Arrivals.META, {3: {"pos": at, "since": 0}})
	net.stop()
	t.check(net._hellos.is_empty() and net._joining.is_empty() and Arrivals.joins_ready(a).is_empty() and Arrivals.points(a).is_empty(),
		"stopping hosting forgets the joins that were still waiting")
	net.free()
	a.free()


static func _requests(t) -> void:
	var at := Vector3(100.0, 40.0, 100.0)
	var good := {"kind": "voxel", "micro": Vector3i(202, 80, 200), "normal": Vector3i.UP, "distance": 2.0, "material": 1,
		"position": Vector3(101.0, 40.5, 100.0), "lay": true}
	t.check(ReplicaAuthority.args_ok("request_place", ["", good]) and RequestCheck.near("request_place", ["", good], at), "a target the game makes is taken")
	t.check(ReplicaAuthority.args_ok("request_take_up", [{"kind": "entity", "id": 12}]) and ReplicaAuthority.args_ok("request_swing", [{}]),
		"so are a thing by its id alone and a swing at nothing")
	var bad := 0
	for change in [{"micro": Vector3(1, 2, 3)}, {"normal": "up"}, {"position": Vector3(NAN, 0, 0)}, {"distance": INF}, {"kind": 3}, {"kind": "door"}, {"id": "12"}]:
		if ReplicaAuthority.args_ok("request_place", ["", good.merged(change, true)]):
			bad += 1
	for gone in ["micro", "normal"]:
		var less := good.duplicate()
		less.erase(gone)
		if ReplicaAuthority.args_ok("request_swing", [less]):
			bad += 1
	t.check(bad == 0, "one in another form is refused (%d taken)" % bad)
	t.check(not ReplicaAuthority.args_ok("request_throw", [Vector3(INF, 0, 0)]) and not ReplicaAuthority.args_ok("request_steer", [NAN])
		and ReplicaAuthority.args_ok("request_steer", [1.5]), "numbers that aren't numbers are refused")
	var deep: Array = []
	for i in 8:
		deep = [deep]
	t.check(not ReplicaAuthority.args_ok("request_trade", [1, deep, []]) and not ReplicaAuthority.args_ok("request_chat", ["a".repeat(100000)]),
		"and so is what is far too deep or long")
	var far := good.merged({"micro": Vector3i(9000, 80, 200)}, true)
	t.check(not RequestCheck.near("request_swing", [far], at) and not RequestCheck.near("request_make_camp", [Vector3i(100, 4000, 100)], at)
		and RequestCheck.near("request_make_camp", [Vector3i(103, 40, 100)], at) and RequestCheck.near("request_drink", [Vector3i(204, 80, 200)], at),
		"a request names only places round its player")
	var w: VoxelWorld = t.world
	var here: Vector3 = t.authority.players[1]["pos"]
	t.check(RequestCheck.place_ok(w, here) and RequestCheck.place_ok(w, here + Vector3(0, 300, 0)) and not RequestCheck.place_ok(w, Vector3(here.x, 1.0e9, here.z))
		and not RequestCheck.place_ok(w, Vector3(1.0e7, here.y, here.z)) and not RequestCheck.place_ok(w, Vector3(NAN, 0, 0)), "and a player stands only in the map")
	# A played world opens on every side of the start (Kyle's friend walked and stood still for Kyle, 2026-12-31).
	var open := VoxelWorld.new()
	open.set_span(WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS)
	var refused := 0
	for p: Vector3 in [Vector3(108.5, 94.5, 128.5), Vector3(-143, 109, 144), Vector3(5000, 100, -5000), Vector3(-5000, 100, 5000)]:
		refused += int(not RequestCheck.place_ok(open, p))
	t.check(refused == 0 and not RequestCheck.place_ok(open, Vector3(open.size_blocks.x + 100.0, 100, 0)) and not RequestCheck.place_ok(open, Vector3(0, 100, open.min_blocks.z - 100.0)),
		"on every side of the start of a world that opens both ways (%d refused)" % refused)
	open.free()
	var g := w.ground_height_at(here.x, here.z, VoxelWorld.ceiling_y())
	var t0 := Time.get_ticks_msec()
	t.check(w.ground_height_at(here.x, here.z, 1.0e12) == g and Time.get_ticks_msec() - t0 < 100, "the ground is looked for from the world's top at most")


static func _damaged(t) -> void:
	var snap := SaveSystem.snapshot(t.world, t.entities, t.authority, t.clock)
	t.check(SaveCheck.refusal(snap) == "", "a whole save is taken (%s)" % SaveCheck.refusal(snap))
	var hours: float = t.clock.hours
	var edits: int = t.world.edit_count
	var count: int = t.entities.entities.size()
	var taken: Array = []
	var ents: Dictionary = snap["entities"]
	for part in [["chunks", null], ["entities", null], ["authority", null], ["hours", NAN], ["seed", "x"], ["entities", {"removed": ents["removed"], "list": ents["list"]}],
			["entities", ents.merged({"list": [{"id": 3, "type": "item"}]}, true)], ["authority", {"players": {1: {"pos": Vector3.ZERO}}, "work": {}}]]:
		var cut := snap.duplicate()
		cut[part[0]] = part[1]
		if SaveSystem.apply_snapshot(cut, t.world, t.entities, t.authority, t.clock)["ok"]:
			taken.append(part[0])
	t.check(taken.is_empty() and t.clock.hours == hours and t.world.edit_count == edits and t.entities.entities.size() == count,
		"a save with a part missing or broken is refused before anything changes (taken: %s)" % str(taken))
	# A save cut off as it was written (a full disk).
	var path := "user://smoke_cut.sav"
	var f := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_var({"some": range(20000)})
	f.close()
	t.check(SaveCheck.written_whole(path), "a file written to its end is whole")
	var bytes := FileAccess.get_file_as_bytes(path)
	var cut_ok := 0
	for n in [bytes.size() - 1, bytes.size() / 2, 18, 0]:
		var r := FileAccess.open(path, FileAccess.WRITE)
		r.store_buffer(bytes.slice(0, n))
		r.close()
		if SaveCheck.written_whole(path):
			cut_ok += 1
	t.check(cut_ok == 0, "one cut off anywhere isn't, and doesn't replace the last good save")
	DirAccess.remove_absolute(path)


## A load into the running game, in a small world of its own.
static func _reload(t) -> void:
	var here := Vector3(100, 40, 100)
	var w := VoxelWorld.new()
	w.set_span(1, 1, 2, 2)
	w.generate(t.world.world_seed, true, [here])
	var ents := EntityManager.new()
	t.get_root().add_child(ents)
	var a := GameAuthority.new()
	t.get_root().add_child(a)
	var clock := GameClock.new()
	clock.paused = true
	t.get_root().add_child(clock)
	GeneratedEntities.spawn_all(w, ents)
	a.setup(w, ents, clock)
	a.add_player(1, here)
	a.add_player(2, here)
	a.players[2]["name"] = "Ada"
	var snap: Dictionary = bytes_to_var(var_to_bytes(SaveSystem.snapshot(w, ents, a, clock)))
	for k in LoadReset.keys():
		a.set_meta(k, {})
	FloatingItems.set_budget_us(a, 123)
	var edits := w.edit_count
	var r := SaveSystem.apply_snapshot(snap, w, ents, a, clock)
	var left: Array = LoadReset.keys().filter(func(k): return a.has_meta(k))
	t.check(r["ok"] and w.edit_count > edits, "a load counts as a change to the blocks, so cellars, shelters and pens are looked at again")
	t.check(left.is_empty() and int(a.get_meta(FloatingItems.BUDGET_META, 0)) == 123, "and drops what was going on in the world before it, not the session's own settings (left: %s)" % str(left))
	NetSync.park_absent(a, [1])
	t.check(a.players.keys() == [1] and a.away.has(2), "the save's other players wait aside")
	var src := (load("res://scripts/main.gd") as GDScript).source_code.get_slice("func _load_save", 1).get_slice("\nfunc ", 0)
	t.check(src.contains("NetSync.park_absent(") and src.contains("unlock_notes.start(world_id)"), "main does so after every load, and tells of unlocks afresh")
	if w.gen.job_region() != null:
		w.gen.step_job(-1.0)
	w.prefill_poll(true)
	a.free()
	ents.free()
	clock.free()
	w.free()
