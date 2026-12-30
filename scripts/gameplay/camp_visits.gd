class_name CampVisits
extends RefCounted
## Camp people come to you (Block, 2026-12-29; docs/design/camp-people.md): in
## winter a hungry camp nearby sends someone to a player who is at home (by the
## bed they made camp on). They walk to the fire, ask for food and wait there
## half a day. Fed, the camp remembers it and the food helps it through the
## winter; sent away or left without an answer, it cools a little.
## The visitor is a "person" of the camp with "visit" set, which carries all of
## it: {"pid", "until_h", "got_h", "home", "told"}, and later "leaving".
## Host only. Numbers in data/camp_people.json "visits".

const SALT := 9283


static func cfg() -> Dictionary:
	return CampLife.cfg("visits")


static func is_visitor(e: Dictionary) -> bool:
	return e.has("visit")


static func visitors(a: GameAuthority) -> Array:
	return a.entities.typed(Settlements.TYPE).filter(is_visitor)


## Once a second (CampLife.step): those here wait or go home; every check_s,
## in the winter's daylight, whether someone sets out.
static func step(a: GameAuthority) -> void:
	for e: Dictionary in visitors(a):
		_step_one(a, e)
	var acc := float(a.get_meta("camp_visit_acc", 0.0)) + float(Settlements.cfg("people").get("check_s", 1.0))
	if acc < float(cfg().get("check_s", 5.0)):
		a.set_meta("camp_visit_acc", acc)
		return
	a.set_meta("camp_visit_acc", 0.0)
	if Calendar.season(a.clock.hours) != "winter":
		return
	var hod := fposmod(a.clock.hours, 24.0)
	if hod < float(cfg().get("from_h", 8.0)) or hod >= float(cfg().get("to_h", 15.0)):
		return
	for sid: String in Settlements.bands(a):
		var pid := called_on(a, sid)
		if pid >= 0:
			if send(a, sid, pid).is_empty():
				a.set_meta("camp_visit_acc", -float(cfg().get("again_s", 60.0)))   # no way in: not looked for again at once
			return   # one at a time


## The player camp `sid` would send someone to today, or -1.
static func called_on(a: GameAuthority, sid: String) -> int:
	var rec: Dictionary = Settlements.bands(a)[sid]
	if SettlementGrowth.is_abandoned(rec) or int(rec.get("visit_sn", -1)) == Settlements.season_no(a.clock.hours) \
			or WorldGenerator.hash3(hash(sid), int(a.clock.hours / 24.0), a.world.world_seed, SALT) >= float(cfg().get("day_chance", 0.5)):
		return -1
	var s := SettlementSites.site(a.world, sid)
	if s.is_empty():
		return -1
	for pid in a.players:
		var home: Variant = home_of(a, int(pid))
		if home == null or not CampLife.likes(rec, int(pid), float(cfg().get("at_least_h", -4.0))):
			continue
		var from := (s["pos"] as Vector3).distance_to(home)
		if from > float(cfg().get("reach_m", 2500.0)) or from <= float(Settlements.cfg("people").get("despawn_m", 140.0)):
			continue
		Settlements.catch_up(a, rec)   # what they hold now, not when they were last seen
		return int(pid) if short(a, rec) else -1
	return -1


## Whether band `rec` is running out of food: it holds little, or it is some
## days into a winter that nobody has helped it through (what players brought,
## SettlementGrowth, is what decides if such a winter costs it people).
static func short(a: GameAuthority, rec: Dictionary) -> bool:
	if BandRaids.hungry(a, rec):
		return true
	var goal := float(SettlementGrowth.cfg().get("supply_goal_h", 12.0)) * float(cfg().get("short_share", 0.5))
	return Calendar.season(a.clock.hours) == "winter" and float(rec.get("supplied_h", 0.0)) < goal \
		and Calendar.day_of_season(a.clock.hours) >= int(Calendar.year_day(float(cfg().get("from_day", 5))))


## They have eaten what they had: a camp that sends someone holds little food,
## so what its visitor says is so.
static func _eat_down(rec: Dictionary) -> void:
	var most := float(BandRaids.cfg().get("hungry_food_h", 6.0)) * 0.5
	var stores: Array = rec.get("stores", [])
	for i in range(stores.size() - 1, -1, -1):
		if Settlements.kind_of_stack(stores[i]) == "food" and Settlements.held_h(rec, "food") > most:
			stores.remove_at(i)


## Where player `pid`'s home is, when they are there and awake; else null.
static func home_of(a: GameAuthority, pid: int) -> Variant:
	var p: Dictionary = a.players[pid]
	var camp: Variant = p.get("camp")
	if not camp is Dictionary or a._asleep(pid) or OneLife.is_out(a, pid):
		return null
	var at: Vector3 = (camp as Dictionary)["pos"]
	return at if at.distance_to(p["pos"]) <= float(cfg().get("home_m", 24.0)) else null


## Someone of camp `sid` sets out for player `pid`'s fire. Their entity, or {}
## when nobody is free or there is no way in.
static func send(a: GameAuthority, sid: String, pid: int) -> Dictionary:
	var rec: Dictionary = Settlements.bands(a)[sid]
	var s := SettlementSites.site(a.world, sid)
	var home: Variant = home_of(a, pid)
	if s.is_empty() or home == null:
		return {}
	var n := _who(a, sid, rec)
	if n < 0:
		return {}
	var by := _fire_by(a, home)
	var goal: Vector3 = by["pos"] if not by.is_empty() else home
	var way := _way_in(a, goal, s["pos"])
	if way.is_empty():
		return {}
	var pd: Dictionary = rec["people"][n]
	var e := {"type": Settlements.TYPE, "sid": sid, "n": n, "name": str(pd["name"]), "role": str(pd["role"]), "body": str(pd["body"]),
		"look": (pd["look"] as Dictionary).duplicate(), "worn": Settlements.wear(pd, true), "fire": goal,
		"visit": {"pid": pid, "until_h": a.clock.hours + float(cfg().get("wait_h", 12.0)), "got_h": 0.0, "home": way["from"], "told": false}}
	_walk(a, e, way["from"], way["to"], goal)
	_eat_down(rec)
	rec["visit_sn"] = Settlements.season_no(a.clock.hours)
	a.feedback.emit(pid, "Someone is coming toward your fire: %s, of %s." % [str(pd["name"]), str(rec["name"])])
	return a.entities.get_entity(a.entities.add(e))


## Who goes: the first living one who isn't the elder and isn't already about,
## at the camp before another player or on a raid; or -1.
static func _who(a: GameAuthority, sid: String, rec: Dictionary) -> int:
	var people: Array = rec.get("people", [])
	var about := {}
	for e: Dictionary in a.entities.typed(Settlements.TYPE):
		if str(e.get("sid", "")) == sid:
			about[int(e.get("n", -1))] = true
	for i in people.size():
		if not about.has(i) and not bool(people[i].get("dead", false)) and str(people[i].get("role", "")) != "elder":
			return i
	return -1


## The burning fire nearest `home` within fire_m, or {}.
static func _fire_by(a: GameAuthority, home: Vector3) -> Dictionary:
	return CampWelcome._nearest(home, a.entities.near(home, float(cfg().get("fire_m", 10.0)), "fire").filter(func(e: Dictionary) -> bool:
		return str(e.get("stage", "")) in Fires.BURNING))


## A straight walk over open ground to beside `goal`, starting on the side of
## their camp if it can: {"from", "to"}, or {} when it is all blocked.
static func _way_in(a: GameAuthority, goal: Vector3, camp: Vector3) -> Dictionary:
	var toward := atan2(camp.z - goal.z, camp.x - goal.x)
	var best := {}
	var most := 6.0   # m: a shorter walk than this isn't arriving
	for k in 12:
		var ang := toward + (1 if k % 2 == 0 else -1) * ceilf(k / 2.0) * TAU / 12.0
		var dir := Vector3(cos(ang), 0, sin(ang))
		var first: Variant = Animals.land_spot(a, goal.x + dir.x * 1.6, goal.z + dir.z * 1.6, goal.y)
		if first == null or absf((first as Vector3).y - goal.y) > 1.1:
			continue
		var at: Vector3 = first
		var d := 1.6
		while d < float(cfg().get("come_m", 38.0)):
			d += 1.0
			var x := goal.x + dir.x * d
			var z := goal.z + dir.z * d
			if not a.world.filled.has(Vector2i(floori(x) >> 4, floori(z) >> 4)):
				break
			var g: Variant = Animals.land_spot(a, x, z, at.y)
			if g == null or absf((g as Vector3).y - at.y) > 0.6 or absf((g as Vector3).y - (first as Vector3).y) > 1.2:
				break   # they are drawn along the straight line between the two ends
			at = g
		if at.distance_to(first) > most:
			most = at.distance_to(first)
			best = {"from": at, "to": first}
			if most >= float(cfg().get("come_m", 38.0)) - 4.0:
				break
	return best


static func _walk(a: GameAuthority, e: Dictionary, from: Vector3, to: Vector3, look_at: Vector3) -> void:
	var h := a.clock.hours
	e["pos"] = from
	e["to"] = to
	e["t0"] = h
	e["t1"] = h + from.distance_to(to) / maxf(0.1, float(Settlements.cfg("people").get("walk_mps", 1.1))) * 24.0 / GameClock.REAL_SECONDS_PER_DAY
	e["yaw"] = Settlements._face(from, to)
	e["face"] = Settlements._face(to, look_at)


static func _step_one(a: GameAuthority, e: Dictionary) -> void:
	if Fighters.in_fight(e):
		return
	var h := a.clock.hours
	var v: Dictionary = e["visit"]
	var id := int(e["id"])
	if Settlements._nearest_player_m(a, Settlements.pos_at(e, h)) > float(Settlements.cfg("people").get("despawn_m", 140.0)):
		a.entities.remove(id)   # nobody is left to see them go
		return
	if h < float(e["t1"]):
		return
	if v.has("leaving"):
		a.entities.remove(id)
		return
	if (e["pos"] as Vector3) != (e["to"] as Vector3):
		e["pos"] = e["to"]
		e["yaw"] = e["face"]
		a.entities.changed(id)
	if not bool(v["told"]):
		v["told"] = true
		a.entities.changed(id)
		a.feedback.emit(int(v["pid"]), "%s has come to your fire. %s" % [str(e["name"]), asks(e)])
	if h >= float(v["until_h"]):
		_turned_down(a, e, "%s has waited long enough, and goes home with nothing." % str(e["name"]))


static func asks(e: Dictionary) -> String:
	var got := float((e.get("visit", {}) as Dictionary).get("got_h", 0.0))
	return "\"We have little left to eat. Can you spare some food?\"" if got <= 0.0 else "\"That helps. A little more would see us through the week.\""


## They go home the way they came.
static func _go(a: GameAuthority, e: Dictionary) -> void:
	var v: Dictionary = e["visit"]
	v["leaving"] = true
	_walk(a, e, Settlements.pos_at(e, a.clock.hours), v["home"], v["home"])
	a.entities.changed(int(e["id"]))


## `by`: who sent them away, or -1 when the one they came for let them wait.
static func _turned_down(a: GameAuthority, e: Dictionary, said: String, by := -1) -> void:
	var rec := Settlements.record_of_person(a, e)
	var pid := by if by >= 0 else int(e["visit"]["pid"])
	if not a.players.has(pid):
		_go(a, e)   # whom they came for left the game: no one let them wait
		return
	if not rec.is_empty():
		Settlements._goodwill_change(a, rec, pid, -float(cfg().get("sent_h", 3.0)))
	a.feedback.emit(pid, said)
	_go(a, e)


# --- the player's answer ------------------------------------------------------------

## E on a visitor: the trade window, where a gift can be laid down or they can
## be sent away (Settlements.interact).
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if (e["visit"] as Dictionary).has("leaving"):
		return a._fail(pid, "%s is on the way home." % str(e["name"]))
	a.feedback.emit(pid, "%s, %s of %s. %s" % [str(e["name"]), str(e["role"]), str(Settlements.record_of_person(a, e).get("name", "a camp")), asks(e)])
	return {"ok": true, "action": "open_trade", "id": id}


## A gift was laid down before visitor `e` (Settlements.trade): with ask_h
## hours of food in all they have what they came for.
static func given(a: GameAuthority, pid: int, rec: Dictionary, e: Dictionary, stacks: Array) -> void:
	var v: Dictionary = e["visit"]
	v["got_h"] = float(v["got_h"]) + float(Settlements._hours_by_kind(stacks).get("food", 0.0))
	if float(v["got_h"]) < float(cfg().get("ask_h", 2.0)):
		a.entities.changed(int(e["id"]))
		return
	Settlements._goodwill_change(a, rec, pid, float(cfg().get("fed_h", 5.0)))
	a.feedback.emit(pid, "%s packs the food away. \"We won't forget this.\"" % str(e["name"]))
	_go(a, e)


static func send_away(a: GameAuthority, pid: int, id: int) -> Dictionary:
	var e := a.entities.get_entity(id)
	if e.is_empty() or not is_visitor(e) or (e["visit"] as Dictionary).has("leaving"):
		return a._fail(pid, "")
	if (a.players[pid]["pos"] as Vector3).distance_to(Settlements.pos_at(e, a.clock.hours)) > float(Settlements.cfg("people").get("reach_m", 3.5)) + 3.0:
		return a._fail(pid, "Come closer to answer.")
	_turned_down(a, e, "You send %s away. They go without a word." % str(e["name"]), pid)
	return {"ok": true, "action": "sent_away"}


## Whether band `rec` holds off raiding for food: it asks this winter instead
## (BandRaids.cause).
static func holds_off(a: GameAuthority, rec: Dictionary) -> bool:
	return int(rec.get("visit_sn", -1)) == Settlements.season_no(a.clock.hours)
