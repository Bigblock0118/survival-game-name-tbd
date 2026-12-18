class_name ColdWork
extends RefCounted
## Cold-hammering copper (Block, question 289: native copper hammered into
## awls, fishhooks, beads and small blades before smelting; over-hammering
## makes copper brittle until it is annealed in a fire). Numbers in
## data/metal.json "cold_work"; recipes mark their stages:
## - "work": true: each blow of this stage hardens the copper by 1.
## - "anneal": true (with "fire": true): heating the piece in a fire beside
##   the workpiece sets the count back to 0. With no fire burning there the
##   stage is skipped, with a warning, and the copper keeps hardening.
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


## An anneal stage with no fire beside the workpiece is skipped (hammering on
## cold). Returns true when the stage moved on.
static func skip_cold_anneal(a: GameAuthority, pid: int, e: Dictionary) -> bool:
	var ss := Crafting.stages(Crafting.recipe_of(e))
	var moved := false
	while int(e.get("stage", 0)) < ss.size() - 1 and int(e["hits"]) == 0:
		var sg: Dictionary = ss[int(e.get("stage", 0))]
		if not bool(sg.get("anneal", false)) or Resin.fire_near(a, e["pos"]):
			break
		e["stage"] = int(e.get("stage", 0)) + 1
		moved = true
		a.feedback.emit(pid, "No fire beside it to anneal the copper: hammering on cold. It grows harder with every blow, and brittle if worked too long.")
	return moved


## One blow (or one swing of an anneal) on the current stage.
static func hit(e: Dictionary, sg: Dictionary) -> void:
	if bool(sg.get("anneal", false)):
		e["work"] = 0
		e["annealed"] = true
	elif bool(sg.get("work", false)):
		e["work"] = _work(e) + 1


## Before the finished stack is made: the condition the copper comes out in.
static func before_finish(e: Dictionary) -> void:
	if not e.has("work") and not e.has("annealed"):
		return
	e["metal_condition"] = condition_for(_work(e), bool(e.get("annealed", false)) or str(_src_condition(e)) == "annealed")


static func _src_condition(e: Dictionary) -> String:
	for p in e.get("src", {}).get("state", {}).get("parts", []):
		if GameData.material(str(p.get("material", ""))).get("category", "") == "metal":
			return str(p.get("condition", ""))
	return ""


## After the finished stack is made: a tool keeps its blow count, and a
## re-edged tool takes the new condition (losing some quality when brittle).
static func after_finish(a: GameAuthority, pid: int, e: Dictionary, st: Dictionary) -> void:
	if not e.has("metal_condition"):
		return
	var cond := str(e["metal_condition"])
	if st.has("dur"):
		st["work"] = _work(e)
	if Crafting.recipe_of(e).get("kind", "") == "repair":
		for p in st.get("state", {}).get("parts", []):
			if GameData.material(str(p.get("material", ""))).get("category", "") == "metal":
				p["condition"] = cond
		if cond == "brittle":
			st["q"] = maxf(1.0, float(st["q"]) * (1.0 - float(cfg().get("brittle_loss", 0.12))))
	if cond == "brittle":
		a.feedback.emit(pid, "Hammered too long without annealing, the copper has grown brittle. Heat it in a fire between hammerings to keep it sound.")
