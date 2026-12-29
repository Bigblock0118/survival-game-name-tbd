class_name Winches
extends RefCounted
## The powered winch (automation step 3, slice 2, with the big water mill;
## Block, question 101914: the winch is called from both ends): a rope drum
## in a frame set down beside a hoist's pulley, at the top, and turned by
## the drive (a belt or shaft from a mill or treadwheel), so the hook rises
## without anyone hauling. E on the winch throws its lever, and a pull on
## the hoist's rope at the bottom tugs its cord: either one sends the hook
## the other way (up from the bottom, down from the top, or back the way it
## came while it moves). Winding up takes the drive's power: the hook rises
## as fast as that power lifts the load and hook (P = m g v), at most
## up_mps; it lets down on its brake at down_mps with no power. It lifts up
## to lift_kg, more than a person hauling (Hoists.lift_kg), through its
## gearing.
##
## A powered machine (Machines.TYPE) of kind "winch": {"hoist": the hoist's
## id, "call": "", "up" or "down"} beside the machine fields. Stepped in the
## curing pass (Machines.step). Numbers in data/survival.json "machines"
## "winch". Host only.

const KIND := "winch"
const ITEM := "powered_winch"


static func cfg() -> Dictionary:
	return Machines.cfg(KIND)


static func is_winch(e: Dictionary) -> bool:
	return Machines.is_machine(e) and str(e.get("kind", "")) == KIND


## The hoist a winch set down at `pos` works: the nearest pulley beside it,
## at or above its feet, with no winch of its own yet. 0 when none.
static func hoist_for(a: GameAuthority, pos: Vector3) -> int:
	var c := cfg()
	var reach := float(c.get("reach_m", 2.0))
	var best := 0
	var best_d := INF
	for h in a.entities.near(pos + Vector3(0, 1.5, 0), reach + 3.0, Hoists.TYPE):
		var hp: Vector3 = h["pos"]
		var d := Vector2(hp.x - pos.x, hp.z - pos.z).length()
		if d > reach or hp.y < pos.y - 0.5 or hp.y > pos.y + float(c.get("above_m", 4.0)):
			continue
		if winch_for(a, h) != 0:
			continue
		if d < best_d:
			best_d = d
			best = int(h["id"])
	return best


## The winch working hoist `h`, or 0.
static func winch_for(a: GameAuthority, h: Dictionary) -> int:
	var hid := int(h.get("id", 0))
	for m in a.entities.near(h["pos"], float(cfg().get("reach_m", 2.0)) + 4.5, Machines.TYPE):
		if str(m.get("kind", "")) == KIND and int(m.get("hoist", 0)) == hid:
			return int(m["id"])
	return 0


## [min_w, max_w] while winding up, nothing otherwise (Machines.demand).
static func demand(e: Dictionary) -> Array:
	if str(e.get("call", "")) != "up":
		return [0.0, 0.0]
	var c := cfg()
	return [float(c.get("min_w", 30.0)), float(c.get("max_w", 1500.0))]


## Send the hook the other way: from the top down, from the bottom up, or
## back while it moves. Returns the new call.
static func toggle(e: Dictionary, h: Dictionary) -> String:
	var was := str(e.get("call", ""))
	var now := "down" if was == "up" else ("up" if was == "down" else ("down" if Hoists.at_top(h) else "up"))
	e["call"] = now
	return now


## E on the winch: its lever.
static func lever(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not a._in_reach(pid, a._closest_on(pid, Machines.aabb_of(e))):
		return a._fail(pid, "Too far away.")
	var h := a.entities.get_entity(int(e.get("hoist", 0)))
	if h.is_empty() or str(h.get("type", "")) != Hoists.TYPE:
		return a._fail(pid, "The hoist this winch worked is gone. Hold E to take the winch up.")
	var to := toggle(e, h)
	if to == "up" and Hoists.load_kg(h) > float(cfg().get("lift_kg", 400.0)) + 0.001:
		e["call"] = ""
		return a._fail(pid, "Too heavy for the winch to wind up.")
	a.entities.changed(id)
	a.feedback.emit(pid, _line(a, id, to, true))
	return {"ok": true, "action": "winch_call", "id": id, "call": to}


## A pull on the rope of a hoist with a winch: tug its cord instead of
## hauling by hand. {} when the hoist has no winch.
static func cord(a: GameAuthority, pid: int, h: Dictionary) -> Dictionary:
	var wid := winch_for(a, h)
	if wid == 0:
		return {}
	var e := a.entities.get_entity(wid)
	var to := toggle(e, h)
	if to == "up" and Hoists.load_kg(h) > float(cfg().get("lift_kg", 400.0)) + 0.001:
		e["call"] = ""
		return a._fail(pid, "Too heavy for the winch to wind up.")
	a.entities.changed(wid)
	a.feedback.emit(pid, _line(a, wid, to, false))
	return {"ok": true, "action": "winch_call", "id": wid, "call": to}


static func _line(a: GameAuthority, id: int, to: String, at_lever: bool) -> String:
	var how := "You throw the winch's lever" if at_lever else "You tug the winch's cord"
	if to == "down":
		return "%s: the brake lets the hook down." % how
	var net := DriveTrain.net_for(a, id)
	if net.is_empty() or (net["sources"] as Array).is_empty():
		return "%s, but nothing turns the drum: belt or shaft it to a mill or treadwheel." % how
	return "%s: the drum winds the hook up." % how


## Wind or let the hook down for the hours since the last step. True when
## anything shown changed.
static func step(a: GameAuthority, id: int, e: Dictionary, hours: float) -> bool:
	var call := str(e.get("call", ""))
	if call == "":
		if float(e.get("w", 0.0)) != 0.0:
			e["w"] = 0.0
			return true
		return false
	var hid := int(e.get("hoist", 0))
	var h := a.entities.get_entity(hid)
	if h.is_empty() or str(h.get("type", "")) != Hoists.TYPE:
		e["call"] = ""
		e["w"] = 0.0
		return true
	var c := cfg()
	var was := float(h.get("hook", 0.0))
	var bottom := float(h.get("bottom", was))
	var top := Hoists.top_of(h)
	var now := was
	if call == "down":
		now = maxf(bottom, was - float(c.get("down_mps", 0.6)) * hours * 3600.0)
		if now <= bottom + 0.001:
			e["call"] = ""
	else:
		var joules := DriveTrain.energy_j(a, id, hours)
		var old_w := float(e.get("w", 0.0))
		e["w"] = DriveTrain.share_now(a, id)
		var kg := Hoists.load_kg(h) + float(c.get("hook_kg", 10.0))
		if Hoists.load_kg(h) > float(c.get("lift_kg", 400.0)) + 0.001:
			e["call"] = ""
			e["w"] = 0.0
			return true
		var rise := minf(joules * float(c.get("eff", 0.8)) / (kg * 9.81), float(c.get("up_mps", 0.5)) * hours * 3600.0)
		now = minf(top, was + rise)
		if now >= top - 0.001:
			e["call"] = ""
			e["w"] = 0.0
		if absf(now - was) < 0.0005:
			return (float(e["w"]) > 0.0) != (old_w > 0.0) or str(e["call"]) == ""
	if absf(now - was) > 0.0:
		h["hook"] = now
		a.entities.changed(hid)
	return true


## Take the winch up (hold E): the machine back.
static func take_down(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var ms: Dictionary = e["stack"]
	if a.give_stack(pid, ms.duplicate(true)) == 0:
		return a._fail(pid, a._room_for(pid, ms["item"]))
	a.entities.remove(id)
	return {"ok": true, "action": "take_machine", "item": ms["item"]}


## Lines for the target box (Machines.describe).
static func describe(e: Dictionary, h: Dictionary) -> PackedStringArray:
	var out := PackedStringArray(["Powered winch"])
	var call := str(e.get("call", ""))
	var w := float(e.get("w", 0.0))
	if call == "up":
		out.append("winding up, %s reaching it" % Units.power(w) if w > 0.0 else "wound to go up: no power reaching it")
	elif call == "down":
		out.append("letting the hook down on its brake")
	else:
		out.append("holding the hook")
	if h.is_empty():
		out.append("no hoist beside it")
	else:
		out.append("lifts up to %s; on it: %s" % [Units.mass(float(cfg().get("lift_kg", 400.0))), Units.mass(Hoists.load_kg(h))])
	return out
