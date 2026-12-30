class_name OreRoasting
extends RefCounted
## Roasting iron ore before the bloomery (Block, question 98703 (a): roasting
## helps but isn't needed). Ore right-clicked onto a fire pit that has no
## bloomery on it sits in the fire; once the fire has burned round it long
## enough it is roasted (dried, cracked, reddened) into the roasted ore item,
## which smelts down into a bigger bloom than raw ore (Bloomery). E rakes the
## roasted pieces out.
##
## State on the fire entity: e["roast"] = [{"item": the ore, "h": hours
## roasted, "done": the roasted item once done, else absent}].
## Numbers in data/metal.json "roasting".


static func cfg() -> Dictionary:
	return GameData.metal_cfg("roasting")


static func into(item_id: String) -> String:
	return str((cfg().get("items", {}) as Dictionary).get(item_id, ""))


static func pieces(e: Dictionary) -> Array:
	return e.get("roast", [])


static func done_count(e: Dictionary) -> int:
	var n := 0
	for p in pieces(e):
		if p.has("done"):
			n += 1
	return n


## Whether a right-click of this item on this fire roasts it.
static func wants(item_id: String, e: Dictionary) -> bool:
	return e.get("type", "") == "fire" and into(item_id) != "" and not Bloomery.built(e) and not Forge.built(e) and not Kiln.built(e) and not Oven.built(e)


static func put_in(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	var list := pieces(e)
	if list.size() >= int(cfg()["max"]):
		return a._fail(pid, "There's no room for more ore in this fire (%d pieces)." % int(cfg()["max"]))
	var item := str(st["item"])
	Inventory.remove(inv, addr, 1)
	list.append({"item": item, "h": 0.0})
	e["roast"] = list
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	var text := "You set the %s in the fire to roast. Keep the fire burning round it about %s, then rake it out (E)." % [ItemDefs.item_name(item).to_lower(), Fires.game_time(float(cfg()["roast_h"]))]
	if not str(e.get("stage", "out")) in Fires.BURNING and str(e.get("stage", "out")) != "embers":
		text += "  Light the fire first."
	a.feedback.emit(pid, text)
	return {"ok": true, "action": "roast_ore", "id": id, "position": e["pos"]}


## Step one fire's roasting ore by dt game hours. Returns event texts.
static func step(e: Dictionary, dt: float) -> Array:
	var out := []
	var list := pieces(e)
	if list.is_empty():
		return out
	var heat := 0.0
	if str(e.get("stage", "out")) in ["kindling", "fuel"]:
		heat = 1.0
	elif str(e.get("stage", "out")) == "embers":
		heat = float(cfg()["embers_mult"])
	if heat <= 0.0:
		return out
	var need := float(cfg()["roast_h"])
	var newly := 0
	for p in list:
		if p.has("done"):
			continue
		p["h"] = float(p["h"]) + heat * dt
		if float(p["h"]) >= need:
			p["done"] = into(str(p["item"]))
			newly += 1
	if newly > 0 and done_count(e) == list.size():
		out.append("The ore in the fire has roasted red and cracked: rake it out (E).")
	return out


## E on a fire with roasted ore: rake the roasted pieces out. {} when none.
static func take_out(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var list := pieces(e)
	if list.is_empty():
		return {}
	var out_n := 0
	var cold := not (str(e.get("stage", "out")) in Fires.BURNING or str(e.get("stage", "out")) == "embers")
	for i in range(list.size() - 1, -1, -1):
		var p: Dictionary = list[i]
		if not p.has("done") and not cold:
			continue
		var item := str(p.get("done", p["item"]))
		Smelting._give(a, pid, Quality.make_stack(item, 1), e["pos"])
		list.remove_at(i)
		out_n += 1
	if out_n == 0:
		return {}
	if list.is_empty():
		e.erase("roast")
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You rake %d piece%s of ore out of the fire." % [out_n, "" if out_n == 1 else "s"])
	return {"ok": true, "action": "rake_ore", "id": id, "count": out_n}


static func describe(e: Dictionary) -> String:
	var list := pieces(e)
	if list.is_empty():
		return ""
	var d := done_count(e)
	return "%d piece%s of ore roasting in it (%d done)." % [list.size(), "" if list.size() == 1 else "s", d]


# --- right click (RmbTable) ----------------------------------------------


static func rmb_put_in() -> RmbRow:
	# Iron ore roasting in the fire (question 98703).
	return RmbRow.make("ore.roast",
		func(c: RmbClick) -> bool: return OreRoasting.wants(c.item, c.e),
		func(c: RmbClick) -> Dictionary: return OreRoasting.put_in(c.a, c.pid, c.id, c.e, c.addr)).at("fire")
