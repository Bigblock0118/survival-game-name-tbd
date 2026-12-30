class_name AutumnGathering
extends RefCounted
## The autumn gathering (Block, 2026-12-29: the First winter plan's "an active
## seasonal trading camp"; docs/roadmap/first-winter.md). For a few days in the
## middle of autumn, people from several camps meet at one place
## (GatheringSite) with winter goods, and its dark smoke is seen from far off
## (BandSmoke) from two days before. Missing it costs nothing: it comes back
## the next autumn.
##
## Its people share one record like a band's, `a.settlements["autumn_gathering"]`, so
## the trade window, prices and goodwill are Settlements'. Whether it is on
## follows from the clock alone, so nothing ticks while nobody is near. Its
## people are entities of type "gathering_person" with a person's fields. The standing
## stone and the shelters are put up the first time a player comes near, and
## stay. Numbers in data/trade.json "autumn_gathering".

const TYPE := "gathering_person"
const ID := "autumn_gathering"
const SALT := 9263
const CATCH_UP_H := 0.1   # game hours the fires may lag the clock in play; more is a time skip


static func cfg() -> Dictionary:
	return Settlements.cfg("autumn_gathering")


static func validate(errors: Array[String]) -> void:
	var c := cfg()
	if c.is_empty():
		return
	for g in c.get("goods", []):
		var gid := str((g as Dictionary).get("item", ""))
		if GameData.item(gid).is_empty():
			errors.append("trade.json autumn_gathering goods: unknown item '%s'" % gid)
		elif Settlements.entry(gid).is_empty():
			errors.append("trade.json autumn_gathering goods: '%s' has no worth in items" % gid)
		if ((g as Dictionary).get("count", []) as Array).size() != 2:
			errors.append("trade.json autumn_gathering goods: '%s' count needs [lo, hi]" % gid)
	if (c.get("roles", []) as Array).is_empty() or (c.get("from_m", []) as Array).size() != 2:
		errors.append("trade.json autumn_gathering: needs roles and from_m [lo, hi]")
	if float(c.get("open_frac", -1.0)) < 0.0 or float(c.get("open_frac", -1.0)) >= 1.0 or int(c.get("days", 0)) < 1:
		errors.append("trade.json autumn_gathering: needs 0 <= open_frac < 1 and days of at least 1")
	if float(c.get("their_mult", 1.0)) < 1.0:
		errors.append("trade.json autumn_gathering: their_mult under 1 would let a player trade goodwill out of nothing")


# --- when -------------------------------------------------------------------------

## "open" while the gathering is on, "smoke" in the days before it, when its
## fire is already lit, else "".
static func phase(hours: float) -> String:
	var c := cfg()
	if c.is_empty() or Calendar.season(hours) != "autumn":
		return ""
	var d := Calendar.day_of_season(hours) - 1
	var from := floori(float(c.get("open_frac", 0.393)) * Calendar.season_days())
	if d >= from and d < from + int(c.get("days", 3)):
		return "open"
	if d >= from - int(c.get("smoke_before_days", 2)) and d < from:
		return "smoke"
	return ""


# --- the record ---------------------------------------------------------------------

## The gathering's record, made from the seed the first time (host).
static func record(a: GameAuthority) -> Dictionary:
	if not a.settlements.has(ID):
		var people: Array = []
		var roles: Array = cfg().get("roles", ["elder"])
		for i in roles.size():   # each from another camp
			var one: Dictionary = Settlements.make_record(a.world.world_seed, "%s:%d" % [ID, i])["people"][0]
			one["role"] = str(roles[i])
			people.append(one)
		a.settlements[ID] = {"sid": ID, "name": str(cfg().get("name", "the gathering")), "start_people": people.size(),
			"people": people, "stores": [], "season": -1, "goodwill": {}, "met": {}, "marked": {},
			"their_mult": float(cfg().get("their_mult", 1.0)), "extra_shelters": []}
	return a.settlements[ID]


## Each year brings its goods, and the copper trader's once copper is known.
static func catch_up(a: GameAuthority, rec: Dictionary) -> bool:
	var year := Calendar.year(a.clock.hours)
	var season := Calendar.season(a.clock.hours)
	var changed := false
	if int(rec.get("season", -1)) != year:
		TradeWorth.restart(a, rec)
		rec["season"] = year
		rec["stores"] = Settlements.goods_from(cfg().get("goods", []), hash([a.world.world_seed, year, SALT]), season)
		rec["brought"] = {}
		rec["copper"] = false
		changed = true
	else:
		changed = TradeWorth.age(a, rec)
	if not bool(rec.get("copper", false)) and Settlements.copper_known(a):
		rec["copper"] = true
		for st in Settlements.goods_from(Traders.cfg().get("goods", []), hash([a.world.world_seed, year, SALT + 1]), season):
			Settlements._store_add(rec["stores"], st)
		var people: Array = rec["people"]
		if not people.any(func(p): return str(p["role"]) == str(Traders.cfg().get("role", "trader"))):
			var one: Dictionary = Settlements.make_record(a.world.world_seed, "%s:trader" % ID)["people"][0]
			one["role"] = str(Traders.cfg().get("role", "trader"))
			people.append(one)
		changed = true
	return changed


# --- near players --------------------------------------------------------------------

## Once a second (host, from Settlements.step): the ground is made ready the
## first time a player comes near; while the gathering is on its people are
## there, and when it is over or everyone has left they are gone.
static func step(a: GameAuthority) -> void:
	var out := a.entities.typed(TYPE)
	var when := phase(a.clock.hours)
	var at := GatheringSite.of(a.world)
	if at.is_empty():
		return
	var pos: Vector3 = at["pos"]
	var c := cfg()
	var near := Settlements._nearest_player_m(a, pos)
	if near <= float(c.get("build_m", 220.0)) and not bool((a.settlements.get(ID, {}) as Dictionary).get("built", false)) and GatheringSite.ready(a.world, pos):
		GatheringSite.build(a, record(a), at)
	if when == "" or near > float(c.get("despawn_m", 150.0)):
		for e in out:
			a.entities.remove(int(e["id"]))
		if not out.is_empty():
			Settlements._let_out(a, GatheringSite.fire(a, pos))
		return
	var rec: Dictionary = a.settlements.get(ID, {})
	if not bool(rec.get("built", false)):
		return
	var spawn := Settlements._nearest_player(a, pos, float(c.get("spawn_m", 110.0)))
	if spawn >= 0:
		var here := {}
		for e in out:
			here[int(e.get("n", -1))] = true
		if here.is_empty():
			catch_up(a, rec)
			GatheringSite.mend(a, rec, at)
		_come_out(a, rec, at, when, here)
		if when == "open":
			_greet(a, rec, spawn)
		out = a.entities.typed(TYPE)
	for e in out:
		Settlements._walk_on(a, {"pos": pos, "fwd": at["fwd"]}, e)
	# Not while a time skip is still being caught up: a fire lit now would burn
	# through the skipped hours too, and then lie cold for an hour (relight_h).
	var behind := a.survived_until >= 0.0 and a.clock.hours - a.survived_until > CATCH_UP_H
	if not out.is_empty() and not behind:
		Settlements._feed(a, GatheringSite.fire(a, pos))


## Those of the gathering's people not out yet (`here`: by number) take their
## places round the fire. Before it opens only the elder is there.
static func _come_out(a: GameAuthority, rec: Dictionary, at: Dictionary, when: String, here: Dictionary) -> void:
	var people: Array = rec["people"]
	var pos: Vector3 = at["pos"]
	var h := a.clock.hours
	var count := people.size() if when == "open" else 1
	for i in count:
		if here.has(i):
			continue
		var pd: Dictionary = people[i]
		var worn := Settlements.wear(pd, true)
		if str(pd["role"]) == str(Traders.cfg().get("role", "trader")):
			worn.merge(Traders.cfg().get("wear", {}), true)
		var spots := GatheringSite.spots(at, i, people.size())
		var sp: Vector3 = spots[0][0]
		var g = Animals.land_spot(a, sp.x, sp.z, pos.y)
		var stand: Vector3 = g if g != null else sp
		var yaw := Settlements._face(stand, pos)
		a.entities.add({"type": TYPE, "sid": ID, "n": i, "name": str(pd["name"]), "role": str(pd["role"]),
			"body": str(pd["body"]), "look": (pd["look"] as Dictionary).duplicate(), "worn": worn, "spots": spots,
			"pos": stand, "to": stand, "t0": h, "t1": h, "rest_h": h + Settlements._rest_h(a, SALT + i), "yaw": yaw, "face": yaw, "fire": pos})


## The first time each year a player comes on the gathering.
static func _greet(a: GameAuthority, rec: Dictionary, pid: int) -> void:
	var year := Calendar.year(a.clock.hours)
	if int((rec.get("met", {}) as Dictionary).get(str(pid), 0)) == year:
		return
	rec["met"][str(pid)] = year
	a.feedback.emit(pid, "Many voices round a big fire: the autumn gathering. Press E by one of them to trade.")


## What a band's people say while the gathering's smoke is up, or "".
static func news(a: GameAuthority, sid: String) -> String:
	if phase(a.clock.hours) == "":
		return ""
	var at := GatheringSite.of(a.world)
	var s := SettlementSites.site(a.world, sid)
	if at.is_empty() or s.is_empty():
		return ""
	var from: Vector3 = s["pos"]
	var to: Vector3 = at["pos"]
	return "The gathering fire is lit, %s of here: follow the tall dark smoke." % ProgressHints.direction_word(from, Vector2(to.x, to.z))


# --- the elder ------------------------------------------------------------------------

## The elder scratches the camps within map_camps_m on the maps the player
## carries, once a year. Returns how many camps were marked.
static func mark_camps(a: GameAuthority, pid: int, rec: Dictionary) -> int:
	var at := GatheringSite.of(a.world)
	var maps := Maps.carried(a.inventory(pid))
	if at.is_empty() or maps.is_empty():
		return 0
	var here: Vector3 = at["pos"]
	var reach := float(cfg().get("map_camps_m", 1500.0))
	var marks: Array = [[here, "camp", "Gathering"]]
	for s in SettlementSites.sites_of(a.world):
		var p: Vector3 = s["pos"]
		if Vector2(p.x - here.x, p.z - here.z).length() > reach or SettlementGrowth.is_abandoned(Settlements.bands(a).get(str(s["id"]), {})):
			continue
		marks.append([p, "fire", str(Settlements.cfg("sites").get("map_sign", "Band camp"))])
	var marked := {}
	for st in maps:
		for pg in Maps.data(st)["pages"]:
			for k in marks.size():
				var p: Vector3 = marks[k][0]
				if Maps.cell_of(pg, p.x, p.z).x < 0:
					continue
				var signs: Array = pg.get("signs", [])
				if signs.any(func(sg): return Vector2(float(sg["x"]) - p.x, float(sg["z"]) - p.z).length() < 4.0):
					continue
				signs.append({"x": p.x, "z": p.z, "icon": str(marks[k][1]), "name": str(marks[k][2]), "by": 0, "t": a.clock.hours})
				pg["signs"] = signs
				if k > 0:
					marked[k] = true
	rec["marked"][str(pid)] = Calendar.year(a.clock.hours)
	a.inventory_changed.emit(pid)
	return marked.size()


static func _elder_news(a: GameAuthority, pid: int, rec: Dictionary, name: String) -> void:
	if int((rec.get("marked", {}) as Dictionary).get(str(pid), 0)) == Calendar.year(a.clock.hours):
		return
	if Maps.carried(a.inventory(pid)).is_empty():
		a.feedback.emit(pid, "%s would mark the camps for you, if you brought a bark map." % name)
		return
	var n := mark_camps(a, pid, rec)
	if n > 0:
		a.feedback.emit(pid, "%s scratches %s onto your map. M to look." % [name, "a camp" if n == 1 else "%d camps" % n])
	if GreatCavern.tell(a, pid):
		a.feedback.emit(pid, "%s draws a pale crag far off: a great cavern, with copper in its walls." % name)


# --- registry and theft ----------------------------------------------------------------

## E on one of the gathering's people (host): the trade window, and from the
## elder the camps on the player's map.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var rec := record(a)
	catch_up(a, rec)
	var name := str(e.get("name", ""))
	if phase(a.clock.hours) != "open":
		return a._fail(pid, "%s tends the fire. \"The others are still on their way.\"" % name)
	a.feedback.emit(pid, "%s, %s at the gathering. %s" % [name, str(e.get("role", "")), Settlements.standing_words(rec, pid)])
	if str(e.get("role", "")) == "elder":
		_elder_news(a, pid, rec, name)
	return {"ok": true, "action": "open_trade", "id": id}


## A piece taken down at the gathering while its people are there is theft, as
## at a band camp (Settlements.took_piece). Returns its record, or {}.
static func took_piece(a: GameAuthority, pid: int, b: Vector3i, res: Dictionary) -> Dictionary:
	var rec: Dictionary = a.settlements.get(ID, {})
	if rec.is_empty() or a.entities.typed(TYPE).is_empty():
		return {}
	if not GatheringSite.is_piece(rec, GatheringSite.of(a.world), [b, res.get("block", b)]):
		return {}
	var item := str(res.get("item", ""))
	var worth := 0.0
	if GameData.has_item(item):
		worth = Settlements.unit_worth(Quality.make_stack(item, 1)) * maxi(1, int(res.get("count", 1)))
	Settlements._goodwill_change(a, rec, pid, -maxf(worth, float(Settlements.cfg("camp").get("theft_min_h", 1.0))))
	a.feedback.emit(pid, "That belongs to the gathering: they will hold it against you. %s" % Settlements.standing_words(rec, pid))
	return rec


static func system_hooks() -> Dictionary:
	return {
		"types": {TYPE: {
			"aabb": Settlements.aabb_of,
			"interact": interact,
			"hint": PeopleHints.fill,
			"mesh": PeopleViews.mesh_for,
			"spot": false,
		}},
	}
