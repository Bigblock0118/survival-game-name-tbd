extends RefCounted
## Smoke checks for fighting people and the ash-marked bandits (asked for by
## Kyle, 2026-12-28; Fighters, Bandits; Block's answers to questions 2265,
## 2271 and 2273). Own file, found by the smoke test by itself; sets up all
## it needs and puts it back.


static func run(t) -> void:
	print("-- Fighting people and the ash-marked bandits")
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_hours := a.clock.hours
	var saved_set: Dictionary = a.settlements.duplicate(true)
	var saved_vitals: Dictionary = (a.players[1]["vitals"] as Dictionary).duplicate(true)
	a.survival_frozen = true
	_clear(a)
	_data(t)
	var home := _spot(a, saved_pos)
	if home == Vector3.INF:
		t.check(false, "a spot on land away from band camps for the bandit checks")
	else:
		_rules(t, a, home)
		_struck_on_line(t, a, home)
		_fight_and_rob(t, a, home)
		_kill_and_drops(t, a, home)
		_flee_and_leave(t, a, home)
	_band(t, a)
	_raids(t, a)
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


## A flat spot on land, with room round it, out of every band camp's reach.
static func _spot(a: GameAuthority, near: Vector3) -> Vector3:
	for r: float in [0.0, 60.0, 120.0, 200.0, 300.0]:
		for i in 8:
			var ang := float(i) * TAU / 8.0
			var x := near.x + cos(ang) * r
			var z := near.z + sin(ang) * r
			var g = Animals.land_spot(a, x, z, a.world.ground_height_at(x, z, near.y + 30.0))
			if g == null or Bandits.near_band(a, g):
				continue
			var ok := true
			for j in 4:
				var dd := Vector2.from_angle(float(j) * TAU / 4.0) * 3.0
				if Animals.land_spot(a, (g as Vector3).x + dd.x, (g as Vector3).z + dd.y, (g as Vector3).y) == null:
					ok = false
			if ok:
				return g
	return Vector3.INF


static func _data(t) -> void:
	var bad: Array = []
	for e in GameData.errors():
		if str(e).begins_with("fighting.json"):
			bad.append(e)
	t.check(bad.is_empty(), "data/fighting.json names only real weapons and loot (%s)" % str(bad))
	t.check(Systems.owns(Bandits.TYPE) and Systems.hook(Bandits.TYPE, "hint").is_valid(), "bandits are a registered type with a target box")
	var r := Bandits.interact(t.authority, 1, 0, {})
	t.check(not r.get("ok", false) and r.get("action", "") != "open_trade", "E on a bandit opens no trade: there is no talking to them")
	t.check(Fighters.max_hp() >= 80.0 and Fighters.max_hp() <= 120.0, "a person is about as strong as a player (question 2271)")


## When the ash-marked may come: not in the first days, not near a band's camp.
static func _rules(t, a: GameAuthority, home: Vector3) -> void:
	t._stand(home)
	a.clock.hours = 30.0
	t.check(not Bandits.may_come_for(a, 1), "no bandits in the first days")
	a.clock.hours = float(Bandits.cfg()["from_day"]) * 24.0 + 10.0
	t.check(Bandits.may_come_for(a, 1), "out in the wilds after the first days, they may come")
	var sites := SettlementSites.sites_of(a.world)
	if not sites.is_empty():
		var s: Vector3 = sites[0]["pos"]
		t._stand(s + Vector3(20, 0, 0))
		t.check(not Bandits.may_come_for(a, 1), "never within reach of a band's camp")
		t._stand(home)
	var bx := {"type": "bandit", "pos": home}
	t.check(Fighters.box_low(bx, home + Vector3(1.1, 0, 0)) and not Fighters.box_low(bx, home + Vector3(8, 0, 0)),
		"the crosshair box drops below a bandit's face at arm's length only")
	t.check(not Fighters.box_low({"type": "person", "pos": home}, home), "a calm person keeps the box where it was")
	t.check(Fighters.name_of(bx) == "the ash-marked bandit", "one name for the ash-marked, written the same everywhere")
	t.check(Bandits.chance(a, 1.0) > 0.0 and Bandits.chance(a, 1.0) < 0.5, "a small chance each hour (%.3f)" % Bandits.chance(a, 1.0))
	var ids := Bandits.come(a, 1)
	var dbg := Bandits.debug_come(a, 1)
	t.check(not dbg.is_empty(), "F6 brings another group at once (%d)" % dbg.size())
	t.check(ReplicaAuthority.args_ok("debug_bandits", []), "a co-op client's F6 bandit button reaches the host")
	for i in dbg:
		a.entities.remove(int(i))
	var gr: Array = Bandits.cfg()["group"]
	t.check(ids.size() >= int(gr[0]) and ids.size() <= int(gr[1]), "they come in twos and threes (%d)" % ids.size())
	var all_follow := not ids.is_empty()
	for id in ids:
		var e := a.entities.get_entity(int(id))
		all_follow = all_follow and str(e.get("fight", "")) == "follow" and int(e.get("foe", -1)) == 1
		var d := Vector2((e["pos"] as Vector3).x - home.x, (e["pos"] as Vector3).z - home.z).length()
		all_follow = all_follow and d > 20.0
	t.check(all_follow, "they show up some way off and follow first")
	# One group at a time: no rolls while one is about.
	a.set_meta("bandit_acc", 999.0)
	var before := a.entities.typed(Bandits.TYPE).size()
	Bandits.step(a, 1.0)
	t.check(a.entities.typed(Bandits.TYPE).size() == before, "one group at a time")
	# After follow_s they attack.
	a.clock.hours += Fighters.game_h(float(Bandits.cfg()["follow_s"])) + 0.01
	for e in a.entities.typed(Bandits.TYPE):
		e["t1"] = a.clock.hours - 0.001
	Fighters.step(a, 0.1)
	var fighting := true
	for e in a.entities.typed(Bandits.TYPE):
		fighting = fighting and str(e["fight"]) == "fight"
	t.check(fighting, "after following a while they come at you")
	_clear(a)


static func _bandit(a: GameAuthority, at: Vector3, st: String, weapon := "club") -> Dictionary:
	var e := {"type": Bandits.TYPE, "group": 77, "n": 0, "body": "male", "look": {}, "worn": {}, "weapon": weapon,
		"loot": [{"item": "cordage", "count": 1}], "taken": [], "pos": at, "to": at, "t0": a.clock.hours, "t1": a.clock.hours,
		"yaw": 0.0, "face": 0.0, "fight": st, "foe": 1, "since_h": a.clock.hours, "seen_h": a.clock.hours}
	var id := a.entities.add(e)
	return a.entities.get_entity(id)


## A strike along the look line meets a bandit, and hurts them; the group turns on you.
static func _struck_on_line(t, a: GameAuthority, home: Vector3) -> void:
	t._stand(home)
	var eye := a._eye(1)
	var b := _bandit(a, home + Vector3(0, 0, 1.6), "follow")
	var b2 := _bandit(a, home + Vector3(2.5, 0, 3.0), "follow")
	var f := Thrust.find(a.world, a.entities, eye, Vector3(0, -0.2, 1).normalized(), "club")
	t.check(not f.is_empty() and int(f["id"]) == int(b["id"]), "a strike along the look line meets the bandit in front")
	t._hold("club")
	t.tick(5000)
	var r := a.request_thrust(1, Vector3(0, -0.2, 1).normalized())
	t.check(r.get("hit", false) and Fighters.hp(b) < Fighters.max_hp(), "a club blow hurts them (%.0f, %s)" % [Fighters.hp(b), str(r)])
	t.check(str(b["fight"]) == "fight" and str(b2["fight"]) == "fight", "the whole group turns on whoever strikes one")
	_clear(a)


## In reach they strike; beaten down, you're robbed of what's worth most and they go.
static func _fight_and_rob(t, a: GameAuthority, home: Vector3) -> void:
	t._stand(home)
	t._clear_inv()
	t._give_raw("meat_dried", "", "", 6)
	t._give_raw("stick", "", "", 3)
	var v := a.vitals(1)
	v["health"] = 100.0
	var b := _bandit(a, home + Vector3(0, 0, 1.4), "fight")
	b["t1"] = a.clock.hours - 0.001
	Fighters.step(a, 0.1)
	t.check(Survival.health(v) < 100.0, "a bandit in reach strikes you (health %.0f)" % Survival.health(v))
	t.check(b.has("swing_h"), "and the blow is marked for drawing")
	# A raised shield facing the bandit takes most of the blow (Guard.take,
	# the weapons pack, pull request 1084).
	var bare := 100.0 - Survival.health(v)
	var sh := Quality.make_stack("hide_shield", 1)
	Durability.init(sh)
	a.inventory(1)["offhand"][0] = sh
	a.players[1]["yaw"] = PI   # facing +z, toward the bandit
	a.request_guard(1, true)
	t.tick(5000)   # the guard closes after open_s
	v["health"] = 100.0
	a.clock.hours += 0.05
	b["t1"] = a.clock.hours - 0.001
	Fighters.step(a, 0.1)
	var held := 100.0 - Survival.health(v)
	t.check(Guard.is_up(a, 1) and held > 0.0 and held < bare * 0.6, "a raised shield takes most of a bandit's blow (%.1f of %.1f)" % [held, bare])
	a.request_guard(1, false)
	a.inventory(1)["offhand"][0] = null
	v["health"] = Fighters.cfg("fight")["yield_health"] - 1.0
	a.clock.hours += 0.05
	b["t1"] = a.clock.hours - 0.001
	Fighters.step(a, 0.1)
	var inv := a.inventory(1)
	t.check(Inventory.count_item(inv, "meat_dried") == 0, "beaten down, you're robbed of the food first")
	t.check(Survival.health(v) > 0.0, "they don't kill a beaten player (question 2273)")
	t.check(str(b["fight"]) == "leave" and (b["taken"] as Array).size() >= 1, "and they leave with it")
	# Strike again after that and they fight to kill.
	Fighters.struck(a, 1, int(b["id"]), b, 1.0, {})
	t.check(bool(b.get("kill", false)) and str(b["fight"]) == "fight", "struck again, they fight to kill")
	_clear(a)
	t._clear_inv()
	v["health"] = 100.0


## Killed, a bandit drops their weapon, their own things and what they took.
static func _kill_and_drops(t, a: GameAuthority, home: Vector3) -> void:
	var b := _bandit(a, home + Vector3(0, 0, 1.4), "leave")
	b["taken"] = [{"item": "meat_dried", "count": 4}]
	b["hp"] = 1.0
	var before := a.entities.typed("item").size()
	var res := {}
	Fighters.struck(a, 1, int(b["id"]), b, 5.0, res)
	t.check(res.get("killed", false) and a.entities.get_entity(int(b["id"])).is_empty(), "a bandit can be killed")
	var got := {}
	for e in a.entities.typed("item"):
		if (e["pos"] as Vector3).distance_to(home + Vector3(0, 0, 1.4)) < 3.0:
			got[str(e.get("item", ""))] = true
	t.check(a.entities.typed("item").size() >= before + 3 and got.has("club") and got.has("meat_dried") and got.has("cordage"),
		"and drops their weapon, their own things and what they took (%s)" % str(got.keys()))
	for e in a.entities.typed("item"):
		if (e["pos"] as Vector3).distance_to(home + Vector3(0, 0, 1.4)) < 3.0:
			a.entities.remove(int(e["id"]))
	# A killing blow from another player still turns the rest of the group on them.
	var b1 := _bandit(a, home + Vector3(0, 0, 2.0), "follow")
	var b2 := _bandit(a, home + Vector3(1.0, 0, 2.0), "follow")
	b1["foe"] = 5   # following someone else (another player in co-op)
	b2["foe"] = 5
	b1["hp"] = 1.0
	Fighters.struck(a, 1, int(b1["id"]), b1, 5.0, {})
	t.check(str(b2["fight"]) == "fight" and int(b2["foe"]) == 1, "kill one and the rest turn on the killer")
	a.entities.remove(int(b2["id"]))
	for e in a.entities.typed("item"):
		if (e["pos"] as Vector3).distance_to(home + Vector3(0, 0, 2.0)) < 3.0:
			a.entities.remove(int(e["id"]))


## Badly hurt they run; far from everyone they're gone.
static func _flee_and_leave(t, a: GameAuthority, home: Vector3) -> void:
	t._stand(home)
	var b := _bandit(a, home + Vector3(0, 0, 2.0), "fight")
	Fighters.struck(a, 1, int(b["id"]), b, Fighters.max_hp() * 0.8, {})
	t.check(str(b["fight"]) == "flee", "badly hurt, a bandit breaks off and runs")
	var d0 := Settlements.pos_at(b, a.clock.hours).distance_to(home)
	for i in 6:
		a.clock.hours = float(b["t1"]) + 0.0001
		Fighters.step(a, 0.1)
	var d1 := Settlements.pos_at(b, float(b["t1"])).distance_to(home)
	t.check(d1 > d0 + 2.0, "running away from you (%.1f to %.1f m)" % [d0, d1])
	b["pos"] = home + Vector3(500, 0, 0)
	b["to"] = b["pos"]
	b["t1"] = a.clock.hours - 0.001
	Fighters.step(a, 0.1)
	t.check(a.entities.get_entity(int(b["id"])).is_empty(), "and gone once far from every player")
	_clear(a)


## One of a band's people struck: the band holds it against you and its
## people fight back; killed, they stay dead (questions 2265, 2271).
static func _band(t, a: GameAuthority) -> void:
	var sites := SettlementSites.sites_of(a.world)
	if sites.is_empty():
		return
	var s: Dictionary = sites[0]
	var sid := str(s["id"])
	a.settlements = {}
	var g: Vector3 = s["pos"]
	t._stand(g + Vector3(30, 0, 0))
	var was_people := a.people
	a.people = true
	Settlements.step(a, 2.0)
	var people := a.entities.typed(Settlements.TYPE)
	a.people = was_people
	if people.size() < 2:
		t.check(false, "a band's people come out for the fighting checks (%d)" % people.size())
		return
	var rec := Settlements.record(a, sid)
	var p0: Dictionary = people[0]
	var p1: Dictionary = people[1]
	var gw0 := Settlements.goodwill(rec, 1)
	Fighters.struck(a, 1, int(p0["id"]), p0, 10.0, {})
	t.check(Settlements.goodwill(rec, 1) < gw0, "striking one of a band's people costs standing with them")
	t.check(str(p0["fight"]) == "fight" and str(p1["fight"]) == "fight", "and the band's people fight back")
	var r := Settlements.interact(a, 1, int(p0["id"]), p0)
	t.check(not r.get("ok", false), "no trading with people who are fighting you")
	# Walk far from their fire: they don't chase you all the way.
	t._stand(g + Vector3(90, 0, 0))
	p1["t1"] = a.clock.hours - 0.001
	Fighters.step(a, 0.1)
	t.check(not Fighters.in_fight(p1), "they stop chasing once you're well away from their camp")
	t._stand(g + Vector3(30, 0, 0))
	p0["hp"] = 1.0
	var n := int(p0["n"])
	Fighters.struck(a, 1, int(p0["id"]), p0, 5.0, {})
	t.check(bool((rec["people"][n] as Dictionary).get("dead", false)), "a person killed stays dead")
	t.check(Settlements.goodwill(rec, 1) <= -float(Settlements.cfg("goodwill")["cap"]) + 0.01, "and the band's standing with the killer falls to the lowest")
	for e in a.entities.typed("item"):
		if (e["pos"] as Vector3).distance_to(g) < 40.0 and str(e.get("item", "")) in ["club", "wooden_spear", "throwing_stick"]:
			a.entities.remove(int(e["id"]))


## A band warns, then raids a player's stores; a gift calls it off; at most
## once a season; raiders take the best and go home (questions 2270, 2272, 2273).
static func _raids(t, a: GameAuthority) -> void:
	var sites := SettlementSites.sites_of(a.world)
	if sites.is_empty():
		return
	_clear(a)
	var s: Dictionary = sites[0]
	var sid := str(s["id"])
	a.settlements = {}
	var rec := Settlements.record(a, sid)
	var g: Vector3 = s["pos"]
	var sp = null
	for r: float in [70.0, 50.0, 100.0, 35.0]:
		for i in 12:
			var x := g.x + cos(float(i) * TAU / 12.0) * r
			var z := g.z + sin(float(i) * TAU / 12.0) * r
			sp = Animals.land_spot(a, x, z, a.world.ground_height_at(x, z, g.y + 30.0))
			if sp != null:
				break
		if sp != null:
			break
	if sp == null:
		t.check(false, "a spot for the stores near the band camp")
		return
	var at: Vector3 = sp
	var basket := Quality.make_stack("grass_basket")
	basket["contents"] = [Quality.make_stack("meat_dried", 8), Quality.make_stack("stick", 2), null, null, null, null]
	var store_id := a.entities.add({"type": "storage", "pos": at, "item": basket, "by": 1}, true)
	var store := a.entities.get_entity(store_id)
	a.clock.hours = float(int(a.clock.hours / 24.0) * 24 + 12)
	rec["goodwill"] = {"1": 0.0}
	t._stand(at + Vector3(200, 0, 0))
	a.set_meta("band_raid_acc", 999.0)
	BandRaids.step(a, 1.0)
	t.check(not rec.has("raid"), "no raid while the band holds nothing against you (and isn't starving)")
	rec["goodwill"]["1"] = -20.0
	a.set_meta("band_raid_acc", 999.0)
	BandRaids.step(a, 1.0)
	t.check(rec.has("raid") and int(rec["raid"]["store"]) == store_id, "low standing: they warn they will come for your stores")
	rec["goodwill"]["1"] = 5.0
	a.set_meta("band_raid_acc", 999.0)
	BandRaids.step(a, 1.0)
	t.check(not rec.has("raid"), "a gift or a fair trade calls it off")
	rec["goodwill"]["1"] = -20.0
	a.set_meta("band_raid_acc", 999.0)
	BandRaids.step(a, 1.0)
	a.clock.hours += float(BandRaids.cfg()["warn_h"]) + 0.5
	a.set_meta("band_raid_acc", 999.0)
	BandRaids.step(a, 1.0)
	t.check(a.entities.typed(Settlements.TYPE).filter(func(e: Dictionary) -> bool: return e.has("raid")).is_empty(),
		"no raid while nobody is near the stores (question 2272)")
	t._stand(at + Vector3(10, 0, 0))
	a.set_meta("band_raid_acc", 999.0)
	BandRaids.step(a, 1.0)
	var raiders: Array = a.entities.typed(Settlements.TYPE).filter(func(e: Dictionary) -> bool: return e.has("raid"))
	t.check(not raiders.is_empty() and str((raiders[0] as Dictionary)["fight"]) == "raid", "with a player near, the raid comes (%d)" % raiders.size())
	var elder := false
	for e in raiders:
		elder = elder or str(e.get("role", "")) == "elder"
	t.check(not elder, "the elder stays home")
	t.check(int(rec.get("raided_sn", -1)) == Settlements.season_no(a.clock.hours), "and it counts as the season's raid")
	# Once a season: no new warning.
	a.set_meta("band_raid_acc", 999.0)
	BandRaids.step(a, 1.0)
	t.check(not rec.has("raid"), "at most once a season")
	if raiders.is_empty():
		return
	var r: Dictionary = raiders[0]
	# A player standing in the way is fought off; beaten down, they go back to the stores.
	t._stand(Settlements.pos_at(r, a.clock.hours) + Vector3(1.5, 0, 0))
	r["t1"] = a.clock.hours - 0.001
	Fighters.step(a, 0.1)
	t.check(str(r["fight"]) == "fight", "a raider fights a player who stands in the way")
	t._stand(at + Vector3(60, 0, 0))
	# At the stores: they take the best and go home.
	r["pos"] = at + Vector3(0.8, 0, 0)
	r["to"] = r["pos"]
	r["fight"] = "raid"
	r["t1"] = a.clock.hours - 0.001
	Fighters.step(a, 0.1)
	var left := 0
	for c in Storage.contents(store):
		if c != null:
			left += 1
	t.check(left == 0 and (r["taken"] as Array).size() == 2 and str(r["fight"]) == "leave", "a raider at the stores takes from them and goes home")
	var food0 := Settlements.held_h(rec, "food")
	r["pos"] = r["home"]
	r["to"] = r["home"]
	r["t1"] = a.clock.hours - 0.001
	Fighters.step(a, 0.1)
	t.check(a.entities.get_entity(int(r["id"])).is_empty() and Settlements.held_h(rec, "food") > food0, "home, what they took joins the band's stores")
	_clear(a)
	a.entities.remove(store_id)
