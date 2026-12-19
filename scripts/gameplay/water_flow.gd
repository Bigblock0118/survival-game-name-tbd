class_name WaterFlow
extends RefCounted
## Water flows into holes (asked for by Block, first draft). An empty block
## beside water, or under it, fills with water a short game time later; the
## new water can then fill the next block, so a trench dug from the river
## floods along its length and a pit beside a pond fills up. Water never
## rises: it spreads sideways at its own level and falls into gaps below.
## Only ground the player opened up can fill (at or below the generator's
## surface), so water never climbs over a natural bank or spills down the
## small falls between river reaches. Every rivers and ponds still has an
## endless supply: nothing drains.
## Water flows cell by cell too (asked for by Block, 2026-12-19): the open
## cells of a partly dug block, or the open upper half of a half block,
## fill where water stands beside them at the same height or above them, so
## water reaches into half blocks and dug steps instead of stopping at them.
## State: `GameAuthority.flow` (block -> game hour it fills), saved.
## Numbers: data/survival.json "water" (fill_minutes, max_fills_per_step).

const SIDES: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]


## True when water would flow into block `b`: some of it is open (a whole
## empty block, a dug block's open cells, a half block's upper half), it was
## ground at generation, and water stands beside or above the open part.
static func feeds(world: VoxelWorld, b: Vector3i) -> bool:
	return wet_cells(world, b) != 0


## The cells of block `b` water would flow into, as a mask (bit = cell index
## x + z * 2 + y * 4): open cells with water beside them at the same height
## or over them, spreading through the block's other open cells the same
## way (never upward). 0 when water can't reach it.
static func wet_cells(world: VoxelWorld, b: Vector3i) -> int:
	var m := world.get_block(b.x, b.y, b.z)
	if m != VoxelDefs.AIR and m != VoxelDefs.SUBDIV:
		return 0
	if not world.in_map_xz(b.x, b.z):
		return 0
	if not world.has_column_data() or b.y > world.gen_height(b.x, b.z):
		return 0
	var open := 0
	if m == VoxelDefs.AIR:
		open = 0xFF
	else:
		for ci in 8:
			if world.get_micro(b.x * 2 + (ci & 1), b.y * 2 + (ci >> 2), b.z * 2 + ((ci >> 1) & 1)) == VoxelDefs.AIR:
				open |= 1 << ci
	if open == 0:
		return 0
	var wet := 0
	var grew := true
	while grew:
		grew = false
		for ci in 8:
			var bit := 1 << ci
			if (open & bit) == 0 or (wet & bit) != 0:
				continue
			var cx := ci & 1
			var cz := (ci >> 1) & 1
			var cy := ci >> 2
			var mx := b.x * 2 + cx
			var my := b.y * 2 + cy
			var mz := b.z * 2 + cz
			# Water over it: in this block's upper cell, or the block above.
			var fed := (cy == 0 and (wet & (1 << (ci + 4))) != 0) or world.get_micro(mx, my + 1, mz) == VoxelDefs.WATER
			if not fed:
				# Beside it at the same height: this block's other cell, or
				# the touching cell of the next block.
				fed = (wet & (1 << (ci ^ 1))) != 0 or (wet & (1 << (ci ^ 2))) != 0
				if not fed:
					var ox := mx + (1 if cx == 1 else -1)
					var oz := mz + (1 if cz == 1 else -1)
					fed = world.get_micro(ox, my, mz) == VoxelDefs.WATER or world.get_micro(mx, my, oz) == VoxelDefs.WATER
			if fed:
				wet |= bit
				grew = true
	return wet


## Look at every block edited since the last step (and its neighbours) and
## queue the ones water will flow into.
static func note_edits(a: GameAuthority) -> void:
	var due := a.clock.hours + float(GameData.survival_cfg("water")["fill_minutes"]) / 60.0
	var edits := a.world.take_edits()
	Dams.note(a, edits)   # dams across running water (Block chose real pools)
	for b in edits:
		_consider(a, b, due)
		_consider(a, b + Vector3i(0, -1, 0), due)
		for d in SIDES:
			_consider(a, b + d, due)


static func _consider(a: GameAuthority, b: Vector3i, due: float) -> void:
	if not a.flow.has(b) and feeds(a.world, b):
		a.flow[b] = due


## Fill the blocks whose time has come (a few per frame at most).
static func step(a: GameAuthority) -> void:
	note_edits(a)
	if a.flow.is_empty():
		return
	var now := a.clock.hours
	var cap := int(GameData.survival_cfg("water")["max_fills_per_step"])
	var n := 0
	for b in a.flow.keys():
		if float(a.flow[b]) > now:
			continue
		a.flow.erase(b)
		if fill(a.world, b):
			n += 1
			if n >= cap:
				break


## Let water into block `b` now: a whole empty block becomes water, a
## partly open one gets water in the cells it reaches. True when any filled.
static func fill(world: VoxelWorld, b: Vector3i) -> bool:
	var wet := wet_cells(world, b)
	if wet == 0:
		return false
	if wet == 0xFF and world.get_block(b.x, b.y, b.z) == VoxelDefs.AIR:
		return world.set_block(b.x, b.y, b.z, VoxelDefs.WATER)
	var changed := false
	for ci in 8:
		if (wet & (1 << ci)) != 0:
			changed = world.set_micro(b.x * 2 + (ci & 1), b.y * 2 + (ci >> 2), b.z * 2 + ((ci >> 1) & 1), VoxelDefs.WATER) or changed
	return changed


static func to_save(flow: Dictionary) -> Dictionary:
	return flow.duplicate()


static func from_save(d: Variant) -> Dictionary:
	if typeof(d) != TYPE_DICTIONARY:
		return {}
	return (d as Dictionary).duplicate()
