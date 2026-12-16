class_name Storage
extends RefCounted
## Storage containers (asked for by Block): baskets and boxes set down in the
## world as placed storage, each a grid of slots like Minecraft and Vintage
## Story (decided by Block). Called through GameAuthority, so every change
## still goes through it.
##
## A container is any item with a "container" block in data/items.json:
## slots, grid [columns, rows], placeable, carry_full, and wear "back" if it
## can be worn. The container stack keeps its own "contents" array, so a
## basket set down and picked up again keeps what is in it.
##
## Placed storage is an entity {"type": "storage", "pos", "item": the
## container's stack with its "contents"}. E opens it; while it is open the
## player's moves see its slots as "store:N" (see view()). Which storage a
## player has open is transient ("open_store" on the player), not saved.

const REACH_M := 3.5


static func cdef(item_id: String) -> Dictionary:
	return GameData.item(item_id).get("container", {})


static func is_placeable(item_id: String) -> bool:
	return bool(cdef(item_id).get("placeable", false))


static func carry_full(item_id: String) -> bool:
	return bool(cdef(item_id).get("carry_full", true))


## Columns and rows of a container's slot grid; a container without a grid
## is one row of its slots.
static func grid(item_id: String) -> Vector2i:
	var c := cdef(item_id)
	var g: Array = c.get("grid", [])
	if g.size() == 2:
		return Vector2i(int(g[0]), int(g[1]))
	return Vector2i(maxi(1, int(c.get("slots", 1))), 1)


static func contents(e: Dictionary) -> Array:
	return e["item"].get("contents", [])


static func used(e: Dictionary) -> int:
	return Inventory.used_slots(e["item"])


## Right-click a placeable container on top of the ground: set it down there.
static func set_down(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return a._fail(pid, "Set it down on top of the ground.")
	var mc: Vector3i = target["micro"]
	var above := mc + Vector3i(0, 1, 0)
	if a.world.get_micro(above.x, above.y, above.z) != VoxelDefs.AIR:
		return a._fail(pid, "No room above.")
	if a.world.get_micro(mc.x, mc.y, mc.z) == VoxelDefs.WATER:
		return a._fail(pid, "Not in the water.")
	var c := GameAuthority.micro_center(mc)
	var pos := Vector3(c.x, (mc.y + 1) * VoxelDefs.MICRO_SIZE, c.z)
	if not a._in_reach(pid, pos):
		return a._fail(pid, "Too far away.")
	for t in ["fire", "workpiece", "woodpile", "vessel", "rack", "storage"]:
		for _x in a.entities.near(pos, 0.5, t):
			return a._fail(pid, "There's something there already.")
	var st := Inventory.remove(a.inventory(pid), addr, 1)
	if not st.has("contents"):
		var slots := []
		slots.resize(int(cdef(st["item"]).get("slots", 1)))
		st["contents"] = slots
	a.inventory_changed.emit(pid)
	var id := a.entities.add({"type": "storage", "pos": pos, "item": st}, true)
	a.feedback.emit(pid, "You set the %s down. Press E on it to open it." % ItemDefs.item_name(st["item"]).to_lower())
	return {"ok": true, "action": "set_down_storage", "id": id, "position": pos}


## E on placed storage: open it (the inventory panel shows its grid).
static func open(a: GameAuthority, pid: int, id: int, _e: Dictionary) -> Dictionary:
	a.players[pid]["open_store"] = id
	return {"ok": true, "action": "open_storage", "id": id}


static func close(a: GameAuthority, pid: int) -> void:
	a.players[pid].erase("open_store")


## The storage entity `pid` has open, or {} (and it is closed) if it is gone
## or out of reach.
static func open_entity(a: GameAuthority, pid: int) -> Dictionary:
	var id := int(a.players[pid].get("open_store", -1))
	if id < 0:
		return {}
	var e := a.entities.get_entity(id)
	if e.get("type", "") != "storage" or (a.players[pid]["pos"] as Vector3).distance_to(e["pos"]) > REACH_M:
		close(a, pid)
		return {}
	return e


static func open_id(a: GameAuthority, pid: int) -> int:
	return int(open_entity(a, pid).get("id", -1))


## The player's inventory as Inventory sees it during a move: the same
## arrays (so changes land in the real inventory and the real storage), plus
## the open storage's slots under "store".
static func view(a: GameAuthority, pid: int) -> Dictionary:
	var inv := a.inventory(pid)
	var e := open_entity(a, pid)
	if e.is_empty():
		return inv
	var v := inv.duplicate(false)
	v["store"] = contents(e)
	return v


## A slot move changed the open storage: let the views redraw it.
static func touched(a: GameAuthority, pid: int, from: String, to: String) -> void:
	if Inventory.area_of(from) == "store" or Inventory.area_of(to) == "store":
		var id := int(a.players[pid].get("open_store", -1))
		if id >= 0:
			a.entities.changed(id)


## Right-click an item onto placed storage: put the whole stack in.
static func put(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	var v := inv.duplicate(false)
	v["store"] = contents(e)
	var n := int(st["count"])
	var why := Inventory.quick_move(v, addr)
	var left = Inventory.get_slot(inv, addr)
	var moved := n - (0 if left == null else int(left["count"]))
	if moved <= 0:
		return a._fail(pid, why if why != "" else "The %s is full." % ItemDefs.item_name(e["item"]["item"]).to_lower())
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	return {"ok": true, "action": "store", "id": id, "count": moved}


## Pick the open storage back up. A small basket comes with its contents; a
## big one has to be emptied first.
static func take_up(a: GameAuthority, pid: int) -> Dictionary:
	var e := open_entity(a, pid)
	if e.is_empty():
		return a._fail(pid, "Nothing open to pick up.")
	var st: Dictionary = e["item"]
	var name := ItemDefs.item_name(st["item"]).to_lower()
	if used(e) > 0 and not carry_full(st["item"]):
		return a._fail(pid, "The %s is too big to carry full. Empty it first." % name)
	if a.give_stack(pid, st.duplicate(true)) == 0:
		return a._fail(pid, a._room_for(pid, st["item"]))
	close(a, pid)
	a.entities.remove(int(e["id"]))
	return {"ok": true, "action": "take_up_storage"}


## Player-facing lines for the HUD.
static func describe(e: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var item: String = e["item"]["item"]
	out.append("%s: %d of %d slots used." % [ItemDefs.item_name(item), used(e), contents(e).size()])
	return out
