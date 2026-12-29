class_name Traders
extends RefCounted
## Walking traders with copper and salt (Block, 2026-12-28: "traders bring
## copper and salt"; docs/roadmap/traders-and-smiths.md). They set out once a
## player has smelted copper (question 2260), and copper then comes only with
## them, not with the bands (question 3424).
##
## One trader walks a round of neighbouring regions (block_regions square) and
## stops stay_days at each region's band camp. Where a trader is follows from
## the world seed and the clock alone (`stop`), so nothing ticks while nobody
## is near and every machine and save agrees. A trader is drawn only near
## players: an entity of type "trader" with a person's fields, walking in from
## from_m away when the stop begins and out again when it ends (each walk one
## entity change, as the bands' people's).
##
## Their pack and each player's standing are a record like a band's, in
## `a.settlements["traders"][tid]`, so the trade window, prices and goodwill
## are Settlements'; a new round brings a fresh pack. Numbers in
## data/trade.json "traders".

const TYPE := "trader"
const SALT := 9251


static func cfg() -> Dictionary:
	return Settlements.cfg("traders")


static func validate(errors: Array[String]) -> void:
	var c := cfg()
	for g in c.get("goods", []):
		var gid := str((g as Dictionary).get("item", ""))
		if GameData.item(gid).is_empty():
			errors.append("trade.json traders goods: unknown item '%s'" % gid)
		elif Settlements.entry(gid).is_empty():
			errors.append("trade.json traders goods: '%s' has no worth in items" % gid)
		if ((g as Dictionary).get("count", []) as Array).size() != 2:
			errors.append("trade.json traders goods: '%s' count needs [lo, hi]" % gid)
	for slot in c.get("wear", {}):
		if GameData.item(str(c["wear"][slot])).is_empty():
			errors.append("trade.json traders wear: unknown item '%s'" % c["wear"][slot])
	var arrive := float(c.get("arrive_h", 0.0))
	var leave := float(c.get("leave_h", 0.0))
	if arrive < 0.0 or leave <= arrive or leave > _stay_h():
		errors.append("trade.json traders: needs 0 <= arrive_h < leave_h <= stay_days in hours")


# --- the round -------------------------------------------------------------------

static func _side() -> int:
	return maxi(1, int(cfg().get("block_regions", 2)))


static func _stay_h() -> float:
	return maxf(1.0, float(cfg().get("stay_days", 2))) * 24.0


static func _round_h() -> float:
	return _stay_h() * _side() * _side()


static func _region(sid: String) -> Vector2i:
	var p := sid.split(",")
	return Vector2i(int(p[0]), int(p[1])) if p.size() >= 2 else Vector2i.ZERO


## The id of the trader whose round takes in band camp `sid`.
static func tid_of(sid: String) -> String:
	var r := _region(sid)
	return "t:%d,%d" % [floori(float(r.x) / _side()), floori(float(r.y) / _side())]


## Hours on trader tid's own clock: rounds start at different days.
static func _own_h(world_seed: int, tid: String, hours: float) -> float:
	return hours + float(absi(hash([world_seed, tid, SALT])) % (_side() * _side())) * _stay_h()


static func round_no(world_seed: int, tid: String, hours: float) -> int:
	return floori(_own_h(world_seed, tid, hours) / _round_h())


## The trader's stop at band camp `sid` as seen at `hours`: {"here": bool,
## "leaves_h": hours until the trader goes (when here), "next_h": hours until
## the trader comes (when not)}.
static func stop(world_seed: int, sid: String, hours: float) -> Dictionary:
	var r := _region(sid)
	var n := _side()
	var at := posmod(r.y, n) * n + posmod(r.x, n)
	var into := fposmod(_own_h(world_seed, tid_of(sid), hours) - at * _stay_h(), _round_h())
	var arrive := float(cfg().get("arrive_h", 9.0))
	var leave := float(cfg().get("leave_h", 41.0))
	if into >= arrive and into < leave:
		return {"here": true, "leaves_h": leave - into, "next_h": 0.0, "since_h": into - arrive}
	return {"here": false, "leaves_h": 0.0, "next_h": fposmod(arrive - into, _round_h())}


## What a band's people say of the trader, or "" before anyone has copper.
static func news(a: GameAuthority, sid: String) -> String:
	if cfg().is_empty() or not Settlements.copper_known(a):
		return ""
	var s := stop(a.world.world_seed, sid, a.clock.hours)
	if s["here"]:
		return "The copper trader is here, and moves on %s." % _in_words(float(s["leaves_h"]))
	return "The copper trader should come by %s." % _in_words(float(s["next_h"]))


static func _in_words(h: float) -> String:
	if h < 24.0:
		return "within a day"
	return "in about %d days" % maxi(2, roundi(h / 24.0))


# --- the record -----------------------------------------------------------------

## Trader tid's record, made from the seed the first time (host).
static func record(a: GameAuthority, tid: String) -> Dictionary:
	if not a.settlements.has("traders"):
		a.settlements["traders"] = {}
	var all: Dictionary = a.settlements["traders"]
	if not all.has(tid):
		var made := Settlements.make_record(a.world.world_seed, tid)
		var one: Dictionary = made["people"][0]
		one["role"] = str(cfg().get("role", "trader"))
		made["people"] = [one]
		made["name"] = "walking trader"
		all[tid] = made
	return all[tid]


## A new round brings a fresh pack: what was in the old one has been traded on.
static func catch_up(a: GameAuthority, rec: Dictionary) -> bool:
	var n := round_no(a.world.world_seed, str(rec["sid"]), a.clock.hours)
	if int(rec.get("season", -1)) == n:
		return TradeWorth.age(a, rec)
	TradeWorth.restart(a, rec)
	rec["season"] = n   # a trader's rounds stand where a band's seasons do
	rec["stores"] = Settlements.goods_from(cfg().get("goods", []), hash([a.world.world_seed, str(rec["sid"]), n, SALT + 1]), Calendar.season(a.clock.hours))
	rec["brought"] = {}
	return true


static func record_of(a: GameAuthority, e: Dictionary) -> Dictionary:
	return (a.settlements.get("traders", {}) as Dictionary).get(str(e.get("tid", "")), {})


# --- near players ----------------------------------------------------------------

## Once a second (host, from Settlements.step): traders whose stop has begun
## come into camps near players, and leave when it ends.
static func step(a: GameAuthority) -> void:
	if cfg().is_empty():
		return
	var pc := Settlements.cfg("people")
	var h := a.clock.hours
	var out := {}
	for e in a.entities.typed(TYPE):
		var sid := str(e.get("sid", ""))
		var s := SettlementSites.site(a.world, sid)
		var gone := s.is_empty() or Settlements._nearest_player_m(a, s["pos"]) > float(pc.get("despawn_m", 140.0))
		if gone or (e.has("leaving") and h >= float(e.get("t1", 0.0))):
			a.entities.remove(int(e["id"]))
			continue
		out[str(e["tid"])] = true
		if e.has("leaving"):
			continue
		if stop(a.world.world_seed, sid, h)["here"]:
			Settlements._walk_on(a, s, e)
		elif h >= float(e.get("t1", 0.0)):
			_leave(a, s, e)
	for s in SettlementSites.sites_of(a.world):
		var sid := str(s["id"])
		var tid := tid_of(sid)
		if out.has(tid) or Settlements._nearest_player(a, s["pos"], float(pc.get("spawn_m", 96.0))) < 0:
			continue
		if SettlementGrowth.is_abandoned(Settlements.bands(a).get(sid, {})):
			continue   # nobody left there to trade with (SettlementGrowth)
		var st := stop(a.world.world_seed, sid, h)
		if not st["here"] or not Settlements.copper_known(a):
			continue
		var g: Vector3 = s["pos"]
		if not a.world.filled.has(Vector2i(floori(g.x) >> 4, floori(g.z) >> 4)):
			continue
		_come(a, s, tid, float(st["since_h"]))
		out[tid] = true


## The trader comes into camp: walking in when the stop has only just begun,
## already by the fire when it began a while ago.
static func _come(a: GameAuthority, s: Dictionary, tid: String, since_h: float) -> void:
	var rec := record(a, tid)
	catch_up(a, rec)
	var pd: Dictionary = rec["people"][0]
	var worn := Settlements.wear(pd, Calendar.season(a.clock.hours) in ["autumn", "winter"])
	worn.merge(cfg().get("wear", {}), true)
	var spot: Vector3 = SettlementSites.work_spots(s)[4]
	var g = Animals.land_spot(a, spot.x, spot.z, (s["pos"] as Vector3).y)
	var to: Vector3 = g if g != null else s["pos"]
	var h := a.clock.hours
	var from := to
	if since_h < 0.5:
		from = _edge(a, s, to)
	var walk_h := _walk_h(from, to)
	a.entities.add({"type": TYPE, "tid": tid, "sid": str(s["id"]), "n": 0, "name": str(pd["name"]), "role": str(pd["role"]),
		"body": str(pd["body"]), "look": (pd["look"] as Dictionary).duplicate(), "worn": worn,
		"pos": from, "to": to, "t0": h, "t1": h + walk_h, "rest_h": h + walk_h + Settlements._rest_h(a, SALT),
		"yaw": Settlements._face(from, to) if walk_h > 0.0 else Settlements._face(to, s["pos"]), "face": Settlements._face(to, s["pos"]), "fire": s["pos"]})


static func _leave(a: GameAuthority, s: Dictionary, e: Dictionary) -> void:
	var from: Vector3 = e.get("to", e["pos"])
	var to := _edge(a, s, from)
	var h := a.clock.hours
	e["leaving"] = true
	e["pos"] = from
	e["to"] = to
	e["t0"] = h
	e["t1"] = h + _walk_h(from, to)
	e["yaw"] = Settlements._face(from, to)
	e["face"] = e["yaw"]
	a.entities.changed(int(e["id"]))


static func _walk_h(from: Vector3, to: Vector3) -> float:
	var d := Vector2(to.x - from.x, to.z - from.z).length()
	return d / maxf(0.1, float(Settlements.cfg("people").get("walk_mps", 1.1))) * 24.0 / GameClock.REAL_SECONDS_PER_DAY


## The farthest point (up to from_m) a person can walk to from `p` in a
## straight line over dry ground, trying eight ways. A walk is one line
## between two points, so the ground on the way has to follow that line.
static func _edge(a: GameAuthority, s: Dictionary, p: Vector3) -> Vector3:
	var best := p
	var far := float(cfg().get("from_m", 34.0))
	var turn := WorldGenerator.hash3(int((s["pos"] as Vector3).x), int((s["pos"] as Vector3).z), 7, SALT) * TAU
	for k in 8:
		var dir := Vector3(cos(turn + k * TAU / 8.0), 0, sin(turn + k * TAU / 8.0))
		var at := p
		var d := 0.0
		while d < far:
			d += 1.0
			var x := p.x + dir.x * d
			var z := p.z + dir.z * d
			if not a.world.filled.has(Vector2i(floori(x) >> 4, floori(z) >> 4)):
				break
			var g = Animals.land_spot(a, x, z, at.y)
			if g == null or absf((g as Vector3).y - p.y) > 0.6:
				break
			at = g
		if at.distance_to(p) > best.distance_to(p):
			best = at
	return best


# --- registry ---------------------------------------------------------------------

## E on the trader (host): the trade window, as on a band's person.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if e.has("leaving"):
		return a._fail(pid, "%s has packed up and is on the road again." % str(e.get("name", "The trader")))
	var rec := record(a, str(e.get("tid", "")))
	catch_up(a, rec)
	a.feedback.emit(pid, "%s, a walking trader with copper and salt. %s" % [str(e.get("name", "")), Settlements.standing_words(rec, pid)])
	return {"ok": true, "action": "open_trade", "id": id}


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
