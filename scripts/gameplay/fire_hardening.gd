class_name FireHardening
extends RefCounted
## Fire-hardening wooden points (Milestone 4, decided by Block): a digging
## stick laid on a fire's embers hardens its point (harder, longer-lasting);
## left too long it chars and loses quality. Called through Fires, so every
## change still goes through the authority. Numbers in data/fire.json
## (_harden_about).
##
## A fire keeps the sticks on it in e["harden"] = [{"stack", "h"}] (game
## hours on the heat). A stack keeps unfinished progress as "harden_h" so it
## resumes, and a finished one carries "hardened": true, which raises its
## maximum durability (Durability.max_of). Re-edging carves the hardened wood
## away (Crafting.repaired).


static func cfg() -> Dictionary:
	return GameData.fire_cfg()


static func hardenable(item_id: String) -> bool:
	return (cfg().get("harden_items", []) as Array).has(item_id)


static func is_hardened(st: Variant) -> bool:
	return st != null and bool((st as Dictionary).get("hardened", false))


static func dur_mult() -> float:
	return float(cfg().get("harden_dur_mult", 1.0))


static func list(e: Dictionary) -> Array:
	return e.get("harden", [])


## Heat rate: embers harden at 1x; an open flame chars much faster.
static func rate(e: Dictionary) -> float:
	match str(e["stage"]):
		"embers":
			return 1.0
		"kindling", "fuel":
			return float(cfg()["harden_flame_rate"])
	return 0.0


## 0..1 of the way to hardened; past 1 it heads for charring.
static func state_of(h: float) -> String:
	var c := cfg()
	if h * 60.0 >= float(c["char_minutes"]):
		return "charred"
	if h * 60.0 >= float(c["harden_minutes"]):
		return "hardened"
	return "hardening"


## Right-click a digging stick onto a fire: lay its point on the embers.
static func put(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "")
	if is_hardened(st):
		return a._fail(pid, "Its point is already fire-hardened.")
	var c := cfg()
	if str(e["stage"]) in Fires.BURNING:
		return a._fail(pid, "Wait until the fire is down to embers: an open flame chars the point instead of hardening it.")
	if str(e["stage"]) != "embers":
		return a._fail(pid, "It needs glowing embers to harden on.")
	if list(e).size() >= int(c["max_hardening"]):
		return a._fail(pid, "There's no room for more on the embers (%d)." % int(c["max_hardening"]))
	var one := Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	var h := float(one.get("harden_h", 0.0))
	one.erase("harden_h")
	var hl: Array = list(e)
	hl.append({"stack": one, "h": h})
	e["harden"] = hl
	a.entities.changed(id)
	a.feedback.emit(pid, "You lay the point of the %s in the embers. Turn it out with E after about %d game minutes; past %d it chars." % [
		ItemDefs.item_name(one["item"]).to_lower(), roundi(float(c["harden_minutes"]) - h * 60.0), roundi(float(c["char_minutes"]))])
	return {"ok": true, "action": "harden", "id": id, "position": e["pos"]}


## Advance the sticks on a fire by dt. Returns event texts.
static func step(e: Dictionary, dt: float) -> Array:
	var out := []
	var k := rate(e)
	if k <= 0.0:
		return out
	for x in list(e):
		var before := state_of(float(x["h"]))
		x["h"] = float(x["h"]) + dt * k
		var now := state_of(float(x["h"]))
		var nm := ItemDefs.item_name(x["stack"]["item"]).to_lower()
		if before != now and now == "hardened":
			out.append("The point of the %s is hardened: take it off the fire (E) before it chars." % nm)
		elif before != now and now == "charred":
			out.append("The point of the %s is charring!" % nm)
	return out


## The finished stack for a stick that spent h game hours on the heat.
static func result(st: Dictionary, h: float) -> Dictionary:
	var c := cfg()
	var out := st.duplicate(true)
	out.erase("harden_h")
	var frac := Durability.fraction(st)
	match state_of(h):
		"hardening":
			out["harden_h"] = h
			return out
		"hardened":
			var stage: String = GameData.item(st["item"]).get("stage", "")
			out["q"] = minf(float(st["q"]) + float(c["harden_q_bonus"]), maxf(float(st["q"]), GameData.stage_ceiling(stage)))
			out["hardened"] = true
		"charred":
			out["q"] = maxf(1.0, float(st["q"]) * (1.0 - float(c["char_q_loss"])))
	if frac >= 0.0:
		out["dur"] = maxi(1, roundi(frac * Durability.max_of(out)))
	return out


## E on a fire: take the sticks off (finished, charred or still hardening,
## which keeps its progress). {} if there are none.
static func take(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var hl: Array = list(e)
	if hl.is_empty():
		return {}
	var x: Dictionary = hl[hl.size() - 1]
	var st := result(x["stack"], float(x["h"]))
	if a.give_stack(pid, st) == 0:
		return a._fail(pid, a._room_for(pid, st["item"]))
	hl.pop_back()
	a.entities.changed(id)
	var nm := ItemDefs.item_name(st["item"]).to_lower()
	var outcome := state_of(float(x["h"]))
	match outcome:
		"hardened":
			a.feedback.emit(pid, "The %s's point is fire-hardened: it lasts longer." % nm)
		"charred":
			a.feedback.emit(pid, "The %s's point is charred and weaker. Re-edge it to carve the char away." % nm)
		_:
			a.feedback.emit(pid, "You take the %s off before it's done (%d%% hardened; it keeps that if you put it back)." % [
				nm, roundi(100.0 * float(x["h"]) * 60.0 / float(cfg()["harden_minutes"]))])
	return {"ok": true, "action": "take_hardened", "outcome": outcome}


static func describe(e: Dictionary) -> String:
	var parts := PackedStringArray()
	for x in list(e):
		var nm := ItemDefs.item_name(x["stack"]["item"]).to_lower()
		match state_of(float(x["h"])):
			"hardened":
				parts.append(nm + " (hardened: take it off)")
			"charred":
				parts.append(nm + " (charring)")
			_:
				parts.append(nm + " (%d%%)" % roundi(100.0 * float(x["h"]) * 60.0 / float(cfg()["harden_minutes"])))
	return "" if parts.is_empty() else "Hardening: %s." % ", ".join(parts)


static func count_states(e: Dictionary) -> String:
	var k := ""
	for x in list(e):
		k += state_of(float(x["h"]))
	return k
