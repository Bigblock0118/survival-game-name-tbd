extends RefCounted
## Smoke checks for the co-op sleep messages (CoopSleep) and where a first-time
## joiner starts (JoinSpot, question 116701), from the outside review Block
## shared (2026-12-28). The players, away list and blocks are put back after.


static func run(t) -> void:
	print("-- co-op comfort: sleep messages and where a joiner starts")
	var a: GameAuthority = t.authority
	var saved: Dictionary = a.players.duplicate(true)
	var away: Dictionary = a.away.duplicate(true)
	_sleep(t, a)
	a.players.clear()
	a.players.merge(saved.duplicate(true))
	_join(t, a)
	a.players.clear()
	a.players.merge(saved)
	a.away.clear()
	a.away.merge(away)
	var net := FileAccess.get_file_as_string("res://scripts/net/net_session.gd")
	t.check(net.contains("JoinSpot.toward(") and net.contains("JoinSpot.place("),
		"a joining player is placed through JoinSpot")


static func _sleep(t, a: GameAuthority) -> void:
	var at: Vector3 = a.players[1]["pos"]
	for pid in a.players.keys():
		if pid != 1:
			a.players.erase(pid)
	var names := {1: "Block", 2: "Kyle", 3: "Sam", 4: "Ash"}
	a.players[1]["name"] = names[1]
	a.players[1]["vitals"]["asleep"] = true
	var v: Dictionary = a.players[1]["vitals"]
	v["awake"] = 5.0
	var solo := CoopSleep.sleep_text(a, 1, t.clock, v)
	t.check(solo.contains("times as fast") and not solo.contains("Waiting") and solo.contains("Press Z to get up.")
		and CoopSleep.badge(a, 1).is_empty(), "alone, sleeping reads as before (%s)" % solo.replace("\n", " / "))

	a.add_player(2, at)
	a.players[2]["name"] = names[2]
	var waiting := CoopSleep.sleep_text(a, 1, t.clock, v)
	t.check(waiting.contains("Waiting for the others to sleep (1 of 2).") and not waiting.contains("times as fast")
		and waiting.contains("5 h of exhaustion left.") and waiting.contains("Press Z to get up."),
		"a sleeper is told the others are still up (%s)" % waiting.replace("\n", " / "))
	var chip := CoopSleep.badge(a, 2)
	t.check(chip.size() == 4 and chip[0] == "Block is asleep (1/2)" and chip[1] == HudStatus.GOOD and str(chip[2]).contains("everyone sleeps"),
		"the player who is up sees who sleeps (%s)" % str(chip))
	t.check(CoopSleep.badge(a, 1).is_empty(), "the sleeper gets no chip")
	t.check(HudMeters.urgent([chip]).size() == 1, "the chip is one the HUD keeps on screen")
	# What a joined game is sent: the whole player once, then the changes.
	var mirror := Node.new()
	a.players[1]["vitals"]["asleep"] = false
	NetSync.mirror_players(mirror, a.players.duplicate(true), {}, [])
	var before := NetSync.player_lite(a.players[1])
	a.players[1]["vitals"]["asleep"] = true
	var sent: Dictionary = NetSync.mirror_players(mirror, {}, {1: StateDelta.diff(before, NetSync.player_lite(a.players[1]), 3)}, [])
	t.check(bool(sent[1]["vitals"]["asleep"]) and str(sent[1]["name"]) == "Block",
		"a joined game is told who fell asleep")
	mirror.free()
	a.players[2]["vitals"]["asleep"] = true
	var both := CoopSleep.sleep_text(a, 1, t.clock, v)
	t.check(both.contains("times as fast") and not both.contains("Waiting") and CoopSleep.badge(a, 2).is_empty(),
		"once everyone sleeps it reads as before and the chip goes")

	a.players[2]["vitals"]["asleep"] = false
	a.add_player(3, at)
	a.players[3]["name"] = names[3]
	a.players[3]["vitals"]["asleep"] = true
	t.check(CoopSleep.badge(a, 2)[0] == "Block and Sam are asleep (2/3)", "two sleepers are both named (%s)" % str(CoopSleep.badge(a, 2)))
	a.add_player(4, at)
	a.players[4]["name"] = names[4]
	a.players[4]["vitals"]["asleep"] = true
	t.check(CoopSleep.badge(a, 2)[0] == "3 are asleep (3/4)", "three or more are counted (%s)" % str(CoopSleep.badge(a, 2)))

	# Out of a one-life world: counted in neither number, and told nothing.
	a.players[4]["out"] = {}
	a.players[4]["vitals"]["asleep"] = false
	t.check(OneLife.is_out(a, 4) and CoopSleep.badge(a, 2)[0] == "Block and Sam are asleep (2/3)" and CoopSleep.badge(a, 4).is_empty(),
		"an out player counts in neither number (%s)" % str(CoopSleep.badge(a, 2)))

	var tips: Dictionary = GameData.tips()
	t.check(tips.has("friend_asleep") and ((tips.get("friend_asleep", {}) as Dictionary).get("when", {}) as Dictionary).get("status") == [CoopSleep.STATUS],
		"the chip has a first-time tip")


static func _join(t, a: GameAuthority) -> void:
	var w: VoxelWorld = t.world
	var spawn: Vector3 = a.players[1]["pos"]
	var changed: Array = []
	var put := func(b: Vector3i, s: int) -> void:
		changed.append([b, w.get_block(b.x, b.y, b.z)])
		w.set_block(b.x, b.y, b.z, s)
	var site: Vector3i = t._find_flat_site(160, 100)
	for dx in range(-4, 6):
		for dz in range(-4, 5):
			put.call(site + Vector3i(dx, 0, dz), VoxelDefs.GRASS)
			for dy in range(1, 6):
				put.call(site + Vector3i(dx, dy, dz), VoxelDefs.AIR)
	a.away.clear()
	a.players[1].erase("camp")
	t.check(JoinSpot.camp_for(a, "Kyle").is_empty() and JoinSpot.toward(a, "Kyle", spawn) == spawn
		and JoinSpot.place(a, "Kyle", spawn) == spawn, "with no camp a new player starts at the world's start")

	var b := site + Vector3i(0, 1, 0)
	put.call(b, BlockRegistry.id("leaf_bedding"))
	put.call(b + Vector3i(0, 2, 0), VoxelDefs.LIMESTONE)
	var pit := Fires.make_fire(Vector3(b.x + 3.5, b.y, b.z + 0.5))
	pit["stage"] = "out"
	var fire: int = a.entities.add(pit, true)
	t._stand(Vector3(b.x + 1.5, b.y, b.z + 0.5))
	var made := a.request_make_camp(1, b)
	t.check(made.get("ok", false), "the host makes camp (%s)" % str(made.get("reason", "")))
	if made.get("ok", false):
		var lie: Vector3 = a.players[1]["camp"]["pos"]
		var at := JoinSpot.place(a, "Kyle", spawn)
		var mover := VoxelMover.new(w, a.entities)
		t.check(at != spawn and Vector2(at.x - lie.x, at.z - lie.z).length() <= 3.01 and absf(at.y - lie.y) <= 1.0
			and not mover.collides(at), "a new player starts in the clear a few steps from the host's bed (%s, bed %s)" % [at, lie])
		t.check(JoinSpot.toward(a, "Kyle", spawn) == lie, "the land round the camp is made first")
		a.add_player(2, at)
		t.check((a.players[2]["spawn"] as Vector3) == at, "they wake there until they make their own camp")
		a.players.erase(2)

		# Someone coming back stands where they left, camp or no camp.
		a.away[5] = {"name": "Sam", "pos": spawn + Vector3(3, 0, 0), "vitals": {}}
		t.check(JoinSpot.camp_for(a, "Sam").is_empty() and JoinSpot.toward(a, "Sam", spawn) == spawn + Vector3(3, 0, 0),
			"a returning player is not moved to the camp")

		# A camp that lost its roof is no camp.
		w.set_block(b.x, b.y + 2, b.z, VoxelDefs.AIR)
		t.check(JoinSpot.place(a, "Kyle", spawn) == spawn, "a camp with no roof left is passed over")

	a.entities.remove(fire)
	changed.reverse()
	for c in changed:
		w.set_block(c[0].x, c[0].y, c[0].z, c[1])
