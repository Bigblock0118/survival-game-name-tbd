class_name CampNeeds
extends RefCounted
## What a camp is shortest of (Block, 2026-12-29: "hear what they need";
## docs/design/camp-people.md). Each season it is one kind of thing, named by
## anyone you talk to. It is no task: they pay more for what they are short of
## as they always did (Settlements.need), and think better of whoever brings
## the thing they named. Kept as rec["lack"] = {"kind", "sn", "got_h"}.
## Numbers and lines in data/camp_people.json "needs".

const SALT := 9277


static func cfg() -> Dictionary:
	return CampLife.cfg("needs")


## The kind band `rec` lacks most this season, chosen the first time it is
## asked for in the season (host).
static func choose(a: GameAuthority, rec: Dictionary) -> String:
	var sn := Settlements.season_no(a.clock.hours)
	var now: Dictionary = rec.get("lack", {})
	if int(now.get("sn", -1)) == sn:
		return str(now["kind"])
	var base: Dictionary = Settlements.cfg("needs").get("kinds", {})
	var best := ""
	var most := 0.0
	var i := 0
	for kind: String in cfg().get("kinds", {}):
		i += 1
		# How much more than usual they want it, so salt isn't always first.
		var short := Settlements.need(rec, kind, a.clock.hours) / maxf(0.01, float(base.get(kind, 1.0)))
		short *= 0.85 + 0.3 * WorldGenerator.hash3(hash(str(rec.get("sid", ""))), sn, i, SALT)
		if short > most:
			most = short
			best = kind
	rec["lack"] = {"kind": best, "sn": sn, "got_h": 0.0}
	return best


## The kind named, as every machine knows it: "" before anyone has asked.
static func kind(rec: Dictionary) -> String:
	return str((rec.get("lack", {}) as Dictionary).get("kind", ""))


static func says(a: GameAuthority, rec: Dictionary) -> String:
	choose(a, rec)
	return words(rec)


## The line that names it, for the trade window too; "" before anyone asked.
static func words(rec: Dictionary) -> String:
	return str((cfg().get("kinds", {}) as Dictionary).get(kind(rec), ""))


## A trade is done: goodwill for what it brought of the kind they lack, less
## what was taken back of it, so nothing is won by trading it to and fro.
## True when they were pleased.
static func traded(a: GameAuthority, rec: Dictionary, pid: int, give: Array, take: Array) -> bool:
	if not rec.has("lack") or int(rec["lack"].get("sn", -1)) != Settlements.season_no(a.clock.hours):
		return false
	var lack: Dictionary = rec["lack"]
	var got := float(lack.get("got_h", 0.0))
	var net := float(Settlements._hours_by_kind(give).get(lack["kind"], 0.0)) - float(Settlements._hours_by_kind(take).get(lack["kind"], 0.0))
	var after := clampf(got + net, 0.0, float(cfg().get("goal_h", 8.0)))
	if absf(after - got) < 0.0001:
		return false
	lack["got_h"] = after
	Settlements._goodwill_change(a, rec, pid, (after - got) * float(cfg().get("bonus", 0.5)))
	return after > got
