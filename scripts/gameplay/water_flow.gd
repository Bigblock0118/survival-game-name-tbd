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
## State: `GameAuthority.flow` (block -> game hour it fills), saved.
## Numbers: data/survival.json "water" (fill_minutes, max_fills_per_step).

const SIDES: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]


## True when water would flow into block `b`: it is empty, it was ground at
## generation, and water stands beside it or above it.
static func feeds(world: VoxelWorld, b: Vector3i) -> bool:
	if world.get_block(b.x, b.y, b.z) != VoxelDefs.AIR:
		return false
	if not world.in_map_xz(b.x, b.z):
		return false
	if not world.has_column_data() or b.y > world.gen_height(b.x, b.z):
		return false
	if world.get_block(b.x, b.y + 1, b.z) == VoxelDefs.WATER:
		return true
	for d in SIDES:
		var n := b + d
		if world.get_block(n.x, n.y, n.z) == VoxelDefs.WATER:
			return true
	return false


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
		if feeds(a.world, b):
			a.world.set_block(b.x, b.y, b.z, VoxelDefs.WATER)
			n += 1
			if n >= cap:
				break


static func to_save(flow: Dictionary) -> Dictionary:
	return flow.duplicate()


static func from_save(d: Variant) -> Dictionary:
	if typeof(d) != TYPE_DICTIONARY:
		return {}
	return (d as Dictionary).duplicate()
