extends RefCounted
## Smoke checks for the animal AI pass (first draft): steering round what
## blocks an animal, stalking senses (motion and cover), the alert pause,
## herds and their alarm, wolf packs taking turns, and wounds that bleed and
## leave a blood trail. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- animal AI: steering, stalking, herds, wolf packs, wounds")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the animal AI tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_hours := a.clock.hours
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	var gy := w.surface_block_y(site.x + 2, site.z + 2) + 1
	var at := Vector3(site.x + 2.5, gy, site.z + 2.5)
	var far := at + Vector3(0, 0, 60)
	a.clock.hours = 48.0 + 19.0   # dusk: hares and deer are about
	_clear_animals(a)

	# --- steering: round a wall instead of stopping at it ------------------
	t._stand(far)
	var wall := []
	for dz in range(-1, 2):
		for dy in 3:
			var b := Vector3i(floori(at.x) + 2, gy + dy, floori(at.z) + dz)
			wall.append([b, w.get_block_raw(b.x, b.y, b.z)])
			w.set_block(b.x, b.y, b.z, VoxelDefs.GRANITE)
	var hare := Animals.make("hare", at)
	var hid := a.entities.add(hare)
	hare["goal"] = at + Vector3(4, 0, 0)
	for i in 120:
		hare["goal"] = at + Vector3(4, 0, 0)
		Animals._move(a, hare, 1.0, 0.1)
	t.check((hare["pos"] as Vector3).x > at.x + 2.5,
		"an animal steers round a wall in its way instead of stopping at it (x %.1f past %.1f)" % [(hare["pos"] as Vector3).x - at.x, 2.5])
	a.entities.remove(hid)

	# --- cover: a wall between hides the player ---------------------------
	var open_m := AnimalSenses.cover_mult(a, at + Vector3(4.5, 0, 0), 0.3, at + Vector3(8.5, 0, 0))
	var hid_m := AnimalSenses.cover_mult(a, at + Vector3(-1.5, 0, 0), 0.3, at + Vector3(5.5, 0, 0))
	t.check(hid_m < open_m and hid_m >= float(AnimalSenses.cfg()["min_cover_mult"]) - 0.001,
		"blocks between an animal and the player hide the player (cover x%.2f behind the wall, x%.2f in the open)" % [hid_m, open_m])
	for wb in wall:
		var b: Vector3i = wb[0]
		w.set_block(b.x, b.y, b.z, int(wb[1]))

	# --- stalking: motion sets how close you get --------------------------
	t.check(AnimalSenses.motion_mult(0.0) < 0.6 and is_equal_approx(AnimalSenses.motion_mult(4.3), 1.0) and AnimalSenses.motion_mult(6.8) > 1.3,
		"standing still lets you get closer, sprinting scares from further off (x%.2f / x%.2f / x%.2f)" % [AnimalSenses.motion_mult(0.0), AnimalSenses.motion_mult(4.3), AnimalSenses.motion_mult(6.8)])
	t._stand(at)
	hare = Animals.make("hare", at + Vector3(6.5, 0, 0))
	hid = a.entities.add(hare)
	AnimalSenses.set_speed(a, 1, 0.0)
	for i in 5:
		Animals.step(a, hare, 0.1)
	t.check(hare["state"] != "flee", "a hare 6.5 m off stays put while you stand still (%s)" % hare["state"])
	AnimalSenses.set_speed(a, 1, 1.5)
	Animals.step(a, hare, 0.1)
	t.check(hare["state"] == "alert",
		"moving slowly closer, it stops and watches you first (%s, alarm at %.1f m)" % [hare["state"], AnimalSenses.alarm_distance(a, hare, 1, Animals.flee_distance(a, hare))])
	t.check(Animals.describe(a, hare).contains("watching"), "aiming at it says it is watching you")
	AnimalSenses.set_speed(a, 1, 6.8)
	for i in 10:
		Animals.step(a, hare, 0.1)
	t.check(hare["state"] == "flee" and (hare["pos"] as Vector3).distance_to(at) > 7.0, "sprinting at it, it bolts")
	a.entities.remove(hid)

	# --- herds: spawned together, kept together, bolting together ---------
	t._stand(far)
	var lead := Animals.make("red_deer", at)
	var lid := a.entities.add(lead)
	var mids := AnimalGroups.spawn_members(a, lid, lead, 4)
	var all_in := mids.size() >= 2
	for m in mids:
		var me := a.entities.get_entity(m)
		if int(me.get("herd", -1)) != lid or (me["pos"] as Vector3).distance_to(at) > 8.0:
			all_in = false
	t.check(all_in and int(lead["herd"]) == lid, "a red deer herd spawns together around its leader (%d members)" % mids.size())
	var stray := a.entities.get_entity(int(mids[0])) if not mids.is_empty() else {}
	if not stray.is_empty():
		stray["pos"] = at + Vector3(20, 0, 0)
		var back = AnimalGroups.herd_goal(a, stray)
		t.check(back != null and (back as Vector3).distance_to(at) < 5.0, "a deer that strays heads back to its leader")
		stray["pos"] = at + Vector3(1.5, 0, 1.0)
	# The leader bolts from a sprinting player: the herd goes with it.
	t._stand(at + Vector3(-6, 0, 0))
	AnimalSenses.set_speed(a, 1, 6.8)
	Animals.step(a, lead, 0.1)
	var bolted := 0
	for m in mids:
		if a.entities.get_entity(m)["state"] == "flee":
			bolted += 1
	t.check(lead["state"] == "flee" and bolted == mids.size(), "when one bolts, its herd bolts too (%d of %d)" % [bolted, mids.size()])
	# Scared, a member keeps running for a while with no player near.
	t._stand(far)
	var m0 := a.entities.get_entity(int(mids[0])) if not mids.is_empty() else {}
	if not m0.is_empty():
		var p0: Vector3 = m0["pos"]
		for i in 10:
			Animals.step(a, m0, 0.1)
		t.check(m0["state"] == "flee" and (m0["pos"] as Vector3).distance_to(p0) > 1.0, "set off by its herd, a deer keeps running for a while")
	# The leader dies: the lowest id left leads.
	a.entities.remove(lid)
	if not m0.is_empty():
		var nl := AnimalGroups.leader_of(a, m0)
		var lowest := int(mids[0])
		t.check((nl.is_empty() and int(m0["id"]) == lowest) or int(nl.get("id", -1)) == lowest,
			"when the leader is gone, the next deer leads the herd")
	_clear_animals(a)

	# --- spawning a group under max_near ---------------------------------
	a.clock.hours = 48.0 + 20.0
	t._stand(at)
	for i in 8:
		a.clock.hours += 0.05
		Animals.keep_population(a)
	var by_herd := {}
	var deer := 0
	for e in a.entities.typed("animal"):
		if e["species"] == "red_deer" and not Husbandry.is_young(e):
			deer += 1
			if e.has("herd"):
				by_herd[int(e["herd"])] = int(by_herd.get(int(e["herd"]), 0)) + 1
	t.check(deer <= int(Animals.spec("red_deer")["max_near"]), "herds spawn within the species' max_near (%d red deer)" % deer)
	_clear_animals(a)

	# --- wolf packs: one lunges at a time, the rest circle ----------------
	a.clock.hours = 48.0 + 23.0
	t._stand(at)
	var wl := Animals.make("wolf", at + Vector3(3, 0, 0))
	var wlid := a.entities.add(wl)
	var pack := [wl]
	for m in AnimalGroups.spawn_members(a, wlid, wl, 3):
		pack.append(a.entities.get_entity(m))
	for wo in pack:
		wo["pos"] = at + ((wo["pos"] as Vector3) - at).normalized() * 3.0 if (wo["pos"] as Vector3).distance_to(at) > 0.5 else at + Vector3(3, 0, 0)
		Animals.step(a, wo, 0.05)
	var lungers := 0
	for wo in pack:
		if AnimalGroups.is_lunger(a, wo):
			lungers += 1
	t.check(pack.size() >= 2 and lungers == 1, "a wolf pack takes turns: one closes in, the others wait (%d wolves, %d lunging)" % [pack.size(), lungers])
	var circle_ok := true
	for wo in pack:
		if not AnimalGroups.is_lunger(a, wo):
			var c := AnimalGroups.circle_spot(a, wo, at)
			if absf(Vector2(c.x - at.x, c.z - at.z).length() - float(AnimalGroups.cfg()["circle_m"])) > 0.01:
				circle_ok = false
	t.check(circle_ok, "the waiting wolves circle at %s" % Units.length(float(AnimalGroups.cfg()["circle_m"])))
	var h0 := a.clock.hours
	a.clock.hours += float(AnimalGroups.cfg()["turn_s"]) * 24.0 / GameClock.REAL_SECONDS_PER_DAY
	var first := -1
	var second := -1
	for wo in pack:
		if AnimalGroups.is_lunger(a, wo):
			second = int(wo["id"])
	a.clock.hours = h0
	for wo in pack:
		if AnimalGroups.is_lunger(a, wo):
			first = int(wo["id"])
	t.check(first != second, "the turn to lunge passes to another wolf")
	# Beat off the leader: the pack leaves.
	var s := Animals.spec("wolf")
	for i in int(s["flee_after_hits"]):
		Animals.hurt(a, wl, 1.0, 1)
	var left := 0
	for wo in pack:
		if wo["state"] == "leave":
			left += 1
	t.check(wl["state"] == "flee" and left == pack.size() - 1, "when the pack's leader is beaten off, the pack leaves (%d)" % left)
	_clear_animals(a)

	# --- wounds: bleeding, a blood trail, bleeding out --------------------
	a.clock.hours = 48.0 + 20.0
	t._stand(far)
	var stag := Animals.make("red_deer", at)
	var sid := a.entities.add(stag)
	Animals.hurt(a, stag, 20.0, 1)
	t.check(Wounds.bleeding(stag) and a.entities.typed("blood").size() == 1, "a hit that doesn't kill makes it bleed, a first drop where it was hit")
	t.check(Animals.describe(a, stag).contains("bleeding"), "aiming at it says it is bleeding")
	var hp0 := float(stag["hp"])
	var sp0 := Wounds.speed_mult(stag)
	stag["pos"] = at + Vector3(3, 0, 0)
	a.clock.hours += 0.25
	Wounds.step(a, stag)
	t.check(float(stag["hp"]) < hp0 and a.entities.typed("blood").size() == 2 and Wounds.speed_mult(stag) < sp0 + 0.001 and sp0 < 1.0,
		"it loses health as it bleeds, slows, and leaves drops as it goes (%d drops, health %d)" % [a.entities.typed("blood").size(), roundi(float(stag["hp"]))])
	var hit := a.entities.raycast(at + Vector3(0, 0.6, 0), Vector3.DOWN, 2.0)
	t.check(hit.is_empty() or a.entities.get_entity(int(hit["id"]))["type"] != "blood", "blood drops are never aimed at")
	# A light wound clots before it kills.
	var hare2 := Animals.make("roe_deer", at + Vector3(0, 0, 4))
	var h2 := a.entities.add(hare2)
	Animals.hurt(a, hare2, 4.0, 1)
	a.clock.hours += 24.0
	Wounds.step(a, hare2)
	t.check(not a.entities.get_entity(h2).is_empty() and not Wounds.bleeding(hare2) and float(hare2["hp"]) > 0.0,
		"a light wound clots and the animal lives (health %d)" % roundi(float(hare2["hp"])))
	a.entities.remove(h2)
	a.entities.remove(sid)
	# Two heavy hits: it bleeds out where it stands, a carcass to find.
	stag = Animals.make("red_deer", at)
	sid = a.entities.add(stag)
	Animals.hurt(a, stag, 25.0, 1)
	Animals.hurt(a, stag, 25.0, 1)
	var carcasses0 := a.entities.typed("carcass").size()
	for i in 12:
		a.clock.hours += 0.25
		if Wounds.step(a, stag):
			break
	t.check(a.entities.get_entity(sid).is_empty() and a.entities.typed("carcass").size() == carcasses0 + 1,
		"a badly wounded deer bleeds out, leaving a carcass")
	var jr: Array = a.players[1].get("journal", [])
	var noted := false
	for j in jr:
		if str((j as Dictionary).get("k", "")) == "kill:red_deer":
			noted = true
	t.check(noted, "bleeding out counts as the hunter's kill in the journal")
	a.clock.hours += float(Wounds.cfg()["fade_h"]) + 0.1
	Wounds.fade(a)
	t.check(a.entities.typed("blood").is_empty(), "blood drops fade after a game day")
	for c in a.entities.typed("carcass"):
		if (c["pos"] as Vector3).distance_to(at) < 10.0:
			a.entities.remove(int(c["id"]))

	_clear_animals(a)
	a.clock.hours = saved_hours
	t._stand(saved_pos)
	a.players[1]["pos"] = saved_pos
	AnimalSenses.set_speed(a, 1, 0.0)


static func _clear_animals(a: GameAuthority) -> void:
	for e in a.entities.typed("animal"):
		a.entities.remove(int(e["id"]))
	for b in a.entities.typed("blood"):
		a.entities.remove(int(b["id"]))
