class_name WoolPluck
extends RefCounted
## Plucking a moulting sheep tuft by tuft (asked for by Block, 2026-12-29:
## "pluck wool tuft by tuft"; docs/design/farm-work-by-hand.md). Hold E and
## sweep over the loose tufts, flank and back; every few tufts make a handful of
## wool, so a whole fleece gives what it always did. Tugging on where the wool
## is gone already makes the sheep fret (HerdCalm).
##
## The sheep carries "moult" while its wool is loose, and the tufts plucked in
## "tufts" (missing: none). WoolTufts says where they lie and draws them.
## Numbers in data/animals.json "husbandry" "wool".

const KEY := "tufts"
const MOULT := "moult"


static func done(e: Dictionary) -> Array:
	return e.get(KEY, [])


static func open(e: Dictionary) -> Array:
	var did := done(e)
	return range(WoolTufts.count()).filter(func(k: int) -> bool: return not did.has(k))


## Keep the sheep's "moult" with the season (Husbandry.step). True when it changed.
static func step(a: GameAuthority, e: Dictionary) -> bool:
	if Husbandry.wool_cfg(str(e.get("species", ""))).is_empty() or not Husbandry.is_kept(e) or e.has("village"):
		return false
	if Husbandry.wool_ready(a, e):
		if e.has(MOULT):
			return false
		e[MOULT] = true
		return true
	if not e.has(MOULT):
		return false
	e.erase(MOULT)
	if e.has(KEY):   # half plucked when the season ended: the rest fell out in the pasture
		e.erase(KEY)
		e["wool_h"] = a.clock.hours
	return true


## E held on a sheep whose wool is loose: pluck the tuft aimed at ("spot"), or
## tug at bare skin ("over").
static func stroke(a: GameAuthority, pid: int, target: Dictionary) -> Dictionary:
	var id := int(target.get("id", -1))
	var e := a.entities.get_entity(id)
	if e.get("type", "") != "animal" or not Husbandry.wool_ready(a, e):
		return a._fail(pid, "")
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	if HerdCalm.wary(a, e):
		return a._fail(pid, HerdCalm.wary_words(e))
	var wc := Husbandry.wool_cfg(str(e["species"]))
	var free := open(e)
	var k := HandMoves.spot_of(target)
	if k < 0:
		k = int(free[0])
	if not free.has(k) and not HandMoves.over_of(target):
		return {"ok": false, "reason": "spot"}
	if not a._rate_ok(pid, float(wc["stroke_s"])):
		return {"ok": false, "reason": "rate"}
	HerdCalm.hold(a, e)
	if not free.has(k):
		return {"ok": true, "action": "tug", "position": e["pos"], "away": HerdCalm.upset(a, pid, id, e)}
	e[MOULT] = true
	var did := done(e).duplicate()
	var before := did.size()
	for i in HandMoves.pace(a.skill_level(pid, HerdCalm.SKILL)):
		if not free.has(k):
			if free.is_empty():
				break
			k = WoolTufts.nearest(free, k)
		did.append(k)
		free.erase(k)
	var whole := int(wc["count"])
	var item := str(wc["item"])
	var due := did.size() * whole / WoolTufts.count() - before * whole / WoolTufts.count()
	if due > 0:
		var n := a.give(pid, item, due)
		if n < due:
			if n > 0:
				a._spawn_item(Quality.make_stack(item, due - n), e["pos"])
			else:
				return a._fail(pid, a._room_for(pid, item))
	e[KEY] = did
	Workpieces._practice(a, pid, HerdCalm.SKILL, float(wc["xp"]) * (did.size() - before))
	var out := {"ok": true, "action": "pluck", "item": item, "count": due, "position": e["pos"], "places": did.size() - before}
	if free.is_empty():
		e["wool_h"] = a.clock.hours
		e.erase(KEY)
		e.erase(MOULT)
		out["done"] = true
		a.feedback.emit(pid, "The %s is plucked: %d handfuls of loose wool." % [Husbandry.name_of(e).to_lower(), whole])
	a.entities.changed(id)
	return out
