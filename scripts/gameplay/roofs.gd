class_name Roofs
extends RefCounted
## Roofs (M5 PR 4, first draft; Block's design from questions 10 and 11).
## A roof is a covering laid on rafters: thatch bundles, bark shingles, and
## sod laid over bark (a sod roof needs bark under it to shed water). Items
## name what they make in `roof_cover` (data/items.json): the roof, how many
## items one block takes (`per_block`), how far a covering reaches sideways
## from a rafter (`reach`) and, for sod, the covering it goes `over`.
##
## - Right-click a covering on a rafter: that rafter piece becomes a covered
##   piece (`<roof>_roof`, frame=rafter). It stays part of its run (same beam
##   id), so it falls with the run.
## - Right-click a covering on the side of a roof piece: the block beside it
##   (across the slope) gets a covering with nothing under it (frame=none),
##   held up by a rafter piece within `reach` blocks along that row.
## - Right-click a covering on a ridge beam: a ridge cap (`<roof>_cap`), so
##   the ridge seals and keeps rain off where the two slopes meet.
## - Right-click sod on a bark roof or cap: it becomes sod over the bark.
##
## A swing at a roof piece takes its top covering off (sod first, then the
## bark or thatch) and gives the items back; the rafter or beam stays. A
## covering with nothing to hold it falls as its items (gravity, Block's
## question 35). Covered pieces seal and cover, so rooms under them close.
##
## Corners and hips (first draft): a covering laid beside a roof piece where
## a roof row of the other direction meets it becomes a corner piece
## (`corner` outer or inner on `<roof>_roof`, frame none), picked from the
## neighbours: an outer corner where two slopes rise away from each other
## round the corner of a hip roof (the hip), an inner corner where they meet
## in a valley (the inside corner of an L). A corner piece's facing is the
## one whose left side is its other slope, so it rises toward that facing and
## its left; it is held by either straight neighbour it joins (see
## `corner_neighbours`). At the end of a hip's ridge the two corners meet
## each other: the first is picked from the opposite row running on beside
## the empty block where the second goes.

const SOD_KEY := "sod"   # per-block data: the sod laid over a bark covering
const DIRS := {"north": Vector3i(0, 0, -1), "east": Vector3i(1, 0, 0), "south": Vector3i(0, 0, 1), "west": Vector3i(-1, 0, 0)}
const OPPOSITE := {"north": "south", "east": "west", "south": "north", "west": "east"}
const LEFT := {"north": "west", "east": "north", "south": "east", "west": "south"}


static func is_roof_state(s: int) -> bool:
	var tn := BlockRegistry.type_name(s)
	return tn.ends_with("_roof") or tn.ends_with("_cap")


static func cover_of(item: String) -> Dictionary:
	return GameData.item(item).get("roof_cover", {})


static func is_cover_item(item: String) -> bool:
	return not cover_of(item).is_empty()


## Does right-clicking `item` at `target` lay a roof covering?
static func wants(a: GameAuthority, _pid: int, item: String, target: Dictionary) -> bool:
	var rc := cover_of(item)
	if rc.is_empty() or target.get("kind", "") != "voxel":
		return false
	var b := GameAuthority.block_of(target["micro"])
	var tn := BlockRegistry.type_name(a.world.get_block(b.x, b.y, b.z))
	if rc.has("over"):
		return tn == str(rc["over"]) + "_roof" or tn == str(rc["over"]) + "_cap"
	return tn == "rafter" or tn == "beam" or tn.ends_with("_roof")


## Lay one block of covering from the stack at addr (see the header).
static func lay(a: GameAuthority, pid: int, addr: String, item: String, target: Dictionary) -> Dictionary:
	var world := a.world
	var rc := cover_of(item)
	var roof := str(rc["roof"])
	var per := int(rc.get("per_block", 1))
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null:
		return a._fail(pid, "")
	if int(st["count"]) < per:
		return a._fail(pid, "One block of %s roof takes %d × %s." % [roof, per, ItemDefs.item_name(item)])
	var b := GameAuthority.block_of(target["micro"])
	var s := world.get_block(b.x, b.y, b.z)
	var tn := BlockRegistry.type_name(s)
	var at := b
	var ns := -1
	var key := Shapes.DATA_KEY
	if rc.has("over"):
		ns = _restyle(s, roof)
		key = SOD_KEY
	elif tn == "rafter":
		ns = BlockRegistry.state_of(roof + "_roof", _geometry(s, "rafter"))
	elif tn == "beam":
		ns = BlockRegistry.state_of(roof + "_cap", {"axis": BlockRegistry.property(s, "axis"), "level": BlockRegistry.property(s, "level")})
	elif tn.ends_with("_roof"):
		var normal: Vector3i = target["normal"]
		var lat := _lateral(s)
		if normal != lat and normal != -lat:
			return a._fail(pid, "Aim at the side of a roof piece (across the slope) to cover the next block.")
		at = b + normal
		if not world.in_bounds_block(at.x, at.y, at.z) or world.get_block(at.x, at.y, at.z) != VoxelDefs.AIR:
			return a._fail(pid, "That space isn't clear.")
		if is_corner(s):
			return a._fail(pid, "Lay the next piece from a straight roof piece.")
		ns = BlockRegistry.state_of(roof + "_roof", _geometry(s, "none"))
		var corner := pick_corner(world, at, s)
		if not corner.is_empty():
			corner["frame"] = "none"
			ns = BlockRegistry.state_of(roof + "_roof", corner)
		if not held(world, at, ns, b):
			return a._fail(pid, "A %s roof reaches only %s from a rafter." % [roof, Units.length(float(rc.get("reach", 1)), 0)])
		for sb in VoxelDefs.shape_boxes(ns):
			var why := Digging.blocked_by_bodies(a, AABB(Vector3(at) + sb.position, sb.size))
			if why != "":
				return a._fail(pid, why)
	if ns < 0:
		return a._fail(pid, "That can't take a %s covering." % roof)
	if world.get_block_data(at, key).size() > 0 and at == b:
		return a._fail(pid, "That is covered already.")
	if not a._in_reach(pid, Vector3(at) + Vector3(0.5, 0.5, 0.5)):
		return a._fail(pid, "Too far away.")
	var used := Inventory.remove(a.inventory(pid), addr, per)
	a.inventory_changed.emit(pid)
	if at == b:
		_swap(a, b, ns)
	else:
		world.set_block(at.x, at.y, at.z, ns)
	world.set_block_data(at, key, used, a.clock.hours)
	return {"ok": true, "action": "place", "block": at, "position": Vector3(at) + Vector3(0.5, 0.5, 0.5), "shape": ns, "roof": roof}


## A swing at a roof piece takes its top covering off.
static func take_down(a: GameAuthority, pid: int, mc: Vector3i) -> Dictionary:
	var world := a.world
	var b := GameAuthority.block_of(mc)
	var s := world.get_block(b.x, b.y, b.z)
	if not a._in_reach(pid, Vector3(b) + Vector3(0.5, 0.5, 0.5)):
		return a._fail(pid, "Too far away.")
	if not a._rate_ok(pid, 0.5):
		return {"ok": false, "reason": "rate"}
	var tn := BlockRegistry.type_name(s)
	var got: Array = []
	var sod := world.get_block_data(b, SOD_KEY)
	if tn.begins_with("sod_") and not sod.is_empty():
		got.append(sod[0])
		_swap(a, b, _restyle(s, "bark"), [SOD_KEY])
	else:
		var cov := world.get_block_data(b, Shapes.DATA_KEY)
		if not cov.is_empty():
			got.append(cov[0])
		if tn.ends_with("_cap"):
			_swap(a, b, BlockRegistry.state_of("beam", {"axis": BlockRegistry.property(s, "axis"), "level": BlockRegistry.property(s, "level")}), [Shapes.DATA_KEY, SOD_KEY])
		elif BlockRegistry.property(s, "frame") == "rafter":
			var g := _geometry(s, "")
			g.erase("frame")
			_swap(a, b, BlockRegistry.state_of("rafter", g), [Shapes.DATA_KEY, SOD_KEY])
		else:
			Shapes._remove_one(a, b)
	var res := {"ok": true, "action": "take_down", "block": b, "material": s, "completed": true}
	for st in got:
		res["item"] = (st as Dictionary)["item"]
		if a.give_stack(pid, st) == 0:
			res["item_entity"] = Shapes._drop(a, b, st)
	return res


## Settling wave hook for a covering with nothing under it: it falls as its
## items when no rafter holds it. Returns true when it fell.
static func settle(a: GameAuthority, b: Vector3i) -> bool:
	var s := a.world.get_block(b.x, b.y, b.z)
	if held(a.world, b, s, Vector3i(-1, -1, -1)):
		return false
	var stacks := coverings_at(a.world, b)
	Shapes._remove_one(a, b)
	for st in stacks:
		Shapes._drop(a, b, st)
	return true


## The covering stacks kept on block b (bark or thatch, then sod).
static func coverings_at(world: VoxelWorld, b: Vector3i) -> Array:
	var out: Array = []
	for k in [Shapes.DATA_KEY, SOD_KEY]:
		var v := world.get_block_data(b, k)
		if not v.is_empty() and typeof(v[0]) == TYPE_DICTIONARY:
			out.append((v[0] as Dictionary).duplicate(true))
	return out


## Is a covering in state s at block b held by a rafter piece within its
## reach along its row? `extra` counts as a matching piece (the one aimed at
## while placing).
static func held(world: VoxelWorld, b: Vector3i, s: int, extra: Vector3i) -> bool:
	if BlockRegistry.property(s, "frame") == "rafter" or BlockRegistry.type_name(s).ends_with("_cap"):
		return true
	if is_corner(s):
		for nb in corner_neighbours(b, s):
			if nb[0] == extra or _slope_at(world, nb[0], str(nb[1]), s):
				return true
		return false
	var reach := int(cover_of(VoxelDefs.drops(s)).get("reach", 1))
	var lat := _lateral(s)
	for sign in [1, -1]:
		for k in range(1, reach + 1):
			var n: Vector3i = b + lat * sign * k
			if not world.in_bounds_block(n.x, n.y, n.z):
				break
			var ns := world.get_block(n.x, n.y, n.z)
			var ntn := BlockRegistry.type_name(ns)
			if not (ntn == "rafter" or ntn.ends_with("_roof")) or not _same_slope(ns, s) or is_corner(ns):
				break
			if ntn == "rafter" or BlockRegistry.property(ns, "frame") == "rafter":
				return true
	return false


static func is_corner(s: int) -> bool:
	var c := BlockRegistry.property(s, "corner")
	return c == "outer" or c == "inner"


## The corner piece (facing, pitch, part, corner) for a covering laid at
## block b beside straight roof piece s, or {} when no roof row of the other
## direction meets it there. Outer (a hip): the other row's piece is on the
## side s rises toward, rising toward s's side of b. Inner (a valley): it is
## on the side s falls away from, rising away from s's side.
static func pick_corner(world: VoxelWorld, b: Vector3i, s: int) -> Dictionary:
	var f1 := BlockRegistry.property(s, "facing")
	if not DIRS.has(f1):
		return {}
	for f2 in DIRS:
		var d2: Vector3i = DIRS[f2]
		if d2 == DIRS[f1] or d2 == -DIRS[f1]:
			continue
		for kind in ["outer", "inner"]:
			# s must sit on the side f2 points to (outer) or away from it (inner).
			var s_side: Vector3i = d2 if kind == "outer" else -d2
			if not _slope_at(world, b + s_side, f1, s):
				continue
			var q_at: Vector3i = b + (DIRS[f1] if kind == "outer" else -DIRS[f1])
			var found := _slope_at(world, q_at, f2, s) or _corner_with(world, q_at, f2, s)
			# The end of a hip's ridge: the two corners there meet each other,
			# so the first one goes in where the opposite row runs on beside it.
			if not found and kind == "outer" and world.in_bounds_block(q_at.x, q_at.y, q_at.z) \
					and world.get_block(q_at.x, q_at.y, q_at.z) == VoxelDefs.AIR:
				found = _slope_at(world, q_at + s_side, OPPOSITE[f1], s) and not _slope_at(world, b - s_side, f1, s)
			if found:
				var facing: String = f1 if LEFT[f1] == f2 else f2
				return {"facing": facing, "pitch": BlockRegistry.property(s, "pitch"),
					"part": BlockRegistry.property(s, "part"), "corner": kind}
	return {}


## The two straight pieces a corner piece at b joins: [block, facing] each.
static func corner_neighbours(b: Vector3i, s: int) -> Array:
	var f1 := BlockRegistry.property(s, "facing")
	var f2: String = LEFT.get(f1, "west")
	var d1: Vector3i = DIRS.get(f1, Vector3i.ZERO)
	var d2: Vector3i = DIRS.get(f2, Vector3i.ZERO)
	if BlockRegistry.property(s, "corner") == "outer":
		return [[b + d2, f1], [b + d1, f2]]
	return [[b - d2, f1], [b - d1, f2]]


## Is there a straight rafter or roof piece at b rising toward `facing`, with
## the pitch and part of `like`?
static func _slope_at(world: VoxelWorld, b: Vector3i, facing: String, like: int) -> bool:
	if not world.in_bounds_block(b.x, b.y, b.z):
		return false
	var n := world.get_block(b.x, b.y, b.z)
	var tn := BlockRegistry.type_name(n)
	if not (tn == "rafter" or tn.ends_with("_roof")) or is_corner(n):
		return false
	return BlockRegistry.property(n, "facing") == facing and BlockRegistry.property(n, "pitch") == BlockRegistry.property(like, "pitch") \
		and BlockRegistry.property(n, "part") == BlockRegistry.property(like, "part")


## Is there a corner piece at b, with the pitch and part of `like`, one of
## whose two slopes rises toward `facing`?
static func _corner_with(world: VoxelWorld, b: Vector3i, facing: String, like: int) -> bool:
	if not world.in_bounds_block(b.x, b.y, b.z):
		return false
	var n := world.get_block(b.x, b.y, b.z)
	if not is_corner(n) or BlockRegistry.property(n, "pitch") != BlockRegistry.property(like, "pitch") \
			or BlockRegistry.property(n, "part") != BlockRegistry.property(like, "part"):
		return false
	var f := BlockRegistry.property(n, "facing")
	return f == facing or LEFT.get(f, "") == facing


## The direction across a roof piece's slope.
static func _lateral(s: int) -> Vector3i:
	var f := BlockRegistry.property(s, "facing")
	return Vector3i(0, 0, 1) if f == "east" or f == "west" else Vector3i(1, 0, 0)


static func _same_slope(x: int, y: int) -> bool:
	for p in ["facing", "pitch", "part"]:
		if BlockRegistry.property(x, p) != BlockRegistry.property(y, p):
			return false
	return true


## facing, pitch and part of rafter or roof state s (plus frame, if given).
static func _geometry(s: int, frame: String) -> Dictionary:
	var g := {}
	for p in ["facing", "pitch", "part"]:
		g[p] = BlockRegistry.property(s, p)
	if frame != "":
		g["frame"] = frame
	return g


## The same roof or cap state in another covering.
static func _restyle(s: int, roof: String) -> int:
	var tn := BlockRegistry.type_name(s)
	var suffix := "_cap" if tn.ends_with("_cap") else "_roof"
	var vals := {}
	for p in ["facing", "pitch", "part", "frame", "corner", "axis", "level"]:
		var v := BlockRegistry.property(s, p)
		if v != "":
			vals[p] = v
	return BlockRegistry.state_of(roof + suffix, vals)


## Change block b's state, keeping its per-block data (its beam id and
## coverings) except the keys in `drop`.
static func _swap(a: GameAuthority, b: Vector3i, ns: int, drop: Array = []) -> void:
	var keep := {}
	for k in [Beams.DATA_KEY, Shapes.DATA_KEY, SOD_KEY]:
		if drop.has(k):
			continue
		var v := a.world.get_block_data(b, k)
		if not v.is_empty():
			keep[k] = v
	a.world.set_block(b.x, b.y, b.z, ns)
	for k in keep:
		a.world.set_block_data(b, k, keep[k][0], float(keep[k][1]))
	for ci in VoxelDefs.MICRO_CELLS:
		a.disturb(b * 2 + VoxelDefs.cell_coords(ci))
