class_name DryStone
extends RefCounted
## Dry stone (early building, asked for by Block, 2026-12-20): rubble that is
## picked over and fitted by hand, with no mortar, instead of being tipped in
## a heap. Tipped rubble slumps (loose, falls); a fitted cell is a dry stone
## cell of the same rock that stands where it is set, so walls go up without
## a spade or clay. C with rubble in hand toggles "fitted" (the player sends
## it in the place target); fitting takes `fit_s()` seconds a cell. A rubble
## item's "dry_stone" names the block it fits as. Taking a dry stone cell
## down is like collecting rubble (hold E, or a spade): it gives the rubble
## back. Called through the authority (PlaceUses).
##
## Bricks laid in mortar go the same way (Block, 2026-12-22, question 2031):
## an item with "fit_with" (a fireclay brick, "lime_mortar") is laid only
## with one of that item carried, which it uses up, as a cell of brick wall
## that has to be broken like stone; broken, the bricks come back loose.

## Seconds to fit one cell (`dry_stone.fit_s` in data/survival.json).
static func fit_s() -> float:
	return float(GameData.survival_cfg("dry_stone").get("fit_s", 0.6))


static func state_for(item: String) -> int:
	var name := str(GameData.item(item).get("dry_stone", ""))
	return BlockRegistry.state_of(name.to_lower()) if name != "" else -1


static func fits(item: String) -> bool:
	return state_for(item) >= 0


## The item laid with each cell (lime mortar for bricks), or "".
static func mortar_of(item: String) -> String:
	return str(GameData.item(item).get("fit_with", ""))


## The C toggle's line for `item`, fitted or not.
static func mode_text(item: String, fitted: bool) -> String:
	if mortar_of(item) != "":
		return "Bricks: laid in %s as a brick wall (one brick per piece of wall)." % ItemDefs.item_name(mortar_of(item)).to_lower() if fitted \
			else "Bricks: laid flat as a hearth."
	return "Stones: fitted by hand as dry stone (stays where it's set)." if fitted else "Stones: tipped loose (slumps like any rubble)."


static func wants(item: String, target: Dictionary) -> bool:
	var kind := str(target.get("kind", ""))
	return bool(target.get("fitted", false)) and fits(item) and (kind == "voxel" or (kind == "water" and mortar_of(item) == ""))


## Fit one rubble item from slot addr as a dry stone cell in front of the aimed face.
static func place(a: GameAuthority, pid: int, addr: String, item: String, target: Dictionary) -> Dictionary:
	var world := a.world
	var c: Vector3i = target["micro"] if target["kind"] == "water" else target["micro"] + target["normal"]
	var b := GameAuthority.block_of(c)
	if not world.in_bounds_block(b.x, b.y, b.z):
		return a._fail(pid, "Out of bounds.")
	var cur := world.get_micro(c.x, c.y, c.z)
	if target["kind"] == "water":
		if cur != VoxelDefs.WATER:
			return a._fail(pid, "Aim at water over a solid bed.")
		while c.y > 0 and world.get_micro(c.x, c.y - 1, c.z) == VoxelDefs.WATER:
			c.y -= 1
	if cur == VoxelDefs.WATER:
		if mortar_of(item) != "":
			return a._fail(pid, "Bricks can't be laid under water.")
		if Sea.at(world, b.x, b.z) and Sea.water_left(world, c.x, c.y, c.z):
			return a._fail(pid, "Wait for low tide to fit stones on the flats.")
	elif cur != VoxelDefs.AIR:
		return a._fail(pid, "That space is taken.")
	while cur == VoxelDefs.AIR and c.y > 0 and world.get_micro(c.x, c.y - 1, c.z) == VoxelDefs.AIR:
		c.y -= 1
	if not VoxelDefs.solid(world.get_micro(c.x, c.y - 1, c.z)):
		return a._fail(pid, "Fitted stones need solid ground or stone under them." if mortar_of(item) == "" else "Bricks need solid ground or a course under them.")
	var center := GameAuthority.micro_center(c)
	if not a._in_reach(pid, center) and (target["kind"] == "water" or not a._in_reach(pid, GameAuthority.micro_center(target["micro"]))):
		return a._fail(pid, "Too far away.")
	var why := Digging.blocked_by_bodies(a, AABB(Vector3(c) * 0.5, Vector3.ONE * 0.5))
	if why != "":
		return a._fail(pid, why)
	var mortar := mortar_of(item)
	if mortar != "" and Inventory.count_item(a.inventory(pid), mortar) < 1:
		return a._fail(pid, "Each brick is laid in %s: carry some." % ItemDefs.item_name(mortar).to_lower())
	if not a._rate_ok(pid, fit_s() + PoorBatch.next_lay_s(a.inventory(pid), mortar)):   # lumpy mortar takes longer
		return {"ok": false, "reason": "rate"}
	if not world.set_micro(c.x, c.y, c.z, state_for(item)):
		return a._fail(pid, Shapes.WRITE_REFUSAL)
	Inventory.remove(a.inventory(pid), addr, 1)
	if mortar != "":
		Inventory.take_item(a.inventory(pid), mortar, 1)
	a.inventory_changed.emit(pid)
	a.disturb(c)
	return {"ok": true, "action": "place", "cell": c, "position": center}


# --- right click (RmbTable) ----------------------------------------------


static func rmb_place() -> RmbRow:
	# Rubble fitted as dry stone (Block, 2026-12-20), bricks laid in mortar (question 2031).
	return RmbRow.make("wall.dry_stone",
		func(c: RmbClick) -> bool: return DryStone.wants(c.item, c.target),
		func(c: RmbClick) -> Dictionary: return DryStone.place(c.a, c.pid, c.addr, c.item, c.target))
