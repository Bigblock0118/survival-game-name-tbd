class_name ClayForm
extends RefCounted
## Clay worked like a coil pot (Block, 2026-12-28: "The coil cost system
## worked well, can we do something similar with other clay forming"). The
## finished shape stands in gold from the start, and each hit of a stage is
## one piece of the work, taken in order: a strip of a mould's block, a ring
## of a furnace wall, a brick, a fold of the heap. Left click lays the next
## piece where you aim, right click smooths it in, and that is the hit. Aimed
## off the gold it comes out uneven, and a piece left unsmoothed is a seam:
## each costs a little quality, never the work (question 109103). A practised
## hand lays two or three pieces with one click (question 109102).
##
## Which crafts: data/hand_moves/clay.json. Where the pieces lie and how they
## look: ClayMoveModels. Called through Workpieces.weave, as coil pots are.
##
## Workpiece keys, for the stage being worked: "lay" (pieces laid and not
## smoothed in yet), "offs" (how far off each piece was laid, in columns) and
## "seams" (the pieces left unsmoothed); "side", the side of a wall its hole is
## cut from. "warm", kept for the whole craft: the side the fire is on, for
## what is melted on a flat stone (SlabMoveModels).

const PLAIN := ["smash"]   # struck like other pieces, not formed
const SINGLE := ["chop", "melt", "roll_up", "scrape_tar", "grind"]   # one click a piece: nothing to smooth in
const SPAN := 32           # cells a piece has: its aim goes from -MISS to MISS
const MISS := 15           # aimed beside the piece


static func applies(e: Dictionary) -> bool:
	if e.get("type", "workpiece") != "workpiece" or not HandMoves.craft(str(e.get("recipe", ""))).has("clay"):
		return false
	var lk := HandMoves.stage_look(e)
	return not lk.is_empty() and not PLAIN.has(str(lk["look"]))


## True for a craft with a stage that is formed this way.
static func forms(rid: String) -> bool:
	var c := HandMoves.craft(rid)
	return c.has("clay") and not PLAIN.has(str(HandMoves.look_of(rid, 0).get("look", "")))


## What to do, said when the craft is picked.
static func how_to(rid: String) -> String:
	if str(HandMoves.craft(rid)["clay"]) == "slab":
		return "Work it on the stone one gold place at a time: aim at the gold and left-click. Where something has to be pressed down after, right-click."
	return "Form it piece by piece, like a coil pot. Left-click lays the next piece out to the gold line, then right-click smooths it in."


static func total(e: Dictionary) -> int:
	return maxi(1, int(Crafting.current_stage(e).get("hits", 1)))


static func smoothed(e: Dictionary) -> int:
	return mini(int(e.get("hits", 0)), total(e))


static func waiting(e: Dictionary) -> int:
	return clampi(int(e.get("lay", 0)), 0, total(e) - smoothed(e))


## The piece a left click lays next; total() when all are laid.
static func next(e: Dictionary) -> int:
	return smoothed(e) + waiting(e)


static func single(e: Dictionary) -> bool:
	return SINGLE.has(str(HandMoves.stage_look(e).get("look", "")))


static func cell(k: int, off: int) -> int:
	return k * SPAN + clampi(off, -MISS, MISS) + MISS + 1


static func piece_of(c: int) -> int:
	return floori(c / float(SPAN))


static func off_of(c: int) -> int:
	return posmod(c, SPAN) - MISS - 1


static func off_at(e: Dictionary, k: int) -> int:
	var offs: Array = e.get("offs", [])
	return int(offs[k]) if k < offs.size() else 0


## Why this click does nothing, or "".
static func refuse(e: Dictionary, c: int, lay: bool) -> String:
	if not lay:
		if waiting(e) > 0:
			return ""
		return "Nothing to smooth in yet: left click the lit part first."
	if done_at(e, c) >= 0:
		return ""
	if next(e) >= total(e):
		return "Smooth it in first (right click)."
	if piece_of(c) != next(e) or absi(off_of(c)) >= MISS:
		return "Aim at the lit part and left click."
	return ""


## The finished piece a click is aimed at that being worked again would spoil
## (a lump that shines already), or -1.
static func done_at(e: Dictionary, c: int) -> int:
	var k := piece_of(c)
	return k if k >= 0 and k < smoothed(e) and bool(HandMoves.stage_look(e).get("wears", false)) else -1


## Turns the work so that its warm side is where the fire is.
static func face_fire(a: GameAuthority, e: Dictionary) -> void:
	if not SlabMoveModels.on_stone(e):
		return
	var f := Fires.fire_near(a.entities, e["pos"], float(GameData.fire_cfg()["work_fire_m"]), Fires.WORKING)
	if not f.is_empty():
		e["warm"] = ClayMoveModels.side_to(e, f["pos"])


static func seconds(a: GameAuthority, pid: int, e: Dictionary) -> float:
	return Workpieces.swing_seconds(a, pid, e) * (1.0 if single(e) else 0.5)


## One click: lay the next piece (left) or smooth in what was laid (right).
static func work(a: GameAuthority, pid: int, id: int, e: Dictionary, c: int, lay: bool) -> Dictionary:
	var why := refuse(e, c, lay)
	if why != "":
		return a._fail(pid, why)
	var sg := Workpieces.stage_variant(a, pid, Crafting.current_stage(e))
	if not lay:
		return Workpieces.swing(a, pid, id, smoothed(e), false, waiting(e), 0.5)
	var drawn := ToolSwap.draw(a, pid, sg)   # the wrong thing in hand: take the best tool out (Block, 2026-12-28)
	if not drawn.is_empty():
		return drawn
	var ht := a.held_tool(pid)
	why = RecipeRequirements.stage_say(a, pid, Crafting.recipe_of(e), sg, RecipeRequirements.GROUND, e["pos"])
	if why != "":
		return a._fail(pid, why)
	var n := mini(HandMoves.pace(a.skill_level(pid, Skills.kind_of(sg))), total(e) - next(e))
	if not e.has("warm"):
		face_fire(a, e)
	if single(e):
		return _once(a, pid, id, e, c, n)
	if bool(sg.get("fire", false)) and not Resin.fire_near(a, e["pos"]):
		return a._fail(pid, "To %s you need a burning fire or embers right beside the workpiece." % str(sg["verb"]).to_lower())
	if not a._rate_ok(pid, Crafting.strike_seconds(sg, ht[0], ht[1], ht[2]) * 0.5):
		return {"ok": false, "reason": "rate"}
	if waiting(e) > 0:
		_leave_seam(e)
		a.feedback.emit(pid, "The last one wasn't smoothed in: a seam is left, and a little quality with it.")
	var offs: Array = (e.get("offs", []) as Array).duplicate()
	if str(HandMoves.stage_look(e)["look"]) == "arch" and not e.has("side"):
		e["side"] = ClayMoveModels.side_to(e, a.players[pid]["pos"])   # the hole goes on the side it is cut from
	offs.resize(next(e))
	for i in n:
		offs.append(off_of(c))
	for i in offs.size():
		offs[i] = 0 if offs[i] == null else int(offs[i])
	e["offs"] = offs
	e["lay"] = n
	var uneven := off_of(c) != 0
	if uneven:
		e["rough"] = int(e.get("rough", 0)) + 1
		a.feedback.emit(pid, "Laid off the gold line: it is uneven there, a little less quality.")
	a.entities.changed(id)
	return {"ok": true, "action": "coil", "mistake": uneven, "progress": Crafting.progress(e), "stage": int(e.get("stage", 0))}


## A piece done with its one click: `off` the gold line it is uneven, and one
## that is done already is spoilt if it is worked on (HandMoves.wear).
static func _once(a: GameAuthority, pid: int, id: int, e: Dictionary, c: int, n: int) -> Dictionary:
	var over := done_at(e, c)
	if over >= 0:
		return Workpieces.swing(a, pid, id, over, true)
	var was := e.duplicate()
	var off := off_of(c)
	if off != 0:
		var offs: Array = (e.get("offs", []) as Array).duplicate()
		while offs.size() < next(e):
			offs.append(0)
		for i in n:
			offs.append(off)
		e["offs"] = offs
		e["rough"] = int(e.get("rough", 0)) + 1   # before the swing: it can be the last
	var out := Workpieces.swing(a, pid, id, smoothed(e), false, n)
	if off != 0:
		if out.get("ok", false):
			out["mistake"] = true
			a.feedback.emit(pid, "%s: a little less quality." % str(HandMoves.look_of(str(was["recipe"]), int(was.get("stage", 0))).get("off", "Off the gold line, it is uneven there")))
		else:   # nothing was done after all
			for k in ["offs", "rough"]:
				if was.has(k):
					e[k] = was[k]
				else:
					e.erase(k)
	return out


## The pieces waiting to be smoothed in are built over as they are.
static func _leave_seam(e: Dictionary) -> void:
	var at := smoothed(e)
	var seams: Array = e.get("seams", [])
	var did := HandMoves.done(e, at, total(e))
	for i in waiting(e):
		seams.append(at + i)
		did.append(at + i)
	e["seams"] = seams
	e["spots"] = did
	e["hits"] = at + waiting(e)
	e["rough"] = int(e.get("rough", 0)) + 1
	e.erase("lay")


## Workpieces.swing: a new stage starts with nothing laid.
static func clear(e: Dictionary) -> void:
	for k in ["lay", "offs", "seams", "side"]:
		e.erase(k)
