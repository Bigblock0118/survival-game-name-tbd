class_name BandRaids
extends RefCounted
## A band raids a player's stores (Block's answers to questions 2270, 2272
## and 2273, 2026-12-22; built with the bandits, asked for by Kyle,
## 2026-12-28). Only for causes players can see and change: a player's low
## standing with the band (after a theft or a blow), or a hungry winter while
## a camp near the band holds plenty of food. They warn first (a sign left at
## the stores and a line on screen), raid at most once a season, and only
## while a player is near the stores (awake or asleep, waking them). A gift
## or a fair trade that lifts the standing, or the hunger ending, calls the
## raid off.
##
## The raiders are the band's own people (type "person" with "raid" set),
## run by Fighters: they walk to the stores and take the take_stacks most
## valuable stacks (food, tools and goods), fight a player who comes at them
## or stands in the way to drive them off (killing only one who keeps
## fighting), and go home with what they took, which joins the band's
## stores. Badly hurt, a raider runs home empty-handed.
## Host only, every check_s, from Fighters.step. Numbers in
## data/fighting.json "raids".


static func cfg() -> Dictionary:
	return Fighters.cfg("raids")


## A player's stores near band site `s`: the placed storage within reach_m of
## its fire holding the most food portions, owned by `pid` when pid >= 0.
## {} when none.
static func stores_near(a: GameAuthority, s: Dictionary, pid: int) -> Dictionary:
	var best := {}
	var most := -1
	for e in a.entities.within_xz(s["pos"], float(cfg().get("reach_m", 400.0)), ["storage"]):
		if str(e.get("type", "")) != "storage":
			continue
		if pid >= 0 and Ownership.owner_of(e) != pid:
			continue
		var n := Raiders.food_portions(e) + Storage.used(e)
		if n > most and Storage.used(e) > 0:
			most = n
			best = e
	return best


## Whether band `rec` is hungry: its winter, and little food held.
static func hungry(a: GameAuthority, rec: Dictionary) -> bool:
	if not Calendar.season(a.clock.hours) in cfg().get("hungry_seasons", ["winter"]):
		return false
	return Settlements.held_h(rec, "food") < float(cfg().get("hungry_food_h", 6.0))


## Why band `rec` would raid player `pid` now: "standing", "hunger" or "".
static func cause(a: GameAuthority, rec: Dictionary, pid: int, store: Dictionary) -> String:
	if Settlements.goodwill(rec, pid) <= float(cfg().get("standing_below_h", -10.0)):
		return "standing"
	if hungry(a, rec) and not CampVisits.holds_off(a, rec) and not store.is_empty() and Raiders.food_portions(store) >= int(cfg().get("plenty_food", 12)):
		return "hunger"
	return ""


static func step(a: GameAuthority, delta: float) -> void:
	var c := cfg()
	var acc := float(a.get_meta("band_raid_acc", 0.0)) + delta
	if acc < float(c.get("check_s", 10.0)):
		a.set_meta("band_raid_acc", acc)
		return
	a.set_meta("band_raid_acc", 0.0)
	var sn := Settlements.season_no(a.clock.hours)
	var bands := Settlements.bands(a)
	for sid in bands:
		var rec: Dictionary = bands[sid]
		var s := SettlementSites.site(a.world, str(sid))
		if s.is_empty():
			continue
		if rec.has("raid"):
			_pending(a, s, rec, sn)
		elif int(rec.get("raided_sn", -1)) != sn:
			_plan(a, s, rec)


## Look for a cause, and warn the player whose stores they mean to come for.
static func _plan(a: GameAuthority, s: Dictionary, rec: Dictionary) -> void:
	for pid in a.players:
		var store := stores_near(a, s, int(pid))
		if store.is_empty():
			continue
		var why := cause(a, rec, int(pid), store)
		if why == "":
			continue
		rec["raid"] = {"pid": int(pid), "store": int(store["id"]), "at": store["pos"], "warned_h": a.clock.hours, "why": why}
		var reason := "they hold it against you" if why == "standing" else "they are hungry, and your stores are full"
		a.feedback.emit(int(pid), "%s has left a sign by your stores: a broken spear stuck in the ground. They mean to come for them (%s). A gift or a fair trade could turn them aside." % [str(rec["name"]), reason])
		return


## A warned raid: called off when its cause is gone; otherwise it comes once
## warn_h has passed and a player is near the stores.
static func _pending(a: GameAuthority, s: Dictionary, rec: Dictionary, sn: int) -> void:
	var r: Dictionary = rec["raid"]
	var pid := int(r.get("pid", -1))
	var store := a.entities.get_entity(int(r.get("store", -1)))
	if store.is_empty() or Storage.used(store) == 0:
		rec.erase("raid")
		return
	if cause(a, rec, pid, store) == "":
		rec.erase("raid")
		if a.players.has(pid):
			a.feedback.emit(pid, "The broken spear by your stores is gone: %s won't come for them after all." % str(rec["name"]))
		return
	if a.clock.hours - float(r.get("warned_h", 0.0)) < float(cfg().get("warn_h", 18.0)):
		return
	var near := -1
	for p in a.players:
		if OneLife.is_out(a, int(p)):
			continue
		if Vector2((a.players[p]["pos"] as Vector3).x - (store["pos"] as Vector3).x, (a.players[p]["pos"] as Vector3).z - (store["pos"] as Vector3).z).length() <= float(cfg().get("near_m", 30.0)):
			near = int(p)
	if near < 0:
		return   # nobody near the stores: no raid out of sight (question 2272)
	if launch(a, s, rec, store, near).is_empty():
		return   # nobody free to come yet: the warned raid waits, and the season isn't spent
	rec.erase("raid")
	rec["raided_sn"] = sn


## The raid comes: up to `raiders` of the band's living people, not the elder,
## from the band's side of the stores. Returns their ids.
static func launch(a: GameAuthority, s: Dictionary, rec: Dictionary, store: Dictionary, pid: int) -> Array:
	var sp: Vector3 = store["pos"]
	var home: Vector3 = s["pos"]
	var dir := Vector2(home.x - sp.x, home.z - sp.z)
	dir = dir.normalized() if dir.length() > 0.1 else Vector2(1, 0)
	var from := Vector2(sp.x, sp.z) + dir * float(cfg().get("come_m", 35.0))
	var people: Array = rec.get("people", [])
	var out: Array = []
	var busy := {}   # already raiding or fighting
	var home_now := {}   # out at the camp, calm: they leave their work and come
	for e in a.entities.typed(Settlements.TYPE):
		if str(e.get("sid", "")) == str(s["id"]):
			if e.has("raid") or CampVisits.is_visitor(e) or Fighters.in_fight(e):
				busy[int(e.get("n", -1))] = true
			else:
				home_now[int(e.get("n", -1))] = int(e["id"])
	var cold := Calendar.season(a.clock.hours) in ["autumn", "winter"]
	for i in people.size():
		var pd: Dictionary = people[i]
		if bool(pd.get("dead", false)) or str(pd.get("role", "")) == "elder" or busy.has(i):
			continue
		if out.size() >= int(cfg().get("raiders", 3)):
			break
		if home_now.has(i):
			a.entities.remove(int(home_now[i]))
		var g = Animals.land_spot(a, from.x + float(out.size()) * 1.2, from.y, a.world.ground_height_at(from.x, from.y, sp.y + 20.0))
		var at: Vector3 = g if g != null else sp + Vector3(dir.x, 0, dir.y) * 6.0
		var e := {"type": Settlements.TYPE, "sid": str(s["id"]), "n": i, "name": str(pd["name"]), "role": str(pd["role"]),
			"body": str(pd["body"]), "look": (pd["look"] as Dictionary).duplicate(), "worn": Settlements.wear(pd, cold),
			"pos": at, "to": at, "t0": a.clock.hours, "t1": a.clock.hours, "yaw": 0.0, "face": 0.0,
			"raid": int(store["id"]), "home": home, "taken": [], "fight": "raid", "foe": pid, "since_h": a.clock.hours, "seen_h": a.clock.hours}
		out.append(a.entities.add(e))
	if out.is_empty():
		return out
	if a._asleep(pid):
		PlayerSurvival.wake(a, pid)   # woken by them (question 2272)
	a.feedback.emit(pid, "Shouts in the dark: %s has come for your stores!" % str(rec["name"]))
	return out


## Whether person `e` is one of a raid's raiders.
static func is_raider(e: Dictionary) -> bool:
	return e.has("raid")


## One step of a raider making for the stores: fight a player close by,
## take from the stores once there, then go home.
static func raid_step(a: GameAuthority, e: Dictionary) -> void:
	var at := Settlements.pos_at(e, a.clock.hours)
	var store := a.entities.get_entity(int(e.get("raid", -1)))
	if store.is_empty() or Storage.used(store) == 0:
		Fighters.start(a, e, "leave", int(e.get("foe", -1)))
		return
	var defend := float(cfg().get("defend_m", 5.0))
	for pid in a.players:
		if OneLife.is_out(a, int(pid)) or (bool(e.get("yielded", false)) and int(e.get("foe", -1)) == int(pid)):
			continue
		var pp: Vector3 = a.players[pid]["pos"]
		if Vector2(pp.x - at.x, pp.z - at.z).length() <= defend and Survival.health(a.vitals(int(pid))) > float(Fighters.cfg("fight").get("yield_health", 25.0)):
			Fighters.start(a, e, "fight", int(pid))   # someone stands in the way: drive them off
			return
	var sp: Vector3 = store["pos"]
	if Vector2(sp.x - at.x, sp.z - at.z).length() <= 1.8:
		take(a, e, store)
		Fighters.start(a, e, "leave", int(e.get("foe", -1)))
		return
	Fighters._leg(a, e, at, sp, false)


## Raider `e` takes the take_stacks stacks of `store` a band wants most.
static func take(a: GameAuthority, e: Dictionary, store: Dictionary) -> void:
	var slots: Array = Storage.contents(store)
	var worth: Array = []
	for i in slots.size():
		var st = slots[i]
		if st == null:
			continue
		worth.append([Settlements.unit_worth(st) * float(st["count"]), i])
	worth.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	var names: Array = []
	for k in mini(int(cfg().get("take_stacks", 4)), worth.size()):
		var i: int = worth[k][1]
		(e["taken"] as Array).append((slots[i] as Dictionary).duplicate(true))
		names.append(ItemDefs.stack_name(slots[i]).to_lower())
		slots[i] = null
	a.entities.changed(int(store["id"]))
	var pid := Ownership.owner_of(store)
	if a.players.has(pid) and not names.is_empty():
		a.feedback.emit(pid, "%s takes %s from your stores." % [str(e.get("name", "A raider")), ", ".join(names)])


## A raider going home (or running): toward the band's fire; home, or far
## from every player, they are gone, and what they took joins the band's stores.
static func leave_step(a: GameAuthority, e: Dictionary) -> void:
	var at := Settlements.pos_at(e, a.clock.hours)
	var home: Vector3 = e.get("home", at)
	var far := Bandits.nearest_player_m(a, at) > float(Bandits.cfg().get("despawn_m", 120.0))
	if Vector2(home.x - at.x, home.z - at.z).length() < 4.0 or far:
		var rec := Settlements.record_of_person(a, e)
		if not rec.is_empty():
			if not rec.has("stores"):
				rec["stores"] = []
			for st in e.get("taken", []):
				Settlements._store_add(rec["stores"], (st as Dictionary).duplicate(true))
		a.entities.remove(int(e["id"]))
		return
	if str(e.get("fight", "")) == "flee" and a.players.has(int(e.get("foe", -1))):
		Fighters._leg(a, e, at, a.players[int(e["foe"])]["pos"], true)
		return
	Fighters._leg(a, e, at, home, false)
