extends RefCounted
## Smoke checks for co-op sending less (efficiency audit, question 1604,
## asked for by Block 2026-12-21): shared state that grows with the land
## walked (trails, tall grass, dams) goes to clients as changes once they
## have it whole; entity and chunk changes go only to players near them, the
## rest kept until they come near (`NetInterest`); trail wear changes too
## (question 1661). Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- Co-op: shared state sent as changes (Q1604)")
	_delta_checks(t)
	_state_checks(t)
	_trails_notes_checks(t)
	_interest_checks(t)
	_trail_interest_checks(t)


static func _delta_checks(t) -> void:
	var old := {"a": 1, "b": [1, 2], "c": {"x": 1, "y": {"deep": 1}}, "gone": true, "t": 1}
	var new := {"a": 1, "b": [1, 3], "c": {"x": 2, "y": {"deep": 2}, "z": 5}, "added": {"q": 1}, "t": "one"}
	var d := StateDelta.diff(old, new)
	var target: Dictionary = old.duplicate(true)
	StateDelta.patch(target, d)
	t.check(target == new, "StateDelta: patching the old form with its delta gives the new form (set, changed, nested, gone, type changed)")
	t.check(not (d.get("s", {}) as Dictionary).has("a") and (d.get("d", []) as Array) == ["gone"] and (d.get("n", {}) as Dictionary).has("c"),
		"StateDelta: only what changed is in the delta (%s)" % str(d))
	t.check(StateDelta.diff(new, new.duplicate(true)).is_empty(), "StateDelta: no change, empty delta")


static func _bytes(v) -> int:
	return var_to_bytes(v).compress(FileAccess.COMPRESSION_ZSTD).size()


static func _state_checks(t) -> void:
	var a: GameAuthority = t.authority
	var sync := NetSync.new(t.world, t.entities, a, t.clock)
	sync.start()
	var holder := RefCounted.new()   # stands in for a client's authority (keeps its copies in meta)
	var now := [100000000]
	var send := func() -> Dictionary:
		sync._state_next.clear()   # every key due now
		now[0] += 5000
		var dd: Dictionary = sync.collect(int(now[0]), false)
		var st: Dictionary = dd.get("state", {})
		var sd: Dictionary = dd.get("state_d", {})
		if not st.is_empty() or not sd.is_empty():
			holder.set_meta("last", NetSync.mirror_state(holder, st, sd))
		return dd
	var wear: Dictionary = a.trails["wear"]
	var keys: Array = []
	# A trails state of a few thousand worn blocks, as after a long walk.
	for i in 3000:
		var k := Vector2i(-90000 - i, -90000)
		keys.append(k)
		Trails.put(a, "wear", k, [10.0 + i % 50, t.clock.hours])
	var d1: Dictionary = send.call()
	t.check((d1.get("state", {}) as Dictionary).has("trails") and not (d1.get("state_d", {}) as Dictionary).has("trails"),
		"co-op: trails go whole the first time (no copy to change yet)")
	var whole_b := _bytes((d1.get("state", {}) as Dictionary).get("trails", {}))
	Trails.put(a, "wear", keys[5], [55.0, t.clock.hours])
	Trails.put(a, "wear", Vector2i(-91000, -91000), [1.0, t.clock.hours])
	var d2: Dictionary = send.call()
	var td: Dictionary = (d2.get("state_d", {}) as Dictionary).get("trails", {})
	var delta_b := _bytes(td)
	t.check(not td.is_empty() and not (d2.get("state", {}) as Dictionary).has("trails") and delta_b * 20 < whole_b,
		"co-op: two worn blocks later only they go (%d bytes, the whole was %d)" % [delta_b, whole_b])
	var last: Dictionary = holder.get_meta("last")
	t.check(last.get("trails", {}) == Trails.to_save(a.trails), "co-op: the client's trails, changed by the delta, match the host's")
	Trails.drop(a, "wear", keys[7])
	send.call()
	last = holder.get_meta("last")
	t.check(last.get("trails", {}) == Trails.to_save(a.trails), "co-op: a worn block faded away on the host goes on the client too")
	# Tall grass cut and a dam's pool go the same way.
	var cut_k := Vector2i(-90500, -90500)
	(a.grass["cut"] as Dictionary)[cut_k] = t.clock.hours
	a.grass["version"] = int(a.grass["version"]) + 1
	var d3: Dictionary = send.call()
	last = holder.get_meta("last")
	t.check((d3.get("state", {}) as Dictionary).has("grass") or (d3.get("state_d", {}) as Dictionary).has("grass"), "co-op: a stand of grass cut is sent")
	(a.grass["cut"] as Dictionary).erase(cut_k)
	a.grass["version"] = int(a.grass["version"]) + 1
	var d4: Dictionary = send.call()
	last = holder.get_meta("last")
	t.check((d4.get("state_d", {}) as Dictionary).has("grass") and last.get("grass", {}) == TallGrass.to_save(a.grass),
		"co-op: the next grass change goes as a change and the client's grass matches the host's")
	# Players go whole once, then as changes (their meters, their inventory).
	var ph := RefCounted.new()
	var water0 := float(a.vitals(1)["water"])
	a.vitals(1)["water"] = water0 - 0.25
	now[0] += 5000
	var p0: Dictionary = sync.collect(int(now[0]), false)
	t.check((p0.get("players", {}) as Dictionary).has(1), "co-op: a player goes whole the first time")
	NetSync.mirror_players(ph, p0.get("players", {}), p0.get("players_d", {}), [])
	a.vitals(1)["water"] = water0 - 0.5
	now[0] += 5000
	var p1: Dictionary = sync.collect(int(now[0]), false)
	var pd: Dictionary = p1.get("players_d", {})
	var mp := NetSync.mirror_players(ph, p1.get("players", {}), pd, [])
	t.check(pd.has(1) and not (p1.get("players", {}) as Dictionary).has(1) and _bytes(pd) * 4 < _bytes(NetSync.player_lite(a.players[1])),
		"co-op: a player's meter changing sends that change, not the whole player (%d bytes, the whole is %d)" % [_bytes(pd), _bytes(NetSync.player_lite(a.players[1]))])
	t.check(mp.has(1) and NetSync.player_lite(mp[1]) == NetSync.player_lite(a.players[1]), "co-op: the client's copy of the player matches the host's after the change")
	a.vitals(1)["water"] = water0
		# A newcomer has trails only from its snapshot: everyone gets them whole once more.
	sync.resend_whole()
	Trails.put(a, "wear", keys[9], [33.0, t.clock.hours])
	var d5: Dictionary = send.call()
	t.check((d5.get("state", {}) as Dictionary).has("trails"), "co-op: after a player joins, the next trails change goes whole")
	# A change arriving before the whole state is refused, not applied to nothing.
	var fresh := RefCounted.new()
	var out := NetSync.mirror_state(fresh, {}, {"trails": {"s": {"fade_h": 1.0}}})
	t.check(not out.has("trails"), "co-op: a client with no copy of the trails ignores a change to them")
	t.script_errors.take()   # its warning, on purpose
	sync.stop()
	for k in keys:
		wear.erase(k)
	wear.erase(Vector2i(-91000, -91000))


## Question 2091 (Block, 2026-12-22): the host sends the trail columns
## `Trails` noted changing, never copying, hashing or comparing the whole
## state (that was a 43 ms frame every 4 s on Block's long-played co-op world).
static func _trails_notes_checks(t) -> void:
	var a: GameAuthority = t.authority
	var sync := NetSync.new(t.world, t.entities, a, t.clock)
	sync.start()
	var holder := RefCounted.new()
	var now := [200000000]
	var send := func() -> Dictionary:
		sync._state_next.clear()
		now[0] += 5000
		var dd: Dictionary = sync.collect(int(now[0]), false)
		var st: Dictionary = dd.get("state", {})
		var sd: Dictionary = dd.get("state_d", {})
		if not st.is_empty() or not sd.is_empty():
			holder.set_meta("last", NetSync.mirror_state(holder, st, sd))
		return dd
	var keys: Array = []
	for i in 20000:   # a long-played world's worn columns, game trails and all
		var k := Vector2i(-80000 - i % 200, -80000 - floori(i / 200.0))
		keys.append(k)
		Trails.put(a, "wear", k, [30.0, t.clock.hours])
	send.call()   # whole, the first time
	t.check(not Trails.to_save(a.trails).has("_net"), "co-op: the host's notes of changed trail columns are never saved or sent")
	var quiet: Dictionary = send.call()
	t.check(not (quiet.get("state", {}) as Dictionary).has("trails") and not (quiet.get("state_d", {}) as Dictionary).has("trails"),
		"co-op: with no trail column changed, the trails check sends nothing")
	# Cost: one changed column among 20,000, against copying the whole state once.
	var t0 := Time.get_ticks_usec()
	var whole := Trails.to_save(a.trails)
	var whole_us := Time.get_ticks_usec() - t0
	var check_us := 0
	var one: Dictionary = {}
	for r in 5:
		Trails.put(a, "wear", keys[r], [31.0 + r, t.clock.hours])
		t0 = Time.get_ticks_usec()
		sync._state_next.clear()
		now[0] += 5000
		one = sync.collect(int(now[0]), false)
		check_us += Time.get_ticks_usec() - t0
		holder.set_meta("last", NetSync.mirror_state(holder, one.get("state", {}), one.get("state_d", {})))
	var ow: Dictionary = (((one.get("state_d", {}) as Dictionary).get("trails", {}) as Dictionary).get("n", {}) as Dictionary).get("wear", {})
	t.check((ow.get("s", {}) as Dictionary).keys() == [keys[4]] and check_us / 5 * 4 < whole_us,
		"co-op: one worn column among 20,000 sends just it, and a check costs a fraction of one whole copy (%d us a check, the copy %d us)" % [check_us / 5, whole_us])
	whole.clear()
	# Fading through Trails.fade drops columns as changes; the hour it ran goes too.
	for i in 3:
		Trails.put(a, "wear", keys[10 + i], [0.5, t.clock.hours - 24.0 * 400.0])
	a.trails["fade_h"] = -1.0
	send.call()
	Trails.fade(a, 0)
	var fd: Dictionary = send.call()
	var fdt: Dictionary = (fd.get("state_d", {}) as Dictionary).get("trails", {})
	var last: Dictionary = holder.get_meta("last")
	var gone: Array = ((fdt.get("n", {}) as Dictionary).get("wear", {}) as Dictionary).get("d", [])
	t.check(not a.trails["wear"].has(keys[10]) and gone.has(keys[10]) and gone.has(keys[11]) and gone.has(keys[12])
		and (fdt.get("s", {}) as Dictionary).has("fade_h") and last.get("trails", {}) == Trails.to_save(a.trails),
		"co-op: columns that faded away and the fade's hour go as a change, and the client's trails match the host's")
	# A load replaces the state whole: it goes whole, and its changes are noted from then on.
	var kept: Dictionary = a.trails
	a.trails = Trails.from_save(Trails.to_save(kept))
	var ld: Dictionary = send.call()
	Trails.put(a, "wear", keys[20], [44.0, t.clock.hours])
	var ld2: Dictionary = send.call()
	last = holder.get_meta("last")
	t.check((ld.get("state", {}) as Dictionary).has("trails") and (ld2.get("state_d", {}) as Dictionary).has("trails")
		and last.get("trails", {}) == Trails.to_save(a.trails),
		"co-op: trails replaced by a load go whole once, then as changes again")
	sync.stop()
	t.check(not a.trails.has("_net"), "co-op: stopping hosting stops noting trail columns")
	a.trails = kept
	Trails.stop_tracking(kept)
	for k in keys:
		(kept["wear"] as Dictionary).erase(k)


static func _interest_checks(t) -> void:
	var em := EntityManager.new()
	var here := Vector3(100, 40, 100)
	var far := here + Vector3(NetInterest.NEAR_M + 200.0, 0, 0)
	var near_e := {"id": 9100001, "type": "item", "pos": here + Vector3(5, 0, 5)}
	var far_e := {"id": 9100002, "type": "item", "pos": far}
	var wolf := {"id": 9100003, "type": "animal", "species": "wolf", "pos": far + Vector3(0, 0, 700)}
	for e in [near_e, far_e, wolf]:
		em.put(e)
	var near_cc := Vector3i(6, 2, 6)
	var far_cc := Vector3i(int(far.x) >> 4, 2, int(far.z) >> 4)
	var ni := NetInterest.new()
	var d := {"put": [near_e, far_e, wolf], "chunks": {near_cc: {"v": 1}, far_cc: {"v": 1}}, "players": {1: {}}}
	var got := ni.take(2, here, d, em)
	t.check((got["put"] as Array).size() == 1 and int(got["put"][0]["id"]) == 9100001 and (got["chunks"] as Dictionary).keys() == [near_cc]
		and got.has("players") and ni.owes(2) == 3,
		"co-op: a player gets the entity and chunk changes near them now; the far ones (2 entities, 1 chunk) are kept for later")
	var got3 := ni.take(3, far + Vector3(0, 0, 350), {"put": [far_e, wolf]}, em)
	t.check((got3.get("put", []) as Array).size() == 2 and ni.owes(3) == 0, "co-op: a player near the far change gets it at once")
	t.check(ni.take(2, here, {}, em).is_empty(), "co-op: nothing new and nothing near: nothing sent")
	# The far chunk changes again while kept: the newest form is what comes.
	ni.take(2, here, {"chunks": {far_cc: {"v": 2}}}, em)
	far_e["q"] = 7   # changed since it was kept (sent as it is when the player arrives)
	got = ni.take(2, far + Vector3(10, 0, 0), {}, em)
	var ids: Array = (got.get("put", []) as Array).map(func(e): return int(e["id"]))
	t.check(ids == [9100002] and int(got["put"][0].get("q", 0)) == 7 and (got.get("chunks", {}) as Dictionary).get(far_cc, {}).get("v", 0) == 2,
		"co-op: walking there brings the kept entity as it is now and the chunk as last changed (%s)" % str(ids))
	# The wolf walked to the player while it was kept: it comes wherever it went.
	(em.get_entity(9100003) as Dictionary)["pos"] = far + Vector3(20, 0, 0)
	got = ni.take(2, far + Vector3(10, 0, 0), {}, em)
	t.check((got.get("put", []) as Array).size() == 1 and int(got["put"][0]["id"]) == 9100003 and ni.owes(2) == 0,
		"co-op: an animal kept for a player comes when it walks near them, wherever it was kept")
	# A removal goes to everyone at once and cancels what was kept.
	ni.take(2, here, {"put": [far_e]}, em)
	got = ni.take(2, here, {"del": [9100002]}, em)
	t.check(got.get("del", []) == [9100002] and ni.owes(2) == 0, "co-op: a removed entity goes everywhere at once and nothing is kept for it")
	ni.take(2, here, {"put": [far_e]}, em)
	ni.forget(2)
	t.check(ni.owes(2) == 0, "co-op: a player who leaves has nothing kept (the snapshot carries it if they come back)")
	em.free()
	# Hosting starts without hashing every entity; the first join does it.
	var sync := NetSync.new(t.world, t.entities, t.authority, t.clock)
	var t0 := Time.get_ticks_usec()
	sync.start()
	var start_ms := (Time.get_ticks_usec() - t0) / 1000.0
	t.check(sync._hash.is_empty() and not sync._based, "co-op: starting to host hashes no entities (%.1f ms)" % start_ms)
	sync.baseline()
	t.check(sync._hash.size() == t.entities.entities.size(), "co-op: the first player joining hashes every entity, for the sweep")
	sync.stop()


## Trail wear sent only near each player (Block, question 1661): a change to
## a far worn column is kept for the player and comes, as the host has it
## then, when they walk near it.
static func _trail_interest_checks(t) -> void:
	var em := EntityManager.new()
	var here := Vector3(100, 40, 100)
	var far := here + Vector3(NetInterest.NEAR_M + 300.0, 0, 0)
	var near_k := Vector2i(int(here.x) + 3, int(here.z))
	var far_k := Vector2i(int(far.x), int(far.z))
	var far_gone := Vector2i(int(far.x) + 4, int(far.z) + 2)
	var host := Trails.new_state()
	host["wear"][far_gone] = [40.0, 1.0]
	var sent := Trails.to_save(host)
	var client: Dictionary = sent.duplicate(true)
	host["wear"][near_k] = [5.0, 2.0]
	host["wear"][far_k] = [6.0, 2.0]
	host["wear"].erase(far_gone)
	host["tracks"][far_k] = true
	host["fade_h"] = 2.0
	var td := StateDelta.diff(sent, Trails.to_save(host))
	var d := {"state_d": {"trails": td}, "players": {1: {}}}
	var ni := NetInterest.new()
	var got := ni.take(2, here, d, em, host)
	var gtd: Dictionary = (got.get("state_d", {}) as Dictionary).get("trails", {})
	var gw: Dictionary = (gtd.get("n", {}) as Dictionary).get("wear", {})
	t.check(not is_same(got, d) and (gw.get("s", {}) as Dictionary).keys() == [near_k] and not gw.has("d")
		and not (gtd.get("n", {}) as Dictionary).has("tracks") and (gtd.get("s", {}) as Dictionary).has("fade_h")
		and ni.owes_trails(2) == 3 and ni.owes(2) == 0,
		"co-op: a player gets trail wear changes near them; far wear, a far fade and far tracks are kept for later (%d kept)" % ni.owes_trails(2))
	t.check(is_same((d["state_d"] as Dictionary)["trails"], td) and ((td["n"] as Dictionary)["wear"]["s"] as Dictionary).size() == 2,
		"co-op: holding trail wear back for one player leaves the shared change whole for the others")
	StateDelta.patch(client, gtd)
	t.check(client["wear"].get(near_k) == host["wear"][near_k] and not client["wear"].has(far_k) and client["wear"].has(far_gone),
		"co-op: the far player's copy has the near wear, not the far wear yet")
	var got_far := ni.take(3, far, d, em, host)
	var fw: Dictionary = (got_far["state_d"]["trails"]["n"] as Dictionary)["wear"]
	t.check((fw.get("s", {}) as Dictionary).keys() == [far_k] and fw.get("d", []) == [far_gone] and ni.owes_trails(3) == 1,
		"co-op: a player out by the far wear gets it at once; only the wear by the other player is kept for them")
	host["wear"][far_k] = [9.0, 3.0]   # walked again while kept: what comes is the wear as it is then
	t.check(ni.take(2, here, {}, em, host).is_empty(), "co-op: nothing new near and nothing kept near: nothing sent")
	var walk := ni.take(2, far + Vector3(10, 0, 0), {}, em, host)
	var wtd: Dictionary = (walk.get("state_d", {}) as Dictionary).get("trails", {})
	StateDelta.patch(client, wtd)
	t.check(client == Trails.to_save(host) and ni.owes_trails(2) == 0,
		"co-op: walking there brings the kept trail wear as the host has it now, faded columns dropped, tracks too (%s)" % str(wtd))
	# Trails sent whole carry everything: nothing is kept after.
	var wd := ni.take(3, here + Vector3(0, 0, 1), {"state": {"trails": Trails.to_save(host)}}, em, host)
	t.check((wd.get("state", {}) as Dictionary).has("trails") and ni.owes_trails(3) == 0,
		"co-op: trails sent whole (after a player joins) leave nothing kept")
	em.free()
