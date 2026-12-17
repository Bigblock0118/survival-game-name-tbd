class_name Doors
extends RefCounted
## Doors and shutters (M5 PR 1, first draft; materials chosen by Block: a
## wattle hurdle door, a split-plank door and plank shutters). They are shape
## blocks with an 'open' property (data/blocks.json): E on one swings it open
## or shut. Closed, it seals its block like a wall panel; open, it seals
## nothing and swings to the hinge side so you can walk through. A door is two
## blocks tall and both halves move together.
## The authority's request_interact forwards here.


## Can state m be opened and shut?
static func is_openable(m: int) -> bool:
	return VoxelDefs.is_shape(m) and BlockRegistry.property(m, "open") != ""


static func is_open(m: int) -> bool:
	return BlockRegistry.property(m, "open") == "true"


## Swing the door or shutter at block b open or shut.
static func toggle(a: GameAuthority, pid: int, b: Vector3i) -> Dictionary:
	var world := a.world
	var s := world.get_block(b.x, b.y, b.z)
	if not is_openable(s):
		return a._fail(pid, "")
	if not a._in_reach(pid, Vector3(b) + Vector3(0.5, 0.5, 0.5)):
		return a._fail(pid, "Too far away.")
	var opening := not is_open(s)
	var blocks: Array[Vector3i] = [b]
	var o := Shapes.partner_block(world, b, s)
	if o != b:
		blocks.append(o)
	var next := {}
	for k in blocks:
		next[k] = swung(world.get_block(k.x, k.y, k.z), opening)
	if not opening:
		# Shutting it must not close it on someone standing in the way.
		for k in blocks:
			for sb in VoxelDefs.shape_boxes(next[k]):
				var why := Digging.blocked_by_bodies(a, AABB(Vector3(k) + sb.position, sb.size))
				if why != "":
					return a._fail(pid, why)
	for k in blocks:
		# Keep the per-block data (the item it came from) across the swap.
		var keep := world.get_block_data(k, Shapes.DATA_KEY)
		world.set_block(k.x, k.y, k.z, next[k])
		if not keep.is_empty():
			world.set_block_data(k, Shapes.DATA_KEY, keep[0], float(keep[1]))
	var label := VoxelDefs.material_name(s)
	a.feedback.emit(pid, "%s %s." % [label, "opened" if opening else "shut"])
	return {"ok": true, "action": "open" if opening else "shut", "block": b}


## The same piece, opened (true) or shut (false).
static func swung(s: int, open: bool) -> int:
	var vals := {"open": "true" if open else "false"}
	for p in ["facing", "half", "inset"]:
		var v := BlockRegistry.property(s, p)
		if v != "":
			vals[p] = v
	var n := BlockRegistry.state_of(BlockRegistry.type_name(s), vals)
	return n if n >= 0 else s
