class_name StationWork
extends RefCounted
## Work at the mortar, crushing stone, quern and threshing floor, place by
## place (asked for by Block, 2026-12-29: "You aim where to pound, grind or
## beat"; docs/design/stations-by-hand.md). What lies on a station shows a
## round of places still to be worked; a stroke does one of them, a practised
## stroke two or three (HandMoves.pace). When a round is done the next lumps
## roll in. A place adds the work one swing always did, so a load takes as many
## strokes as before; a stroke at a place that is done does nothing.
##
## The station keeps the places done this round in "spots" ([] or missing: none,
## as on older saves). StationMarks says where they lie and draws them. Mills and
## trip hammers don't come through here.

const SKILL := "pound"
const MORTAR := "mortar"
## Numbers of a round's places, by station: `all`, and `few` when no more than
## one portion is left.
const PLACES := {
	MORTAR: {"all": [0, 1, 2, 3], "few": [0, 3]},
	Pounding.FLOOR: {"all": [0, 1, 2, 3, 4, 5], "few": [1, 2, 4]},
	Pounding.STONE: {"all": [0, 1, 2, 3, 4, 5], "few": [0, 2, 3]},
	Pounding.QUERN: {"all": [0, 1, 2, 3, 4, 5, 6, 7], "few": [0, 1, 2, 3, 4, 5, 6, 7]},
}
## The crushing stone: the big piece each small one splits off.
const PART_OF := {2: 0, 3: 0, 4: 1, 5: 1}
const WORDS := {
	MORTAR: "Pound the lumps that are still whole",
	Pounding.FLOOR: "Beat the ears that still hold grain",
	Pounding.STONE: "Hit the biggest pieces first, then the bits they split into",
	Pounding.QUERN: "Push from one end of the dish to the other and back",
}


static func station(e: Dictionary) -> String:
	match str(e.get("type", "")):
		"mortar":
			return MORTAR
		Pounding.TYPE:
			return str(e.get("kind", ""))
	return ""


## The step worked place by place here ("" for none): the first one with
## enough on the station, tossing in the wind left out (WindToss).
static func step(e: Dictionary) -> String:
	if station(e) == MORTAR:
		return "pound" if Mortars.loaded(e) > 0 and Mortars.blocked_stock(e) == "" and portions(e, "pound") > 0 else ""
	if station(e) == "":
		return ""
	var steps := Pounding.steps_of(str(e["kind"]))
	for s: String in steps:
		if not (steps[s] as Dictionary).has("wind") and portions(e, s) > 0:
			return s
	return ""


## What is worked: the stack in the hollow or on the heap.
static func stock(e: Dictionary, s: String) -> Dictionary:
	return e["load"] if station(e) == MORTAR else Pounding._next(e, s)


## Portions of it left, whole ones only.
static func portions(e: Dictionary, s: String) -> int:
	var st := stock(e, s)
	if st.is_empty():
		return 0
	if station(e) == MORTAR:
		return int(st["count"]) / Mortars.takes(str(st["item"]))
	return int(st["count"]) / maxi(1, int(Pounding.how(str(st["item"]), str(Pounding.steps_of(str(e["kind"]))[s]["key"])).get("takes", 1)))


## Does what is held (`held`: the item) work the places on `e`?
static func applies(e: Dictionary, held: String) -> bool:
	var s := step(e)
	if s == "":
		return false
	return Mortars.is_pestle(held) if station(e) == MORTAR else Pounding.step_of_tool(str(e["kind"]), held) == s


## This round's places.
static func places(e: Dictionary) -> Array:
	var s := step(e)
	if s == "":
		return []
	return PLACES[station(e)]["all" if portions(e, s) > 1 else "few"]


static func done(e: Dictionary) -> Array:
	var all := places(e)
	return (e.get("spots", []) as Array).filter(func(k: int) -> bool: return all.has(k))


## The places that can be worked now, the next one first. The quern goes along
## the dish and back; a small piece is there once its big one is split.
static func open(e: Dictionary) -> Array:
	var did := done(e)
	var left := places(e).filter(func(k: int) -> bool: return not did.has(k))
	match station(e):
		Pounding.QUERN:
			return left.slice(0, 1)
		Pounding.STONE:
			return left.filter(func(k: int) -> bool: return not PART_OF.has(k) or did.has(PART_OF[k]))
	return left


## Aimed at a place that is done, or not there yet.
static func refused(e: Dictionary, spot: int) -> bool:
	return spot >= 0 and not open(e).has(spot)


## How many places player `pid` does with one stroke.
static func pace(a: GameAuthority, pid: int) -> int:
	return HandMoves.pace(a.skill_level(pid, SKILL))


## Mark one more place done, `spot` or the next. False when the round is over.
static func mark(e: Dictionary, spot := -1) -> bool:
	var free := open(e)
	if free.is_empty():
		return false
	var did := done(e)
	did.append(spot if free.has(spot) else int(free[0]))
	e["spots"] = did
	return true


## After the work of a place went in: a full round starts over, and nothing is
## kept on a station with nothing left to work.
static func settle(e: Dictionary) -> void:
	if e.has("spots") and open(e).is_empty():
		e.erase("spots")


## One stroke at `spot` (-1: the next place). `one` adds a place's work and
## returns its result, or {} when it couldn't. Returns the last finished
## portion's result, else the last, with "places" done.
static func stroke(a: GameAuthority, pid: int, e: Dictionary, spot: int, one: Callable) -> Dictionary:
	var out := {}
	var n := 0
	for i in pace(a, pid):
		if not mark(e, spot if i == 0 else -1):
			break
		var r: Dictionary = one.call()
		if not r.get("ok", false):
			break
		n += 1
		if not out.get("completed", false) or r.get("completed", false):
			out = r
		settle(e)
		if not e.has("spots"):
			break   # the round is over: the next lumps are for the next stroke
	settle(e)
	out["places"] = n
	Workpieces._practice(a, pid, SKILL, float(Skills.cfg()["xp_per_action"]) * n)
	return out


## The crosshair box's line, or "".
static func words(e: Dictionary) -> String:
	return "" if step(e) == "" else str(WORDS[station(e)])
