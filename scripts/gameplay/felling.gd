class_name Felling
extends RefCounted
## Tree felling by technique: a notch on the side it should fall toward,
## then a back cut from the opposite side. TreeLogic does the maths; this
## applies a chop for the authority (stump, log, crown sticks, feedback).
## Split out of GameAuthority (planned by Block, agreed by Kyle); its
## request_swing forwards here, and changes go only through the authority.


## One axe swing at tree entity `id` (dictionary `e`).
static func chop(a: GameAuthority, pid: int, id: int, e: Dictionary, tool_id: String, q: float) -> Dictionary:
	if not ToolDefs.can_chop(tool_id):
		return a._fail(pid, "You need an axe to fell a tree.")
	if not a._rate_ok(pid, ToolDefs.chop_time(tool_id, q)):
		return {"ok": false, "reason": "rate"}
	var had_notch: bool = int(e["notch"]) >= 0
	var side := TreeLogic.chop(e, a.players[pid]["pos"])
	if not had_notch and int(e["notch"]) >= 0:
		a.feedback.emit(pid, "Notch cut on the %s side. Back-cut from the %s side to drop it %s." % [
			TreeLogic.SIDES[side], TreeLogic.SIDES[(side + 4) % 8], TreeLogic.SIDES[side]])
	if int(e["chops"]) < int(e["required"]):
		a.entities.changed(id)
		var r := {"ok": true, "action": "chop", "progress": float(e["chops"]) / float(e["required"]), "side": side}
		a._wear_held(pid, tool_id, -1, r)
		return r
	var fall := TreeLogic.fall_direction(e)
	var dir: Vector3 = fall[0]
	var quality: String = fall[1]
	var parts := TreeLogic.fell(e, dir)
	parts[0]["fall"] = dir   # the stump keeps how it was cut (WorldClues.stump_marks)
	parts[0]["cut"] = quality
	parts[0]["felled_h"] = a.clock.hours if a.clock != null else 0.0   # its shoots come up after a few seasons (StumpShoots)
	SapTaps.on_felled(a, e)
	BeeNests.on_felled(a, e, parts[1])   # a bee tree's hollow breaks open on the log (Q1045)
	a.entities.remove(id)
	var stump_id := a.entities.add(parts[0], false)
	parts[1]["bark"] = Gathering.BARK_ON_LOG - (Gathering.BARK_ON_TREE - Gathering.bark_left(e))
	if Embers.hosts(e):
		parts[1]["fungus"] = Embers.fungus_left(e)   # the same brackets, not a fresh roll for the log
	var log_id := a.entities.add(parts[1], true)
	for st in Gathering.crown_sticks(e, dir, float(parts[1]["length"])):
		var sp_pos: Vector3 = st["pos"]
		st.erase("pos")
		a._spawn_item(st, Vector3(sp_pos.x, a.world.ground_height_at(sp_pos.x, sp_pos.z, sp_pos.y + 3.0), sp_pos.z))
	var sp: Dictionary = TreeLogic.SPECIES[e["species"]]
	var to_player: Vector3 = (a.players[pid]["pos"] as Vector3) - (e["pos"] as Vector3)
	to_player.y = 0.0
	var toward_you := to_player.length() > 0.01 and dir.dot(to_player.normalized()) > 0.6
	var how: String = {"clean": "Clean fell: it dropped where you notched it.",
		"rough": "Rough fell: the back cut was off-line and it twisted.",
		"one-sided": "Cut from one side only: it fell toward the cut.",
		"uncontrolled": "No notch: it went with its lean."}[quality]
	a.feedback.emit(pid, "The %s falls. %s%s" % [sp["name"].to_lower(), how,
		"  It came down toward you!" if toward_you else ""])
	var res := {"ok": true, "action": "chop", "progress": 1.0, "completed": true, "stump": stump_id,
		"log": log_id, "quality": quality, "dir": dir, "toward_player": toward_you}
	a._wear_held(pid, tool_id, -1, res)
	return res
