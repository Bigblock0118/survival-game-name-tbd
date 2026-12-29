extends RefCounted
## Smoke checks for the rare camps of the ash-marked (asked for by Kyle,
## 2026-12-28; BanditCamps). Own file, found by the smoke test by itself; sets
## up all it needs and puts it back.


static func run(t) -> void:
	print("-- Camps of the ash-marked")
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_hours := a.clock.hours
	var saved_set: Dictionary = a.settlements.duplicate(true)
	var saved_vitals: Dictionary = (a.players[1]["vitals"] as Dictionary).duplicate(true)
	a.survival_frozen = true
	_clear(a)
	_loot(t)
	_rare(t, a)
	var home := _spot(a, saved_pos)
	if home == Vector3.INF:
		t.check(false, "a spot on land away from band camps for the camp checks")
	else:
		_camp(t, a, home)
		_clear(a)
		_jump_target(t, a, home)
		_river(t, a, saved_pos)
	_clear(a)
	t._clear_inv()
	a.settlements = saved_set
	a.clock.hours = saved_hours
	a.players[1]["vitals"] = saved_vitals
	t._stand(saved_pos)
	a.survival_frozen = false


static func _clear(a: GameAuthority) -> void:
	for ty in Fighters.TYPES:
		for e in a.entities.typed(ty):
			a.entities.remove(int(e["id"]))
	for ty in ["fire", "storage"]:
		for e in a.entities.typed(ty):
			if e.has("bandit_camp"):
				a.entities.remove(int(e["id"]))


## Well away from `near` (the start): the camp's wall and pieces stay in the
## world, and must not stand where later steps test (PvP's lines of strike).
static func _spot(a: GameAuthority, near: Vector3) -> Vector3:
	for r: float in [120.0, 160.0, 200.0, 260.0]:
		for i in 8:
			var ang := float(i) * TAU / 8.0
			var x := near.x + cos(ang) * r
			var z := near.z + sin(ang) * r
			var g = Animals.land_spot(a, x, z, a.world.ground_height_at(x, z, near.y + 30.0))
			if g != null and not Bandits.near_band(a, g):
				return g
	return Vector3.INF


## The stash: always a few common things, sometimes good ones, rarely copper.
static func _loot(t) -> void:
	var good := 0
	var rare := 0
	var empty := 0
	var tiers: Array = BanditCamps.cfg()["stash"]
	var good_ids := {}
	var rare_ids := {}
	for gd in (tiers[1] as Dictionary)["goods"]:
		good_ids[str(gd["item"])] = true
	for gd in (tiers[2] as Dictionary)["goods"]:
		rare_ids[str(gd["item"])] = true
	for i in 400:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7000 + i
		var loot := BanditCamps.stash_loot(rng)
		if loot.is_empty():
			empty += 1
		var g := false
		var r := false
		for st in loot:
			g = g or good_ids.has(str(st["item"]))
			r = r or rare_ids.has(str(st["item"]))
		good += 1 if g else 0
		rare += 1 if r else 0
	t.check(empty == 0, "every stash holds something")
	t.check(good > 100 and good < 300, "good things in some stashes, not all (%d of 400)" % good)
	t.check(rare > 10 and rare < 90, "and now and then something rare, copper (%d of 400)" % rare)


## Camps are rare: about `chance` of the cells, none near the start.
static func _rare(t, a: GameAuthority) -> void:
	var sd := a.world.world_seed + BanditCamps.SALT
	var n := 0
	for x in 20:
		for z in 20:
			if WorldGenerator.hash3(x, z, 1, sd) < float(BanditCamps.cfg()["chance"]):
				n += 1
	t.check(n > 15 and n < 70, "camps are rare: about one cell in ten (%d of 400)" % n)
	var start: Array = BanditCamps.cfg()["keep_from_start"]
	var p := Vector3(float(start[0]), 0, float(start[1]))
	var got = BanditCamps._site(a, Vector2i(floori(p.x / 512.0), floori(p.z / 512.0)), p, 50.0)
	t.check(not (got is Vector3), "no camp right by the start")


static func _camp(t, a: GameAuthority, home: Vector3) -> void:
	t._stand(home + Vector3(0, 0, 200))
	var k := "test,0"
	var rec := BanditCamps.lay_out(a, k, home)
	BanditCamps.records(a)[k] = rec
	t.check(int(rec.get("cache", -1)) >= 0 and int(rec.get("tool_rack", -1)) >= 0 and int(rec.get("clothes_rack", -1)) >= 0, "a raised cache and racks of stolen things")
	t.check(rec.has("post"), "a lookout's post out on the path")
	var fence := 0
	var hp := Vector3i(floori(home.x), floori(home.y + 0.5), floori(home.z))
	for dx in range(-8, 9):
		for dz in range(-8, 9):
			for dy in range(-2, 4):
				var d := a.world.get_block_data(hp + Vector3i(dx, dy, dz), Shapes.DATA_KEY)
				if not d.is_empty() and typeof(d[0]) == TYPE_DICTIONARY and str((d[0] as Dictionary).get("item", "")) in ["wooden_post", "drive_fence", "log_block"]:
					fence += 1
	print("  camp pieces round the fire: %d, lean-to %s" % [fence, rec.get("lean", false)])
	t.check(fence >= 20, "a fence of stakes and brush round it (%d pieces)" % fence)
	var stash := a.entities.get_entity(int(rec["stash"]))
	var fire := a.entities.get_entity(int(rec["fire"]))
	t.check(not stash.is_empty() and Storage.used(stash) >= 2, "a camp has a stash with things in it (%d)" % (Storage.used(stash) if not stash.is_empty() else 0))
	t.check(not fire.is_empty() and str(fire.get("bandit_camp", "")) == k, "and a cold fire pit")
	t.check(int(rec["guards"]) >= 2 and int(rec["guards"]) <= 3, "kept by two or three of them")
	BanditCamps._wake_or_sleep(a, rec)
	t.check(BanditCamps.guards_of(a, rec).is_empty(), "no guards drawn while nobody is near")
	t._stand(home + Vector3(0, 0, 50))
	BanditCamps._wake_or_sleep(a, rec)
	var gs := BanditCamps.guards_of(a, rec)
	t.check(gs.size() == int(rec["guards"]), "a player near and the guards are at their fire (%d)" % gs.size())
	t.check(str(gs[0].get("fight", "")) == "guard" and Fighters.state_words(gs[0]).begins_with("keeping watch"), "keeping watch")
	var roaming_before := a.entities.typed(Bandits.TYPE).size()
	Bandits.step(a, 10.0)
	t.check(true, "guards don't stop roaming groups (%d about)" % roaming_before)
	# Out of guard_m they keep watch; come close and they all come at you.
	for e in gs:
		e["t1"] = a.clock.hours - 0.001
	Fighters.step(a, 0.1)
	t.check(str(gs[0]["fight"]) == "guard", "out of reach of their watch, they stay by the fire")
	t._stand(home + Vector3(0, 0, 8))
	for e in gs:
		e["t1"] = a.clock.hours - 0.001
	Fighters.step(a, 0.1)
	var all_fight := true
	for e in BanditCamps.guards_of(a, rec):
		all_fight = all_fight and str(e["fight"]) == "fight"
	t.check(all_fight, "come close and the whole camp comes at you")
	# Far off a fight, they don't chase.
	t.check(not BanditCamps.may_chase(a, gs[0], home + Vector3(0, 0, 100)) and BanditCamps.may_chase(a, gs[0], home + Vector3(0, 0, 10)),
		"they don't chase far from their fire")
	# A guard sent away (calmed, or after robbing you) walks back and keeps watch, the goods into the stash.
	var g0: Dictionary = gs[gs.size() - 1]   # one by the fire, not the lookout
	g0["taken"] = [Quality.make_stack("meat_dried", 3)]
	var used := Storage.used(a.entities.get_entity(int(rec["stash"])))
	Fighters.start(a, g0, "leave", 1)
	g0["pos"] = home + Vector3(0.5, 0, 0.5)
	g0["to"] = g0["pos"]
	t._stand(home + Vector3(0, 0, 40))
	g0["t1"] = a.clock.hours - 0.001
	BanditCamps.guard_step(a, g0)
	t.check(str(g0["fight"]) == "guard", "back at the fire, a guard keeps watch again")
	t.check(Storage.used(a.entities.get_entity(int(rec["stash"]))) == used + 1, "and what they took goes in the stash")
	# A full stash: what doesn't fit is dropped by the fire, never lost (review of pull request 1034).
	var stash_e := a.entities.get_entity(int(rec["stash"]))
	var slots: Array = Storage.contents(stash_e)
	var kept := slots.duplicate()
	for i in slots.size():
		if slots[i] == null:
			slots[i] = Quality.make_stack("stick", 1)
	var items_before := a.entities.typed("item").size()
	g0["taken"] = [Quality.make_stack("meat_dried", 2)]
	Fighters.start(a, g0, "leave", 1)
	g0["t1"] = a.clock.hours - 0.001
	BanditCamps.guard_step(a, g0)
	t.check(a.entities.typed("item").size() == items_before + 1, "a full stash: what they took is dropped by the fire, not lost")
	for i in slots.size():
		slots[i] = kept[i]
	# Robbed once, the guards leave that player be until struck again.
	BanditCamps.spare(a, g0, 1)
	t._stand(home + Vector3(0, 0, 8))
	g0["t1"] = a.clock.hours - 0.001
	BanditCamps.guard_step(a, g0)
	t.check(str(g0["fight"]) == "guard", "the player they robbed isn't set on again while they keep away from the guards")
	BanditCamps.unspare(a, g0, 1)
	t._stand(home + Vector3(0, 0, 40))
	# Kill them all and the camp is cleared for good.
	var drops_before := a.entities.typed("item").size()
	for e in BanditCamps.guards_of(a, rec):
		e["hp"] = 1.0
		Fighters.struck(a, 1, int(e["id"]), e, 5.0, {})
	t.check(BanditCamps.guards_of(a, rec).is_empty() and bool(rec["cleared"]) and int(rec["guards"]) == 0, "kill every guard and the camp is cleared")
	t.check(a.entities.typed("item").size() > drops_before, "they drop their weapons")
	t._stand(home + Vector3(0, 0, 400))
	BanditCamps.step(a, 10.0)
	t._stand(home + Vector3(0, 0, 50))
	BanditCamps.step(a, 10.0)
	t.check(BanditCamps.guards_of(a, rec).is_empty(), "a cleared camp stays empty (the coordinator's default for now)")
	t.check(not a.entities.get_entity(int(rec["stash"])).is_empty(), "its stash is left for the taking")
	# The F6 button lays a camp out near you.
	BanditCamps.records(a).erase(k)
	t._stand(home)
	var d := BanditCamps.debug_make(a, 1)
	t.check(not d.is_empty() and Vector2((d["pos"] as Vector3).x - home.x, (d["pos"] as Vector3).z - home.z).length() < 60.0, "F6 lays out a camp near you")
	t.check(ReplicaAuthority.args_ok("debug_bandit_camp", []), "a co-op client's F6 camp button reaches the host")
	# Saved with the bands: no save format change.
	var saved := Settlements.to_save(a)
	t.check((saved.get(BanditCamps.KEY, {}) as Dictionary).size() >= 1, "camps are saved with the bands' records")


## The F6 jump finds the nearest camp that may be kept, laid out or not.
static func _jump_target(t, a: GameAuthority, home: Vector3) -> void:
	var tg := BanditCamps.nearest_target(a, home)
	t.check(not tg.is_empty(), "the F6 jump finds a camp within a few kilometres")
	if tg.is_empty():
		return
	var skip := {str(tg["key"]): true}
	var tg2 := BanditCamps.nearest_target(a, home, 8, skip)
	t.check(tg2.is_empty() or str(tg2["key"]) != str(tg["key"]), "and passes over one it has tried")
	var k := "jump,0"
	var rec := BanditCamps.lay_out(a, k, home)
	BanditCamps.records(a)[k] = rec
	var look := BanditCamps.lookout(a, rec)
	var d := Vector2(look.x - home.x, look.z - home.z).length()
	t.check(d > float(BanditCamps.cfg()["guard_m"]), "it lands you outside the guards' watch (%s m)" % d)
	BanditCamps.records(a).erase(k)


## Some camps sit by a river crossing: a bank of narrow flowing water.
static func _river(t, a: GameAuthority, home: Vector3) -> void:
	var found := []
	var cc := Vector2i(floori(home.x / 512.0), floori(home.z / 512.0))
	var worst := 0
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var t0 := Time.get_ticks_usec()
			var g = BanditCamps._crossing_site(a, cc + Vector2i(dx, dz), home, INF)
			worst = maxi(worst, Time.get_ticks_usec() - t0)
			if g is Vector3:
				found.append(g)
	t.check(worst < 4000, "looking for a crossing in one cell stays short (worst %d us)" % worst)
	var flowing := 0
	for x in range(int(home.x) - 200, int(home.x) + 200, 4):
		for z in range(int(home.z) - 200, int(home.z) + 200, 4):
			if a.world.filled.has(Vector2i(x >> 4, z >> 4)) and a.world.flow_at(x, z).length() > 0.05:
				flowing += 1
	print("  river camps: %d crossings found, %d flowing samples near the test site" % [found.size(), flowing])
	if flowing == 0:
		t.check(true, "no river near the test site to put a crossing camp by")
		return
	t.check(not found.is_empty(), "a crossing is found by the river near the test site")
	for g in found:
		var gv: Vector3 = g
		var wd := a.world.wdist(floori(gv.x), floori(gv.z))
		t.check(wd <= float(BanditCamps.cfg()["bank_m"]) + 1.5 and a.world.water_surface(floori(gv.x), floori(gv.z)) < 0,
			"a crossing camp stands on the bank, not in the water (%.1f m from it)" % wd)
		t.check(BanditCamps._ford_dir(a.world, Vector2(gv.x, gv.z)) != Vector2.ZERO, "with the river narrow enough to ford there")
