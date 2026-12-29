class_name BuildUndo
extends RefCounted
## Taking a big thing apart again, piece by piece (BuildSites): exactly what
## went in comes out.


## E: the last part set comes out again, exactly as it went in. What fixed it
## (lashings, pegs) comes back with it, and those places are worked again.
static func take_last(a: GameAuthority, pid: int, id: int) -> Dictionary:
	var e := a.entities.get_entity(id)
	if not a._in_reach(pid, a._closest_on(pid, BuildParts.aabb(e))):
		return a._fail(pid, "Too far away.")
	var back := []
	var theirs := {}   # whose parts come out
	var log: Array = e.get("log", [])
	if _only_first(log) and int(e.get("stage", 0)) == 0:
		return Workpieces._abandon(a, pid, id, e)
	if log.is_empty() or (_only_first(log) and int(e["stage"]) > 0):
		_back_a_stage(e, back, theirs)
		log = e["log"]
	while not log.is_empty() and str((log[-1] as Array)[1]) != "":
		var l: Array = log.pop_back()
		(e["set"] as Array).erase(int(l[0]))
		_pull(e, str(l[1]), int(l[2]), back, theirs)
		break
	e["hits"] = 0
	e.erase("spots")
	for st: Dictionary in back:
		Workpieces._give_or_drop(a, pid, st, e["pos"])
	var names := PackedStringArray()
	for st: Dictionary in back:
		names.append(Inventory.label(st))
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You take back %s." % ", ".join(names) if not names.is_empty() else "You undo the last lashing.")
	for w: int in theirs:
		if w != pid:
			Ownership.tell(a, w, pid, "took back a part you put into the %s." % BuildSites.thing(str(e["recipe"])))
	return {"ok": true, "action": "take_part", "id": id, "position": e["pos"], "returned": back}


static func _only_first(log: Array) -> bool:
	return log.is_empty() or (log.size() == 1 and str((log[0] as Array)[1]) == "")


## The stage before opens again, with its parts still in place and what its
## work used up given back.
static func _back_a_stage(e: Dictionary, back: Array, theirs: Dictionary) -> void:
	var was: Array = (e["logs"] as Array).pop_back()
	e["stage"] = int(e["stage"]) - 1
	e["log"] = was[0]
	e["set"] = (was[0] as Array).map(func(l: Array) -> int: return int(l[0]))
	for u: Array in was[1]:
		_pull(e, str(u[0]), int(u[1]), back, theirs)
	var tq: Array = e.get("stage_tq", [])
	if str(Crafting.current_stage(e).get("tool", "")) != "" and not tq.is_empty():
		tq.pop_back()


static func _pull(e: Dictionary, item: String, stacks: int, back: Array, theirs: Dictionary) -> void:
	var had: Array = (e["taken"] as Dictionary).get(item, [])
	var who: Array = (e.get("taken_by", {}) as Dictionary).get(item, [])
	for k in stacks:
		if had.is_empty():
			return
		back.append(had.pop_back())
		if not who.is_empty():
			theirs[int(who.pop_back())] = true
	if had.is_empty():
		(e["taken"] as Dictionary).erase(item)
