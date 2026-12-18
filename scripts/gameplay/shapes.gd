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
##
## Walls and openings (M5 PR 1): a type with a 'facing' property is turned to
## face away from the player when placed (a wall panel spans across your
## view). A type with 'half' is two blocks tall (doors): both halves are
## placed, taken down and fall together, and the item is kept on the lower
## half. Opening and closing is in Doors.
##
## Beams and rafters (M5 PR 3) are placed, taken down and fall as whole runs:
## place, take_down and settle forward them to Beams.

const DATA_KEY := "item"


static func is_shape_item(item: String) -> bool:
	return ItemDefs.places_shape(item) >= 0


## Place the selected shape item into the block in front of the aimed face.
static func place(a: GameAuthority, pid: int, addr: String, item: String, target: Dictionary) -> Dictionary:
	if Beams.is_run_state(ItemDefs.places_shape(item)):
		return Beams.place(a, pid, addr, item, target)
	var world := a.world
	var driven := str(GameData.item(item).get("drive_in", "")) != ""
	var b: Vector3i
	if target.get("kind", "") == "water" and driven:
		b = bed_block(world, GameAuthority.block_of(target["micro"]))
	elif target.get("kind", "") != "voxel":
		return a._fail(pid, "Aim at the ground or a block face." if target.get("kind", "") != "water" \
			else "%s can't stand in water." % ItemDefs.item_name(item))
	else:
		b = GameAuthority.block_of(target["micro"] + target["normal"])
	if not world.in_bounds_block(b.x, b.y, b.z):
		return a._fail(pid, "Out of bounds.")
	var cur := world.get_block(b.x, b.y, b.z)
	# Pieces driven in on stakes (pen hurdles) stand in water too, on the
	# bed of a stream or pond: the wattle of a fish weir (M5 leftovers).
	if cur == VoxelDefs.WATER and driven:
		cur = VoxelDefs.AIR
	if cur == VoxelDefs.WATER:
		return a._fail(pid, "%s can't stand in water." % ItemDefs.item_name(item))
	if cur != VoxelDefs.AIR:
		return a._fail(pid, "%s needs a clear %s space." % [ItemDefs.item_name(item), Units.length(1.0, 0)])
	var center := Vector3(b) + Vector3(0.5, 0.5, 0.5)
	var s := state_for(ItemDefs.places_shape(item), center - (a.players[pid]["pos"] as Vector3), str(target.get("inset", "")))
	var tall := BlockRegistry.property(s, "half") == "lower"
	if tall:
		if not world.in_bounds_block(b.x, b.y + 1, b.z) or world.get_block(b.x, b.y + 1, b.z) != VoxelDefs.AIR:
			return a._fail(pid, "%s needs %s of clear height." % [ItemDefs.item_name(item), Units.length(2.0, 0)])
	if not supported(world, b):
		return a._fail(pid, "%s needs solid ground or a post under it." % ItemDefs.item_name(item))
	var drive := str(GameData.item(item).get("drive_in", ""))
	if drive != "" and a.count_item(pid, drive) <= 0:
		return a._fail(pid, "Its stakes are driven into the ground: carry a %s." % ItemDefs.item_name(drive).to_lower())
	if not a._in_reach(pid, center):
		return a._fail(pid, "Too far away.")
	var parts := [[b, s]]
	if tall:
		parts.append([b + Vector3i.UP, partner_state(s)])
	for pt in parts:
		for sb in VoxelDefs.shape_boxes(pt[1]):
			var why := Digging.blocked_by_bodies(a, AABB(Vector3(pt[0]) + sb.position, sb.size))
			if why != "":
				return a._fail(pid, why)
	var st = Inventory.get_slot(a.inventory(pid), addr)
	var one: Dictionary = (st as Dictionary).duplicate(true)
	one["n"] = 1
	Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	world.set_block(b.x, b.y, b.z, s)
	if tall:
		world.set_block(b.x, b.y + 1, b.z, partner_state(s))
	world.set_block_data(b, DATA_KEY, one, a.clock.hours)
	if driven and target.get("kind", "") == "water":
		Weirs.on_set(a, b)   # it wears in running water from now (Block, question 125)
	return {"ok": true, "action": "place", "block": b, "position": center, "shape": s}


## The lowest water block in the column under the water block `b` (the
## one on the bed), for pieces driven into a stream bed.
static func bed_block(world: VoxelWorld, b: Vector3i) -> Vector3i:
	var out := b
	while out.y > 0 and world.get_block(out.x, out.y - 1, out.z) == VoxelDefs.WATER:
		out.y -= 1
	return out


## The state of shape type `first` (its first state) turned to face along
## `look` (from the player to the block): a panel spans across the view.
## `inset` ("middle" or "flush", for types with that property; decided by
## Block, question 82): a panel across the middle of its block, or flush
## against its far face so it lines up with a full-block wall beside it.
static func state_for(first: int, look: Vector3, inset := "") -> int:
	var tn := BlockRegistry.type_name(first)
	if BlockRegistry.property(first, "facing") == "":
		return first
	var facing := "north"
	if absf(look.x) > absf(look.z):
		facing = "east" if look.x > 0.0 else "west"
	else:
		facing = "south" if look.z > 0.0 else "north"
	var vals := {"facing": facing}
	if BlockRegistry.property(first, "half") != "":
		vals["half"] = "lower"
	if inset != "" and BlockRegistry.property(first, "inset") != "":
		vals["inset"] = inset
	var st := BlockRegistry.state_of(tn, vals)
	return st if st >= 0 else first


## Other half of a two-block piece in state s (same facing and open state).
static func partner_state(s: int) -> int:
	var h := BlockRegistry.property(s, "half")
	if h == "":
		return -1
	var vals := {"half": "upper" if h == "lower" else "lower"}
	for p in ["facing", "open", "inset"]:
		var v := BlockRegistry.property(s, p)
		if v != "":
			vals[p] = v
	return BlockRegistry.state_of(BlockRegistry.type_name(s), vals)


## Block of the other half of a two-block piece at b (state s), or b itself
## when s is a one-block piece or the other half is missing.
static func partner_block(world: VoxelWorld, b: Vector3i, s: int) -> Vector3i:
	var h := BlockRegistry.property(s, "half")
	if h == "":
		return b
	var o := b + (Vector3i.UP if h == "lower" else Vector3i.DOWN)
	if world.in_bounds_block(o.x, o.y, o.z) and BlockRegistry.type_name(world.get_block(o.x, o.y, o.z)) == BlockRegistry.type_name(s):
		return o
	return b


## Lower (item-keeping) block of the piece at b.
static func base_block(world: VoxelWorld, b: Vector3i, s: int) -> Vector3i:
	return partner_block(world, b, s) if BlockRegistry.property(s, "half") == "upper" else b


## A swing at a shape takes it down whole, by hand or with any tool, and
## gives its item back (or leaves it on the ground when there's no room).
static func take_down(a: GameAuthority, pid: int, mc: Vector3i) -> Dictionary:
	var world := a.world
	var b := GameAuthority.block_of(mc)
	var s := world.get_block(b.x, b.y, b.z)
	if not VoxelDefs.is_shape(s):
		return a._fail(pid, "")
	if Roofs.is_roof_state(s):
		return Roofs.take_down(a, pid, mc)
	if Beams.is_run_state(s):
		return Beams.take_down(a, pid, mc)
	var center := Vector3(b) + Vector3(0.5, 0.5, 0.5)
	if not a._in_reach(pid, center):
		return a._fail(pid, "Too far away.")
	if not a._rate_ok(pid, 0.5):
		return {"ok": false, "reason": "rate"}
	b = base_block(world, b, s)
	s = world.get_block(b.x, b.y, b.z)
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
	if VoxelDefs.hangs(world.get_block(b.x, b.y, b.z)):
		return VoxelDefs.solid(world.get_block(b.x, b.y + 1, b.z))   # a stalactite (caves)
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
	if VoxelDefs.is_shape(s) and Beams.is_run_state(s):
		return Beams.settle(a, b)
	if VoxelDefs.is_shape(s) and Roofs.is_roof_state(s):
		return Roofs.settle(a, b)
	if not VoxelDefs.is_shape(s) or supported(world, b):
		return false
	b = base_block(world, b, s)
	s = world.get_block(b.x, b.y, b.z)
	var st := _stack_of(world, b, s)
	_remove(a, b)
	_drop(a, b, st)
	return true


## Degrees of comfort a bedding piece gives a sleeper beyond sparing the
## bare-ground penalty (item "bedding_c": a woven mat, M4.1 leftovers).
static func bedding_c(a: GameAuthority, pos: Vector3) -> float:
	if not on_bedding(a, pos):
		return 0.0
	var b := Vector3i(floori(pos.x), floori(pos.y + 0.05), floori(pos.z))
	return float(GameData.item(VoxelDefs.drops(a.world.get_block(b.x, b.y, b.z))).get("bedding_c", 0.0))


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
	var o := partner_block(a.world, b, a.world.get_block(b.x, b.y, b.z))
	if o != b:
		_remove_one(a, o)
	_remove_one(a, b)


static func _remove_one(a: GameAuthority, b: Vector3i) -> void:
	a.world.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	# What stood on it is checked next wave (and items resting on it settle).
	for ci in VoxelDefs.MICRO_CELLS:
		a.disturb(b * 2 + VoxelDefs.cell_coords(ci))
	Settling.items(a, Vector3(b) + Vector3(0.5, 0.5, 0.5))


static func _drop(a: GameAuthority, b: Vector3i, st: Dictionary) -> int:
	var at := Vector3(b) + Vector3(0.5, 0.0, 0.5)
	at.y = a.world.ground_height_at(at.x, at.z, at.y + 0.5)
	return a._spawn_item(st, at)
