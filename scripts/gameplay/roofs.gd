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
## Corner, hip and ridge pieces picked from the neighbours come later.

const SOD_KEY := "sod"   # per-block data: the sod laid over a bark covering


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
		ns = BlockRegistry.state_of(roof + "_roof", _geometry(s, "none"))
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
	var reach := int(cover_of(VoxelDefs.drops(s)).get("reach", 1))
	var lat := _lateral(s)
	for sign in [1, -1]:
		for k in range(1, reach + 1):
			var n: Vector3i = b + lat * sign * k
			if not world.in_bounds_block(n.x, n.y, n.z):
				break
			var ns := world.get_block(n.x, n.y, n.z)
			var ntn := BlockRegistry.type_name(ns)
			if not (ntn == "rafter" or ntn.ends_with("_roof")) or not _same_slope(ns, s):
				break
			if ntn == "rafter" or BlockRegistry.property(ns, "frame") == "rafter":
				return true
	return false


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
	for p in ["facing", "pitch", "part", "frame", "axis", "level"]:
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
