extends RefCounted
## Smoke checks for the rest of the animal AI pass (Block's answers to
## questions 216-220): the sneak key and the crouch others see, lone wolves
## before packs, bedding down and flushing (G), wolves and foxes hunting
## prey (D) and animals walking into traps and food stores (F). Own file so
## parallel branches don't collide in smoke_test.gd; run from there with
## `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- animal AI pass 2: sneaking, lone wolves, bedding, predators, walk-ins")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the animal AI pass 2 tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_hours := a.clock.hours
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	var gy := w.surface_block_y(site.x + 2, site.z + 2) + 1
	var at := Vector3(site.x + 2.5, gy, site.z + 2.5)
	var far := at + Vector3(0, 0, 70)
	_clear(a)

	# --- sneaking (question 216) -------------------------------------------
	a.clock.hours = 48.0 + 19.0
	t._stand(at)
	var r := a.request_sneak(1, true)
	t.check(bool(r.get("ok", false)) and AnimalSenses.sneaking(a, 1), "the sneak key marks the player as sneaking")
	var slow := 4.3 * AnimalSenses.sneak_speed()
	AnimalSenses.set_speed(a, 1, slow)
	var sneak_m := AnimalSenses.player_motion_mult(a, 1)
	a.request_sneak(1, false)
	var walk_m := AnimalSenses.player_motion_mult(a, 1)
	t.check(sneak_m < walk_m and absf(sneak_m - float(AnimalSenses.cfg()["sneak_mult"])) < 0.001 and sneak_m < 0.6,
		"sneaking at a third of the walking pace counts as nearly still (x%.2f sneaking, x%.2f walking as slowly)" % [sneak_m, walk_m])
	var hare := Animals.make("hare", at + Vector3(5.8, 0, 0))
	var hid := a.entities.add(hare)
	a.request_sneak(1, true)
	AnimalSenses.set_speed(a, 1, slow)
	for i in 3:
		Animals.step(a, hare, 0.1)
	t.check(hare["state"] != "flee", "a hare %s off stays put while you sneak up (%s)" % [Units.length(5.8), hare["state"]])
	a.request_sneak(1, false)
	AnimalSenses.set_speed(a, 1, 4.3)
	for i in 3:
		Animals.step(a, hare, 0.1)
	t.check(hare["state"] == "flee", "walking up the same way, it bolts")
	a.entities.remove(hid)
	AnimalSenses.set_speed(a, 1, 0.0)
	t.check(ReplicaAuthority.FORWARDED.has("request_sneak"), "co-op clients forward the sneak key to the host")
	var st := PlayerRig.new_state()
	PlayerRig.step(st, at, 0.1, false, false, true)
	var low := PlayerRig.step(st, at, 0.1, false, false, true)
	var hp: Vector3 = (low["pose"] as Dictionary).get("hips_pos", Vector3.ZERO)
	t.check(str(st["stance"]) == "sneak" and hp.y < -0.2, "other players see a sneaking player crouch low (hips %.2f)" % hp.y)

	# --- lone wolves first, packs later (question 218) -------------------
	a.clock.hours = 24.0 + 23.0   # the second night
	t.check(Animals.lone_night(a, "wolf") and Animals.max_near_now(a, "wolf") == 1,
		"on the first nights wolves come singly (night %d, at most %d)" % [Animals.night_number(a, "wolf"), Animals.max_near_now(a, "wolf")])
	a.clock.hours = 24.0 * float(Animals.spec("wolf")["packs_from_night"]) + 23.0
	t.check(not Animals.lone_night(a, "wolf") and Animals.max_near_now(a, "wolf") == int(Animals.spec("wolf")["max_near"]),
		"from night %d they come in packs" % Animals.night_number(a, "wolf"))
	t.check(not Animals.lone_night(a, "hare"), "species without packs are untouched")

	# --- bedding down and flushing (G) --------------------------------------
	a.clock.hours = 48.0 + 12.0   # midday: hares rest
	t._stand(far)
	var bh := Animals.make("hare", at)
	var bid := a.entities.add(bh)
	for i in 400:
		Animals.step(a, bh, 0.1)
		if AnimalBeds.bedded(bh):
			break
	t.check(AnimalBeds.bedded(bh) and Animals.describe(a, bh).contains("bedded"),
		"outside its hours a hare beds down in cover (%s, %s from where it was)" % [bh["state"], Units.length((bh["pos"] as Vector3).distance_to(at))])
	var bed_pos: Vector3 = bh["pos"]
	for i in 20:
		Animals.step(a, bh, 0.1)
	t.check(AnimalBeds.bedded(bh) and (bh["pos"] as Vector3).distance_to(bed_pos) < 0.01, "bedded, it lies still")
	var rest_d := AnimalSenses.alarm_distance(a, bh, 1, Animals.flee_distance(a, bh))
	var bed_d := AnimalSenses.alarm_distance(a, bh, 1, Animals.flee_distance(a, bh) * AnimalBeds.lie_mult(bh))
	t.check(bed_d < rest_d, "bedded, it holds tight: you get closer (%s against %s)" % [Units.length(bed_d), Units.length(rest_d)])
	var hours := Animals.scare_hours(bh)
	t._stand(bed_pos + Vector3(-1.5, 0, 0))
	AnimalSenses.set_speed(a, 1, 4.3)
	Animals.step(a, bh, 0.1)
	t.check(bh["state"] == "flee" and AnimalBeds.burst(a, bh) > 1.0 and float(bh["scared_h"]) - a.clock.hours > hours * 1.2,
		"walk right up and it flushes: a burst of speed and a longer scare")
	var p0: Vector3 = bh["pos"]
	Animals.step(a, bh, 0.1)
	var burst_m := (bh["pos"] as Vector3).distance_to(p0)
	t.check(burst_m > float(Animals.spec("hare")["run"]) * 0.1 * 1.05, "it bursts away faster than its run (%s in 0.1 s)" % Units.length(burst_m))
	a.entities.remove(bid)
	AnimalSenses.set_speed(a, 1, 0.0)
	t._stand(far)
	var gh := Animals.make("hare", at)
	var gid := a.entities.add(gh)
	AnimalBeds.lie_down(a, gh)
	a.clock.hours = 48.0 + 17.5
	Animals.step(a, gh, 0.1)
	t.check(not AnimalBeds.bedded(gh) and not gh.has("bed_at"), "when its hours come round it gets up")
	a.entities.remove(gid)

	# --- predators hunting prey (D) -----------------------------------------
	a.clock.hours = 48.0 + 20.0
	t._stand(far)
	var fox := Animals.make("fox", at)
	var fid := a.entities.add(fox)
	var prey := Animals.make("hare", at + Vector3(10, 0, 0))
	var pid := a.entities.add(prey)
	Animals.step(a, fox, 0.1)
	t.check(str(fox["state"]) in ["stalk", "chase"] and int(fox.get("prey", -1)) == pid, "a fox out at dusk goes after a hare near it (%s)" % fox["state"])
	t.check(Animals.describe(a, fox).contains("stalking") or Animals.describe(a, fox).contains("chasing"), "aiming at it says it is hunting")
	for i in 200:
		Animals.step(a, fox, 0.05)
		if fox["state"] == "chase":
			break
	t.check(fox["state"] == "chase" and prey["state"] == "flee", "close enough, it rushes and the hare bolts")
	fox["will_catch"] = true
	var carcs0 := a.entities.typed("carcass").size()
	for i in 400:
		Animals.step(a, fox, 0.05)
		if a.entities.get_entity(pid).is_empty():
			break
		Animals.step(a, prey, 0.05)
	var kill := {}
	for c in a.entities.typed("carcass"):
		if str(c.get("killed_by", "")) == "fox":
			kill = c
	t.check(a.entities.get_entity(pid).is_empty() and a.entities.typed("carcass").size() == carcs0 + 1 and not kill.is_empty(),
		"a rush that comes off kills the hare: a carcass where it fell")
	t.check(float(kill.get("yield", 1.0)) < 0.99 and Butchery.describe(kill).contains("eaten"), "the kill is partly eaten, the rest there to scavenge")
	t.check(fox["state"] == "feed" and Animals.describe(a, fox).contains("feeding"), "the fox feeds at its kill")
	t._stand((fox["pos"] as Vector3) + Vector3(4, 0, 0))
	AnimalSenses.set_speed(a, 1, 4.3)
	Animals.step(a, fox, 0.1)
	t.check(fox["state"] == "flee", "walk up and it runs off, leaving the kill")
	AnimalSenses.set_speed(a, 1, 0.0)
	t._stand(far)
	if not kill.is_empty():
		a.entities.remove(int(kill["id"]))
	# A rush that won't come off: the hare outruns it, and it rests a while.
	fox["state"] = "idle"
	fox.erase("hunt_rest_h")
	fox.erase("prey_pick_h")
	fox["pos"] = at
	fox["scared_h"] = 0.0
	prey = Animals.make("hare", at + Vector3(10, 0, 0))
	pid = a.entities.add(prey)
	for i in 200:
		Animals.step(a, fox, 0.05)
		if fox["state"] == "chase":
			break
	fox["will_catch"] = false
	for i in 400:
		Animals.step(a, fox, 0.05)
		Animals.step(a, prey, 0.05)
		a.clock.hours += 0.05 * 24.0 / GameClock.REAL_SECONDS_PER_DAY
		if fox["state"] != "chase":
			break
	t.check(not a.entities.get_entity(pid).is_empty() and fox["state"] != "chase" and float(fox.get("hunt_rest_h", 0.0)) > a.clock.hours,
		"a rush that fails: the hare gets away and the fox rests before it hunts again")
	t.check(Predators.pick_prey(a, fox, Predators.cfg("fox")).get("species", "") != "roe_deer", "a fox doesn't go for deer")
	_clear(a)
	# Wolves with no player near hunt deer.
	a.clock.hours = 48.0 + 23.0
	var wolf := Animals.make("wolf", at)
	a.entities.add(wolf)
	var roe := Animals.make("roe_deer", at + Vector3(15, 0, 0))
	var rid := a.entities.add(roe)
	Animals.step(a, wolf, 0.1)
	t.check(str(wolf["state"]) in ["stalk", "chase"] and int(wolf.get("prey", -1)) == rid, "a wolf with no player close by hunts a roe deer (%s)" % wolf["state"])
	t._stand(at + Vector3(-10, 0, 0))
	Animals.step(a, wolf, 0.1)
	t.check(wolf["state"] == "hunt" and not wolf.has("prey"), "a player coming close draws it off the deer")
	t._stand(far)
	_clear(a)

	# --- walk-ins (F) ---------------------------------------------------------
	a.clock.hours = 48.0 + 20.0
	# Snares catch hares only on open ground: find a spot with no trees near.
	var open_at := at
	for k in 40:
		var q = Animals.land_spot(a, at.x + float(k % 7) * 6.0 - 18.0, at.z + float(k / 7) * 6.0 - 12.0, at.y)
		if q != null and a.entities.near(q, 8.0, "tree").is_empty() and a.entities.near((q as Vector3) + Vector3(6, 0, 0), 8.0, "tree").is_empty() \
				and Animals.land_spot(a, (q as Vector3).x + 6.0, (q as Vector3).z, (q as Vector3).y) != null:
			open_at = q
			break
	at = open_at
	var trap := {"type": "trap", "kind": "snare", "pos": at + Vector3(6, 0, 0), "kept": [], "rolled_h": a.clock.hours, "catch": "", "caught_h": -1.0}
	var tid := a.entities.add(trap)
	var th := Animals.make("hare", at)
	var thid := a.entities.add(th)
	var odds := WalkIns.trap_odds(a, trap, "hare", a.clock.hour_of_day())
	t.check(odds > 0.0 and WalkIns.trap_odds(a, trap, "roe_deer", a.clock.hour_of_day()) == 0.0, "a snare draws hares, not deer")
	var drawn := false
	for i in 400:
		a.clock.hours += 0.01
		if WalkIns.pick(a, th) != null:
			drawn = true
			break
	t.check(drawn and int((th.get("walk_in", {}) as Dictionary).get("id", -1)) == tid, "now and then a hare picking its way heads for a set snare")
	th["goal"] = trap["pos"]
	th["state"] = "walk"
	if th.has("walk_in"):
		th["walk_in"]["h"] = a.clock.hours
	for i in 600:
		Animals.step(a, th, 0.05)
		if a.entities.get_entity(thid).is_empty():
			break
	t.check(a.entities.get_entity(thid).is_empty() and trap["catch"] == "hare" and bool(trap.get("walked_in", false)),
		"it walks into the snare and is caught: the trap holds it")
	a.entities.remove(tid)
	# A fox walks to food left out and takes some.
	var store := {"type": "storage", "pos": at + Vector3(5, 0, 0), "item": Quality.make_stack("grass_basket")}
	store["item"]["contents"][0] = Quality.make_stack("acorns", 6)
	var sid := a.entities.add(store)
	var rf := Animals.make("fox", at)
	a.entities.add(rf)
	var to_store := false
	for i in 1500:
		a.clock.hours += 0.01
		var g = WalkIns.pick(a, rf)
		if g != null and str((rf.get("walk_in", {}) as Dictionary).get("kind", "")) == "raid":
			to_store = true
			break
		rf.erase("walk_in")
	t.check(to_store, "a fox about at night heads for a basket of food left out")
	rf["goal"] = store["pos"]
	rf["state"] = "walk"
	if rf.has("walk_in"):
		rf["walk_in"]["h"] = a.clock.hours
	for i in 600:
		Animals.step(a, rf, 0.05)
		if rf["state"] == "flee":
			break
	var left := int(Storage.contents(store)[0]["count"]) if Storage.contents(store)[0] != null else 0
	t.check(left < 6 and str(store.get("raided", {}).get("by", "")) == "fox" and rf["state"] == "flee",
		"it takes some of the acorns and runs off (%d left)" % left)
	a.entities.remove(sid)
	_clear(a)

	# --- scavenging (Block, question 430) ------------------------------------
	t._stand(far)
	var sf := Animals.make("fox", at)
	a.entities.add(sf)
	var left_c := Butchery.make({"species": "hare", "pos": at + Vector3(6, 0, 0)})
	var lcid := a.entities.add(left_c)
	var went := false
	for i in 400:
		a.clock.hours += 0.01
		sf["state"] = "idle"
		sf.erase("prey_pick_h")
		sf.erase("hunt_rest_h")
		if Predators.start_scavenge(a, sf, 0.05):
			went = true
			break
	t.check(went and sf["state"] == "scavenge" and int(sf.get("food", -1)) == lcid, "a fox with no prey about heads for a carcass left lying")
	for i in 600:
		Animals.step(a, sf, 0.05)
		if sf["state"] != "scavenge":
			break
	t.check(float(left_c.get("yield", 1.0)) < 0.99 and str(left_c.get("scavenged_by", "")) == "fox" and sf["state"] == "feed",
		"it eats some of it and feeds there (%d%% left)" % int(float(left_c.get("yield", 1.0)) * 100.0))
	t.check(Butchery.describe(left_c).contains("picked at"), "aiming at the carcass says something has picked at it")
	t._stand(at + Vector3(8, 0, 0))
	t.check(not Predators.scavengeable(a, left_c) and Predators.pick_food(a, sf).is_empty(), "food with a player close by is left alone")
	t._stand(far)
	a.entities.remove(lcid)
	var mid := a._spawn_item(Quality.make_stack("meat_raw", 4), at + Vector3(5, 0, 0))
	var acid := a._spawn_item(Quality.make_stack("acorns", 4), at + Vector3(3, 0, 0))
	sf["state"] = "idle"
	sf.erase("feed_until_h")
	t.check(int(Predators.pick_food(a, sf).get("id", -1)) == mid, "it goes for raw meat on the ground, not acorns")
	sf["food"] = mid
	sf["scav_h"] = a.clock.hours
	sf["state"] = "scavenge"
	for i in 600:
		Animals.step(a, sf, 0.05)
		if sf["state"] != "scavenge":
			break
	var meat := a.entities.get_entity(mid)
	t.check(not meat.is_empty() and int(meat["count"]) < 4 and int(meat["count"]) >= 2 and sf["state"] == "feed",
		"it takes a portion or two of the meat (%d left)" % (int(meat.get("count", 0))))
	a.entities.remove(mid)
	a.entities.remove(acid)
	_clear(a)

	# --- tiring and bleeding (Block, 2026-12-18) -----------------------------
	var tr := Animals.make("roe_deer", at)
	var run := float(Animals.spec("roe_deer")["run"])
	var dts := 0.1
	for i in 150:   # 15 s of running
		a.clock.hours += dts * 24.0 / GameClock.REAL_SECONDS_PER_DAY
		AnimalStamina.step(a, tr, run, dts)
	var after15 := AnimalStamina.speed_mult(tr)
	for i in 250:   # 25 s more
		a.clock.hours += dts * 24.0 / GameClock.REAL_SECONDS_PER_DAY
		AnimalStamina.step(a, tr, run, dts)
	var after40 := AnimalStamina.speed_mult(tr)
	t.check(after15 < 1.0 and after40 < after15 and after40 <= float(AnimalStamina.cfg()["tired_mult"]) + 0.05 and Animals.describe(a, tr).contains("exhausted"),
		"a deer fleeing on and on tires: x%.2f after 15 s, x%.2f after 40 s, exhausted" % [after15, after40])
	a.clock.hours += float(AnimalStamina.cfg()["recover_s"]) * 24.0 / GameClock.REAL_SECONDS_PER_DAY
	AnimalStamina.step(a, tr, 0.0, dts)
	t.check(AnimalStamina.level(tr) > 0.95, "left to rest a minute, it gets its wind back")
	var fresh_b := Animals.make("roe_deer", at)
	var bled := Animals.make("roe_deer", at)
	bled["bleed"] = 5.0
	bled["bleed_h"] = a.clock.hours
	for i in 100:
		AnimalStamina.step(a, fresh_b, run, dts)
		AnimalStamina.step(a, bled, run, dts)
	t.check(AnimalStamina.level(bled) < AnimalStamina.level(fresh_b), "a bleeding animal tires faster")
	var unbled := Animals.make("roe_deer", at)
	unbled["hp"] = 20.0
	var bleeder := Animals.make("roe_deer", at)
	bleeder["hp"] = 20.0
	bleeder["bleed"] = 5.0
	bleeder["bleed_h"] = a.clock.hours
	t.check(Wounds.speed_mult(bleeder) < Wounds.speed_mult(unbled), "while it bleeds it is slower than its wounds alone make it (x%.2f against x%.2f)" % [Wounds.speed_mult(bleeder), Wounds.speed_mult(unbled)])
	var pc := Predators.cfg("wolf")
	var tired_prey := Animals.make("roe_deer", at)
	tired_prey["stam"] = 0.0
	var n_fresh := 0
	var n_tired := 0
	var wf := Animals.make("wolf", at)
	for i in 200:
		wf["id"] = 900000 + i
		var fp := Animals.make("roe_deer", at)
		fp["id"] = 800000 + i
		tired_prey["id"] = 800000 + i
		if Predators.roll_catch(a, wf, fp, pc):
			n_fresh += 1
		if Predators.roll_catch(a, wf, tired_prey, pc):
			n_tired += 1
	t.check(n_tired > n_fresh, "a wolf catches a run-down deer more often (%d against %d of 200 rushes)" % [n_tired, n_fresh])

	# --- not getting stuck on blocks (playtest report, 2026-12-18) -----------
	_clear(a)
	var wall := []
	for dz in range(-6, 7):
		for dy in 3:
			var b := Vector3i(floori(at.x) + 2, floori(at.y) + dy, floori(at.z) + dz)
			wall.append([b, w.get_block_raw(b.x, b.y, b.z)])
			w.set_block(b.x, b.y, b.z, VoxelDefs.GRANITE)
	var sh := Animals.make("hare", at)
	a.entities.add(sh)
	var behind := at + Vector3(4, 0, 0)
	var end = Animals.path_end(a, sh, at, behind - at)
	t.check(end == null or (end as Vector3).x < at.x + 1.6, "a walk's goal is cut short where a wall stops it, never set past it")
	sh["goal"] = behind
	var gave_up := false
	for i in 120:
		a.clock.hours += 0.1 * 24.0 / GameClock.REAL_SECONDS_PER_DAY
		if not Animals._move(a, sh, 1.0, 0.1):
			gave_up = true
			break
	t.check(gave_up, "an animal that can't get nearer its goal gives up on it instead of shuffling at the wall")
	var t0: Vector3 = sh["pos"]
	sh["state"] = "flee"
	var fg := Animals.flee_goal(a, sh, t0 - Vector3(3, 0, 0))   # threat on the open side: the wall is straight ahead
	t.check((fg - t0).x < 1.6 and Vector2(fg.x - t0.x, fg.z - t0.z).length() > 2.0, "fleeing, it runs along the wall rather than into it")
	for wb in wall:
		var b: Vector3i = wb[0]
		w.set_block(b.x, b.y, b.z, int(wb[1]))
	_clear(a)

	# --- the blood trail's look (question 219) -------------------------------
	var tex = load(BloodViews.ATLAS) if ResourceLoader.exists(BloodViews.ATLAS) else null
	t.check(tex is Texture2D and (tex as Texture2D).get_width() == 64 and (tex as Texture2D).get_height() == 64, "blood drops have their blocky decal atlas (four 32 px patterns)")
	var soft = load(BloodViews.ATLAS_SOFT) if ResourceLoader.exists(BloodViews.ATLAS_SOFT) else null
	t.check(soft is Texture2D and (soft as Texture2D).get_width() == 256, "the soft first decal atlas is kept until Block picks one")
	var faces_up := true
	var bd_mi := MeshInstance3D.new()
	var bv := BloodViews.new()
	for id in [1, 2, 3, 4, 5, 6, 7, 8]:
		var bm := bv.build({"id": id, "amount": 0.5, "h": 0.0}, bd_mi, 0.0)
		var arr: Array = (bd_mi.mesh as ArrayMesh).surface_get_arrays(0)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in range(0, vs.size() - 2, 3):
			faces_up = faces_up and (vs[i + 1] - vs[i]).cross(vs[i + 2] - vs[i]).y < 0.0   # clockwise from above: Godot's front face (they were culled before)
		faces_up = faces_up and bm != null
	t.check(faces_up, "a blood drop's quad faces up, so it is drawn from above (its winding was reversed and it was culled)")
	var m0: Material = bv.build({"id": 1, "amount": 0.5, "h": 100.0}, bd_mi, 100.0)
	var m0b: Material = bv.build({"id": 2, "amount": 0.9, "h": 100.0}, bd_mi, 100.0)
	var m_old: Material = bv.build({"id": 3, "amount": 0.5, "h": 100.0}, bd_mi, 120.0)
	t.check(m0 == m0b and m0 != m_old, "blood drops share one material per age step, and an older drop gets a later step")
	t.check(BloodViews.age_step(10.0, 10.0, 24.0) == 0 and BloodViews.age_step(40.0, 10.0, 24.0) == BloodViews.AGE_STEPS - 1,
		"a blood drop's age step runs from 0 when laid to the last step when it is about to go")
	t.check(BloodViews.half_m(1.0) > BloodViews.half_m(0.2), "a drop from a worse wound is a bigger mark")
	bd_mi.free()

	_clear(a)
	a.request_sneak(1, false)
	a.clock.hours = saved_hours
	t._stand(saved_pos)
	AnimalSenses.set_speed(a, 1, 0.0)


static func _clear(a: GameAuthority) -> void:
	for e in a.entities.typed("animal"):
		a.entities.remove(int(e["id"]))
	for b in a.entities.typed("blood"):
		a.entities.remove(int(b["id"]))
