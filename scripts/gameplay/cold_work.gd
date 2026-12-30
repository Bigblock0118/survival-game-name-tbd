class_name ColdWork
extends RefCounted
## Cold-hammering copper (Block, question 289: native copper hammered into
## awls, fishhooks, beads and small blades before smelting; over-hammering
## makes copper brittle until it is annealed in a fire). Numbers in
## data/metal.json "cold_work"; recipes mark their stages:
## - "work": true: each blow of this stage hardens the copper by 1.
## Annealing is its own action (Block, question 654): a copper piece or tool
## right-clicked onto a burning fire (`anneal`) is heated to a dull red and
## quenched, which clears its count ("work" on the stack) and leaves the
## copper soft ("annealed") until it is hammered hard again.
## The blows since the last anneal (e["work"]) give the copper's condition
## (materials.json "metal") when the piece is finished. Tools keep the count
## on the stack ("work"), so re-edging without annealing adds up.


static func cfg() -> Dictionary:
	return GameData.metal_cfg("cold_work")


## The copper's condition after this many blows since it was last annealed.
## annealed: whether it was ever heated (soft "annealed" rather than "native").
static func condition_for(work: int, annealed: bool) -> String:
	var c := cfg()
	if work > int(c.get("brittle_over", 9)):
		return "brittle"
	if work >= int(c.get("hardened_from", 3)):
		return "work_hardened"
	return "annealed" if annealed else "native"


static func _work(e: Dictionary) -> int:
	if e.has("work"):
		return int(e["work"])
	return int(e.get("src", {}).get("work", 0))   # a tool brought back to re-edge


## One blow on the current stage, moving it on by `n` (a metal hammer's blow
## moves it on by more than one, and works the copper as much: question 3464).
static func hit(e: Dictionary, sg: Dictionary, n := 1) -> void:
	if bool(sg.get("work", false)):
		e["work"] = _work(e) + n


## Before the finished stack is made: the condition the copper comes out in.
static func before_finish(e: Dictionary) -> void:
	if not e.has("work"):
		return
	e["metal_condition"] = condition_for(_work(e), str(_src_condition(e)) == "annealed")


static func _src_condition(e: Dictionary) -> String:
	return str(metal_part(e.get("src", {})).get("condition", ""))


## After the finished stack is made: a tool keeps its blow count, and a
## re-edged tool takes the new condition (losing some quality when brittle).
static func after_finish(a: GameAuthority, pid: int, e: Dictionary, st: Dictionary) -> void:
	if not e.has("metal_condition"):
		return
	var cond := str(e["metal_condition"])
	if st.has("dur"):
		st["work"] = _work(e)
	if Crafting.recipe_of(e).get("kind", "") == "repair":
		for p in metal_parts(st):
			p["condition"] = cond
		if cond == "brittle":
			st["q"] = maxf(1.0, float(st["q"]) * (1.0 - float(cfg().get("brittle_loss", 0.12))))
	if cond == "brittle":
		a.feedback.emit(pid, "Hammered too long without annealing, the copper has grown brittle. Anneal it first next time: right-click it onto a burning fire.")


## The copper part of a stack ({} if it has none).
static func metal_part(st: Dictionary) -> Dictionary:
	var ps := metal_parts(st)
	return ps[0] if not ps.is_empty() else {}


## The parts a stack is metal by. Wire bound round a stone axe or a haft
## doesn't make it a metal tool, nor iron wire a copper one an iron one.
static func metal_parts(st: Dictionary) -> Array:
	return (st.get("state", {}).get("parts", []) as Array).filter(func(p: Dictionary) -> bool:
		return str(p.get("role", "")) != "binding" and GameData.material(str(p.get("material", ""))).get("category", "") == "metal")


static func _has_metal(item_id: String) -> bool:
	for p in GameData.item(item_id).get("parts", []):
		if GameData.material(str(p.get("default", ""))).get("category", "") == "metal":
			return true
	return false


## Whether right-clicking this item onto this fire anneals it.
static func wants_anneal(item_id: String, e: Dictionary) -> bool:
	return e.get("type", "") == "fire" and _has_metal(item_id)


## Anneal the held copper (Block, question 654): heat it to a dull red in a
## burning fire and quench it. Clears its hammer count and leaves it soft.
static func anneal(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	if not (str(e.get("stage", "out")) in ["kindling", "fuel", "embers"]):
		return a._fail(pid, "Annealing needs a fire with some heat in it: light it, or let it burn down to glowing embers.")
	if not a._rate_ok(pid, float(cfg().get("anneal_s", 2.0))):
		return {"ok": false, "reason": "rate"}
	var p := metal_part(st)
	var was := str(p.get("condition", ""))
	if not p.is_empty():
		p["condition"] = "annealed"
	st.erase("work")
	a.inventory_changed.emit(pid)
	var name := ItemDefs.stack_name(st).to_lower()   # "bronze flat axe" for a bronze one
	# Bronze anneals like copper (Block, question 4060 (a)): name the metal it is.
	var metal := str(GameData.material(str(p.get("material", "copper"))).get("name", "copper")).to_lower()
	var msg := "You heat the %s to a dull red glow and quench it: the %s is soft again, ready to hammer." % [name, metal]
	if was == "brittle":
		msg += "  The brittleness is gone, though the cracks it left still cost some quality."
	elif st.has("dur") and was == "work_hardened":
		msg += "  Its edge is soft now: hammer it hard again (re-edge it) before you use it."
	a.feedback.emit(pid, msg)
	return {"ok": true, "action": "anneal", "id": id}


# --- right click (RmbTable) ----------------------------------------------


static func rmb_anneal() -> RmbRow:
	# Copper annealed in the fire (Q654).
	return RmbRow.make("copper.anneal",
		func(c: RmbClick) -> bool: return ColdWork.wants_anneal(c.item, c.e),
		func(c: RmbClick) -> Dictionary: return ColdWork.anneal(c.a, c.pid, c.id, c.e, c.addr)).at("fire")
