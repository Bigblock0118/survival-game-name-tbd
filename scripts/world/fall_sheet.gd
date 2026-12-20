class_name FallSheet
extends RefCounted
## A waterfall over a slanting lip drawn as one smooth slanted sheet (Block,
## 2026-12-20, question 921: his exception to the blocky look). The world's
## water is blocks, so where a river crosses a fall's lip at a slant to the
## grid the water standing to the fall's top just past the lip (the curtain,
## `WorldGenerator._column_data`) ends in a staircase. `note` finds the
## corners of that staircase when a fall is laid out and works out where each
## goes on one straight line across the river; the chunk mesher (`apply`, on
## its worker thread) moves the water's vertices at those corners there, so the
## curtain's stepped faces become one flat sheet and its top meets it in a
## straight edge. Only the water mesh moves: blocks, saves and every system
## that reads water stay as they are.
##
## Kept per chunk column in `VoxelWorld.fall_sheet` ({Vector2i column:
## {Vector2i corner: Vector4(x, z, dir.x, dir.z)}}), rebuilt with the falls
## from the world seed, so nothing is saved.

## Past the lip the water stands to the fall's top this far (column centres,
## metres along the river; `WorldGenerator`'s curtain test).
const CURTAIN_M := 1.0
## A fall this close to the grid's axes is already a flat sheet.
const AXIS_SLACK := 0.1
## Corners this close to a bank (metres in from the channel's half width)
## stay put, so the sheet meets the banks beside it without a gap.
const BANK_KEEP := 0.5


## The corners to move for a fall at `mid` (its lip's middle) running `dir`
## (downstream, unit) in a channel `hw` metres half wide:
## {Vector2i corner: Vector2 new xz}. Empty for a fall square to the grid.
static func corners(mid: Vector2, dir: Vector2, hw: float) -> Dictionary:
	var out := {}
	if minf(absf(dir.x), absf(dir.y)) < AXIS_SLACK:
		return out
	var across := Vector2(-dir.y, dir.x)
	var reach := hw + 2.0
	var x0 := floori(mid.x - reach)
	var x1 := ceili(mid.x + reach)
	var z0 := floori(mid.y - reach)
	var z1 := ceili(mid.y + reach)
	var found: Array[Vector2i] = []
	var s_sum := 0.0
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var v := Vector2(x, z)
			if absf((v - mid).dot(across)) > hw - BANK_KEEP:
				continue
			var up := 0
			for k in 4:
				var c := v + Vector2(0.5 if (k & 1) == 1 else -0.5, 0.5 if (k & 2) == 2 else -0.5)
				if (c - mid).dot(dir) <= CURTAIN_M:
					up += 1
			if up == 0 or up == 4:
				continue
			found.append(Vector2i(x, z))
			s_sum += (v - mid).dot(dir)
	if found.is_empty():
		return out
	var s0 := s_sum / found.size()
	for c in found:
		var v := Vector2(c)
		out[c] = v + dir * (s0 - (v - mid).dot(dir))
	return out


## Note a fall's sheet in `world.fall_sheet`, by the chunk columns its corners
## touch (a corner on a chunk's edge goes in both).
static func note(world: VoxelWorld, mid: Vector2, dir: Vector2, hw: float) -> void:
	var cs := corners(mid, dir, hw)
	for c in cs:
		var to: Vector2 = cs[c]
		var rec := Vector4(to.x, to.y, dir.x, dir.y)
		for dz in [0, -1]:
			for dx in [0, -1]:
				var col := Vector2i((c.x + dx) >> 4, (c.y + dz) >> 4)
				if not world.fall_sheet.has(col):
					world.fall_sheet[col] = {}
				(world.fall_sheet[col] as Dictionary)[c] = rec


## The sheet corners for chunk column (cx, cz), for the mesher's snapshot (a
## copy: the worker thread must not read a dictionary the main thread adds to).
static func for_column(world: VoxelWorld, cx: int, cz: int) -> Dictionary:
	var d = world.fall_sheet.get(Vector2i(cx, cz))
	return {} if d == null else (d as Dictionary).duplicate()


## Move the water vertices at the sheet's corners (chunk-local `wv`, chunk
## origin wx0, wz0); a vertex halfway along an edge between two moved corners
## (a 0.5 m water cell's) goes halfway between them. A side face that moved
## faces along the river (up or down it, as it faced before). Static, for the
## mesher's worker thread.
static func apply(wv: PackedVector3Array, wn: PackedVector3Array, sheet: Dictionary, wx0: int, wz0: int) -> void:
	if sheet.is_empty():
		return
	for k in wv.size():
		var v := wv[k]
		var wx := v.x + wx0
		var wz := v.z + wz0
		var fx := floorf(wx + 0.001)
		var fz := floorf(wz + 0.001)
		var hx := absf(wx - fx) > 0.25
		var hz := absf(wz - fz) > 0.25
		if hx and hz:
			continue
		var to = null
		if not hx and not hz:
			to = sheet.get(Vector2i(int(fx), int(fz)))
		else:
			var a = sheet.get(Vector2i(int(fx), int(fz)))
			var b = sheet.get(Vector2i(int(fx) + (1 if hx else 0), int(fz) + (1 if hz else 0)))
			if a != null and b != null:
				to = ((a as Vector4) + (b as Vector4)) * 0.5
		if to == null:
			continue
		var r: Vector4 = to
		wv[k] = Vector3(r.x - wx0, v.y, r.y - wz0)
		var n := wn[k]
		if absf(n.y) < 0.5:
			var d := Vector3(r.z, 0.0, r.w).normalized()
			wn[k] = d if n.dot(d) >= 0.0 else -d
