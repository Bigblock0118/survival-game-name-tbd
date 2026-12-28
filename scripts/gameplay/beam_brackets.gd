class_name BeamBrackets
extends RefCounted
## Iron brackets brace a level beam that is too long to hold without them
## (the full iron tool set; asked for by Block, 2026-12-28; question in
## docs/questions/). Numbers in data/materials.json "beams".
##
## Brackets are held in the off hand while the beam is placed, and are used
## only when the run needs them. They become part of the run's saved stacks,
## so they come back with it when it is taken down or falls, and the run's
## stored limit_m already counts them.


static func item() -> String:
	return str(GameData.beam_cfg().get("bracket_item", ""))


## How many brackets brace one run.
static func count() -> int:
	return int(GameData.beam_cfg().get("brackets", 2))


static func mult() -> float:
	return float(GameData.beam_cfg().get("bracket_span_mult", 1.0))


## Does pid hold enough brackets in the off hand to brace a run?
static func held(inv: Dictionary) -> bool:
	var off: Variant = Inventory.get_slot(inv, Hands.OFFHAND)
	return off != null and str(off["item"]) == item() and int(off["count"]) >= count()


## A planned run `rec` that doesn't bear for `why`: braced when it is a level
## beam that would bear with brackets and they are in the off hand (rec's
## limit_m is raised, out["braced"] set and "" returned). Else `why`, with a
## word about brackets when the player carries some and they would help.
static func brace(a: GameAuthority, pid: int, out: Dictionary, rec: Dictionary, why: String) -> String:
	if why == "" or str(rec.get("kind", "")) != "beam" or item() == "":
		return why
	var braced := rec.duplicate()
	braced["limit_m"] = float(rec["limit_m"]) * mult()
	if Beams.why_not(a.world, braced) != "":
		return why   # too long even braced, or not resting on anything
	var inv := a.inventory(pid)
	if held(inv):
		rec["limit_m"] = braced["limit_m"]
		out["limit_m"] = braced["limit_m"]
		out["braced"] = count()
		return ""
	for pair in Inventory.stacks(inv):
		if str((pair[1] as Dictionary).get("item", "")) == item():
			return why + " Hold %d iron brackets in your off hand to brace it." % count()
	return why


## Takes the brackets a braced plan needs out of the off hand, into the run's
## stacks. Call after the timbers are counted: brackets aren't timber.
static func take(a: GameAuthority, pid: int, plan: Dictionary, stacks: Array) -> void:
	if not plan.has("braced"):
		return
	stacks.append(Inventory.remove(a.inventory(pid), Hands.OFFHAND, int(plan["braced"])))
	a.inventory_changed.emit(pid)


## Is this placed run braced?
static func braced(rec: Dictionary) -> bool:
	for st in rec.get("stacks", []):
		if str((st as Dictionary).get("item", "")) == item():
			return true
	return false


## A braced run burned away: the iron doesn't burn, so it drops where it was.
static func after_burn(a: GameAuthority, b: Vector3i, stacks: Array) -> void:
	for st in stacks:
		if str((st as Dictionary).get("item", "")) == item():
			Shapes._drop(a, b, st)
