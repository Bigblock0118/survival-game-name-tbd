class_name Mortars
extends RefCounted
## An early mortar and pestle (Milestone 4, decided by Block): a stone with a
## hollow pecked into it, set on the ground, and a hammerstone held as the
## pestle. It grinds foraged food into meal or flour: acorns (ground acorns
## leach faster) and dried cattail roots (flour). Called through the
## authority, so every change still goes through it.
##
## A mortar is an entity {"type": "mortar", "pos", "stack": the mortar's
## stack, "load": the stack in the hollow or {}, "work": pounds done on the
## current portion, "done": [ground stacks waiting to be taken]}. Right-click
## a grindable item onto it to fill the hollow (max_load portions of one
## kind); hold LMB with a hammerstone to pound; every grind_work pounds turns
## one portion into its grinds_into item. E takes ground food, then what is
## left in the hollow, then the empty mortar. Numbers in data/items.json.

const PESTLE := "hammerstone"


static func max_load() -> int:
	return int(GameData.item("mortar_stone").get("max_load", 4))


static func swing_s() -> float:
	return float(GameData.item("mortar_stone").get("swing_s", 0.8))


static func is_mortar_item(item_id: String) -> bool:
	return item_id == "mortar_stone"


static func grinds(item_id: String) -> bool:
	return GameData.item(item_id).has("grinds_into")


static func is_pestle(tool_id: String) -> bool:
	return tool_id == PESTLE


static func loaded(e: Dictionary) -> int:
	return int((e["load"] as Dictionary).get("count", 0))


## Food in the hollow may have rotted since it was put in.
static func blocked_stock(e: Dictionary) -> String:
	var item := str((e.get("load", {}) as Dictionary).get("item", ""))
	if loaded(e) > 0 and not grinds(item):
		return "Take the %s out first (E): it cannot be ground." % ItemDefs.item_name(item).to_lower()
	return ""


## Portions that grind together into one (grind_takes; two potsherds make
## one measure of grog: Block, question 630).
static func takes(item_id: String) -> int:
	return maxi(1, int(GameData.item(item_id).get("grind_takes", 1)))


static func work_needed(item_id: String) -> float:
	return maxf(1.0, float(GameData.item(item_id).get("grind_work", 5)))


## Right-click a stone mortar on top of the ground: set it down there.
static func set_down(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return a._fail(pid, "Set the mortar down on top of the ground.")
	var mc: Vector3i = target["micro"]
	var above := mc + Vector3i(0, 1, 0)
	if a.world.get_micro(above.x, above.y, above.z) != VoxelDefs.AIR:
		return a._fail(pid, "No room on top.")
	var c := GameAuthority.micro_center(mc)
	var pos := Vector3(c.x, (mc.y + 1) * VoxelDefs.MICRO_SIZE, c.z)
	if not a._in_reach(pid, pos):
		return a._fail(pid, "Too far away.")
	if not PlacedThings.is_free(a, pos, 0.6):   # one list for every placed thing (Block, question 1651)
		return a._fail(pid, "There's something there already.")
	var st := Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	var id := a.entities.add({"type": "mortar", "pos": pos, "stack": st, "load": {}, "work": 0.0, "done": []}, true)
	a.feedback.emit(pid, "You set the mortar down. Put acorns, dried cattail roots or red ochre in it, then pound them with a hammerstone (hold the left mouse button).")
	return {"ok": true, "action": "set_down_mortar", "id": id, "position": pos}


## Right-click food onto a mortar: one portion goes into the hollow.
static func add(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	var item: String = st["item"]
	if not grinds(item):
		return a._fail(pid, "That doesn't grind in the mortar. Acorns, dried cattail roots, grain, berries and red ochre do.")
	var load: Dictionary = e["load"]
	var why := blocked_stock(e)
	if why != "":
		return a._fail(pid, why)
	if not load.is_empty() and load["item"] != item:
		return a._fail(pid, "Grind the %s first, or take it out (E)." % ItemDefs.item_name(load["item"]).to_lower())
	if loaded(e) >= max_load():
		return a._fail(pid, "The hollow is full (%d portions)." % max_load())
	var piece := Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	if load.is_empty():
		e["load"] = piece
	else:
		Inventory._merge(load, piece, 1)
	a.entities.changed(id)
	a.feedback.emit(pid, "You put the %s in the mortar (%d of %d). Pound it with a hammerstone." % [
		ItemDefs.item_name(item).to_lower(), loaded(e), max_load()])
	return {"ok": true, "action": "fill_mortar", "id": id, "position": e["pos"]}


## Hold LMB with a hammerstone on a mortar: one pound. Every grind_work pounds
## grind one portion. `spot`: the lump aimed at, -1 for the next (StationWork).
static func grind(a: GameAuthority, pid: int, id: int, e: Dictionary, tool_id: String, q: float, spot := -1) -> Dictionary:
	if not is_pestle(tool_id):
		return a._fail(pid, "Pound it with a hammerstone as the pestle.")
	var load: Dictionary = e["load"]
	if load.is_empty():
		return a._fail(pid, "The mortar is empty. Put acorns, dried cattail roots or red ochre in it.")
	var why := blocked_stock(e)
	if why != "":
		return a._fail(pid, why)
	var n := takes(load["item"])
	if loaded(e) < n:
		var many := ItemDefs.item_name(load["item"]).to_lower()
		if not many.ends_with("s"):
			many += "s"   # potsherds; raspberries are already plural
		return a._fail(pid, "%d %s grind together into one %s: put %d more in." % [n, many,
			ItemDefs.item_name(GameData.item(load["item"])["grinds_into"]).to_lower().get_slice(" (", 0), n - loaded(e)])
	if StationWork.refused(e, spot):
		return {"ok": false, "reason": "spot"}   # that lump is broken already
	if not a._rate_ok(pid, swing_s()):
		return {"ok": false, "reason": "rate"}
	var res := StationWork.stroke(a, pid, e, spot, _pound.bind(e, Quality.tool_speed(q)))
	if res.get("completed", false):
		a.feedback.emit(pid, "Ground to %s%s. Press E to take it." % [ItemDefs.item_name(str(res["made"])).to_lower(),
			" (%d more in the hollow)" % loaded(e) if loaded(e) > 0 else ""])
	a.entities.changed(id)
	a._wear_held(pid, tool_id, -1, res, float(res["places"]))
	return res


## The work of one place: every work_needed of it grinds a portion.
static func _pound(e: Dictionary, amount: float) -> Dictionary:
	var load: Dictionary = e["load"]
	if load.is_empty() or loaded(e) < takes(str(load["item"])):
		return {}
	var need := work_needed(str(load["item"]))
	e["work"] = float(e["work"]) + amount
	var res := {"ok": true, "action": "grind", "progress": minf(1.0, float(e["work"]) / need)}
	if float(e["work"]) >= need:
		e["work"] = 0.0
		var one := Inventory._piece(load, 1)
		load["count"] = int(load["count"]) - takes(str(load["item"]))
		var out := Quality.make_stack(GameData.item(one["item"])["grinds_into"])
		if Spoilage.is_spoiling(one):
			out["spoil"] = Spoilage.frac(one)
		_put_done(e, out)
		if loaded(e) <= 0:
			e["load"] = {}
		res["completed"] = true
		res["made"] = out["item"]
	return res


static func _put_done(e: Dictionary, st: Dictionary) -> void:
	for d in e["done"]:
		if Inventory.same_kind(d, st) and Spoilage.close(d, st):
			Inventory._merge(d, st, int(st["count"]))
			return
	(e["done"] as Array).append(st)


## E on a mortar: ground food first, then what is left in the hollow, then
## the empty mortar itself.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var done: Array = e["done"]
	if not done.is_empty():
		var st: Dictionary = done[done.size() - 1]
		var n := a.give_stack(pid, st)
		if n <= 0:
			return a._fail(pid, a._room_for(pid, st["item"]))
		st["count"] = int(st["count"]) - n
		if int(st["count"]) <= 0:
			done.remove_at(done.size() - 1)
		a.entities.changed(id)
		return {"ok": true, "action": "take_ground", "item": st["item"], "count": n}
	var load: Dictionary = e["load"]
	if not load.is_empty():
		var n := a.give_stack(pid, load)
		if n <= 0:
			return a._fail(pid, a._room_for(pid, load["item"]))
		load["count"] = int(load["count"]) - n
		if int(load["count"]) <= 0:
			e["load"] = {}
			e["work"] = 0.0
		StationWork.settle(e)
		a.entities.changed(id)
		return {"ok": true, "action": "take_back", "count": n}
	var ms: Dictionary = e["stack"]
	if a.give_stack(pid, ms.duplicate(true)) == 0:
		return a._fail(pid, a._room_for(pid, ms["item"]))
	a.entities.remove(id)
	return {"ok": true, "action": "pick_up_mortar"}


## Food in a mortar keeps spoiling like food left in the world.
static func step_food(a: GameAuthority, e: Dictionary, hours: float, now_h: float) -> void:
	var stacks := []
	if not (e["load"] as Dictionary).is_empty():
		stacks.append(e["load"])
	stacks.append_array(e["done"])
	var shown := false
	for st in stacks:
		var tmp := {"type": "item", "pos": e["pos"]}
		for k in st:
			tmp[k] = st[k]
		var changed := Spoilage.step_item(a, tmp, hours, now_h)
		shown = shown or changed or str(tmp["item"]) != str(st["item"])
		for k in tmp:
			if not k in ["type", "pos"]:
				st[k] = tmp[k]
		if not tmp.has("spoil"):
			st.erase("spoil")
	# Even a stopped or unattended grinder must announce a changed stack
	# to views and peers; its normal grinding step may report no work done.
	if shown and e.has("id"):
		a.entities.changed(int(e["id"]))


## Player-facing lines.
static func describe(e: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var load: Dictionary = e["load"]
	if load.is_empty():
		out.append("Stone mortar: empty.")
	elif blocked_stock(e) != "":
		out.append("Stone mortar: %s. %s" % [Inventory.label(load).to_lower(), blocked_stock(e)])
	else:
		out.append("Stone mortar: %s, %d%% ground." % [Inventory.label(load).to_lower(),
			roundi(100.0 * float(e["work"]) / work_needed(load["item"]))])
	for d in e["done"]:
		out.append("Ground: %s" % Inventory.label(d).to_lower())
	return out


# --- right click (RmbTable) ----------------------------------------------


static func rmb_add() -> RmbRow:
	return RmbRow.make("mortar.load",
		func(_c: RmbClick) -> bool: return true,
		func(c: RmbClick) -> Dictionary: return Mortars.add(c.a, c.pid, c.id, c.e, c.addr)).at("mortar")


static func rmb_set_down() -> RmbRow:
	return RmbRow.make("mortar.set_down",
		func(c: RmbClick) -> bool: return Mortars.is_mortar_item(c.item),
		func(c: RmbClick) -> Dictionary: return Mortars.set_down(c.a, c.pid, c.addr, c.target)).sent()
