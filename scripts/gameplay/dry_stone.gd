class_name DryStone
extends RefCounted
## Dry stone (early building, asked for by Block, 2026-12-20): rubble that is
## picked over and fitted by hand, with no mortar, instead of being tipped in
## a heap. Tipped rubble slumps (loose, falls); a fitted cell is a dry stone
## cell of the same rock that stands where it is set, so walls go up without
## a spade or clay. C with rubble in hand toggles "fitted" (the player sends
## it in the place target); fitting takes `FIT_S` seconds a cell. A rubble
## item's "dry_stone" names the block it fits as. Taking a dry stone cell
## down is like collecting rubble (hold E, or a spade): it gives the rubble
## back. Called through the authority (PlaceUses).

const FIT_S := 0.6


static func state_for(item: String) -> int:
	var name := str(GameData.item(item).get("dry_stone", ""))
	return BlockRegistry.state_of(name.to_lower()) if name != "" else -1


static func fits(item: String) -> bool:
	return state_for(item) >= 0


static func wants(item: String, target: Dictionary) -> bool:
	return bool(target.get("fitted", false)) and fits(item) and target.get("kind", "") == "voxel"


## Fit one rubble item from slot addr as a dry stone cell in front of the aimed face.
static func place(a: GameAuthority, pid: int, addr: String, item: String, target: Dictionary) -> Dictionary:
	var world := a.world
	var c: Vector3i = target["micro"] + target["normal"]
	var b := GameAuthority.block_of(c)
	if not world.in_bounds_block(b.x, b.y, b.z):
		return a._fail(pid, "Out of bounds.")
	var cur := world.get_micro(c.x, c.y, c.z)
	if cur == VoxelDefs.WATER:
		return a._fail(pid, "Stones can't be fitted under water.")
	if cur != VoxelDefs.AIR:
		return a._fail(pid, "That space is taken.")
	while c.y > 0 and world.get_micro(c.x, c.y - 1, c.z) == VoxelDefs.AIR:
		c.y -= 1
	if not VoxelDefs.solid(world.get_micro(c.x, c.y - 1, c.z)):
		return a._fail(pid, "Fitted stones need solid ground or stone under them.")
	var center := GameAuthority.micro_center(c)
	if not a._in_reach(pid, center) and not a._in_reach(pid, GameAuthority.micro_center(target["micro"])):
		return a._fail(pid, "Too far away.")
	var why := Digging.blocked_by_bodies(a, AABB(Vector3(c) * 0.5, Vector3.ONE * 0.5))
	if why != "":
		return a._fail(pid, why)
	if not a._rate_ok(pid, FIT_S):
		return {"ok": false, "reason": "rate"}
	Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	world.set_micro(c.x, c.y, c.z, state_for(item))
	a.disturb(c)
	return {"ok": true, "action": "place", "cell": c, "position": center}
