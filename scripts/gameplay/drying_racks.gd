class_name DryingRacks
extends RefCounted
## Drying racks (Milestone 4, decided by Block): bark dries only hung on a
## rack, the same rack that will dry food once spoilage comes (decided by
## Block). Called through GameAuthority, so every change still goes through it.
##
## A rack is an entity {"type": "rack", "pos", "rack": the rack item's stack,
## "stacks": [stack]}, each stack an ordinary inventory stack (item, count, q,
## state, cure). Right-click a drying rack onto the ground to set it up;
## right-click bark (data/fire.json rack_items) onto it to hang it; E takes
## back the driest piece, then the empty rack. Numbers in data/fire.json
## (_rack_about). Rain doesn't exist yet: when weather comes, a rack has to be
## out of the rain to dry.


static func cfg() -> Dictionary:
	return GameData.fire_cfg()


static func is_rack_item(item_id: String) -> bool:
	return item_id == "drying_rack"


static func hangs(item_id: String) -> bool:
	return (cfg().get("rack_items", []) as Array).has(item_id)


static func max_pieces() -> int:
	return int(cfg()["rack_max"])


static func piece_count(e: Dictionary) -> int:
	var n := 0
	for st in e["stacks"]:
		n += int(st["count"])
	return n


## Right-click a drying rack on top of the ground: set it up there.
static func set_up(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return a._fail(pid, "Set the rack up on top of the ground.")
	var mc: Vector3i = target["micro"]
	for dy in [1, 2]:
		var above := mc + Vector3i(0, dy, 0)
		if a.world.get_micro(above.x, above.y, above.z) != VoxelDefs.AIR:
			return a._fail(pid, "No room: the rack needs about %s of clear space above." % Units.length(1.0, 0))
	if a.world.get_micro(mc.x, mc.y, mc.z) == VoxelDefs.WATER:
		return a._fail(pid, "Not in the water.")
	var c := GameAuthority.micro_center(mc)
	var pos := Vector3(c.x, (mc.y + 1) * VoxelDefs.MICRO_SIZE, c.z)
	if not a._in_reach(pid, pos):
		return a._fail(pid, "Too far away.")
	for t in ["fire", "workpiece", "woodpile", "vessel", "rack"]:
		for _x in a.entities.near(pos, 0.7, t):
			return a._fail(pid, "There's something there already.")
	var inv := a.inventory(pid)
	var st := Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	var id := a.entities.add({"type": "rack", "pos": pos, "rack": st, "stacks": []}, true)
	a.feedback.emit(pid, "You set up the drying rack. Right-click birch bark onto it to hang it to dry.")
	return {"ok": true, "action": "set_up_rack", "id": id, "position": pos}


## Right-click bark onto a rack: one piece is hung.
static func add(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	var item: String = st["item"]
	if not hangs(item):
		return a._fail(pid, "Only birch bark dries on the rack for now.")
	if piece_count(e) >= max_pieces():
		return a._fail(pid, "The rack is full (%d pieces)." % max_pieces())
	var piece := Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	Woodpiles._put(e, piece)
	a.entities.changed(id)
	var line := Curing.describe_line(piece)
	a.feedback.emit(pid, "You hang the %s on the rack (%d of %d).%s" % [ItemDefs.item_name(item).to_lower(), piece_count(e), max_pieces(),
		"  %s." % line if line != "" else "  It's already dry."])
	return {"ok": true, "action": "hang", "id": id, "position": e["pos"]}


## Index of the driest stack: one that is done first, then the furthest along.
static func _driest(e: Dictionary) -> int:
	var best := -1
	var best_v := -1.0
	var stacks: Array = e["stacks"]
	for i in stacks.size():
		var st: Dictionary = stacks[i]
		var v := 1000.0 if Curing.rule_for(st).is_empty() else float(st.get("cure", 0.0))
		if v > best_v:
			best_v = v
			best = i
	return best


## E on a rack: take back one piece of the driest bark; an empty rack is
## taken down and picked up.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var i := _driest(e)
	if i < 0:
		var rk: Dictionary = e["rack"]
		if a.give_stack(pid, rk.duplicate(true)) == 0:
			return a._fail(pid, a._room_for(pid, rk["item"]))
		a.entities.remove(id)
		return {"ok": true, "action": "take_down_rack"}
	var st: Dictionary = e["stacks"][i]
	var one := st.duplicate(true)
	one["count"] = 1
	if a.give_stack(pid, one) == 0:
		return a._fail(pid, a._room_for(pid, st["item"]))
	st["count"] = int(st["count"]) - 1
	if int(st["count"]) <= 0:
		(e["stacks"] as Array).remove_at(i)
	a.entities.changed(id)
	return {"ok": true, "action": "take", "item": one["item"]}


## Dry everything on the rack by `hours`. True if anything changed condition.
static func cure(e: Dictionary, hours: float) -> bool:
	var changed := false
	for st in e["stacks"]:
		if Curing.advance(st, hours, Curing.RACK):
			changed = true
	if changed:
		var old: Array = e["stacks"]
		e["stacks"] = []
		for st in old:
			Woodpiles._put(e, st)
	return changed


## Player-facing lines: what hangs on the rack and how dry it is.
static func describe(e: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	out.append("Drying rack: %d of %d pieces." % [piece_count(e), max_pieces()])
	for st in e["stacks"]:
		var line := Curing.describe_line(st)
		out.append("%d %s%s" % [int(st["count"]), Inventory.label(st).to_lower(), (": " + line) if line != "" else " (dry)"])
	return out
