class_name PoorBatch
extends RefCounted
## Pitch, tar, salve and paint have no quality of their own, so a batch worked
## badly (scorched, streaky, scraped short) says so on its stack instead:
## "poor" is the share it lost. It glues with less of its bonus, heals less or
## paints a fainter mark, is never lost, and stays apart from a good batch
## (StackState keeps differing keys apart). Chosen by the coordinator
## 2026-12-28 from Block's rule that bad work only lowers quality (question
## 109103); Block can change it. Numbers: "poor_batch" in
## data/hand_moves/pitch.json, on the crafts whose group says "batch".
##
## Cob, mortar, plaster and limewash (Block's card pick 2026-12-29, "Build it
## as planned"): a poor one is lumpy and goes on slower, and uses up no more
## than a good one, since bad work never costs material (question 109103). That
## it is paid in time is Claude's reading; Block can change it.

const KEY := "poor"


static func cfg() -> Dictionary:
	return HandMoves.cfg().get("sets", {}).get("poor_batch", {})


## Marks the finished stack of workpiece `wp` when its work was rough. The loss
## goes up in steps, so there are never more than a few kinds of stack.
static func mark(wp: Dictionary, st: Dictionary, skill: float) -> void:
	var n := int(wp.get("rough", 0))
	if n <= 0 or not bool(HandMoves.craft(str(wp.get("recipe", ""))).get("batch", false)):
		return
	var step := float(cfg()["step"])
	var lost := float(cfg()["per_place"]) * n * Skills.mistake_mult(skill)
	st[KEY] = minf(float(cfg()["most"]), ceilf(lost / step - 0.001) * step)


## The share a stack lost, 0 for a good one.
static func lost(st: Dictionary) -> float:
	return clampf(float(st.get(KEY, 0.0)), 0.0, 1.0)


## What is left of `st`'s own work, 0 to 1 (a salve's healing).
static func worth(st: Dictionary) -> float:
	return 1.0 - lost(st)


## The glue factor `glue` (over 1) from the stacks used: a poor batch gives less
## of the bonus, the worst none, and is never worse than no glue at all.
static func glue(factor: float, used: Array) -> float:
	var worst := 0.0
	for st in used:
		worst = maxf(worst, lost(st))
	if worst <= 0.0 or factor <= 1.0:
		return factor
	return 1.0 + (factor - 1.0) * clampf(1.0 - worst / float(cfg()["most"]), 0.0, 1.0)


## How strongly a mark in this paint shows, 0 to 1.
static func cover(st: Dictionary) -> float:
	return clampf(1.0 - lost(st) * float(cfg()["paint_fade"]), 0.1, 1.0)


## How long the lumps in `st` take to work in where it is laid, 0 for a good mix.
static func lay_s(st: Dictionary) -> float:
	return lost(st) * float(cfg()["lay_s"])


## The same for the stack that Inventory.take_item takes `item` from next.
static func next_lay_s(inv: Dictionary, item: String) -> float:
	var addrs := Inventory.addresses(inv)
	addrs.reverse()
	for addr in addrs:
		var st = Inventory.get_slot(inv, addr)
		if st != null and str(st["item"]) == item and not StackState.filled(st):
			return lay_s(st)
	return 0.0


## Asked before `st` is laid: {} when it can go on, else the refusal, as the
## last of it is still being worked in. Nothing is used up by asking.
static func hold_up(a: GameAuthority, pid: int, st: Dictionary) -> Dictionary:
	if lost(st) <= 0.0 or a._rate_ok(pid, lay_s(st)):
		return {}
	return a._fail(pid, "The poor %s is lumpy: work it in before more goes on." % ItemDefs.item_name(str(st["item"])).to_lower())


static func tag(st: Dictionary) -> String:
	return " [poor batch]" if lost(st) > 0.0 else ""
