class_name Digging
extends RefCounted
## Digging and placing in the voxel world: swings at cells (loosen, break,
## collect), whole-block spade cuts, and placing blocks and cells.
## Split out of GameAuthority (planned by Block, agreed by Kyle). The
## authority's request_swing, request_scoop and request_place forward here;
## these helpers change the world and inventory only through the authority
## they are given, so the one-gateway rule holds.


## A swing at cell `mc` with `tool_id` (quality `q`): validate, then hit the
## cell or cut its whole block.
static func swing_voxel(a: GameAuthority, pid: int, tool_id: String, q: float, mc: Vector3i) -> Dictionary:
	var world := a.world
	var m := world.get_micro(mc.x, mc.y, mc.z)
	if not VoxelDefs.solid(m):
		return a._fail(pid, "")
	if not a._in_reach(pid, GameAuthority.micro_center(mc)):
		return a._fail(pid, "Too far away.")
	if VoxelDefs.harvest_class(m) == VoxelDefs.CLASS_UNBREAKABLE:
		return a._fail(pid, "%s cannot be broken." % VoxelDefs.material_name(m))
	var b := GameAuthority.block_of(mc)
	var bm := world.get_block(b.x, b.y, b.z)
	var cutting := ToolDefs.can_cut(tool_id, bm)
	var swing := ToolDefs.swing_time(tool_id, bm if cutting else m, cutting, q)
	if swing <= 0.0:
		var tool_name := ToolDefs.label(tool_id).to_lower()
		match ToolDefs.action_for(m):
			"scoop":
				return a._fail(pid, "%s is loose: scoop it up by hand (hold E) or with a spade. A %s only breaks ground up." % [
					VoxelDefs.material_name(m), GameData.item(tool_id).get("name", tool_id).to_lower()])
			"break":
				return a._fail(pid, "%s is too hard to break with %s." % [VoxelDefs.material_name(m), tool_name])
		return a._fail(pid, "You can't dig %s with %s." % [VoxelDefs.material_name(m).to_lower(), tool_name])
	var too_hard := Mining.refuse(a, tool_id, mc, m, pid) if not cutting else ""
	if too_hard != "":
		return a._fail(pid, too_hard)   # the antler pick needs soft or fire-cracked rock
	if ToolDefs.action_for(m) == "scoop" and not cutting:
		var why := a._room_for(pid, VoxelDefs.cell_yield(m))
		if why != "":
			return a._fail_stop(pid, why)   # no room: holding on won't make any (T-0137)
	if not a._rate_ok(pid, swing):
		return {"ok": false, "reason": "rate"}
	var res := cut(a, pid, tool_id, b, bm) if cutting else hit_cell(a, pid, tool_id, mc, m)
	a._wear_held(pid, tool_id, m, res)
	return res


## One swing damages the aimed cell. When the damage reaches the toughness
## the cell's step completes: compact soil turns loose in place, stone turns
## to rubble in place, and a loose cell is collected as an item. Damage is
## stored on the cell (persists, saved).
static func hit_cell(a: GameAuthority, pid: int, tool_id: String, mc: Vector3i, m: int) -> Dictionary:
	var action := ToolDefs.action_for(m)
	var dmg := Mining.damage(a, Mining.profile(a, pid, tool_id, m), mc, m)   # a bronze pick on granite: slower
	var key := GameAuthority.work_key("cell", mc)
	var total: float = float(a.work.get(key, 0.0)) + dmg
	var tough: float = Mining.toughness(a, mc, m)   # fire-cracked rock is softer
	if total + 0.0001 < tough:
		a.work[key] = total
		return {"ok": true, "action": action, "material": m, "progress": total / tough, "removed": 0}
	a.work.erase(key)
	if action == "scoop":
		remove_cell(a, mc)
		a.give(pid, VoxelDefs.cell_yield(m), 1)   # room was checked before the swing
		if m == VoxelDefs.GRAVEL:
			Salvage.quarry(a, pid, mc, m)   # smooth stones for a sling, from a natural bed only (Weapons)
		return {"ok": true, "action": action, "material": m, "progress": 1.0, "removed": 1, "completed": true}
	var into: int = VoxelDefs.breaks_to(m)
	a.world.set_micro(mc.x, mc.y, mc.z, into)
	Mining.forget(a, mc)
	var root := Gathering.dig_root(a, pid, mc, m)
	var quarried := Salvage.quarry(a, pid, mc, m) if action == "break" else ""
	a.work.erase(GameAuthority.work_key("cut", GameAuthority.block_of(mc)))
	a.disturb(mc)
	return {"ok": true, "action": action, "material": m, "into": into, "progress": 1.0, "removed": 0,
		"completed": true, "root": root, "quarried": quarried}


## Remove a cell, then let granular material around it slump and items settle.
static func remove_cell(a: GameAuthority, mc: Vector3i) -> void:
	a.world.set_micro(mc.x, mc.y, mc.z, VoxelDefs.AIR)
	a.work.erase(GameAuthority.work_key("cut", GameAuthority.block_of(mc)))
	a.disturb(mc)
	Settling.items(a, GameAuthority.micro_center(mc))
	Mining.after_open(a, mc)   # a roof too wide for its rock caves in (Block, question 600)


## Full-block cut with a spade. Progress is stored on the block, so stopping
## and coming back keeps it (the world-workpiece rule).
static func cut(a: GameAuthority, pid: int, tool_id: String, b: Vector3i, bm: int) -> Dictionary:
	var needed := ToolDefs.cut_swings(tool_id, bm)
	var key := GameAuthority.work_key("cut", b)
	var done := int(a.work.get(key, 0)) + 1
	if done < needed:
		a.work[key] = done
		return {"ok": true, "action": "cut", "material": bm, "progress": float(done) / needed}
	a.work.erase(key)
	a.world.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	for ci in VoxelDefs.MICRO_CELLS:
		var c := VoxelDefs.cell_coords(ci)
		a.work.erase(GameAuthority.work_key("cell", b * 2 + c))
	for ci in VoxelDefs.MICRO_CELLS:
		a.disturb(b * 2 + VoxelDefs.cell_coords(ci))
	var item := ToolDefs.cut_yield(bm)
	var res := {"ok": true, "action": "cut", "material": bm, "progress": 1.0, "completed": true, "removed": 8}
	if a.give(pid, item, 1) == 0:
		# No room: the block is left lying in its hole.
		var at := Vector3(b) + Vector3(0.5, 0.0, 0.5)
		at.y = a.world.ground_height_at(at.x, at.z, at.y + 0.5)
		res["item_entity"] = a._spawn_item(Quality.make_stack(item, 1), at)
		a.feedback.emit(pid, "Cut out an intact %s, but you have no room for it: it's left in the hole." % ItemDefs.item_name(item).to_lower())
	Settling.items(a, Vector3(b) + Vector3(0.5, 0.5, 0.5))
	return res


## Is a player or a solid entity inside `box`? Returns "" or why it's blocked.
static func blocked_by_bodies(a: GameAuthority, box: AABB) -> String:
	for p in a.players.values():
		if (p as Dictionary).has("out"):
			continue   # a player who is out (one life) has no body there
		var pp: Vector3 = p["pos"]
		if box.intersects(AABB(pp - Vector3(0.3, 0, 0.3), Vector3(0.6, 1.75, 0.6))):
			return "You're standing there."
	for c in a.entities.colliders_near(box.get_center()):
		if box.intersects(c):
			return "Something is in the way."
	if not Storage.inside(a, box).is_empty():
		return "Storage is in the way: pick it up or move it first."
	return ""


## Intact cut block -> whole 1 m block of its cut material.
static func place_block(a: GameAuthority, pid: int, addr: String, item: String, target: Dictionary) -> Dictionary:
	var world := a.world
	var b := GameAuthority.block_of(target["micro"] + target["normal"])
	if not world.in_bounds_block(b.x, b.y, b.z):
		return a._fail(pid, "Out of bounds.")
	var cur := world.get_block(b.x, b.y, b.z)
	var sank := false
	if target.get("kind", "") == "water":
		# Aimed at water: the block sinks through it to the bed and puts the
		# water out of its way (Kyle, 2026-12-24).
		b = GameAuthority.block_of(target["micro"])
		while b.y > 0 and world.get_block(b.x, b.y - 1, b.z) in [VoxelDefs.AIR, VoxelDefs.WATER]:
			b.y -= 1
		cur = world.get_block(b.x, b.y, b.z)
		sank = true
	# A half-height step aimed at takes the block, set into it level with the
	# whole ground beside it (HalfSteps; Block, 2026-12-20).
	var set_in := not sank and HalfSteps.sets_in(world, target)
	if cur != VoxelDefs.AIR and cur != VoxelDefs.WATER and not set_in:
		return a._fail(pid, "An intact block needs a fully clear %s space." % Units.length(1.0, 0))
	var box := AABB(Vector3(b), Vector3.ONE)
	if set_in:
		box = AABB(Vector3(b) + Vector3(0, 0.5, 0), Vector3(1, 0.5, 1))   # only its upper half is open
	if not a._in_reach(pid, box.get_center()) and not (sank and a._in_reach(pid, GameAuthority.micro_center(target["micro"]))):
		return a._fail(pid, "Too far away.")
	var why := blocked_by_bodies(a, box)
	if why != "":
		return a._fail(pid, why)
	# Earth laid over open air (not water: dams) reaches only so far from a block that stands (Block,
	# question 105602). Only a placing is checked: an earth roof already there,
	# or ground dug out from under one, never falls (earth does not settle).
	var placed := ItemDefs.places_block(item)
	if not sank and not set_in and Shapes.hang_reach(placed) > 0 and world.get_block(b.x, b.y - 1, b.z) == VoxelDefs.AIR \
			and not Shapes.supported(world, b, placed):
		return a._fail(pid, Shapes.unsupported_why(world, b, placed, item))
	if not world.set_block(b.x, b.y, b.z, placed):
		return a._fail(pid, Shapes.WRITE_REFUSAL)
	Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	if set_in:
		for ci in VoxelDefs.MICRO_CELLS:
			a.disturb(b * 2 + VoxelDefs.cell_coords(ci))   # what reached down onto the step stands on whole ground now
	return {"ok": true, "action": "place", "block": b, "position": box.get_center(), "set_in": set_in}


## Loose item -> one 0.5 m cell of its loose/rubble form. It drops until it
## rests on something solid.
static func place_cell(a: GameAuthority, pid: int, addr: String, item: String, target: Dictionary) -> Dictionary:
	var world := a.world
	var c: Vector3i = target["micro"] + target["normal"]
	if target.get("kind", "") == "water":
		c = target["micro"]   # aimed at water: into the water cell itself
	var b := GameAuthority.block_of(c)
	if not world.in_bounds_block(b.x, b.y, b.z):
		return a._fail(pid, "Out of bounds.")
	var cur := world.get_micro(c.x, c.y, c.z)
	if cur != VoxelDefs.AIR and cur != VoxelDefs.WATER:
		return a._fail(pid, "That space is taken.")
	# It drops through air and sinks through water to the bed, and the water
	# makes way for it (Kyle, 2026-12-24: sand into the sea).
	while c.y > 0 and world.get_micro(c.x, c.y - 1, c.z) in [VoxelDefs.AIR, VoxelDefs.WATER]:
		c.y -= 1
	var center := GameAuthority.micro_center(c)
	if not a._in_reach(pid, center) and not a._in_reach(pid, GameAuthority.micro_center(target["micro"])):
		return a._fail(pid, "Too far away.")
	var why := blocked_by_bodies(a, AABB(Vector3(c) * 0.5, Vector3.ONE * 0.5))
	if why != "":
		return a._fail(pid, why)
	var slow := PoorBatch.hold_up(a, pid, Inventory.get_slot(a.inventory(pid), addr))
	if not slow.is_empty():
		return slow
	if not world.set_micro(c.x, c.y, c.z, ItemDefs.places_cell(item)):
		return a._fail(pid, Shapes.WRITE_REFUSAL)
	Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	a._settle_next[c] = true   # it may slump off a steep edge
	return {"ok": true, "action": "place", "cell": c, "position": center}
