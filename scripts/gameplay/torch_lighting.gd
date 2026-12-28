class_name TorchLighting
extends RefCounted
## Lighting a torch or a lamp straight from a fire starter (asked for by Block,
## 2026-12-23: "should be able to light it with a firestarter").
##
## A fire drill and a bow drill take both hands, so the torch is pushed into
## the ground (or set in a cairn or marker stick) first, as a lamp is set
## down. Hold LMB on it with a fire drill, bow drill or pyrite nodule on the
## hotbar while carrying tinder: the ember (or spark) is caught in the driest
## tinder carried, blown up and held to the torch. It takes the strokes the
## same tinder would take on a fire (Fires.strokes_needed: damp tinder, a poor
## drill and cold or tired hands take more), pyrite keeps its own rules
## (Sparks: a striker carried, very dry tinder or fungus tinder), and one
## tinder is used up when it catches. Rain or snow that would put a light out
## in the open refuses it (Weather.puts_out_light): get the torch under cover.
## Strokes count on the light entity ("drill"), so co-op clients see the same
## progress; the swing comes through GameAuthority.request_swing.


static func can_try(e: Dictionary, tool_id: String) -> bool:
	return str(e.get("type", "")) == Lights.PLACED and Fires.can_ignite(tool_id)


## The driest tinder carried: [addr, dryness 0..100], or ["", 0.0] when none.
static func best_tinder(a: GameAuthority, pid: int) -> Array:
	var best := ["", 0.0]
	var found := false
	for pair in Inventory.stacks(a.inventory(pid)):
		var st: Dictionary = pair[1]
		if not Fires.is_tinder(str(st["item"])):
			continue
		var dry := _dryness(st)
		if not found or dry > float(best[1]):
			best = [str(pair[0]), dry]
			found = true
	return best


static func _dryness(st: Dictionary) -> float:
	var part := _part_of(st)
	return Fires.tinder_dryness(str(part["material"]), str(part["condition"]), str(st.get("item", "")))


## The tinder's material, condition and item (the item's default for a stack
## that carries no parts).
static func _part_of(st: Dictionary) -> Dictionary:
	var item := str(st.get("item", ""))
	var part := Fires._part(st)
	if part.is_empty():
		var parts: Array = GameData.item(item).get("parts", [])
		if parts.is_empty():
			return {"material": "", "condition": "", "item": item}
		return {"material": str(parts[0].get("default", "")), "condition": str(parts[0].get("default_condition", "")), "item": item}
	return {"material": str(part.get("material", "")), "condition": str(part.get("condition", "")), "item": item}


## What lighting this light with tool_id takes now: {"why": refusal or "",
## "need": strokes, "addr": the tinder's slot, "spark": bool}. Read only, so
## the target box uses it too.
static func plan(a: GameAuthority, pid: int, e: Dictionary, tool_id: String, q: float) -> Dictionary:
	var out := {"why": "", "need": 0, "addr": "", "spark": Sparks.is_spark(tool_id)}
	var ps: Dictionary = e.get("stack", {})
	var name := ItemDefs.item_name(str(ps.get("item", ""))).to_lower()
	if Lights.is_lit(a, ps):
		out["why"] = "The %s is already lit." % name
		return out
	if Lights.hours_left(a, ps) <= 0.0:
		out["why"] = "The lamp is empty: fill it with fat first." if Lights.is_lamp(str(ps.get("item", ""))) else "That torch has burned down."
		return out
	if Weather.puts_out_light(a, e["pos"]):
		out["why"] = "The rain would drown the ember: set the %s under cover first." % name
		return out
	var t := best_tinder(a, pid)
	if str(t[0]) == "":
		out["why"] = "Carry tinder (a tinder bundle): the ember is caught in it and held to the %s." % name
		return out
	if float(t[1]) <= 0.0:
		out["why"] = "Your tinder is too green to take a spark: season it in a woodpile first."
		return out
	var st: Dictionary = Inventory.get_slot(a.inventory(pid), str(t[0]))
	var as_fire := {"tinder": _part_of(st)}
	if out["spark"]:
		var why := Sparks.refusal(a, pid, as_fire, tool_id)
		if why != "":
			out["why"] = why
			return out
	var need := Fires.strokes_needed(as_fire, tool_id, q, Survival.craft_mult(a.vitals(pid)))
	if out["spark"]:
		need = Sparks.strokes(a, pid, tool_id, need)
	out["need"] = need
	out["addr"] = str(t[0])
	return out


## How far the strokes on this light have got (0..1), for the hold ring.
static func progress(a: GameAuthority, pid: int, e: Dictionary, tool_id: String) -> float:
	if not can_try(e, tool_id) or int(e.get("drill", 0)) <= 0:
		return 0.0
	var need := int(plan(a, pid, e, tool_id, float(a.held_tool(pid)[1]))["need"])
	return float(e["drill"]) / need if need > 0 else 0.0


## Hold LMB on a light set in the ground with a fire starter: one stroke.
static func drill(a: GameAuthority, pid: int, id: int, e: Dictionary, tool_id: String, q: float) -> Dictionary:
	var p := plan(a, pid, e, tool_id, q)
	if str(p["why"]) != "":
		return a._fail(pid, str(p["why"]))
	if not a._rate_ok(pid, Fires.stroke_seconds(tool_id, q)):
		return {"ok": false, "reason": "rate"}
	var need := int(p["need"])
	e["drill"] = int(e.get("drill", 0)) + 1
	var res := {"ok": true, "action": "drill_light", "id": id, "progress": float(e["drill"]) / need}
	a._wear_held(pid, tool_id, -1, res)
	var ps: Dictionary = e["stack"]
	var name := ItemDefs.item_name(str(ps["item"])).to_lower()
	if int(e["drill"]) < need:
		if int(e["drill"]) == 1:
			if p["spark"]:
				a.feedback.emit(pid, "Striking sparks into your tinder: about %d strikes." % need)
			else:
				a.feedback.emit(pid, "Drilling an ember for the %s: about %d strokes with this tinder." % [name, need])
		a.entities.changed(id)
		return res
	e.erase("drill")
	var inv := a.inventory(pid)
	Inventory.remove(inv, str(p["addr"]), 1)
	var amadou: bool = bool(p["spark"]) and Sparks.on_lit(a, pid)
	a.inventory_changed.emit(pid)
	Lights._light_on(a, ps)
	a.entities.changed(id)
	res["completed"] = true
	res["lit"] = true
	var how := "An ember! You fold it into the tinder, blow it into flame and hold it to the %s." % name
	if p["spark"]:
		how = ("A spark takes in the fungus tinder; you fold it into the tinder, blow it into flame and hold it to the %s." if amadou
			else "A spark catches in the dry tinder; you blow it into flame and hold it to the %s.") % name
	a.feedback.emit(pid, "%s  It catches and burns for about %s." % [how, Fires.game_time(Lights.hours_left(a, ps))])
	return res
