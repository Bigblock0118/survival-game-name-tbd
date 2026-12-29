class_name BuildSites
extends RefCounted
## Big things put up piece by piece where they will stand (Block, question
## 109104: "Each pole, board and lashing goes where its outline shows, and
## friends can help"; the plan of 2026-12-29). A site is a workpiece with
## "site": the recipe, its stages, what went in ("taken") and the places
## worked ("hits", "spots") are kept as for every other craft, so quality,
## practice, co-op and saves work the same. What is new:
##   "yaw"  the way it faces
##   "set"  which parts of this stage are in place (indexes into the "set"
##          list of data/hand_moves/big.json)
##   "log"  what each of them was made of, so the last one can come out again
## A machine stands where its own system says it can (Systems.plan_item): its
## site also keeps "from", where it was started from, and "layout", where a
## mill's wheel hangs (BuildParts.key). A small one ("bench") is worked where the
## piece was laid down, and goes to the hands when it is done.
## GameAuthority forwards here; BuildParts knows where things lie.

const PLAN := "build_plan"       # on the player: the big thing they chose, until it is started
const CLEAR_STEP := 0.5
const SIDE_LIMIT := 0.55         # m the ground may fall away under a site
const SEAMS := ["sew_over", "weave_in"]
const RISE_LIMIT := 0.3          # m it may rise


static func is_big(rid: String) -> bool:
	return HandMoves.craft(rid).has("site")


## Is it worked where its first piece was laid, and carried away when done?
static func on_bench(rid: String) -> bool:
	return bool((HandMoves.craft(rid).get("site", {}) as Dictionary).get("bench", false))


static func is_site(e: Dictionary) -> bool:
	return bool(e.get("site", false))


static func plan_of(a: GameAuthority, pid: int) -> String:
	return str((a.players.get(pid, {}) as Dictionary).get(PLAN, ""))


static func thing(rid: String) -> String:
	return str(GameData.recipe(rid)["name"]).get_slice(" (", 0).to_lower()


# --- choosing one and starting it ----------------------------------------------

## A big thing was chosen for the stock lying at `id`: the stock goes back to
## the player, and its outline follows where they look (PlaceGhost).
static func plan(a: GameAuthority, pid: int, id: int, e: Dictionary, rid: String) -> Dictionary:
	if a.give_stack(pid, e["src"]) == 0:
		return a._fail(pid, a._room_for(pid, e["src"]["item"]))
	a.entities.remove(id)
	a.players[pid][PLAN] = rid
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "Look where the %s should stand and right click with the %s in hand to start it there." % [thing(rid), ItemDefs.stack_name(e["src"]).to_lower()])
	return {"ok": true, "action": "plan", "recipe": rid}


## A small thing was chosen for the piece lying there: it is worked where it lies,
## facing whoever chose it.
static func open_bench(a: GameAuthority, pid: int, e: Dictionary) -> void:
	var to: Vector3 = (a.players[pid]["pos"] as Vector3) - (e["pos"] as Vector3)
	e["site"] = true
	e["yaw"] = snappedf(atan2(to.x, to.z), PI / 12.0)
	_open_stage(e)


## Does a right click with `item` start the big thing the player chose?
static func starts(a: GameAuthority, pid: int, item: String, target: Dictionary) -> bool:
	var rid := plan_of(a, pid)
	return rid != "" and str(target.get("kind", "")) == "voxel" and not bool(target.get("lay", false)) \
		and str(GameData.recipe(rid).get("input", "")) == item


## Where the chosen thing would stand: {"ok", "why", "pos", "yaw", "recipe",
## "layout"}.
static func spot(a: GameAuthority, pid: int, rid: String, target: Dictionary) -> Dictionary:
	var out := {"ok": false, "why": "", "recipe": rid, "layout": rid, "pos": Vector3.ZERO, "yaw": 0.0}
	var item := str(GameData.recipe(rid)["output"])
	var mc: Vector3i = target["micro"]
	var c := GameAuthority.micro_center(mc)
	var pos := Vector3(c.x, (mc.y + 1) * VoxelDefs.MICRO_SIZE, c.z)
	var eye := a._eye(pid)
	out["pos"] = pos
	out["yaw"] = snappedf(atan2(eye.x - pos.x, eye.z - pos.z), PI / 12.0) + deg_to_rad(float((HandMoves.craft(rid)["site"] as Dictionary).get("turn", 0.0)))
	if Systems.plans(item):
		var p := Systems.plan_item(a, pid, item, target)
		out["why"] = str(p["why"])
		if p.has("e"):
			out["pos"] = p["e"]["pos"]
			out["yaw"] = float(p["turn"])
			if p.has("hub"):
				out["layout"] = "%s|%.2f,%.2f" % [rid, p["hub"].y, p["hub"].z]
		else:
			out["pos"] = Vector3((mc.x >> 1) + 0.5, pos.y, (mc.z >> 1) + 0.5)
			out["yaw"] = snappedf(float(out["yaw"]), PI * 0.5)
	elif target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		out["why"] = "Aim at the top of the ground."
	elif not a._in_reach(pid, pos):
		out["why"] = "Too far away."
	else:
		out["why"] = _ground_refusal(a, rid, pos, float(out["yaw"]))
	if TallGrass.placing_blocked(a, item, target):
		out["why"] = "Tall grass grows here: pull or cut it first."
	elif SoftGround.placing_blocked(a, item, target):
		out["why"] = "The ground is too soft to build on (bog or mud)."
	out["ok"] = out["why"] == ""
	return out


static func _ground_refusal(a: GameAuthority, rid: String, pos: Vector3, yaw: float) -> String:
	var b := BuildParts.bounds(rid)
	var turn := Basis(Vector3.UP, yaw)
	var nx := maxi(1, ceili(b.size.x / CLEAR_STEP))
	var nz := maxi(1, ceili(b.size.z / CLEAR_STEP))
	for ix in nx + 1:
		for iz in nz + 1:
			var p := pos + turn * Vector3(b.position.x + b.size.x * ix / nx, 0.0, b.position.z + b.size.z * iz / nz)
			var h := RISE_LIMIT
			while h < b.end.y:
				if a.world.get_micro(floori(p.x * 2.0), floori((pos.y + h) * 2.0), floori(p.z * 2.0)) != VoxelDefs.AIR:
					return "The ground rises here: it needs a level place." if h < CLEAR_STEP + RISE_LIMIT else "No room: the %s needs %s by %s of clear ground and %s above." % [thing(rid), Units.length(maxf(b.size.x, b.size.z), 1), Units.length(minf(b.size.x, b.size.z), 1), Units.length(b.end.y, 1)]
				h += CLEAR_STEP
			if a.world.get_micro(floori(p.x * 2.0), floori((pos.y - 0.1) * 2.0), floori(p.z * 2.0)) == VoxelDefs.WATER:
				return "Not in the water."
			if pos.y - a.world.ground_height_at(p.x, p.z, pos.y + RISE_LIMIT) > SIDE_LIMIT:
				return "The ground falls away here: it needs a level place."
	if not PlacedThings.is_free(a, pos, clampf(minf(b.size.x, b.size.z) * 0.5 + 0.2, 0.5, 1.4)):
		return "There's something there already."
	return ""


static func start(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var rid := plan_of(a, pid)
	var at := spot(a, pid, rid, target)
	if not bool(at["ok"]):
		return a._fail(pid, str(at["why"]))
	var st = Inventory.get_slot(a.inventory(pid), addr)
	var why := Crafting.refuse_lay(st)
	if why != "":
		return a._fail(pid, why)
	var wp := Crafting.make_workpiece(Inventory.remove(a.inventory(pid), addr, 1), at["pos"], "ground")
	why = Crafting.choose(wp, rid)
	if why != "":
		a.give_stack(pid, wp["src"])
		return a._fail(pid, why)
	wp["by"] = pid
	wp["site"] = true
	wp["yaw"] = at["yaw"]
	if Systems.plans(str(GameData.recipe(rid)["output"])):
		wp["from"] = a.players[pid]["pos"]
		if str(at["layout"]) != rid:
			wp["layout"] = at["layout"]
	_open_stage(wp)
	a.players[pid].erase(PLAN)
	CraftChoices.remember(a, pid, str(wp["src"]["item"]), rid)
	var id := a.entities.add(wp, true)
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "You start the %s. %s" % [thing(rid), next_words(wp)])
	return {"ok": true, "action": "site", "id": id, "position": at["pos"]}


## A stage begins: nothing set in it yet but the piece it was started with.
static func _open_stage(e: Dictionary) -> void:
	e["set"] = []
	e["log"] = []
	var ps := BuildParts.sets(BuildParts.key(e), int(e.get("stage", 0)))
	for j in ps.size():
		if bool(ps[j].get("first", false)):
			(e["set"] as Array).append(j)
			(e["log"] as Array).append([j, "", 0])


# --- setting the parts -----------------------------------------------------------

## The next part of this stage not in place yet, or -1.
static func next_part(e: Dictionary) -> int:
	var ps := BuildParts.sets(BuildParts.key(e), int(e.get("stage", 0)))
	for j in ps.size():
		if not (e.get("set", []) as Array).has(j):
			return j
	return -1


## The part a right click with `item` sets, or -1: the first open one made of it.
static func part_for(e: Dictionary, item: String) -> int:
	if not is_site(e):
		return -1
	var ps := BuildParts.sets(BuildParts.key(e), int(e.get("stage", 0)))
	for j in ps.size():
		if not (e.get("set", []) as Array).has(j) and str(ps[j].get("item", "")) == item:
			return j
	return -1


static func wants(a: GameAuthority, item: String, target: Dictionary) -> bool:
	return str(target.get("kind", "")) == "entity" and is_site(a.entities.get_entity(int(target["id"]))) and item != ""


static func set_part(a: GameAuthority, pid: int, item: String, target: Dictionary) -> Dictionary:
	var id := int(target["id"])
	var e := a.entities.get_entity(id)
	if not a._in_reach(pid, a._closest_on(pid, BuildParts.aabb(e))):
		return a._fail(pid, "Too far away.")
	var j := part_for(e, item)
	if j < 0:
		return a._fail(pid, next_words(e))
	var part: Dictionary = BuildParts.sets(BuildParts.key(e), int(e.get("stage", 0)))[j]
	var n := int(part.get("n", 1))
	if a.count_item(pid, item) < n:
		return a._fail(pid, "You need %d %s for that place." % [n, ItemDefs.item_name(item).to_lower()])
	var got := Workpieces._take(a, pid, item, n, false)
	var taken: Dictionary = e.get("taken", {})
	var had: Array = taken.get(item, [])
	had.append_array(got)
	taken[item] = had
	e["taken"] = taken
	Workpieces.note_taken_by(e, item, pid, got.size())
	(e["set"] as Array).append(j)
	(e["log"] as Array).append([j, item, got.size()])
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	var at := BuildParts.place(e) * part_middle(part)
	if next_part(e) < 0:
		a.feedback.emit(pid, next_words(e))
	return {"ok": true, "action": "set_part", "id": id, "position": at}


static func part_middle(p: Dictionary) -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for r: Array in (p.get("rods", []) as Array) + (p.get("boxes", []) as Array):
		sum += (Vector3(r[0], r[1], r[2]) + Vector3(r[3], r[4], r[5])) * 0.5
		n += 1
	return sum / maxi(1, n)


## The stage `sg` with only what the work itself still takes: the lashings and
## pegs, not the parts already set by hand.
static func rest(e: Dictionary, sg: Dictionary) -> Dictionary:
	if not is_site(e) or (sg.get("uses", {}) as Dictionary).is_empty():
		return sg
	var left: Dictionary = (sg["uses"] as Dictionary).duplicate()
	for p: Dictionary in BuildParts.sets(BuildParts.key(e), int(e.get("stage", 0))):
		if not bool(p.get("first", false)):
			left.erase(str(p["item"]))
	var out := sg.duplicate()
	out["uses"] = left
	return out


# --- working the places ------------------------------------------------------------

## The places that can be worked now: not done, and the parts they hold set.
static func open_marks(e: Dictionary) -> Array:
	var rid := BuildParts.key(e)
	var i := int(e.get("stage", 0))
	var n := int(Crafting.current_stage(e).get("hits", 0))
	var did := HandMoves.done(e, int(e.get("hits", 0)), n)
	var have: Array = e.get("set", [])
	var out := []
	for k in n:
		if not did.has(k) and BuildParts.holds(rid, i, k).all(func(j: int) -> bool: return have.has(j)):
			out.append(k)
	return out


## Why a stroke can't go on at `mark` (-1: the first open one), or "".
static func stroke_refusal(e: Dictionary, mark: int) -> String:
	var open := open_marks(e)
	if open.is_empty() or (mark >= 0 and not open.has(mark)):
		return next_words(e)
	return ""


## The open places that can be worked without leaving something loose: the rest
## of a joint already begun, or along a seam or weave the places next to what is
## done. Any of them when nothing is begun.
static func tidy_marks(e: Dictionary, open: Array, did: Array) -> Array:
	var rid := BuildParts.key(e)
	var i := int(e.get("stage", 0))
	var out := []
	if SEAMS.has(str(BuildParts.stage(rid, i).get("look", ""))):
		var n := BuildParts.marks(rid, i).size()
		out = open.filter(func(k: int) -> bool: return did.has((k + 1) % n) or did.has((k + n - 1) % n))
	else:
		var joint := BuildParts.joints(rid, i)
		out = open.filter(func(k: int) -> bool: return did.any(func(d: int) -> bool: return joint[d] == joint[k]))
	return open if out.is_empty() else out


## One stroke at `mark`, going on to the next places of the same joint or seam,
## `count` in all. Returns [places worked, places left loose]: leaving a joint
## half bound or jumping along a seam leaves one loose (question 109103).
static func stroke(e: Dictionary, did: Array, mark: int, count: int) -> Array:
	var open := open_marks(e)
	var loose := 0
	var n := 0
	var k := mark
	while n < count and not open.is_empty():
		var tidy := tidy_marks(e, open, did)
		if n > 0 or k < 0:
			k = int(tidy[0])
		elif not tidy.has(k):
			loose = 1
		did.append(k)
		open.erase(k)
		n += 1
	return [n, loose]


## What to do next, in one sentence.
static func next_words(e: Dictionary) -> String:
	var sg := Crafting.current_stage(e)
	var j := next_part(e)
	if j >= 0:
		var p: Dictionary = BuildParts.sets(BuildParts.key(e), int(e.get("stage", 0)))[j]
		var n := int(p.get("n", 1))
		return "Next: hold %s and right click to set %s in the gold place." % [_some(str(p["item"]), n), "it" if n == 1 else "them"]
	return "Next: hold left click on the gold marks: %s." % str(sg["verb"]).to_lower()


static func _some(item: String, n: int) -> String:
	var nm := ItemDefs.item_name(item).to_lower()
	return "%d %s" % [n, nm] if n > 1 else ("an " if nm[0] in "aeiou" else "a ") + nm


# --- taking parts back, and the end -------------------------------------------------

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
			Ownership.tell(a, w, pid, "took back a part you put into the %s." % thing(str(e["recipe"])))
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


## The stage just ended: `used` is what its work took ([item, stacks]).
static func next_stage(e: Dictionary, used: Array) -> void:
	var logs: Array = e.get("logs", [])
	logs.append([e.get("log", []), used])
	e["logs"] = logs
	_open_stage(e)


## Finished: it stands where it was built, set down as the item would be, and
## turned the way its outline was. A machine is set down as if from where it was
## started, so its own system turns it the same way again. If that can't be, it
## lies there to pick up.
static func stand(a: GameAuthority, pid: int, e: Dictionary, st: Dictionary) -> Dictionary:
	var pos: Vector3 = e["pos"]
	var inv := a.inventory(pid)
	var addr := Inventory.selected_addr(inv)
	var held = Inventory.get_slot(inv, addr)
	Inventory._put(inv, addr, st)
	var mc := Vector3i(floori(pos.x * 2.0), roundi(pos.y * 2.0) - 1, floori(pos.z * 2.0))
	var was: Vector3 = a.players[pid]["pos"]
	a.players[pid]["pos"] = e["from"] if e.has("from") else pos + Basis(Vector3.UP, float(e["yaw"])) * Vector3(0, 0, 1.2)   # it is set down from its own front, wherever the builder stands
	var got := PlaceUses.route(a, pid, addr, st, {"kind": "voxel", "micro": mc, "normal": Vector3i(0, 1, 0), "position": pos})
	a.players[pid]["pos"] = was
	var stood := bool(got.get("ok", false)) and got.has("id")
	Inventory._put(inv, addr, held)
	if stood:
		var t := a.entities.get_entity(int(got["id"]))
		if e.has("from"):
			if str(t.get("kind", "")) == "wind":
				t["yaw"] = float(e["yaw"])   # it swings round to the wind from here
				a.entities.changed(int(got["id"]))
			return got
		t["pos"] = pos
		if t.has("yaw") or float(e["yaw"]) != 0.0:
			t["yaw"] = float(e["yaw"])
		a.entities.changed(int(got["id"]))
		return got
	return {"ok": false, "item_entity": a._spawn_item(st, pos)}
