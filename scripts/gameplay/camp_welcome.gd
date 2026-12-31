class_name CampWelcome
extends RefCounted
## A place at a camp's fire (Block, 2026-12-29: "earn a place at their fire";
## docs/design/camp-people.md). Someone the camp is glad to see may sit down by
## its fire (E on it), where they share a meal in the evening. A friend may
## sleep in their beds, where nothing hunts them, and is told of wolves and of
## the ash-marked's camps nearby. An angry camp gives none of it.
## Sitting is players[pid]["seat"] = {"sid", "at", "h"}; any step gets up.
## Host only, but for the readings. Numbers in data/camp_people.json "welcome".

const SEAT := "seat"
const GUEST := "guest"   # the camp whose bed a sleeper lies on


static func cfg() -> Dictionary:
	return CampLife.cfg("welcome")


static func eye_m() -> float:
	return float(cfg().get("eye_m", 0.95))


static func seated(a: GameAuthority, pid: int) -> bool:
	return (a.players.get(pid, {}) as Dictionary).has(SEAT)


# --- by the fire ----------------------------------------------------------------

## Is `e` a camp's burning fire with nothing of the player's on it to take off?
static func seat_fire(e: Dictionary) -> bool:
	return e.has("band") and str(e.get("stage", "")) in Fires.LIT and Fires.cooked_count(e) == 0 and (e.get("cook", []) as Array).is_empty() \
		and not Boiling.has_pot(e) and FireHardening.list(e).is_empty() and Smelting.crucible_of(e).is_empty() and (e.get("stones", []) as Array).is_empty()


## The record of the camp or village `sid`, or {}.
static func rec_of(a: GameAuthority, sid: String) -> Dictionary:
	var rec: Dictionary = Settlements.bands(a).get(sid, {})
	return rec if not rec.is_empty() else (a.settlements.get("villages", {}) as Dictionary).get(sid, {})


## Why player `pid` can't sit down by camp fire `e`, or "".
static func sit_refusal(a: GameAuthority, pid: int, e: Dictionary) -> String:
	var rec: Dictionary = rec_of(a, str(e.get("band", "")))
	if rec.is_empty() or SettlementGrowth.is_abandoned(rec):
		return "Nobody camps here."
	if TraderAnger.is_angry(rec, pid):
		return TraderAnger.words()
	if not CampLife.likes(rec, pid, float(cfg().get("glad_h", 4.0))):
		return "They make no room for you yet: trade fairly, or bring them a gift"
	return ""


## E on a camp's fire: sit down where you stand. {} when it isn't one.
static func sit(a: GameAuthority, pid: int, e: Dictionary) -> Dictionary:
	if not seat_fire(e):
		return {}
	if seated(a, pid):
		return stand(a, pid)
	var why := sit_refusal(a, pid, e)
	if why != "":
		return a._fail(pid, why.trim_suffix(".") + ".")
	var p: Dictionary = a.players[pid]
	if (p["pos"] as Vector3).distance_to(e["pos"]) > float(cfg().get("sit_m", 3.2)):
		return a._fail(pid, "Come closer to the fire to sit down.")
	p[SEAT] = {"sid": str(e["band"]), "at": p["pos"], "h": a.clock.hours}
	a.feedback.emit(pid, "They make room, and you sit down by the fire. Walk to get up.")
	return {"ok": true, "action": "sit"}


static func stand(a: GameAuthority, pid: int) -> Dictionary:
	if not seated(a, pid):
		return a._fail(pid, "")
	a.players[pid].erase(SEAT)
	return {"ok": true, "action": "stand"}


## Once a second: a guest who woke is one no more, who has walked off or
## fallen asleep is up, and in the evening those who sit are given a meal.
static func step(a: GameAuthority) -> void:
	for pid in a.players:
		var p: Dictionary = a.players[pid]
		if p.has(GUEST) and not a._asleep(int(pid)):
			p.erase(GUEST)   # up again: passing out elsewhere later is no guest's sleep
		if not p.has(SEAT):
			continue
		var seat: Dictionary = p[SEAT]
		var rec: Dictionary = rec_of(a, str(seat["sid"]))
		if (p["pos"] as Vector3).distance_to(seat["at"]) > float(cfg().get("seat_m", 0.9)) or a._asleep(int(pid)) or OneLife.is_out(a, int(pid)) \
				or not CampLife.likes(rec, int(pid), float(cfg().get("glad_h", 4.0))):
			p.erase(SEAT)
			continue
		if a.clock.hours - float(seat["h"]) >= Fighters.game_h(float(cfg().get("meal_after_s", 6.0))):
			meal(a, int(pid), rec)


## Player `pid` shares their evening meal: out of their stores while they hold
## something ready to eat, else thin broth. Once a day. True when they ate.
static func meal(a: GameAuthority, pid: int, rec: Dictionary) -> bool:
	var hod := fposmod(a.clock.hours, 24.0)
	var day := int(a.clock.hours / 24.0)
	if hod < float(cfg().get("meal_from_h", 17.0)) or hod >= float(cfg().get("meal_to_h", 22.0)) or int((rec.get("meals", {}) as Dictionary).get(str(pid), -1)) == day:
		return false
	var v := a.vitals(pid)
	var ate := 0
	var what := ""
	if not BandRaids.hungry(a, rec):
		for item: String in cfg().get("share", []):
			for i in range((rec["stores"] as Array).size() - 1, -1, -1):
				var st: Dictionary = rec["stores"][i]
				if str(st["item"]) != item or Spoilage.spoiled(st) > 0.0:
					continue
				while ate < int(cfg().get("portions", 2)) and int(st["count"]) > 0 and Survival.refuse_eat(v, item) == "":
					Survival.eat(v, item, Spoilage.worth(st))
					Inventory.drop_front(st, 1)
					ate += 1
				if int(st["count"]) <= 0:
					(rec["stores"] as Array).remove_at(i)
			if ate > 0:
				what = ItemDefs.item_name(item).to_lower()
				break
	if ate == 0:
		var most := float(Survival.cfg("nutrition")["max_kcal"])
		if float(v["kcal"]) >= most - 1.0:
			return false   # full: they ask again later
		v["kcal"] = minf(most, float(v["kcal"]) + float(cfg().get("broth_kcal", 180.0)))
		v["water"] = minf(100.0, float(v["water"]) + float(cfg().get("broth_water", 10.0)))
		what = "a bowl of thin broth"
	if not rec.has("meals"):
		rec["meals"] = {}
	rec["meals"][str(pid)] = day
	a.feedback.emit(pid, "They hand you %s, and you eat with them." % what)
	return true


# --- a night in their shelter ------------------------------------------------------

## The camp whose bed lies at `at` (a sleeper's place, or the bed's block), as
## its record, or {}: only while people live there.
static func bed_owner(a: GameAuthority, at: Vector3) -> Dictionary:
	var s := SettlementSites.nearest(a.world, at, 20.0)
	if s.is_empty():
		return {}
	var rec: Dictionary = Settlements.bands(a).get(str(s["id"]), {})
	if rec.is_empty() or SettlementGrowth.is_abandoned(rec):
		return {}
	var here := Vector3i(floori(at.x), floori(at.y), floori(at.z))
	for lean in SettlementGrowth.all_lean_tos(s, rec):
		var b := Camps.bed_block(lean)
		for q: Vector3i in [b, b + (lean["fwd"] as Vector3i)]:
			if q.x == here.x and q.z == here.z and absi(q.y - here.y) <= 1:
				return rec
	return {}


## Why player `pid` can't sleep in camp `rec`'s bed, or "".
static func bed_refusal(rec: Dictionary, pid: int) -> String:
	if rec.is_empty() or CampLife.likes(rec, pid, float(cfg().get("friend_h", 15.0))):
		return ""
	return TraderAnger.words() if TraderAnger.is_angry(rec, pid) else "This is their bed. They only share it with friends."


## Player `pid` lies down at `at`: "" when they may, and as a guest when it is
## a camp's bed (PlayerSurvival.sleep).
static func lie_down(a: GameAuthority, pid: int, at: Vector3) -> String:
	var rec := bed_owner(a, at)
	var why := bed_refusal(rec, pid)
	var p: Dictionary = a.players[pid]
	p.erase(GUEST)
	if why == "" and not rec.is_empty():
		p[GUEST] = str(rec["sid"])
		a.feedback.emit(pid, "They keep watch while you sleep.")
	return why


## Whether player `pid` sleeps as a camp's guest: nothing hunts them there.
static func safe(a: GameAuthority, pid: int) -> bool:
	return (a.players.get(pid, {}) as Dictionary).has(GUEST) and a._asleep(pid)


# --- a warning ---------------------------------------------------------------------

## What a friend is told, once a day: wolves about, and the nearest camp of
## the ash-marked, scratched onto the maps they carry.
static func warn(a: GameAuthority, pid: int, rec: Dictionary) -> String:
	var day := int(a.clock.hours / 24.0)
	if not CampLife.likes(rec, pid, float(cfg().get("friend_h", 15.0))) or int((rec.get("warned", {}) as Dictionary).get(str(pid), -1)) == day:
		return ""
	var s := SettlementSites.site(a.world, str(rec["sid"]))
	if s.is_empty():
		return ""
	var from: Vector3 = s["pos"]
	var out := PackedStringArray()
	var wolf := _nearest(from, a.entities.near(from, float(cfg().get("wolf_m", 160.0)), "animal").filter(func(e: Dictionary) -> bool:
		return str(e.get("species", "")) == "wolf" and not Husbandry.is_kept(e)))
	if not wolf.is_empty():
		out.append("\"There are wolves to the %s. Keep a fire.\"" % ProgressHints.direction_word(from, Vector2(wolf["pos"].x, wolf["pos"].z)))
	var den := _nearest(from, BanditCamps.camps(a).filter(func(r: Dictionary) -> bool:
		return not bool(r.get("cleared", false)) and from.distance_to(r["pos"]) <= float(cfg().get("bandit_m", 900.0))))
	if not den.is_empty():
		var p: Vector3 = den["pos"]
		var maps := Maps.mark_place(a, pid, "ash_marked:%d,%d" % [int(p.x), int(p.z)], p, "danger", "Ash-marked")
		out.append("\"The ash-marked camp %s of here, about %s off.\"%s" % [ProgressHints.direction_word(from, Vector2(p.x, p.z)),
			Units.length(snappedf(Vector2(p.x - from.x, p.z - from.z).length(), 50.0), 0), " They mark it on your %s." % " and ".join(PackedStringArray(maps)) if not maps.is_empty() else ""])
	if out.is_empty():
		return ""
	if not rec.has("warned"):
		rec["warned"] = {}
	rec["warned"][str(pid)] = day
	return " ".join(out)


static func _nearest(from: Vector3, list: Array) -> Dictionary:
	var best := {}
	for r: Dictionary in list:
		if best.is_empty() or from.distance_squared_to(r["pos"]) < from.distance_squared_to(best["pos"]):
			best = r
	return best
