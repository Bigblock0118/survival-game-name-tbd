class_name Furnace
extends RefCounted
## The bowl furnace (M9): a fired fireclay lining set into a fire pit, with a
## fireclay tuyere for the bellows. Block (2026-12-18, question 690): both
## furnaces, this bowl furnace first, then the shaft furnace (ShaftFurnace)
## stacked on it. Copper already melts in an
## open charcoal fire (question 650), so the furnace makes it quicker and
## hotter on less charcoal, and gives later metals the heat they need.
## Numbers in data/metal.json "furnace". Smelting reads heat_bonus,
## tau_mult and blast_mult; Fires.step_all reads burn_mult through
## Smelting.burn_mult.
##
## State on the fire entity: e["furnace"] = {"st": the lining stack,
## "tuyere": the tuyere stack (absent until set in)}.


static func cfg() -> Dictionary:
	return GameData.metal_cfg("furnace")


static func is_lining(item_id: String) -> bool:
	return bool(GameData.item(item_id).get("furnace", {}).get("lining", false))


static func is_tuyere(item_id: String) -> bool:
	return bool(GameData.item(item_id).get("furnace", {}).get("tuyere", false))


static func lined(e: Dictionary) -> bool:
	return e.has("furnace")


static func has_tuyere(e: Dictionary) -> bool:
	return lined(e) and (e["furnace"] as Dictionary).has("tuyere")


## Whether a right-click of this item on this fire is furnace work.
static func wants(item_id: String, e: Dictionary) -> bool:
	if e.get("type", "") != "fire":
		return false
	return is_lining(item_id) or is_tuyere(item_id) or (item_id == "fireclay" and lined(e))


static func _hot(e: Dictionary) -> bool:
	return str(e.get("stage", "out")) in Fires.BURNING or str(e.get("stage", "out")) == "embers"


static func use(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	var item: String = st["item"]
	if item == "fireclay":
		return mend(a, pid, id, e, addr)
	if is_lining(item):
		if lined(e):
			return a._fail(pid, "This fire pit is already lined.")
		if _hot(e):
			return a._fail(pid, "Let the fire die and cool before you set a lining into the pit.")
		if FireStations.standing(e) != "":
			return a._fail(pid, FireStations.build_refusal(e))
		var ls: Dictionary = (st as Dictionary).duplicate(true)
		ls["count"] = 1
		Inventory.remove(inv, addr, 1)
		e["furnace"] = {"st": ls}
		a.inventory_changed.emit(pid)
		a.entities.changed(id)
		a.feedback.emit(pid, "You set the fireclay lining into the pit: a bowl furnace. It holds the heat round a crucible, so copper melts sooner on less charcoal. A tuyere set through its side lets the bellows blow straight into the coals.")
		return {"ok": true, "action": "line_furnace", "id": id}
	if not lined(e):
		return a._fail(pid, "A tuyere goes through the side of a furnace lining: set a fireclay lining into this pit first.")
	if has_tuyere(e):
		return a._fail(pid, "This furnace already has a tuyere.")
	var ts: Dictionary = (st as Dictionary).duplicate(true)
	ts["count"] = 1
	Inventory.remove(inv, addr, 1)
	e["furnace"]["tuyere"] = ts
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You set the tuyere through the hole in the lining. Bellows worked here blow straight into the charcoal.")
	return {"ok": true, "action": "set_tuyere", "id": id}


## Mend the most worn of the lining and the shaft with a lump of fireclay
## (Block, question 692): it gives back mend_dur firings, up to new.
static func mend(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	if _hot(e):
		return a._fail(pid, "Let the furnace cool before you daub fresh fireclay on it.")
	var worst: Dictionary = {}
	var frac := 1.0
	var parts: Array = [e["furnace"]["st"]]
	if not ShaftFurnace.shaft_of(e).is_empty():
		parts.append(ShaftFurnace.shaft_of(e)["st"])
	for ps in parts:
		var f := float((ps as Dictionary).get("dur", 0)) / maxf(1.0, float(Durability.max_of(ps)))
		if f < frac - 0.0001:
			frac = f
			worst = ps
	if worst.is_empty():
		return a._fail(pid, "The furnace is sound: it needs no mending.")
	var inv := a.inventory(pid)
	Inventory.remove(inv, addr, 1)
	worst["dur"] = mini(Durability.max_of(worst), int(worst["dur"]) + int(cfg().get("mend_dur", 10)))
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You daub fresh fireclay into the cracks of the %s (good for about %d more firings)." % [ItemDefs.item_name(str(worst["item"])).to_lower().replace("fireclay ", ""), int(worst["dur"])])
	return {"ok": true, "action": "mend_furnace", "id": id}


## Degrees added to the heat a burning fire drives the crucible toward.
static func heat_bonus(e: Dictionary) -> float:
	return float(cfg().get("lining_c", 0.0)) if lined(e) else 0.0


static func tau_mult(e: Dictionary) -> float:
	return float(cfg().get("tau_mult", 1.0)) if lined(e) else 1.0


## How much slower the fuel burns in a lined pit (the lining holds the heat).
static func burn_mult(e: Dictionary) -> float:
	return float(cfg().get("burn_mult", 1.0)) if lined(e) else 1.0


## Multiplier on the bellows' blast: strong only through a tuyere.
static func blast_mult(e: Dictionary) -> float:
	return float(cfg().get("tuyere_blast", 1.0)) if has_tuyere(e) else 1.0


## A firing up to melting heat wears the lining. Returns a line when it
## crumbles ("" otherwise); the tuyere is left lying in the ashes.
static func wear_firing(a: GameAuthority, e: Dictionary) -> String:
	if not lined(e):
		return ""
	var ls: Dictionary = e["furnace"]["st"]
	if not Durability.wear(ls, float(cfg().get("wear", 1.0))):
		return ""
	var tu = e["furnace"].get("tuyere")
	e.erase("furnace")
	if tu != null and a != null:
		a._spawn_item(tu, e["pos"] + Vector3(0.35, 0.05, 0.0))
	return "The furnace lining has cracked through after many firings: it is no use any more.%s" % ("  The tuyere lies in the ashes." if tu != null else "")


## E on a lined fire pit that is cold and empty: lift the lining (and the
## tuyere) back out. {} when this isn't furnace work.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not lined(e) or _hot(e) or not Smelting.crucible_of(e).is_empty():
		return {}
	if not (e.get("stones", []) as Array).is_empty() or not Pottery.pieces(e).is_empty() or Boiling.has_pot(e):
		return {}
	var f: Dictionary = e["furnace"]
	if f.has("tuyere"):
		if a.give_stack(pid, f["tuyere"]) == 0:
			return a._fail(pid, a._room_for(pid, str(f["tuyere"]["item"])))
		f.erase("tuyere")
		a.inventory_changed.emit(pid)
		a.entities.changed(id)
		a.feedback.emit(pid, "You draw the tuyere out of the furnace lining.")
		return {"ok": true, "action": "take_tuyere", "id": id}
	if a.give_stack(pid, f["st"]) == 0:
		return a._fail(pid, a._room_for(pid, str(f["st"]["item"])))
	e.erase("furnace")
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You lift the fireclay lining out of the pit.")
	return {"ok": true, "action": "take_lining", "id": id}


## A line for the fire's inspect text.
static func describe(e: Dictionary) -> String:
	if not lined(e):
		return ""
	var ls: Dictionary = e["furnace"]["st"]
	return "It is lined with fireclay as a bowl furnace%s (good for about %d more firings)." % [
		", with a tuyere for the bellows" if has_tuyere(e) else "", int(ls.get("dur", 0))]


# --- right click (RmbTable) ----------------------------------------------


static func rmb_use() -> RmbRow:
	# Bowl furnace lining and tuyere (M9).
	return RmbRow.make("furnace.use",
		func(c: RmbClick) -> bool: return Furnace.wants(c.item, c.e),
		func(c: RmbClick) -> Dictionary: return Furnace.use(c.a, c.pid, c.id, c.e, c.addr)).at("fire")
