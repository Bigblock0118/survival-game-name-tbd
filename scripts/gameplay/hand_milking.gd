class_name HandMilking
extends RefCounted
## Milking by hand (asked for by Block, 2026-12-29: "Milk by hand in a steady
## rhythm"; docs/design/farm-work-by-hand.md). Hold right click with a vessel to
## squeeze, let go at the mark, then go on. A squeeze let go near the mark brings
## a full udder's eighth into the vessel (a practised hand two or three); let go
## too soon or too late it brings nothing and the animal frets (HerdCalm). The
## amount a milking gives is what it always was.
##
## The player keeps the squeeze in "milking": {"id", "at" (ms, only while squeezed), "got" (l)}.
## Numbers in data/animals.json "husbandry" "milk" "squeeze".

const KEY := "milking"


static func cfg() -> Dictionary:
	return Husbandry.milk_cfg()["squeeze"]


## How far from the mark still counts, in seconds.
static func window(lv: float) -> float:
	return float(cfg()["window_s"]) * (1.0 + 0.6 * lv / 100.0)


## Whether letting go after `s` seconds is on the beat.
static func on_beat(s: float, lv: float) -> bool:
	return absf(s - float(cfg()["mark_s"])) <= window(lv)


## What one squeeze brings of a full udder.
static func portion(e: Dictionary) -> float:
	return Husbandry.max_milk(e) / float(cfg()["squeezes"])


## Why `e` can't be milked into the held vessel, or "".
static func refusal(a: GameAuthority, pid: int, e: Dictionary, st: Dictionary) -> String:
	var nm := Husbandry.name_of(e).to_lower()
	if not a._in_reach(pid, e["pos"]):
		return "Too far away."
	if not Husbandry.in_milk(a.clock.hours, e):
		return "The %s has no milk: only one that has had young in your pen gives milk." % nm
	if not Cattle.stands_for_milking(e):
		return "The %s won't stand to be milked: it's only %d%% tame. Feed it by hand, and breed from the tamest." % [nm, Cattle.percent(e)]
	var k := Liquids.kind(st)
	if k != "" and k != "milk":
		return "Empty the %s first: it holds %s." % [ItemDefs.item_name(st["item"]).to_lower(), Liquids.name_of(st)]
	if float(e.get("milk_l", 0.0)) < 0.05:
		return "The %s has been milked dry. It makes more while it's well fed." % nm
	if Liquids.room(st) < 0.01:
		return "The %s is full." % ItemDefs.item_name(st["item"]).to_lower()
	return HerdCalm.wary_words(e) if HerdCalm.wary(a, e) else ""


## The animal aimed at with a vessel in hand: [id, entity, vessel], or [].
static func _at(a: GameAuthority, pid: int, target: Dictionary) -> Array:
	var st = Inventory.held(a.inventory(pid))
	if st == null or not Husbandry.wants_milk(a, str(st["item"]), target):
		return []
	var id := int(target["id"])
	return [id, a.entities.get_entity(id), st]


## Right click goes down: the hand closes.
static func squeeze(a: GameAuthority, pid: int, target: Dictionary) -> Dictionary:
	var it := _at(a, pid, target)
	if it.is_empty():
		return a._fail(pid, "")
	var why := refusal(a, pid, it[1], it[2])
	if why != "":
		(a.players[pid] as Dictionary).erase(KEY)
		return a._fail(pid, why)
	var was: Dictionary = (a.players[pid] as Dictionary).get(KEY, {})
	var got := float(was.get("got", 0.0)) if int(was.get("id", -1)) == int(it[0]) else 0.0
	a.players[pid][KEY] = {"id": it[0], "at": int(a.now_ms.call()), "got": got}
	HerdCalm.hold(a, it[1])
	return {"ok": true, "action": "squeeze"}


## Right click comes up: milk on the beat, a fretful animal off it.
static func let_go(a: GameAuthority, pid: int, target: Dictionary) -> Dictionary:
	var w: Dictionary = (a.players[pid] as Dictionary).get(KEY, {})
	var it := _at(a, pid, target)
	if not w.has("at"):
		return {"ok": false, "reason": ""}
	var s := float(int(a.now_ms.call()) - int(w["at"])) / 1000.0
	w.erase("at")
	if it.is_empty() or int(it[0]) != int(w["id"]) or refusal(a, pid, it[1], it[2]) != "":
		return {"ok": false, "reason": ""}   # looked away: neither good nor bad
	var id: int = it[0]
	var e: Dictionary = it[1]
	var lv := a.skill_level(pid, HerdCalm.SKILL)
	if not on_beat(s, lv):
		return {"ok": true, "action": "squeeze_off", "early": s < float(cfg()["mark_s"]), "away": HerdCalm.upset(a, pid, id, e)}
	HerdCalm.hold(a, e)
	var got := Husbandry.take_milk(a, pid, id, e, it[2], portion(e) * HandMoves.pace(lv))
	w["got"] = float(w["got"]) + got
	Workpieces._practice(a, pid, HerdCalm.SKILL, float(cfg()["xp"]))
	var out := {"ok": true, "action": "milk", "litres": got, "position": e["pos"]}
	if refusal(a, pid, e, it[2]) != "":   # dry, or the vessel is full
		a.feedback.emit(pid, "You milk the %s: %s of milk%s." % [Husbandry.name_of(e).to_lower(), Units.volume(float(w["got"])),
			"" if float(e.get("milk_l", 0.0)) < 0.05 else ". The %s is full" % ItemDefs.item_name(it[2]["item"]).to_lower()])
		(a.players[pid] as Dictionary).erase(KEY)
		out["done"] = true
	return out


## The hand opens for another reason than the beat (a panel opened, asleep):
## neither good nor bad, and the vessel is taken away.
static func stop(a: GameAuthority, pid: int) -> Dictionary:
	((a.players[pid] as Dictionary).get(KEY, {}) as Dictionary).erase("at")
	return {"ok": true, "action": "squeeze_stop"}
