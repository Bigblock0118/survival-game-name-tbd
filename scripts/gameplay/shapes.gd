class_name Shapes
extends RefCounted
## Block shapes (M5 step 2, first draft): posts, bedding and later beams,
## roofs and panels. A shape is a non-cube block state from data/blocks.json,
## placed and taken down as a whole 1 m block. The item it was placed from
## (with its materials and quality) is kept in the block's per-block data, so
## it comes back unchanged.
##
## Gravity (decided by Block, roadmap question 35): placed building parts
## need support. A shape rests on a solid block top below it (any solid cell
## of the top layer), or on a shape that carries (a post). When that goes, it
## falls and lands as its item. Natural terrain never falls this way; loose
## material keeps slumping (Settling). The check runs in Settling's waves, so
## a stack of parts comes down one after another.
## The authority's request_place, request_swing and the settling waves
## forward here; these helpers change the world only through the authority.

const DATA_KEY := "item"


static func is_shape_item(item: String) -> bool:
	return ItemDefs.places_shape(item) >= 0


## Place the selected shape item into the block in front of the aimed face.
static func place(a: GameAuthority, pid: int, addr: String, item: String, target: Dictionary) -> Dictionary:
	var world := a.world
	if target.get("kind", "") != "voxel":
		return a._fail(pid, "Aim at the ground or a block face.")
	var b := GameAuthority.block_of(target["micro"] + target["normal"])
	if not world.in_bounds_block(b.x, b.y, b.z):
		return a._fail(pid, "Out of bounds.")
	var cur := world.get_block(b.x, b.y, b.z)
	if cur == VoxelDefs.WATER:
		return a._fail(pid, "Can't place that in water yet.")
	if cur != VoxelDefs.AIR:
		return a._fail(pid, "%s needs a clear %s space." % [ItemDefs.item_name(item), Units.length(1.0, 0)])
	var s := ItemDefs.places_shape(item)
	if not supported(world, b):
		return a._fail(pid, "%s needs solid ground or a post under it." % ItemDefs.item_name(item))
	var center := Vector3(b) + Vector3(0.5, 0.5, 0.5)
	if not a._in_reach(pid, center):
		return a._fail(pid, "Too far away.")
	for sb in VoxelDefs.shape_boxes(s):
		var why := Digging.blocked_by_bodies(a, AABB(Vector3(b) + sb.position, sb.size))
		if why != "":
			return a._fail(pid, why)
	var st = Inventory.get_slot(a.inventory(pid), addr)
	var one: Dictionary = (st as Dictionary).duplicate(true)
	one["n"] = 1
	Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	world.set_block(b.x, b.y, b.z, s)
	world.set_block_data(b, DATA_KEY, one, a.clock.hours)
	return {"ok": true, "action": "place", "block": b, "position": center, "shape": s}


## A swing at a shape takes it down whole, by hand or with any tool, and
## gives its item back (or leaves it on the ground when there's no room).
static func take_down(a: GameAuthority, pid: int, mc: Vector3i) -> Dictionary:
	var world := a.world
	var b := GameAuthority.block_of(mc)
	var s := world.get_block(b.x, b.y, b.z)
	if not VoxelDefs.is_shape(s):
		return a._fail(pid, "")
	var center := Vector3(b) + Vector3(0.5, 0.5, 0.5)
	if not a._in_reach(pid, center):
		return a._fail(pid, "Too far away.")
	if not a._rate_ok(pid, 0.5):
		return {"ok": false, "reason": "rate"}
	var st := _stack_of(world, b, s)
	_remove(a, b)
	var res := {"ok": true, "action": "take_down", "block": b, "material": s, "item": st["item"], "completed": true}
	if a.give_stack(pid, st) == 0:
		res["item_entity"] = _drop(a, b, st)
	return res


## Does the block at b have something under it that holds a shape up?
static func supported(world: VoxelWorld, b: Vector3i) -> bool:
	if b.y <= 0:
		return true
	var below := world.get_block(b.x, b.y - 1, b.z)
	if below == VoxelDefs.SUBDIV:
		var cells := world.get_cells(b.x, b.y - 1, b.z)
		for ci in range(4, 8):
			if VoxelDefs.solid(cells[ci]):
				return true
		return false
	return VoxelDefs.solid(below) or VoxelDefs.carries(below)


## Settling wave hook: cell c changed or was disturbed. If it is part of a
## shape that lost its support, the shape falls. Returns true when it fell.
static func settle(a: GameAuthority, c: Vector3i) -> bool:
	var world := a.world
	var b := GameAuthority.block_of(c)
	var s := world.get_block(b.x, b.y, b.z)
	if not VoxelDefs.is_shape(s) or supported(world, b):
		return false
	var st := _stack_of(world, b, s)
	_remove(a, b)
	_drop(a, b, st)
	return true


## Is player pid lying on bedding? (Sleeping on it needs no extra warmth.)
static func on_bedding(a: GameAuthority, pos: Vector3) -> bool:
	var b := Vector3i(floori(pos.x), floori(pos.y + 0.05), floori(pos.z))
	var s := a.world.get_block(b.x, b.y, b.z)
	return VoxelDefs.is_shape(s) and GameData.item(VoxelDefs.drops(s)).get("bedding", false)


static func _stack_of(world: VoxelWorld, b: Vector3i, s: int) -> Dictionary:
	var d := world.get_block_data(b, DATA_KEY)
	if not d.is_empty() and typeof(d[0]) == TYPE_DICTIONARY:
		return (d[0] as Dictionary).duplicate(true)
	return Quality.make_stack(VoxelDefs.drops(s), 1)


static func _remove(a: GameAuthority, b: Vector3i) -> void:
	a.world.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	# What stood on it is checked next wave (and items resting on it settle).
	for ci in VoxelDefs.MICRO_CELLS:
		a.disturb(b * 2 + VoxelDefs.cell_coords(ci))
	Settling.items(a, Vector3(b) + Vector3(0.5, 0.5, 0.5))


static func _drop(a: GameAuthority, b: Vector3i, st: Dictionary) -> int:
	var at := Vector3(b) + Vector3(0.5, 0.0, 0.5)
	at.y = a.world.ground_height_at(at.x, at.z, at.y + 0.5)
	return a._spawn_item(st, at)
