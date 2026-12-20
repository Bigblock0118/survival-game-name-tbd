class_name Doors
extends RefCounted
## Doors and shutters (M5 PR 1, first draft; materials chosen by Block: a
## wattle hurdle door, a split-plank door and plank shutters). They are shape
## blocks with an 'open' property (data/blocks.json): E on one swings it open
## or shut. Closed, it seals its block like a wall panel; open, it seals
## nothing and swings to the hinge side so you can walk through. A door is two
## blocks tall and both halves move together.
## The authority's request_interact forwards here.
##
## Double doors and paired shutters (asked for by Block, 2026-12-20): every
## door and shutter has a `hinge` (left or right, seen from the side it was
## placed from; right mirrors its shape and model). Two doors, or two
## shutters, side by side in the same wall line, facing the same way, set
## the same (inset) and on the same level pair up: the left one hinged on
## its left, the right one on its right, so they swing apart from the middle,
## and E on either opens or shuts both. They pair when the second is placed
## beside a lone one, or when one is shut beside a lone shut one (pairing
## only rehinges shut leaves, whose shape doesn't change). A lone door works
## on its own; taking one leaf down leaves the other a lone door. The pair is
## not saved apart from the two hinges, which are part of the block states.


## Can state m be opened and shut?
static func is_openable(m: int) -> bool:
	return VoxelDefs.is_shape(m) and BlockRegistry.property(m, "open") != ""


static func is_open(m: int) -> bool:
	return BlockRegistry.property(m, "open") == "true"


## Swing the door or shutter at block b open or shut, with the other leaf
## of a double door or a pair of shutters.
static func toggle(a: GameAuthority, pid: int, b: Vector3i) -> Dictionary:
	var world := a.world
	var s := world.get_block(b.x, b.y, b.z)
	if not is_openable(s):
		return a._fail(pid, "")
	if not a._in_reach(pid, Vector3(b) + Vector3(0.5, 0.5, 0.5)):
		return a._fail(pid, "Too far away.")
	var opening := not is_open(s)
	var blocks: Array[Vector3i] = _leaf_blocks(world, b, s)
	var p := pair_of(world, b, s)
	if p != b:
		blocks.append_array(_leaf_blocks(world, p, world.get_block(p.x, p.y, p.z)))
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
		_swap(world, k, next[k])
	if not opening and p == b:
		pair_up(world, b)   # shut beside a lone shut leaf: they hang as a pair from now on
	var label := VoxelDefs.material_name(s)
	if p != b:
		label += "s"
	a.feedback.emit(pid, "%s %s." % [label, "opened" if opening else "shut"])
	return {"ok": true, "action": "open" if opening else "shut", "block": b, "pair": p}


## The same piece, opened (true) or shut (false).
static func swung(s: int, open: bool) -> int:
	return _with(s, "open", "true" if open else "false")


## The same piece with property `prop` set to `v` (s when it has no such state).
static func _with(s: int, prop: String, v: String) -> int:
	var vals := {}
	for p in ["facing", "half", "open", "inset", "hinge"]:
		var cur := BlockRegistry.property(s, p)
		if cur != "":
			vals[p] = cur
	vals[prop] = v
	var n := BlockRegistry.state_of(BlockRegistry.type_name(s), vals)
	return n if n >= 0 else s


## One block to the right of a piece, seen from the side it was placed from
## (looking along its facing): +x for a north-facing piece.
static func right_step(s: int) -> Vector3i:
	var f := Shapes.facing_step(s)
	return Vector3i(-f.z, 0, f.x)


## Can the leaves in states s and n hang side by side as a pair: both doors
## (the same half) or both shutters, facing the same way, set the same.
static func _matches(s: int, n: int) -> bool:
	if not is_openable(n) or BlockRegistry.property(n, "hinge") == "" or BlockRegistry.property(s, "hinge") == "":
		return false
	for p in ["half", "facing", "inset"]:
		if BlockRegistry.property(s, p) != BlockRegistry.property(n, p):
			return false
	return true


## Block of the other leaf of the double door or pair of shutters at b
## (state s; the same half of a door), or b when it hangs alone. A left leaf
## pairs with a right-hinged one on its right, and the other way round.
static func pair_of(world: VoxelWorld, b: Vector3i, s: int) -> Vector3i:
	var h := BlockRegistry.property(s, "hinge")
	if h == "" or not is_openable(s):
		return b
	var n := b + (right_step(s) if h == "left" else -right_step(s))
	if not world.in_bounds_block(n.x, n.y, n.z):
		return b
	var ns := world.get_block(n.x, n.y, n.z)
	if _matches(s, ns) and BlockRegistry.property(ns, "hinge") != h:
		return n
	return b


## Pair the lone shut door or shutter at b with a lone shut one beside it in
## its line (the one on its right first): the left one is hinged on its left,
## the right one on its right. True when they paired.
static func pair_up(world: VoxelWorld, b: Vector3i) -> bool:
	var s := world.get_block(b.x, b.y, b.z)
	if not is_openable(s) or BlockRegistry.property(s, "hinge") == "" or is_open(s):
		return false
	var base := Shapes.base_block(world, b, s)
	s = world.get_block(base.x, base.y, base.z)
	if pair_of(world, base, s) != base:
		return false
	var r := right_step(s)
	for d in [r, -r]:
		var n: Vector3i = base + d
		if not world.in_bounds_block(n.x, n.y, n.z):
			continue
		var ns := world.get_block(n.x, n.y, n.z)
		if not _matches(s, ns) or is_open(ns) or pair_of(world, n, ns) != n:
			continue
		var left := base if d == r else n
		var right := n if d == r else base
		_rehinge(world, left, "left")
		_rehinge(world, right, "right")
		return true
	return false


## Every block of the leaf at b: a door's two halves, a shutter's one.
static func _leaf_blocks(world: VoxelWorld, b: Vector3i, s: int) -> Array[Vector3i]:
	var out: Array[Vector3i] = [b]
	var o := Shapes.partner_block(world, b, s)
	if o != b:
		out.append(o)
	return out


static func _rehinge(world: VoxelWorld, b: Vector3i, h: String) -> void:
	for k in _leaf_blocks(world, b, world.get_block(b.x, b.y, b.z)):
		var ks := world.get_block(k.x, k.y, k.z)
		if BlockRegistry.property(ks, "hinge") != h:
			_swap(world, k, _with(ks, "hinge", h))


## Set block k to state ns, keeping its per-block data (the item it came from).
static func _swap(world: VoxelWorld, k: Vector3i, ns: int) -> void:
	var keep := world.get_block_data(k, Shapes.DATA_KEY)
	world.set_block(k.x, k.y, k.z, ns)
	if not keep.is_empty():
		world.set_block_data(k, Shapes.DATA_KEY, keep[0], float(keep[1]))
