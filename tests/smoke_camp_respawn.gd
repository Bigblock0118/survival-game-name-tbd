extends RefCounted
## Smoke checks for camps as respawn points (HomeCamp; asked for by Block,
## 2026-12-20, who chose "fire, bed and cover" on a card): what a camp needs,
## making camp with hold E on the bed, waking there after death, a camp that
## is lost, one camp per player, co-op forwarding, the panel and death screen
## words. Kept in its own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- camps as respawn points (HomeCamp)")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var saved_p: Dictionary = a.players[1].duplicate(true)
	var changed: Array = []
	var put := func(b: Vector3i, s: int) -> void:
		changed.append([b, w.get_block(b.x, b.y, b.z)])
		w.set_block(b.x, b.y, b.z, s)
	# Clear the air over the site so nothing generated covers the bed.
	for dx in range(-1, 6):
		for dz in range(-1, 3):
			for dy in range(1, 6):
				put.call(site + Vector3i(dx, dy, dz), VoxelDefs.AIR)
	var said: Array[String] = []
	var listen := func(pid: int, text: String) -> void:
		if pid == 1:
			said.append(text)
	a.feedback.connect(listen)
	var fires: Array[int] = []

	var b := site + Vector3i(0, 1, 0)
	put.call(b, BlockRegistry.id("leaf_bedding"))
	t._stand(Vector3(b.x + 1.5, b.y, b.z + 0.5))
	a.players[1].erase("camp")
	var need := HomeCamp.missing(w, a.entities, b)
	t.check(need.size() == 2 and need[0].contains("fire pit") and need[1].contains("roof"),
		"a bed alone is not a camp: it needs a fire pit and a roof (%s)" % str(need))
	var r := a.request_make_camp(1, b)
	t.check(not r.get("ok", false) and str(r.get("reason", "")).contains("fire pit") and not a.players[1].has("camp"),
		"making camp on a bare bed is refused and says what's missing (%s)" % str(r.get("reason", "")))
	t.check(not a.request_make_camp(1, b + Vector3i(1, 0, 0)).get("ok", false), "making camp needs bedding")

	# A fire pit too far away doesn't count; one within the radius does, lit or not.
	var far := Fires.make_fire(Vector3(b.x + 0.5 + HomeCamp.radius_m() + 2.0, b.y, b.z + 0.5))
	fires.append(a.entities.add(far, true))
	t.check(not HomeCamp.has_fire_pit(w, a.entities, b), "a fire pit past %.0f m is not part of the camp" % HomeCamp.radius_m())
	var pit := Fires.make_fire(Vector3(b.x + 3.5, b.y, b.z + 0.5))
	pit["stage"] = "out"
	fires.append(a.entities.add(pit, true))
	t.check(HomeCamp.has_fire_pit(w, a.entities, b), "a cold fire pit a few metres from the bed counts")
	t.check(not HomeCamp.has_cover(w, b), "open sky over the bed is no roof")
	t.check(not bool(HomeCamp.hint(w, a.entities, b, null)[1]) and str(HomeCamp.hint(w, a.entities, b, null)[0]).contains("roof"),
		"the crosshair line says the roof is missing")

	# A roof two blocks over the bed makes it a camp.
	var roof := b + Vector3i(0, 2, 0)
	put.call(roof, VoxelDefs.LIMESTONE)
	t.check(HomeCamp.missing(w, a.entities, b).is_empty() and bool(HomeCamp.hint(w, a.entities, b, null)[1]),
		"bed, fire pit and roof together make a camp")
	t._stand(Vector3(b.x + 1.5 + 8.0, b.y, b.z + 0.5))
	t.check(not a.request_make_camp(1, b).get("ok", false), "making camp needs the bed in reach")
	t._stand(Vector3(b.x + 1.5, b.y, b.z + 0.5))
	said.clear()
	r = a.request_make_camp(1, b)
	t.check(r.get("ok", false) and a.players[1].has("camp") and a.players[1]["camp"]["bed"] == b and said.size() == 1 and said[0].contains("make camp"),
		"hold E on the bed makes camp there (%s)" % str(said))
	t.check(str(HomeCamp.hint(w, a.entities, b, a.players[1]["camp"])[0]) == "Your camp", "the crosshair knows it is your camp")
	t.check(HomeCamp.status_text(a, 1).begins_with("Camp: ") and HomeCamp.status_text(a, 1).contains("wake there"),
		"the Surroundings panel names your camp (%s)" % HomeCamp.status_text(a, 1))
	t.check(Surroundings.text(Surroundings.report(a, 1)).contains("Camp: "), "the Surroundings text has the camp line")
	var saved: Dictionary = a.to_save()["players"][1]
	t.check(saved.has("camp") and saved["camp"]["bed"] == b, "the camp is saved with the player")

	# Death: wake on the camp's bed.
	var lie := Shapes.lie_point(w, b)
	t._stand(Vector3(b.x + 40.5, b.y, b.z + 0.5))
	PlayerSurvival.die(a, 1, "thirst")
	var p: Dictionary = a.players[1]
	t.check((p["pos"] as Vector3).distance_to(lie) < 0.01 and bool(p["woke_at_camp"]) and p.has("camp"),
		"after death you wake on your camp's bed (%s)" % str(p["pos"]))
	t.check(HomeCamp.woke_at(p["camp"], p["pos"]) and not HomeCamp.woke_at(null, p["pos"]), "the death screen can tell you woke at camp")
	var dt := DeathScreen.texts({"cause": "thirst", "at": Vector3(b.x + 40, b.y, b.z), "spawn": lie, "camp": true, "lived_h": 5.0, "deaths": 1})
	t.check(str(dt["body"]).contains("bed at camp") and str(dt["body"]).contains("to the east"),
		"the death screen says you wake at camp and which way your things lie (%s)" % str(dt["body"]))

	# A second camp replaces the first.
	var b2 := site + Vector3i(2, 1, 0)
	put.call(b2, BlockRegistry.id("leaf_bedding"))
	put.call(b2 + Vector3i(0, 2, 0), VoxelDefs.LIMESTONE)
	t._stand(Vector3(b2.x + 0.5, b2.y, b2.z + 1.5))
	said.clear()
	r = a.request_make_camp(1, b2)
	t.check(r.get("ok", false) and a.players[1]["camp"]["bed"] == b2 and said[0].contains("old camp"),
		"making camp elsewhere moves your one camp there (%s)" % str(said))

	# Co-op: each player has their own camp.
	var other := 7
	a.add_player(other, Vector3(b.x + 1.5, b.y, b.z + 0.5))
	r = a.request_make_camp(other, b)
	t.check(r.get("ok", false) and a.players[other]["camp"]["bed"] == b and a.players[1]["camp"]["bed"] == b2,
		"another player makes their own camp, and yours stays where it was")
	t.check(ReplicaAuthority.args_ok("request_make_camp", [b]) and not ReplicaAuthority.args_ok("request_make_camp", [Vector3(b)]),
		"co-op clients can make camp (forwarded with the bed's block)")
	PlayerSurvival.die(a, other, "thirst")
	t.check((a.players[other]["pos"] as Vector3).distance_to(lie) < 0.01, "the other player wakes at their own camp")
	a.players.erase(other)

	# A lost camp: take the roof away, and death sends you to the start.
	put.call(b2 + Vector3i(0, 2, 0), VoxelDefs.AIR)
	said.clear()
	t._stand(Vector3(b.x + 40.5, b.y, b.z + 0.5))
	PlayerSurvival.die(a, 1, "thirst")
	p = a.players[1]
	var lost := ""
	for s in said:
		if s.contains("camp is gone"):
			lost = s
	t.check((p["pos"] as Vector3).distance_to(p["spawn"]) < 0.01 and not bool(p["woke_at_camp"]) and not p.has("camp")
		and lost.contains("roof"), "a camp that lost its roof is gone: you wake at the start and are told why (%s)" % lost)
	t.check(HomeCamp.status_text(a, 1).contains("none"), "with no camp the panel says how to make one")

	a.feedback.disconnect(listen)
	for id in fires:
		a.entities.remove(id)
	changed.reverse()
	for c in changed:
		var cb: Vector3i = c[0]
		w.set_block(cb.x, cb.y, cb.z, int(c[1]))
	a.players[1] = saved_p
