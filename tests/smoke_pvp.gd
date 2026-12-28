extends RefCounted
## Smoke checks for PvP (Pvp; asked for by Kyle, 2026-12-28): off by default,
## the host's switch, saved with the world; with it on a blow or a throw
## meets another player as it meets an animal. Found by smoke_test.gd itself.


static func run(t) -> void:
	print("-- PvP")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var site: Vector3i = t.main_site
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the PvP tests")
	if site == Vector3i(-1, -1, -1):
		return
	var errors: Array[String] = []
	Pvp.validate(GameData._db()["survival"], errors)
	t.check(errors.is_empty(), "survival.json pvp passes its check (%s)" % ", ".join(errors))
	t.check(not Pvp.is_on(a), "PvP starts off")

	var p1: Dictionary = a.players[1]
	var saved_pos: Vector3 = p1["pos"]
	var saved_vitals: Dictionary = (p1["vitals"] as Dictionary).duplicate(true)
	var gy := w.surface_block_y(site.x + 1, site.z + 1) + 1
	var at := Vector3(site.x + 1.5, gy, site.z + 1.5)
	t._stand(at)
	t._clear_inv()
	t._hold("wooden_spear")
	var other := NetSync.join_player(a, "PvpTester", at + Vector3(2.5, 0, 0))
	a.update_player_position(other, at + Vector3(2.5, 0, 0))
	a.vitals(other)["health"] = 100.0
	var eye := a._eye(1)
	var dir := (Pvp.body_box(a, other).get_center() - eye).normalized()

	# Off: the thrust passes them by.
	t.tick(5000)
	var r0 := a.request_thrust(1, dir)
	t.check(r0.get("ok", false) and not r0.get("hit", false) and Survival.health(a.vitals(other)) == 100.0,
		"with PvP off a thrust at another player doesn't hurt them")
	t.check(Pvp.find(a, 1, eye, dir, 10.0).is_empty(), "with PvP off no player is found on the line")

	# A client can't switch it.
	var ra := ReplicaAuthority.new()
	t.check(not ra.set_pvp(1, true).get("ok", true), "a co-op client can't switch PvP")
	t.check(not ReplicaAuthority.FORWARDED.has("set_pvp"), "the PvP switch is never forwarded from a client")
	ra.free()

	# On: the thrust hurts them and pushes them back.
	t.check(a.set_pvp(1, true).get("ok", false) and Pvp.is_on(a), "the host switches PvP on")
	t.check(NetSync.STATE_EVERY_MS.has("rules"), "co-op clients are sent the host's PvP switch")
	var pushed := [false]
	var on_push := func(pid: int, _p: Vector3): pushed[0] = pushed[0] or pid == other
	a.player_pushed.connect(on_push)
	t.tick(5000)
	var r1 := a.request_thrust(1, dir)
	var h1 := Survival.health(a.vitals(other))
	t.check(r1.get("hit", false) and int(r1.get("player", -1)) == other and h1 < 100.0,
		"with PvP on a thrust hurts the other player (health %.1f)" % h1)
	t.check(pushed[0], "the hit throws them back")
	a.player_pushed.disconnect(on_push)

	# A thrust well wide misses.
	t.tick(5000)
	var wide := (Pvp.body_box(a, other).get_center() + Vector3(0, 0, 1.5) - eye).normalized()
	var rw := a.request_thrust(1, wide)
	t.check(not rw.get("hit", false) and Survival.health(a.vitals(other)) == h1, "a thrust 1.5 m wide of them misses")

	# Out of reach, a throw still reaches them (a sure throw close in).
	var far := at + Vector3(6.0, 0, 0)
	a.update_player_position(other, far)
	t._hold("wooden_spear")
	var dir2 := (Pvp.body_box(a, other).get_center() - eye).normalized()
	t.tick(5000)
	var rt := Hunting.throw(a, 1, dir2, 0.0)
	t.check(rt.get("hit", false) and int(rt.get("player", -1)) == other and Survival.health(a.vitals(other)) < h1,
		"a thrown spear hits the other player 6 m off")

	# Killing them: they die like any death, with the killer named.
	a.update_player_position(other, at + Vector3(2.5, 0, 0))
	a.vitals(other)["health"] = 1.0
	t._hold("wooden_spear")
	t.tick(5000)
	var rk := a.request_thrust(1, dir)
	t.check(rk.get("killed", false) and Survival.health(a.vitals(other)) > 1.0, "a killing blow kills them, and they come back with fresh vitals")
	t.check(PlayerSurvival.cause_text("player:PvpTester").contains("PvpTester"), "the death screen names the player who killed them")

	# One's own blow never finds oneself; god mode takes no harm.
	t.check(Pvp.find(a, 1, eye, Vector3.DOWN, 3.0).is_empty(), "a player's own body is never on their own line")

	# Saved with the world; a save from before has it off.
	t.check(bool(a.to_save().get("pvp", false)), "the switch is saved with the world")
	Pvp.from_save(a, null)
	t.check(not Pvp.is_on(a), "a save from before PvP loads with it off")
	Pvp.from_save(a, true)
	t.check(Pvp.is_on(a), "a save with it on loads with it on")
	a.set_pvp(1, false)
	t.check(not Pvp.is_on(a), "the host switches it off again")

	NetSync.leave_player(a, other)
	a.players.erase(other)
	a.away.erase(other)
	p1["vitals"] = saved_vitals
	p1["pos"] = saved_pos
	t._clear_inv()
