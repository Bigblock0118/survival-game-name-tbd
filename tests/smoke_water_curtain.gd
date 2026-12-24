extends RefCounted
## Smoke checks for water pouring over a ledge (Kyle, 2026-12-23: the water
## at a step "is just hanging on there"): where water stands over a ledge of
## ground and the water beside it is lower, its side face carries on down
## the ledge to the lower surface instead of stopping short with the bed
## showing under it (ChunkMesher._curtain_cells, _curtain). Run from
## smoke_test.gd with `t` = the smoke test.

const AT := Vector3i(70, 100 + Basins.LIFT, 40)   # high in the air, inside one chunk


static func run(t) -> void:
	print("-- water pours down a ledge to the water below")
	var w: VoxelWorld = t.world
	var g := VoxelDefs.GRAVEL
	var wa := VoxelDefs.WATER
	# A whole water block on a ledge, the water beside it a block and a half
	# lower (a half block of gravel under it): the face must reach it.
	var spots := [
		[Vector3i(0, -3, 0), g], [Vector3i(0, -2, 0), g], [Vector3i(0, -1, 0), g], [Vector3i(0, 0, 0), wa],
		[Vector3i(1, -3, 0), g], [Vector3i(1, -2, 0), wa],
	]
	for s in spots:
		var b: Vector3i = AT + s[0]
		w.set_block(b.x, b.y, b.z, s[1])
	var lx := AT.x + 1 + ChunkMesher.CURTAIN_OFF
	t.check(_covered(w, AT, lx, float(AT.y), float(AT.y) - 1.0 - ChunkMesher.WATER_DROP),
		"water over a ledge pours down its face to the water a block below (no bed showing under it)")
	# The same over a half block of water: the lower water's top half empty.
	var low := AT + Vector3i(1, -2, 0)
	for c in 8:
		if c >= 4:
			w.set_micro(low.x * 2 + (c & 1), low.y * 2 + 1, low.z * 2 + ((c >> 1) & 1), VoxelDefs.AIR)
	t.check(_covered(w, AT, lx, float(AT.y), float(AT.y) - 1.5 - ChunkMesher.WATER_DROP),
		"down to a lower half block of water too")
	# Over dry ground below: no curtain (water doesn't drape down to dry land).
	w.set_block(low.x, low.y, low.z, g)
	t.check(not _covered(w, AT, lx, float(AT.y), float(AT.y) - 1.5),
		"no pouring face down to dry ground")
	for s in spots:
		var b: Vector3i = AT + s[0]
		w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)


## True when the chunk's water mesh has +x faces on the plane x = lx that
## run from top down to bottom (both rows of 0.5 m across the block).
static func _covered(w: VoxelWorld, at: Vector3i, lx: float, top: float, bottom: float) -> bool:
	var cc := Vector3i(at.x >> 4, at.y >> 4, at.z >> 4)
	var res := ChunkMesher.build(w.snapshot_for_mesh(cc))
	var arr: Array = res["water"]
	if arr.is_empty():
		return false
	var vv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var o := Vector3(cc * 16)
	var lo := INF
	var hi := -INF
	var zs := {}
	for v in vv:
		var p: Vector3 = v + o
		if absf(p.x - lx) > 0.001 or p.y > top + 0.001 or p.z < at.z - 0.001 or p.z > at.z + 1.001:
			continue
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
		zs[snappedf(p.z - at.z, 0.5)] = true
	return zs.size() == 3 and absf(hi - top) < 0.001 and absf(lo - bottom) < 0.001
