class_name StartCobbles
extends RefCounted
## A few hard cobbles by bare rock near where a new world starts, so the first
## hammerstone is always in reach (Block, 2026-12-28: "Make sure a few hard
## cobbles always lie near the start, close to bare rock"). The seed's own
## cobbles lie along streams, 20 to 30 m off at the nearest and one or two of
## them, among many soft ones. These are laid once, when a new world is made:
## not part of what the seed generates, so old saves and the generation golden
## are untouched. Where no bare rock shows within NEAR_M of the start (two of
## eight seeds tried: 33 and 43 m), a small granite boulder is set down there.

const COUNT := 3
const STONE := "granite"
const NEAR_M := 24     # bare rock further than this from the start gets a boulder instead
const CLIMB := 5       # the rock is at most this many blocks above or below the start
const SPREAD := 4      # blocks round the rock the cobbles lie within
const APART_M := 0.9   # between two of them


## Lay them for a new world starting at `spawn`; returns their entity ids.
static func lay(a: GameAuthority, spawn: Vector3) -> Array:
	var out := []
	var at := spots(a.world, a.entities, spawn)
	if at.is_empty():
		var rock := boulder(a.world, a.entities, spawn)
		if rock != Vector2i.MAX:
			at = _round(a.world, a.entities, rock, Vector2i(floori(spawn.x), floori(spawn.z)), floori(spawn.y - 0.01))
	for p in at:
		out.append(a._spawn_item(Gathering.stack_of("chert_nodule", STONE, "sound"), p))
	return out


## Where they go: beside the bare rock nearest the start that has room round
## it; [] when none within NEAR_M has.
static func spots(w: VoxelWorld, ents: EntityManager, spawn: Vector3) -> Array:
	var c := Vector2i(floori(spawn.x), floori(spawn.z))
	var level := floori(spawn.y - 0.01)
	var rocks: Array = []   # [squared distance, column]
	# Outward in bands, so the columns far from the start are read only when
	# nothing nearer has rock.
	for band in range(0, NEAR_M, 8):
		for dz in range(-band - 8, band + 9):
			for dx in range(-band - 8, band + 9):
				var d2 := dx * dx + dz * dz
				if d2 < band * band or d2 >= (band + 8) * (band + 8) or d2 > NEAR_M * NEAR_M:
					continue
				var col := c + Vector2i(dx, dz)
				if _bare_rock(w, col, level):
					rocks.append([d2, col])
		rocks.sort_custom(func(x, y): return x[0] < y[0])
		for r in rocks:
			var found := _round(w, ents, r[1], c, level)
			if found.size() >= COUNT:
				return found
		rocks.clear()
	return []


## A small granite boulder on clear ground a few metres from the start, three
## blocks in an L with its corner a block higher; its column, or Vector2i.MAX
## when no ground near the start is clear.
static func boulder(w: VoxelWorld, ents: EntityManager, spawn: Vector3) -> Vector2i:
	var c := Vector2i(floori(spawn.x), floori(spawn.z))
	var level := floori(spawn.y - 0.01)
	var shape := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]
	for r in range(7, NEAR_M):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var col := c + Vector2i(dx, dz)
				var y := w.surface_block_y(col.x, col.y)
				if absi(y - level) > 2 or not shape.all(func(d: Vector2i): return _clear_ground(w, ents, col + d, y)):
					continue
				var quiet := w.quiet_edits
				w.quiet_edits = true   # part of making the world: no water, dam or regrowth checks
				for d: Vector2i in shape:
					var x := col.x + d.x
					var z := col.y + d.y
					var half := w.is_half_block(x, y, z)
					w.set_block(x, y if half else y + 1, z, VoxelDefs.GRANITE)
					if d == Vector2i.ZERO:
						w.set_block(x, y + 1 if half else y + 2, z, VoxelDefs.GRANITE)
				w.quiet_edits = quiet
				return col
	return Vector2i.MAX


## Grass at height `y` with air above it and nothing standing on it.
static func _clear_ground(w: VoxelWorld, ents: EntityManager, col: Vector2i, y: int) -> bool:
	if w.surface_block_y(col.x, col.y) != y or w.ground_block(col.x, y, col.y) != VoxelDefs.GRASS:
		return false
	var p := Vector3(col.x + 0.5, y + 1.0, col.y + 0.5)
	for box in ents.colliders_near(p):
		if (box as AABB).grow(1.0).has_point(p + Vector3(0, 0.3, 0)):
			return false
	return ["item", "plant", "log"].all(func(t: String): return ents.near(p, 1.2, t).is_empty())


## A column whose ground shows solid rock: on top, or in a face a step down
## beside it, in the open air.
static func _bare_rock(w: VoxelWorld, col: Vector2i, level: int) -> bool:
	var y := w.surface_block_y(col.x, col.y)
	if absi(y - level) > CLIMB:
		return false
	var top := Vector3i(col.x * 2, y * 2 + (0 if w.is_half_block(col.x, y, col.y) else 1), col.y * 2)
	if StoneStriking.is_rock(w, top) and w.get_micro(top.x, top.y + 1, top.z) == VoxelDefs.AIR:
		return true
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var low := w.surface_block_y(col.x + d.x, col.y + d.y)
		for by in range(y - 1, maxi(low, y - 3), -1):
			var cell := Vector3i(col.x * 2 + (1 if d.x > 0 else 0), by * 2 + 1, col.y * 2 + (1 if d.y > 0 else 0))
			if StoneStriking.is_rock(w, cell) and w.get_micro(cell.x + d.x, cell.y, cell.z + d.y) == VoxelDefs.AIR:
				return true
	return false


## Up to COUNT dry, clear spots on the ground round `rock`, those toward the
## start first.
static func _round(w: VoxelWorld, ents: EntityManager, rock: Vector2i, start: Vector2i, level: int) -> Array:
	var cols: Array = []
	for dz in range(-SPREAD, SPREAD + 1):
		for dx in range(-SPREAD, SPREAD + 1):
			var col := rock + Vector2i(dx, dz)
			cols.append([Vector2(col - rock).length() + 0.25 * Vector2(col - start).length(), col])
	cols.sort_custom(func(x, y): return x[0] < y[0])
	var out := []
	for entry in cols:
		var col: Vector2i = entry[1]
		var y := w.surface_block_y(col.x, col.y)
		if absi(y - level) > CLIMB:
			continue
		var half := w.is_half_block(col.x, y, col.y)
		var p := Vector3(col.x + 0.5, y + (0.5 if half else 1.0), col.y + 0.5)
		var above := Vector3i(col.x * 2, floori(p.y * 2.0 + 0.01), col.y * 2)
		if w.get_micro(above.x, above.y, above.z) != VoxelDefs.AIR or w.get_micro(above.x, above.y + 1, above.z) != VoxelDefs.AIR:
			continue   # water, a plant's block or an overhang
		if out.any(func(q: Vector3): return q.distance_to(p) < APART_M):
			continue
		var blocked := false
		for box in ents.colliders_near(p):
			if (box as AABB).grow(0.3).has_point(p + Vector3(0, 0.3, 0)):
				blocked = true
				break
		if blocked:
			continue
		out.append(p)
		if out.size() >= COUNT:
			break
	return out
