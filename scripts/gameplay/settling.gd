class_name Settling
extends RefCounted
## Granular slumping (angle of repose) and items settling after an edit.
## Split out of GameAuthority (planned by Block, agreed by Kyle). The
## authority keeps the queue of cells to check (`_settle_next`) and forwards
## here; these helpers change the world only through the authority they are
## given, so the one-gateway rule holds.

## Slumping runs in waves so a collapse visibly cascades: each wave checks the
## cells queued by the previous one.
const WAVE_SECONDS := 0.06
const WAVE_BUDGET := 4000
const HORIZONTAL := [Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(-1, 0, 0), Vector3i(0, 0, -1)]


## Something changed at cell p: queue every cell whose stability could depend
## on it (p itself, the cell above, the 4 side cells, the 4 above those and
## shapes in the 4 below them: a rafter's top can rest on a block diagonally
## above it).
static func disturb(a: GameAuthority, p: Vector3i) -> void:
	a._settle_next[p] = true
	var up := p + Vector3i(0, 1, 0)
	var down := p - Vector3i(0, 1, 0)
	a._settle_next[up] = true
	for h in HORIZONTAL:
		a._settle_next[p - h] = true
		a._settle_next[up - h] = true
		var dh: Vector3i = down - h
		if a.world.is_shape_state(a.world.get_micro(dh.x, dh.y, dh.z)):
			a._settle_next[dh] = true


## Check every cell queued by the previous wave. Returns cells moved.
static func wave(a: GameAuthority) -> int:
	var batch: Array = a._settle_next.keys()
	a._settle_next = {}
	var moved := 0
	for i in batch.size():
		if i >= WAVE_BUDGET:
			a._settle_next[batch[i]] = true   # carry over
			continue
		if settle_cell(a, batch[i]):
			moved += 1
	return moved


## A granular cell falls straight down through air; if it rests on something
## but the drop beside it is deeper than its repose, it slides off that side
## and falls. Water counts as support for now.
static func settle_cell(a: GameAuthority, c: Vector3i) -> bool:
	var world := a.world
	var m := world.get_micro(c.x, c.y, c.z)
	if world.is_shape_state(m):
		return Shapes.settle(a, c)
	if not VoxelDefs.falls(m):
		return false
	var dest := c
	if world.get_micro(c.x, c.y - 1, c.z) != VoxelDefs.AIR:
		var repose: int = VoxelDefs.repose(m)
		var start := (c.x * 7 + c.y * 3 + c.z * 13) & 3   # varies the side tried first
		var found := false
		for k in 4:
			var n: Vector3i = c + HORIZONTAL[(start + k) & 3]
			if not world.in_bounds_block(n.x >> 1, n.y >> 1, n.z >> 1) or world.get_micro(n.x, n.y, n.z) != VoxelDefs.AIR:
				continue
			var steep := true
			for d in range(1, repose + 1):
				if world.get_micro(n.x, n.y - d, n.z) != VoxelDefs.AIR:
					steep = false
					break
			if steep:
				dest = n
				found = true
				break
		if not found:
			return false
	while dest.y > 0 and world.get_micro(dest.x, dest.y - 1, dest.z) == VoxelDefs.AIR:
		Crumb.n = 83
		dest.y -= 1
	world.set_micro(c.x, c.y, c.z, VoxelDefs.AIR)
	world.set_micro(dest.x, dest.y, dest.z, m)
	a.work.erase(GameAuthority.work_key("cell", c))
	a.work.erase(GameAuthority.work_key("cut", GameAuthority.block_of(c)))
	a.work.erase(GameAuthority.work_key("cut", GameAuthority.block_of(dest)))
	disturb(a, c)
	a._settle_next[dest] = true
	items(a, GameAuthority.micro_center(c))
	return true


## Items resting near an edit drop onto whatever is below them now.
static func items(a: GameAuthority, near: Vector3) -> void:
	for id in a.entities.items_near(near, 2.5):
		var e := a.entities.get_entity(id)
		var p: Vector3 = e["pos"]
		var y := a.world.ground_height_at(p.x, p.z, p.y + 0.1)
		if absf(y - p.y) > 0.001:
			e["pos"] = Vector3(p.x, y, p.z)
			a.entities.changed(id)
	Storage.settle(a, near)
