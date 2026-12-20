class_name HeatTreating
extends RefCounted
## Heat-treating chert, flint and quartzite (M4, placed by Block; the stones
## in heat_treat.materials, 2026-12-20): bury nodules under a fire pit,
## burn a fire over them, and dig them out once the pit has cooled, the next
## day. Treated stone ("heat_treated" condition) fractures more cleanly: fewer
## accidental breaks while knapping and a better cutting edge.
## Numbers in data/fire.json under "heat_treat". A fire's buried stones live in
## e["buried"]: [{"stack", "heat_h", "cool_h"}].
## - Right-click a heat_treat.items stone onto an empty fire pit (out, or laid
##   with nothing on it yet) to bury it (up to max_buried).
## - Each game hour the fire burns (kindling or fuel) adds 1 to heat_h; embers
##   add embers_mult. At treat_hours a stone is treated; it may crack
##   (crack_chance), coming out flawed.
## - While nothing burns, cool_h counts up; E on the bare pit digs the stones
##   out once they have cooled for cool_hours (taking them out hot is refused).


static func cfg() -> Dictionary:
	return Fires.cfg().get("heat_treat", {})


static func buries(item_id: String) -> bool:
	return (cfg().get("items", []) as Array).has(item_id)


static func buried(e: Dictionary) -> Array:
	return e.get("buried", [])


static func _pit_bare(e: Dictionary) -> bool:
	return e["stage"] in ["laid", "out"] and (e["lay"] as Array).is_empty() and (e.get("tinder", {}) as Dictionary).is_empty()


## Whether a right-click of this item on this fire buries it (otherwise the
## stone goes into the fire to heat, as for hot-stone boiling).
static func would_bury(e: Dictionary, item_id: String) -> bool:
	return buries(item_id) and _pit_bare(e)


static func bury(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "")
	var stone := ItemDefs.stone_of(st)
	if stone != "" and not (cfg().get("materials", ["chert"]) as Array).has(stone):
		return a._fail(pid, "Heat does nothing for %s: only fine-grained flint, chert and quartzite flake better for it. Put it on a burning fire instead to heat it as a boiling stone." % GameData.material(stone).get("name", stone).to_lower())
	var list := buried(e)
	if list.size() >= int(cfg()["max_buried"]):
		return a._fail(pid, "There's no room to bury more stones under this pit (%d)." % int(cfg()["max_buried"]))
	var taken := Inventory.remove(inv, addr, 1)
	list.append({"stack": taken, "heat_h": 0.0, "cool_h": 0.0})
	e["buried"] = list
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You bury the %s under the fire pit. Lay a fire over it and keep it burning about %s, then let the pit cool before digging it out." % [
		ItemDefs.stack_name(taken).to_lower(), Fires.game_time(float(cfg()["treat_hours"]))])
	return {"ok": true, "action": "bury", "id": id, "position": e["pos"]}


static func treated(s: Dictionary) -> bool:
	return float(s["heat_h"]) >= float(cfg()["treat_hours"])


static func _cond(st: Dictionary) -> String:
	var parts: Array = st.get("state", {}).get("parts", [])
	return "sound" if parts.is_empty() else str(parts[0].get("condition", "sound"))


static func _with_cond(st: Dictionary, cond: String) -> Dictionary:
	var parts: Array = st.get("state", {}).get("parts", [])
	var mat := "chert" if parts.is_empty() else str(parts[0].get("material", "chert"))
	return Gathering.stack_of(st["item"], mat, cond, 1)


## Step one fire's buried stones by dt game hours. Returns event texts.
static func step(e: Dictionary, dt: float) -> Array:
	var out := []
	var list := buried(e)
	if list.is_empty():
		return out
	var heat := 0.0
	if e["stage"] in ["kindling", "fuel"]:
		heat = 1.0
	elif e["stage"] == "embers":
		heat = float(cfg()["embers_mult"])
	for i in list.size():
		var s: Dictionary = list[i]
		if heat > 0.0:
			s["cool_h"] = 0.0
			var was := treated(s)
			s["heat_h"] = float(s["heat_h"]) + heat * dt
			if not was and treated(s):
				var st: Dictionary = s["stack"]
				var rng := RandomNumberGenerator.new()
				rng.seed = int(e.get("id", 0)) * 6151 + i * 97 + int(float(s["heat_h"]) * 1000.0)
				var cond := "flawed" if rng.randf() < float(cfg()["crack_chance"]) else "heat_treated"
				s["stack"] = _with_cond(st, cond)
				if i == 0:
					out.append("The stones under the fire have been hot long enough: let the pit cool, then dig them out.")
		else:
			s["cool_h"] = float(s["cool_h"]) + dt
	return out


static func cool(s: Dictionary) -> bool:
	return float(s["cool_h"]) >= float(cfg()["cool_hours"])


## E on a bare pit with stones under it: dig one out if it has cooled.
static func dig_out(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var list := buried(e)
	var s: Dictionary = list[list.size() - 1]
	if not cool(s):
		return a._fail(pid, "The ground under the pit is still hot: leave the stones to cool slowly (about %s more), or they'll shatter." % Fires.game_time(float(cfg()["cool_hours"]) - float(s["cool_h"])))
	var st: Dictionary = s["stack"]
	if a.give_stack(pid, st.duplicate(true)) == 0:
		return a._fail(pid, a._room_for(pid, st["item"]))
	list.remove_at(list.size() - 1)
	a.entities.changed(id)
	var cond := _cond(st)
	var text := "You dig out the %s: glossy and reddened, it will flake cleanly." % ItemDefs.stack_name(st).to_lower()
	if cond == "flawed" and float(s["heat_h"]) > 0.0 and treated(s):
		text = "You dig out the %s: it crazed in the heat and is cracked through." % ItemDefs.stack_name(st).to_lower()
	elif not treated(s):
		text = "You dig out the %s. It wasn't heated long enough to change." % ItemDefs.stack_name(st).to_lower()
	a.feedback.emit(pid, text)
	return {"ok": true, "action": "dig_out", "item": st["item"], "condition": cond}


static func describe(e: Dictionary) -> String:
	var list := buried(e)
	if list.is_empty():
		return ""
	var s: Dictionary = list[0]
	var state := "heated through" if treated(s) else "heated %s of %s" % [Fires.game_time(float(s["heat_h"])), Fires.game_time(float(cfg()["treat_hours"]))]
	if not e["stage"] in ["kindling", "fuel", "embers"] and float(s["heat_h"]) > 0.0:
		state += ", cooling" if not cool(s) else ", cool"
	return "%d stone%s buried under the pit (%s)." % [list.size(), "" if list.size() == 1 else "s", state]
