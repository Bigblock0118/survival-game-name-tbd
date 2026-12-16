class_name FoodStores
extends RefCounted
## Sealable food storage (M4, decided by Block; set down in the world, Block's
## "mix of both" choice: bowls are carried, stores are placed). A store is an
## entity {"type": "store", "kind": "box" or "pit", "pos", "stacks": food
## portions, "box": the box item's stack (box), "lining": item id (pit)}.
## - Lidded bark box: right-click it onto the ground to set it down. Food in it
##   spoils at box_mult, or box_sealed_mult when its seams were sealed with
##   pitch, and the lid keeps the sun off.
## - Storage pit: dig a hole at least one cell (0.5 m) deep, then right-click
##   lining (pit_lining in data/items.json: birch bark or cut grass) onto its
##   floor. The lining sets the spoil rate, and the ground keeps food
##   pit_cool_c cooler than the air.
## Right-click food onto a store to put one portion in; E takes the last one
## out, then (empty) the box or the lining back. Numbers in data/survival.json
## spoilage.store and data/items.json.


static func cfg() -> Dictionary:
	return Spoilage.cfg().get("store", {})


static func is_box_item(item_id: String) -> bool:
	return GameData.item(item_id).has("food_store")


static func is_lining(item_id: String) -> bool:
	return GameData.item(item_id).has("pit_lining")


static func lining_count(item_id: String) -> int:
	return int(GameData.item(item_id).get("pit_lining", {}).get("count", 0))


static func slots(e: Dictionary) -> int:
	if e["kind"] == "box":
		return int(GameData.item(e["box"]["item"])["food_store"]["slots"])
	return int(cfg()["pit_slots"])


static func count(e: Dictionary) -> int:
	var n := 0
	for st in e["stacks"]:
		n += int(st["count"])
	return n


## How fast food spoils in this store, against food left out in the shade.
static func spoil_mult(e: Dictionary) -> float:
	if e["kind"] == "box":
		var fs: Dictionary = GameData.item(e["box"]["item"])["food_store"]
		return float(fs["sealed_mult"]) if bool(e["box"].get("sealed", false)) else float(fs["spoil_mult"])
	return float(GameData.item(e["lining"])["pit_lining"]["spoil_mult"])


static func _free_spot(a: GameAuthority, pos: Vector3) -> bool:
	for t in ["fire", "workpiece", "woodpile", "vessel", "rack", "mortar", "store"]:
		for _x in a.entities.near(pos, 0.6, t):
			return false
	return true


static func _top_pos(mc: Vector3i) -> Vector3:
	var c := GameAuthority.micro_center(mc)
	return Vector3(c.x, (mc.y + 1) * VoxelDefs.MICRO_SIZE, c.z)


## Right-click a lidded bark box on top of the ground.
static func set_down_box(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return a._fail(pid, "Set the box down on top of the ground.")
	var mc: Vector3i = target["micro"]
	var above := mc + Vector3i(0, 1, 0)
	if a.world.get_micro(above.x, above.y, above.z) != VoxelDefs.AIR:
		return a._fail(pid, "No room on top.")
	var pos := _top_pos(mc)
	if not a._in_reach(pid, pos):
		return a._fail(pid, "Too far away.")
	if not _free_spot(a, pos):
		return a._fail(pid, "There's something there already.")
	var st := Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	var id := a.entities.add({"type": "store", "kind": "box", "pos": pos, "box": st, "stacks": []}, true)
	a.feedback.emit(pid, "You set the box down. Right-click food onto it to store it; %s" % (
		"its sealed seams keep food much longer." if bool(st.get("sealed", false)) else "the lid keeps the sun off, and sealing the seams with pitch would keep food longer."))
	return {"ok": true, "action": "set_down_store", "id": id, "position": pos}


## A pit floor: the top of a solid cell, with the cell above it open and
## walled in on all four sides (a hole at least one cell deep).
static func is_pit_floor(a: GameAuthority, mc: Vector3i) -> bool:
	var above := mc + Vector3i(0, 1, 0)
	if a.world.get_micro(above.x, above.y, above.z) != VoxelDefs.AIR:
		return false
	for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		var w: Vector3i = above + d
		if not a.world.is_solid_micro(w.x, w.y, w.z):
			return false
	return true


## Right-click lining onto the floor of a dug hole: it becomes a storage pit.
static func line_pit(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "")
	var item: String = st["item"]
	var need := int(GameData.item(item)["pit_lining"]["count"])
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0) or not is_pit_floor(a, target["micro"]):
		return a._fail(pid, "Line a storage pit on the floor of a hole at least half a block deep, walled in on every side.")
	var pos := _top_pos(target["micro"])
	if not a._in_reach(pid, pos):
		return a._fail(pid, "Too far away.")
	if not _free_spot(a, pos):
		return a._fail(pid, "There's something there already.")
	if a.count_item(pid, item) < need:
		return a._fail(pid, "Lining a pit takes %d %s." % [need, ItemDefs.item_name(item).to_lower()])
	Inventory.take_item(inv, item, need)
	a.inventory_changed.emit(pid)
	var id := a.entities.add({"type": "store", "kind": "pit", "pos": pos, "lining": item, "stacks": []}, true)
	a.feedback.emit(pid, "You line the pit with %s. Right-click food onto it to store it: the cool ground keeps it longer." % ItemDefs.item_name(item).to_lower())
	return {"ok": true, "action": "line_pit", "id": id, "position": pos}


## Right-click food onto a store: one portion goes in.
static func add(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	if not Spoilage.perishable(st["item"]):
		return a._fail(pid, "Only food goes in a food store.")
	if count(e) >= slots(e):
		return a._fail(pid, "It's full (%d portions)." % slots(e))
	var piece := Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	var merged := false
	for s in e["stacks"]:
		if Inventory.same_kind(s, piece) and Spoilage.close(s, piece):
			Inventory._merge(s, piece, 1)
			merged = true
			break
	if not merged:
		(e["stacks"] as Array).append(piece)
	a.entities.changed(id)
	a.feedback.emit(pid, "You store the %s (%d of %d)." % [ItemDefs.item_name(piece["item"]).to_lower(), count(e), slots(e)])
	return {"ok": true, "action": "store_food", "id": id, "position": e["pos"]}


## E on a store: take the last food stack out, then the empty box or lining.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var stacks: Array = e["stacks"]
	if not stacks.is_empty():
		var st: Dictionary = stacks[stacks.size() - 1]
		var n := a.give_stack(pid, st)
		if n <= 0:
			return a._fail(pid, a._room_for(pid, st["item"]))
		st["count"] = int(st["count"]) - n
		if int(st["count"]) <= 0:
			stacks.remove_at(stacks.size() - 1)
		a.entities.changed(id)
		return {"ok": true, "action": "take_stored", "item": st["item"], "count": n}
	if e["kind"] == "box":
		var bx: Dictionary = e["box"]
		if a.give_stack(pid, bx.duplicate(true)) == 0:
			return a._fail(pid, a._room_for(pid, bx["item"]))
	else:
		# Pit lining comes back as one piece; the rest has packed down.
		a.give_stack(pid, Quality.make_stack(e["lining"], 1))
	a.entities.remove(id)
	return {"ok": true, "action": "take_up_store"}


## Food in a store spoils at the store's rate, out of the sun; a pit is cooler.
static func step(a: GameAuthority, e: Dictionary, hours: float, now_h: float) -> bool:
	var stacks: Array = e["stacks"]
	if stacks.is_empty() or hours <= 0.0:
		return false
	var cool := float(cfg()["pit_cool_c"]) if e["kind"] == "pit" else 0.0
	var slices := maxi(1, ceili(hours / Spoilage.STEP_H))
	var dt := hours / slices
	var before := Spoilage._tags(stacks)
	var changed := false
	for i in slices:
		var t := now_h - hours + (i + 0.5) * dt
		var m := Spoilage.temp_mult(Survival.air_c(t) - cool) * spoil_mult(e)
		for st in stacks:
			if Spoilage.advance(st, dt, m):
				changed = true
	return changed or Spoilage._tags(stacks) != before


static func name_of(e: Dictionary) -> String:
	if e["kind"] == "box":
		return ("Sealed " if bool(e["box"].get("sealed", false)) else "") + ItemDefs.item_name(e["box"]["item"]).to_lower()
	return "storage pit lined with %s" % ItemDefs.item_name(e["lining"]).to_lower()


static func describe(e: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var n := name_of(e)
	out.append("%s%s: %d of %d portions; food keeps about %s as long as left out." % [n.substr(0, 1).to_upper(), n.substr(1), count(e), slots(e),
		"%.1fx" % (1.0 / maxf(0.01, spoil_mult(e)))])
	for st in e["stacks"]:
		out.append("%d %s" % [int(st["count"]), Inventory.label(st).to_lower()])
	return out
