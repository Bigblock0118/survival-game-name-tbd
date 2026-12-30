class_name WallFinishes
extends RefCounted
## Finishing a standing wall (early building, asked for by Block, 2026-12-20):
## daub (clay and chopped grass; Block, question 330: daub first) smeared on a
## wattle panel turns it into daubed wattle, which keeps heat in far better
## (question 90 lets daub lift wattle); daub or sphagnum moss pressed into the
## seams of a log wall chinks it. An item's "finish" list in data/items.json
## names what it goes onto ("onto", a block type), what that becomes
## ("makes") and how many items one block takes ("per_block").
## An entry marked `cell` goes onto one 0.5 m cell instead of a whole piece:
## moss or daub pressed into the joints of a dry stone cell makes moss-packed
## or clay-packed dry stone, two blocks with their own looks, which keep heat
## in like a log wall with its gaps packed (Block, questions 1145 and 1403).
## The piece keeps its facing, inset and placed item (taking it down gives the
## wattle panel or the wall log back; the daub or moss is lost). Called
## through the authority (PlaceUses).


## The finish entry of `item` for the block type at the aimed block, or {}.
static func entry(a: GameAuthority, item: String, target: Dictionary) -> Dictionary:
	if target.get("kind", "") != "voxel":
		return {}
	var list: Array = GameData.item(item).get("finish", [])
	if list.is_empty():
		return {}
	var mc: Vector3i = target["micro"]
	var ctn := BlockRegistry.type_name(a.world.get_micro(mc.x, mc.y, mc.z))
	for f in list:
		if bool((f as Dictionary).get("cell", false)) and str(f.get("onto", "")) == ctn:
			return f
	var b := GameAuthority.block_of(mc)
	var s := a.world.get_block(b.x, b.y, b.z)
	var at := Shapes.base_block(a.world, b, s)
	var tn := BlockRegistry.type_name(a.world.get_block(at.x, at.y, at.z))
	for f in list:
		if not bool((f as Dictionary).get("cell", false)) and str(f.get("onto", "")) == tn:
			return f
	return {}


static func wants(a: GameAuthority, item: String, target: Dictionary) -> bool:
	return not entry(a, item, target).is_empty()


## Right-click `item` from slot addr onto the aimed wall: finish it.
static func apply(a: GameAuthority, pid: int, addr: String, item: String, target: Dictionary) -> Dictionary:
	var f := entry(a, item, target)
	if f.is_empty():
		return a._fail(pid, "")
	if bool(f.get("cell", false)):
		return _pack_cell(a, pid, addr, item, f, target["micro"])
	var b := GameAuthority.block_of(target["micro"])
	var at := Shapes.base_block(a.world, b, a.world.get_block(b.x, b.y, b.z))
	var s := a.world.get_block(at.x, at.y, at.z)
	var per := int(f.get("per_block", 1))
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or int(st["count"]) < per:
		return a._fail(pid, "One %s takes %d × %s." % [VoxelDefs.material_name(s).to_lower(), per, ItemDefs.item_name(item).to_lower()])
	if not a._in_reach(pid, Vector3(at) + Vector3(0.5, 0.5, 0.5)):
		return a._fail(pid, "Too far away.")
	var vals := {}
	for p in ["facing", "inset"]:
		var v := BlockRegistry.property(s, p)
		if v != "":
			vals[p] = v
	var ns := BlockRegistry.state_of(str(f["makes"]), vals)
	if ns < 0:
		return a._fail(pid, "")
	var slow := PoorBatch.hold_up(a, pid, st)
	if not slow.is_empty():
		return slow
	if not Roofs._swap(a, at, ns):   # keeps the placed piece's item
		return a._fail(pid, Shapes.WRITE_REFUSAL)
	Inventory.remove(a.inventory(pid), addr, per)
	a.inventory_changed.emit(pid)
	var name := VoxelDefs.material_name(ns).to_lower()
	a.feedback.emit(pid, "%s: %s now." % ["Whitewashed" if item == "limewash" else ("Daubed" if str(f["makes"]) == "daubed_wall" else "Packed"), name])
	return {"ok": true, "action": "finish", "block": at, "position": Vector3(at) + Vector3(0.5, 0.5, 0.5), "made": str(f["makes"])}


## Pack or limewash the cell at mc, consuming material only if the change succeeds.
static func _pack_cell(a: GameAuthority, pid: int, addr: String, item: String, f: Dictionary, mc: Vector3i) -> Dictionary:
	var world := a.world
	var per := int(f.get("per_block", 1))
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or int(st["count"]) < per:
		return a._fail(pid, "One wall cell takes %d × %s." % [per, ItemDefs.item_name(item).to_lower()])
	var center := GameAuthority.micro_center(mc)
	if not a._in_reach(pid, center):
		return a._fail(pid, "Too far away.")
	var ns := BlockRegistry.state_of(str(f["makes"]))
	if ns < 0:
		return a._fail(pid, "")
	var slow := PoorBatch.hold_up(a, pid, st)
	if not slow.is_empty():
		return slow
	if not world.set_micro(mc.x, mc.y, mc.z, ns):
		return a._fail(pid, "That cell could not be finished; the material is still in your hand.")
	Inventory.remove(a.inventory(pid), addr, per)
	a.inventory_changed.emit(pid)
	a.disturb(mc)
	a.feedback.emit(pid, "%s: %s now." % ["Whitewashed" if item == "limewash" else "Packed", VoxelDefs.material_name(ns).to_lower()])
	return {"ok": true, "action": "finish", "cell": mc, "position": center, "made": str(f["makes"])}


## The crosshair line for right-clicking `item` at the aimed wall ([] if none).
static func hint(a: GameAuthority, item: String, target: Dictionary) -> Array:
	var f := entry(a, item, target)
	if f.is_empty():
		return []
	var verb := "Daub the wattle"
	if item == "limewash":
		verb = "Brush limewash onto the wall"
	elif bool(f.get("cell", false)):
		verb = "Pack the dry stone joints"
	elif str(f["makes"]) != "daubed_wall":
		verb = "Pack the gaps in the log wall"
	return ["RMB", "%s (%d × %s)" % [verb, int(f.get("per_block", 1)), ItemDefs.item_name(item).to_lower()], true]


# --- right click (RmbTable) ----------------------------------------------


static func rmb_apply() -> RmbRow:
	# Daub or chink on a wall (Block, 2026-12-20).
	return RmbRow.make("wall.finish",
		func(c: RmbClick) -> bool: return WallFinishes.wants(c.a, c.item, c.target),
		func(c: RmbClick) -> Dictionary: return WallFinishes.apply(c.a, c.pid, c.addr, c.item, c.target)).sent()
