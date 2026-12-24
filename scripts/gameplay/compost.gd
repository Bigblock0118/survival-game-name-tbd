class_name Compost
extends RefCounted
## Compost heap (question 128, answered by Block 2026-12-18: "a compost heap:
## a placed heap turns green waste (cut grass, rotten food, leaf litter) into
## compost over game days, put onto tilled plots"). First draft.
##
## A compost bin (stakes woven round with withies) right-clicked onto the
## ground becomes an entity of type "compost": {"stack" (the bin), "loads"
## ([[units, hours rotted], ...]), "done" (units rotted and not yet taken)}.
## Green waste right-clicked onto it goes in (data/soil.json "compost"
## "takes": units per item, up to "capacity"). Each load rots for rot_days
## game days, slower below cold_c, with larger heaps retaining heat; every
## per_compost rotted units make one compost item. E takes the compost, or
## picks the empty bin back up, or reads how far along it is. Compost is a
## fertilizer (Farming, data/soil.json "farming" "fertilizers").

const TYPE := "compost"


static func cfg() -> Dictionary:
	return GameData.soil_cfg().get("compost", {})


static func is_bin_item(item_id: String) -> bool:
	return bool(GameData.item(item_id).get("compost_bin", false))


## Units of compostable stuff one of this item adds (0 = it doesn't compost).
static func units_of(item_id: String) -> int:
	return int((cfg().get("takes", {}) as Dictionary).get(item_id, 0))


static func held_units(e: Dictionary) -> int:
	var n := int(e.get("done", 0))
	for l in e.get("loads", []):
		n += int(l[0])
	return n


## Right-click a compost bin onto the top of the ground: set it down.
static func set_down(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return a._fail(pid, "Set the compost bin down on top of the ground.")
	var mc: Vector3i = target["micro"]
	var above := mc + Vector3i(0, 1, 0)
	if a.world.get_micro(above.x, above.y, above.z) != VoxelDefs.AIR:
		return a._fail(pid, "No room on top.")
	var c := GameAuthority.micro_center(mc)
	var pos := Vector3(c.x, (mc.y + 1) * VoxelDefs.MICRO_SIZE, c.z)
	if not a._in_reach(pid, pos):
		return a._fail(pid, "Too far away.")
	if not PlacedThings.is_free(a, pos, 0.8):   # one list for every placed thing (Block, question 1651)
		return a._fail(pid, "There's something there already.")
	var st := Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	var id := a.entities.add({"type": TYPE, "pos": pos, "stack": st, "loads": [], "done": 0}, true)
	a.feedback.emit(pid, "You set the compost bin down. Fill it with green waste: cut grass, leaf litter, rotten food, manure.")
	return {"ok": true, "action": "set_down_compost", "id": id, "position": pos}


## Right-click something onto the bin: green waste goes in.
static func add(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	var item: String = st["item"]
	var u := units_of(item)
	if u <= 0:
		return a._fail(pid, "That won't rot down into compost. Green waste goes in: cut grass, leaf litter, rotten food, manure.")
	var room := int(cfg().get("capacity", 48)) - held_units(e)
	var n := mini(int(st["count"]), room / u)
	if n <= 0:
		return a._fail(pid, "The compost bin is full.")
	Inventory.remove(inv, addr, n)
	a.inventory_changed.emit(pid)
	(e["loads"] as Array).append([n * u, 0.0])
	a.entities.changed(id)
	a.feedback.emit(pid, "You fork %d %s into the compost bin. %s" % [n, ItemDefs.item_name(item).to_lower(), describe(e)])
	return {"ok": true, "action": "compost", "count": n}


## The whole heap insulates each load until finished compost is dug out.
static func rot_pace(e: Dictionary, air_c: float) -> float:
	var c := cfg()
	if air_c >= float(c["cold_c"]):
		return 1.0
	var fill := clampf(float(held_units(e)) / float(c["capacity"]), 0.0, 1.0)
	return lerpf(float(c["cold_mult"]), float(c["full_cold_mult"]), fill)


## Rot the loads by `hours` game hours (with curing). True when it changed.
static func step(a: GameAuthority, e: Dictionary, hours: float) -> bool:
	var loads: Array = e.get("loads", [])
	if loads.is_empty() or hours <= 0.0:
		return false
	var c := cfg()
	var pace := rot_pace(e, Survival.air_c(a.clock.hours,
		Climate.latitude_at(a.world, e["pos"]), Climate.cool_at(a.world, e["pos"])))
	var need := float(c.get("rot_days", 12.0)) * 24.0
	var keep: Array = []
	for l in loads:
		var h := float(l[1]) + hours * pace
		if h >= need:
			e["done"] = int(e.get("done", 0)) + int(l[0])
		else:
			keep.append([int(l[0]), h])
	e["loads"] = keep
	return true


## Compost items ready to take.
static func ready_count(e: Dictionary) -> int:
	return int(e.get("done", 0)) / maxi(1, int(cfg().get("per_compost", 4)))


## E on the bin: take the compost, pick up an empty bin, or read it.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	var n := ready_count(e)
	if n > 0:
		var got := a.give(pid, "compost", n)
		if got <= 0:
			return a._fail(pid, a._room_for(pid, "compost"))
		e["done"] = int(e["done"]) - got * int(cfg().get("per_compost", 4))
		a.entities.changed(id)
		a.feedback.emit(pid, "You dig out %d compost. %s" % [got, describe(e)])
		return {"ok": true, "action": "take_compost", "count": got}
	if held_units(e) == 0:
		if a.give_stack(pid, e["stack"]) <= 0:
			return a._fail(pid, a._room_for(pid, str(e["stack"]["item"])))
		a.entities.remove(id)
		return {"ok": true, "action": "pick_up_compost_bin"}
	a.feedback.emit(pid, "Compost bin. %s" % describe(e))
	return {"ok": true, "action": "inspect"}


## How the heap is getting on, for E and the target panel.
static func describe(e: Dictionary) -> String:
	var loads: Array = e.get("loads", [])
	var need := float(cfg().get("rot_days", 12.0)) * 24.0
	var out := ""
	if not loads.is_empty():
		var best := 0.0
		for l in loads:
			best = maxf(best, float(l[1]))
		out = "%d%% full, the oldest load %d%% rotted." % [roundi(100.0 * held_units(e) / float(cfg().get("capacity", 48))), roundi(100.0 * best / need)]
	else:
		out = "Empty." if int(e.get("done", 0)) == 0 else ""
	var r := ready_count(e)
	if r > 0:
		out = ("%s %d compost ready: E takes it." % [out, r]).strip_edges()
	return out


# --- the system registry (Systems; Block, questions 1603 and 1650) --------------

## How the compost bin plugs into the shared dispatchers
## (docs/design/system-registry.md). It has no target box lines of its own.
static func system_hooks() -> Dictionary:
	return {
		"types": {TYPE: {
			"aabb": _aabb,
			"interact": interact,
			"take_up": true,
			"takes": true,
			"use_on": _use_on,
			"step": _step,
			"mesh": PieceMeshes.compost_mesh,
			"redraw": true,
		}},
		"place_item": [is_bin_item, set_down],
		"clear_grass": true,   # tall grass pulled or cut first (Kyle, 2026-12-20)
	}


static func _aabb(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	return AABB(p - Vector3(0.4, 0, 0.4), Vector3(0.8, 0.5, 0.8))


static func _use_on(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String, _st: Dictionary, _target: Dictionary) -> Dictionary:
	return add(a, pid, id, e, addr)


static func _step(a: GameAuthority, _id: int, e: Dictionary, hours: float) -> bool:
	return step(a, e, hours)
