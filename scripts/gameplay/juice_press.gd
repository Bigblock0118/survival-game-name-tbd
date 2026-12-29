class_name JuicePress
extends RefCounted
## A hand-cranked screw press for berry mash (asked for by Block, 2026-12-21:
## "a mechanical juice press, not with water wheel or windmill, just a screw
## press style that you turn the crank on"). Static helpers, called through
## the authority. Settings in data/survival.json "juicing" "press".
##
## The press is an entity {"type": "juice_press", "pos", "yaw", "stack": the
## press item, "load": mash waiting in the basket or {}, "work": turns done
## on the mash being pressed, "pulp": {item: count}, "trough": a liquid stack
## (Liquids keys: water_l, liquid, juice_h, unsafe) for the juice it has run
## out}. Right-click mash onto it to fill the basket (one kind of juice at a
## time); hold the left mouse button on it, with anything in hand, to turn
## the crank: every turns_per_mash turns press one mash into its strains_into
## litres times the press's share (more than a cloth wrings out) and one
## pulp. Right-click a container on it to draw the juice off. E takes the
## pulp, then the unpressed mash, then the press itself once the trough is
## empty. The juice in the trough ferments like juice anywhere (Juicing).

const TYPE := "juice_press"
const ITEM := "juice_press"


static func cfg() -> Dictionary:
	return (Juicing.cfg().get("press", {}) as Dictionary)


static func is_press_item(item_id: String) -> bool:
	return item_id == ITEM


static func loaded(e: Dictionary) -> int:
	return int((e.get("load", {}) as Dictionary).get("count", 0))


static func trough(e: Dictionary) -> Dictionary:
	if not e.has("trough"):
		e["trough"] = {"item": ITEM}
	return e["trough"]


## How many of `item` the basket holds: max_load pressings of it.
static func capacity(item: String) -> int:
	return int(cfg().get("max_load", 6)) * Juicing.takes(item)


## Is there enough in the basket for a pressing?
static func ready(e: Dictionary) -> bool:
	return loaded(e) > 0 and loaded(e) >= Juicing.takes(str((e["load"] as Dictionary).get("item", "")))


static func trough_l() -> float:
	return float(cfg().get("trough_l", 2.0))


static func turns_needed() -> float:
	return maxf(1.0, float(cfg().get("turns_per_mash", 5.0)))


static func turn_seconds() -> float:
	return float(cfg().get("turn_s", 0.9))


## Litres one mash gives in the press.
static func litres_of(mash: String) -> float:
	return float(Juicing.how(mash).get("litres", 0.15)) * float(cfg().get("share", 1.3))


## Where the press set down at `target` would stand, or why it can't
## (Systems.plan_item). Read only.
static func plan_at(a: GameAuthority, pid: int, _item: String, target: Dictionary) -> Dictionary:
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return Systems.no("Set the press down on top of the ground.")
	var mc: Vector3i = target["micro"]
	for dy in range(1, 4):
		if a.world.get_micro(mc.x, mc.y + dy, mc.z) != VoxelDefs.AIR:
			return Systems.no("No room for the press here.")
	var c := GameAuthority.micro_center(mc)
	var pos := Vector3(c.x, (mc.y + 1) * VoxelDefs.MICRO_SIZE, c.z)
	if not a._in_reach(pid, pos):
		return Systems.no("Too far away.")
	if not PlacedThings.is_free(a, pos, 0.7):   # one list for every placed thing (Block, question 1651)
		return Systems.no("There's something there already.")
	var eye: Vector3 = a.players[pid]["pos"]
	var yaw := snappedf(atan2(eye.x - pos.x, eye.z - pos.z), PI / 2.0)   # the crank and spout face the player
	return {"why": "", "e": {"type": TYPE, "pos": pos, "yaw": yaw, "load": {}, "work": 0.0, "pulp": {}, "trough": {"item": ITEM}}, "turn": yaw}


## Right-click the press item on top of the ground: set it down there.
static func set_down(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var p := plan_at(a, pid, ITEM, target)
	if str(p["why"]) != "":
		return a._fail(pid, str(p["why"]))
	var e: Dictionary = p["e"]
	var pos: Vector3 = e["pos"]
	e["stack"] = Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	var id := a.entities.add(e, true)
	a.feedback.emit(pid, "You set the press down. Right-click berry mash into its basket, then turn the crank (hold the left mouse button).")
	return {"ok": true, "action": "set_down_press", "id": id, "position": pos}


## Why mash `item` can't go into press `e` ("" when it can).
static func refuse_load(e: Dictionary, item: String) -> String:
	if not Juicing.pressable(item):
		return "Only berry mash or oil seeds go in the press: pound berries in a mortar first."
	var load: Dictionary = e.get("load", {})
	if not load.is_empty() and str(load["item"]) != item:
		return "Press the %s first, or take it out (E)." % ItemDefs.item_name(str(load["item"])).to_lower()
	var tr: Dictionary = e.get("trough", {})   # read only: the target box asks too
	var k := Liquids.kind(tr)
	if k != "" and k != str(Juicing.how(item).get("liquid", "")):
		return "The trough holds %s: draw it off first." % Liquids.name_of(tr)
	if loaded(e) >= capacity(item):
		return "The basket is full."
	return ""


## Right-click mash onto the press: one mash into the basket.
static func add(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	var item: String = st["item"]
	var why := refuse_load(e, item)
	if why != "":
		return a._fail(pid, why)
	var n := mini(mini(Juicing.takes(item), int(st["count"])), capacity(item) - loaded(e))   # a pressing's worth at a time
	var piece := Inventory.remove(inv, addr, n)
	a.inventory_changed.emit(pid)
	if (e["load"] as Dictionary).is_empty():
		e["load"] = piece
	else:
		Inventory._merge(e["load"], piece, n)
	a.entities.changed(id)
	a.feedback.emit(pid, "You tip the %s into the press basket (%d of %d). Turn the crank to press it." % [
		ItemDefs.item_name(item).to_lower(), loaded(e), capacity(item)])
	return {"ok": true, "action": "fill_press", "id": id, "position": e["pos"]}


## Why the complete output of a pressing cannot fit in the trough.
## Check the liquid again when turning: while the basket waits the juice
## can ferment, so a check only when loading the basket is not enough.
static func refuse_output(tr: Dictionary, liquid: String, litres: float) -> String:
	var kind := Liquids.kind(tr)
	if kind != "" and kind != liquid:
		return "The trough holds %s: draw it off first." % Liquids.name_of(tr)
	if Liquids.amount(tr) + litres > trough_l() + 0.0000001:
		return "Not enough room for a pressing: draw the juice off with a container."
	return ""


## The crank's refusal is also the crosshair's reason, without changing e.
static func refuse_turn(e: Dictionary) -> String:
	if loaded(e) <= 0:
		return "The basket is empty: right-click berry mash or oil seeds into it."
	var mash := str(e["load"]["item"])
	if not ready(e):
		return "It takes %d %s for a pressing: add more." % [Juicing.takes(mash), ItemDefs.item_name(mash).to_lower()]
	return refuse_output(e.get("trough", {}), str(Juicing.how(mash)["liquid"]), litres_of(mash))


## Hold LMB on the press: one turn of the crank.
static func turn(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var why := refuse_turn(e)
	if why != "":
		return a._fail(pid, why)
	var tr := trough(e)
	var mash := str(e["load"]["item"])
	if not a._rate_ok(pid, turn_seconds()):
		return {"ok": false, "reason": "rate"}
	e["work"] = float(e.get("work", 0.0)) + 1.0
	e["turns"] = int(e.get("turns", 0)) + 1   # for the crank's drawn angle
	var done := float(e["work"]) >= turns_needed()
	var res := {"ok": true, "action": "turn_press", "id": id, "completed": done, "progress": clampf(float(e["work"]) / turns_needed(), 0.0, 1.0), "position": e["pos"]}
	if done:
		e["work"] = 0.0
		var h := Juicing.how(mash)
		var moved := run_out(a, tr, str(h["liquid"]), litres_of(mash), bool(h.get("unsafe", false)))
		Inventory.drop_front(e["load"], Juicing.takes(mash))
		if int(e["load"].get("count", 0)) <= 0:
			e["load"] = {}
		var pulp := str(h.get("pulp", ""))
		if pulp != "":
			var p: Dictionary = e["pulp"]
			p[pulp] = int(p.get(pulp, 0)) + 1
		res["moved_l"] = moved
		a.feedback.emit(pid, "The board presses the load down: %s of %s runs into the trough (%s in it)." % [
			Units.volume(moved, 2), Liquids.name_of(tr), Units.volume(Liquids.amount(tr), 2)])
	a.entities.changed(id)
	return res


## Pour `litres` of fresh juice into a trough, dating it and keeping its
## rawness. Returns the full output, or zero if the trough cannot take it.
static func run_out(a: GameAuthority, tr: Dictionary, liquid: String, litres: float, unsafe: bool) -> float:
	if refuse_output(tr, liquid, litres) != "":
		return 0.0
	var had := Liquids.amount(tr)
	var moved := minf(litres, maxf(0.0, trough_l() - had))
	if moved <= 0.0:
		return 0.0
	tr["water_l"] = had + moved
	tr["liquid"] = liquid
	tr[Juicing.AGE_KEY] = (float(tr.get(Juicing.AGE_KEY, a.clock.hours)) * had + a.clock.hours * moved) / maxf(had + moved, 0.0001)
	if unsafe:
		tr["unsafe"] = true
	return moved


## Why the held vessel cannot take the trough's liquid (also the RMB hint).
static func refuse_draw(e: Dictionary, st: Dictionary) -> String:
	if JarLids.has_lid(st):
		return JarLids.refuse(st)
	var tr: Dictionary = e.get("trough", {})
	if Liquids.amount(tr) <= 0.0001:
		return "There's no juice in the trough yet."
	if Liquids.room(st) <= 0.0001:
		return "Yours is full."
	if not Liquids.can_mix(tr, st):
		return "Yours holds %s: empty it first (Shift+right-click)." % Liquids.name_of(st)
	return ""


## Right-click a container on the press: draw the juice off into it.
static func draw(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not WaterContainers.holds_water(str(st["item"])):
		return a._fail(pid, "")
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	var why := refuse_draw(e, st)
	if why != "":
		return a._fail(pid, why)
	var tr := trough(e)
	var liquid := Liquids.name_of(tr)
	var moved := Liquids.transfer(tr, st)
	if Liquids.amount(tr) <= 0.0001:
		e["trough"] = {"item": ITEM}
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You draw %s of %s from the press." % [Units.volume(moved), liquid])
	return {"ok": true, "action": "draw_press", "id": id, "moved_l": moved, "position": e["pos"]}


## E on the press: the pulp, then the unpressed mash, then the press itself
## once the trough is empty.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	var p: Dictionary = e.get("pulp", {})
	for it: String in p.keys():
		var n := int(p[it])
		p.erase(it)
		if n > 0:
			Panning.give_or_drop(a, pid, it, n, e["pos"])
			a.inventory_changed.emit(pid)
			a.entities.changed(id)
			return {"ok": true, "action": "take_pulp", "id": id, "item": it, "count": n}
	if loaded(e) > 0:
		var st: Dictionary = e["load"]
		e["load"] = {}
		e["work"] = 0.0
		var taken := a.give_stack(pid, st)
		Inventory.drop_front(st, taken)
		if int(st["count"]) > 0:
			a._spawn_item(st, e["pos"])
		a.inventory_changed.emit(pid)
		a.entities.changed(id)
		return {"ok": true, "action": "take_back", "id": id}
	if Liquids.amount(trough(e)) > 0.0001:
		return a._fail(pid, "Draw the juice off first (right-click a container on the press).")
	var stack: Dictionary = e["stack"]
	if a.give_stack(pid, stack) <= 0:
		return a._fail(pid, "No room to carry the press.")
	a.entities.remove(id)
	a.inventory_changed.emit(pid)
	return {"ok": true, "action": "pick_up_press", "id": id}


## The trough's juice ferments like juice anywhere (from Juicing.ferment_all).
static func ferment_all(a: GameAuthority, now: float) -> void:
	for e in a.entities.typed(TYPE):
		if e.has("trough") and Juicing.ferment(e["trough"], now):
			a.entities.changed(int(e["id"]))


## A line for the target box.
static func describe(e: Dictionary) -> String:
	var parts := PackedStringArray()
	if loaded(e) > 0:
		parts.append("%d %s in the basket" % [loaded(e), ItemDefs.item_name(str(e["load"]["item"])).to_lower()])
	var tr: Dictionary = e.get("trough", {})   # read only: the target box must not add keys
	if Liquids.amount(tr) > 0.0001:
		parts.append("%s of %s in the trough" % [Units.volume(Liquids.amount(tr)), Liquids.name_of(tr)])
	var np := 0
	for it in (e.get("pulp", {}) as Dictionary):
		np += int(e["pulp"][it])
	if np > 0:
		parts.append("%d pulp to take out" % np)
	if parts.is_empty():
		return "Empty."
	var s := ", ".join(parts)
	return s.substr(0, 1).to_upper() + s.substr(1) + "."


## What the shared dispatchers call for a juice press (Systems, question
## 1603).
static func system_hooks() -> Dictionary:
	return {
		"types": {TYPE: {
			"aabb": PressVoxels.aabb,
			"interact": interact,
			"take_up": true,
			"takes": true,
			"use_on": _use_on,
			"work_seconds": _work_seconds,
			"work": _work,
			"hint": PressHints.fill,
			"mesh": PieceMeshes.press_mesh,
			"redraw": true,
		}},
		"place_item": [is_press_item, set_down],
		"plan_item": plan_at,
		"rmb_hint": PressHints.rmb,
	}


## Something right-clicked onto the press: a container draws the juice off,
## anything else (mash) goes into the basket.
static func _use_on(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String, st: Dictionary, _target: Dictionary) -> Dictionary:
	if WaterContainers.holds_water(str(st["item"])):
		return draw(a, pid, id, e, addr)   # juice drawn off the trough
	return add(a, pid, id, e, addr)   # mash into the basket (Block, 2026-12-21)


## Holding the left mouse button on the press: the crank turns whatever is
## in hand, while there is mash in the basket.
static func _work_seconds(_a: GameAuthority, _pid: int, e: Dictionary) -> float:
	return turn_seconds() if ready(e) else 0.0


static func _work(a: GameAuthority, pid: int, id: int, e: Dictionary, _tool_id: String, _q: float) -> Dictionary:
	return turn(a, pid, id, e)   # the crank turns whatever is in hand
