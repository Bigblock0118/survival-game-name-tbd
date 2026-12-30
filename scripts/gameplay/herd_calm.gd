class_name HerdCalm
extends RefCounted
## How much a kept animal puts up with while it is milked or plucked (asked for
## by Block, 2026-12-29: "A nervous animal steps away"; docs/design/
## farm-work-by-hand.md). It stands still while hands are on it. Each squeeze off
## the beat and each tug at bare skin adds one to its "fret"; past its patience
## it steps away and won't stand for a moment. Nothing it carries is lost.
## A tame, well fed animal and a practised hand allow more.
## Numbers in data/animals.json "husbandry" "calm".

const SKILL := "herd"


static func cfg() -> Dictionary:
	return Husbandry.cfg()["calm"]


## Its fret now: it eases while it is left in peace.
static func fret(a: GameAuthority, e: Dictionary) -> float:
	return maxf(0.0, float(e.get("fret", 0.0)) - (a.clock.hours - float(e.get("fret_h", 0.0))) / float(cfg()["ease_h"]))


## How much it puts up with before it steps away.
static func patience(a: GameAuthority, pid: int, e: Dictionary) -> float:
	var c := cfg()
	var tame := Cattle.tame(e) if Cattle.is_line(e) else maxf(float(e.get("tame", 0.0)), float(c["flock_tame"]))
	return float(c["patience"]) + tame * float(c["tame"]) + (float(c["fed"]) if float(e.get("fed", 0.0)) >= 0.6 else 0.0) \
		+ a.skill_level(pid, SKILL) / 100.0 * float(c["skill"])


## Hands on it: it stands where it is for a moment.
static func hold(a: GameAuthority, e: Dictionary) -> void:
	e["stand_h"] = a.clock.hours + float(cfg()["stand_h"])


static func standing(a: GameAuthority, e: Dictionary) -> bool:
	return a.clock.hours < float(e.get("stand_h", -1.0))


## Has it just stepped away and won't have hands on it yet?
static func wary(a: GameAuthority, e: Dictionary) -> bool:
	return a.clock.hours < float(e.get("wary_h", -1.0))


static func wary_words(e: Dictionary) -> String:
	return "The %s is restless: give it a moment to calm down." % Husbandry.name_of(e).to_lower()


## A clumsy touch. True when it was one too many and the animal steps away.
static func upset(a: GameAuthority, pid: int, id: int, e: Dictionary) -> bool:
	e["fret"] = fret(a, e) + 1.0
	e["fret_h"] = a.clock.hours
	a.entities.changed(id)
	if float(e["fret"]) <= patience(a, pid, e):
		return false
	e["fret"] = float(e["fret"]) * 0.5
	e.erase("stand_h")
	e["wary_h"] = a.clock.hours + float(cfg()["wary_h"])
	var from: Vector3 = a.players[pid]["pos"]
	var way := (e["pos"] as Vector3) - from
	way.y = 0.0
	way = way.normalized() if way.length() > 0.1 else Vector3.BACK
	e["goal"] = (e["pos"] as Vector3) + way * float(cfg()["away_m"])
	e["state"] = "walk"
	a.feedback.emit(pid, "The %s steps away from you. Go back to it once it has calmed down." % Husbandry.name_of(e).to_lower())
	return true


## The line in the crosshair box, or "".
static func words(a: GameAuthority, e: Dictionary) -> String:
	if wary(a, e):
		return "Restless: let it calm down"
	return "Growing restless" if fret(a, e) >= 1.0 else ""


## Which first-time tip the animal aimed at brings up (data/tips/farm_work.json).
static func tip_of(a: GameAuthority, target: Dictionary) -> String:
	var e := a.entities.get_entity(int(target.get("id", -1))) if target.get("kind", "") == "entity" else {}
	if e.get("type", "") != "animal":
		return ""
	if Husbandry.wool_ready(a, e):
		return "moulting"
	return "milkable" if Husbandry.is_kept(e) and Husbandry.in_milk(a.clock.hours, e) else ""
