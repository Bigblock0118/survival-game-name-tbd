extends RefCounted
## Smoke checks for water at its edges (asked for by Block, 2026-12-19):
## banks taper into the water on a half block, water is drawn against the
## open half of a half block and over a lowered surface below a step (no
## gaps in falls), and water flows into the open cells of half blocks and
## partly dug blocks. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- water edges: tapered banks, no gaps, water into partial blocks")
	var w: VoxelWorld = t.world
	_banks(t, w)
	_bank_slopes(t, w)
	_mesh(t, w)
	_flow(t, w)


## Running water's banks: the dry column beside the water mostly ends on a
## half block just over the water, so the bank steps down to it in halves.
static func _banks(t, w: VoxelWorld) -> void:
	var edges := 0
	var halves := 0
	var high := 0
	for z in range(8, w.size_blocks.z - 8, 3):
		for x in range(8, w.size_blocks.x - 8, 3):
			var s := w.water_surface(x, z)
			if s < 0 or w.flow_at(x, z).length() < 0.01:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var bx := x + d.x
				var bz := z + d.y
				if w.water_surface(bx, bz) >= 0 or w.gen_height(bx, bz) != s + 1:
					continue
				edges += 1
				if w.is_half_block(bx, s + 1, bz):
					halves += 1
				elif VoxelDefs.solid(w.get_block(bx, s + 1, bz)):
					high += 1
	t.check(edges > 50 and halves * 2 > edges,
		"river and stream banks end on a half block just over the water (%d of %d edge columns; %d whole)" % [halves, edges, high])


## Where the land beside a pond lies lower than its water, the bank falls
## away to meet the slope instead of standing level and ending in a sheer
## wall (asked for by Kyle, 2026-12-23).
static func _bank_slopes(t, w: VoxelWorld) -> void:
	t.check(is_equal_approx(WorldGenerator.bank_floor(10.0, 2.0), 10.0)
		and is_equal_approx(WorldGenerator.bank_floor(10.0, WorldGenerator.BANK_FLAT + 6.0), 10.0 - 6.0 * WorldGenerator.BANK_FALL),
		"a bank is level beside the water, then falls away at a steady slope")
	var ponds := 0
	var shelf := 0
	var walls := 0
	for r in w.gen.built_regions():
		for p: Vector4 in w.gen._ponds_of(r):
			ponds += 1
			var lev := int(p.w)
			var reach := int(p.z * 2.6) + 3
			for z in range(int(p.y) - reach, int(p.y) + reach):
				for x in range(int(p.x) - reach, int(p.x) + reach):
					if w.gen_height(x, z) != lev + 1 or w.water_surface(x, z) >= 0:
						continue
					shelf += 1
					for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var h2 := w.gen_height(x + d.x, z + d.y)
						# A drop of two blocks or more onto dry ground (a
						# few are cave fissures opening beside a pond).
						if h2 >= 0 and h2 <= lev - 1 and w.water_surface(x + d.x, z + d.y) < 0:
							walls += 1
	t.check(ponds > 10 and shelf > 1000 and walls * 100 < shelf,
		"the level ground beside ponds doesn't end in sheer walls (%d drops of 2 blocks or more off %d bank columns of %d ponds)" % [walls, shelf, ponds])


## The mesher closes the gaps: water faces where it meets a half block's open
## upper half, a side reaching down over the lowered surface of the water
## below a step, and water standing in cells drawn like water blocks.
static func _mesh(t, w: VoxelWorld) -> void:
	# A spot high in the air over the test map: nothing else is drawn there.
	var o := Vector3i(40, w.size_blocks.y - 12, 40)
	var keep := {}
	for dy in range(-1, 3):
		for dz in range(-1, 3):
			for dx in range(-1, 4):
				var b := o + Vector3i(dx, dy, dz)
				keep[b] = w.get_block_raw(b.x, b.y, b.z)
	w.set_block(o.x, o.y, o.z, VoxelDefs.WATER)
	w.set_block(o.x + 1, o.y, o.z, BlockRegistry.id("grass_half"))
	w.set_block(o.x, o.y, o.z + 1, VoxelDefs.WATER)
	w.set_block(o.x, o.y - 1, o.z + 2, VoxelDefs.WATER)   # a step down beyond it
	w.set_block(o.x + 2, o.y, o.z, VoxelDefs.LIMESTONE)
	w.set_micro((o.x + 2) * 2, o.y * 2, o.z * 2, VoxelDefs.WATER)   # one water cell in a dug block
	w.set_micro((o.x + 2) * 2, o.y * 2 + 1, o.z * 2, VoxelDefs.AIR)
	var cc := Vector3i(o.x >> 4, o.y >> 4, o.z >> 4)
	var res := ChunkMesher.build(w.snapshot_for_mesh(cc))
	var water: Array = res["water"]
	var vv: PackedVector3Array = water[Mesh.ARRAY_VERTEX] if not water.is_empty() else PackedVector3Array()
	var nn: PackedVector3Array = water[Mesh.ARRAY_NORMAL] if not water.is_empty() else PackedVector3Array()
	var l := Vector3(o.x & 15, o.y & 15, o.z & 15)
	var half_face := false
	var low_side := false
	var cell_top := false
	for i in range(0, vv.size(), 4):
		var lo := vv[i]
		var hi := vv[i]
		for k in 4:
			lo = lo.min(vv[i + k])
			hi = hi.max(vv[i + k])
		# +x side of the water block against the half block: its upper half.
		if nn[i].x > 0.9 and is_equal_approx(lo.x, l.x + 1.0) and lo.y >= l.y + 0.49 and lo.z >= l.z - 0.01 and hi.z <= l.z + 1.01:
			half_face = true
		# +z side of the second water block over the lower water: reaches below its block.
		if nn[i].z > 0.9 and is_equal_approx(lo.z, l.z + 2.0) and lo.y < l.y - 0.05:
			low_side = true
		# The water cell's top: a 0.5 m square, lowered under the open cell above.
		if nn[i].y > 0.9 and lo.x >= l.x + 1.99 and hi.x <= l.x + 2.51 and lo.y < l.y + 0.5 and lo.y > l.y + 0.3:
			cell_top = true
	t.check(half_face, "water beside a half block is drawn over its open upper half (no hole)")
	t.check(low_side, "a water side over a step down reaches the lowered surface below it (no seam)")
	t.check(cell_top, "water standing in a cell is drawn with a lowered half-metre top")
	for b in keep:
		w.set_block(b.x, b.y, b.z, int(keep[b]))
	w.take_edits()


## Water flows into the open part of a block: a half block's upper half
## beside water fills, so does a dug cell, never higher than the water.
static func _flow(t, w: VoxelWorld) -> void:
	var edge := Vector3i(-1, -1, -1)
	var out := Vector3i.ZERO
	var ring := false   # the water at the bank is the shallow ring (question 920): water only in its upper half
	for z in range(40, w.size_blocks.z - 40, 2):
		for x in range(20, w.size_blocks.x - 20, 2):
			var s := w.water_surface(x, z)
			if s < 0 or w.flow_at(x, z) != Vector2.ZERO or (w.get_block(x, s, z) != VoxelDefs.WATER and not w.is_wet_half(x, s, z)):
				continue
			for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
				var b: Vector3i = Vector3i(x, s, z) + d
				if VoxelDefs.solid(w.get_block(b.x, b.y, b.z)) and w.water_surface(b.x, b.z) < 0 \
						and (w.get_block(b.x, b.y + 1, b.z) == VoxelDefs.AIR or w.is_half_block(b.x, b.y + 1, b.z)):
					edge = Vector3i(x, s, z)
					out = d
					ring = w.is_wet_half(x, s, z)
					break
			if edge.x >= 0:
				break
		if edge.x >= 0:
			break
	t.check(edge.x >= 0, "found still water with a whole bank block at its level %s" % edge)
	if edge.x < 0:
		return
	var b := edge + out
	var above := b + Vector3i(0, 1, 0)
	var keep := w.get_block_raw(b.x, b.y, b.z)
	var keep_up := w.get_block_raw(above.x, above.y, above.z)
	# A half block at the water's level: its open upper half fills.
	w.set_block(b.x, b.y, b.z, BlockRegistry.id("grass_half"))
	var wet := WaterFlow.wet_cells(w, b)
	t.check(wet == 0xF0, "water will flow into a half block's open upper half beside it (cells %x)" % wet)
	WaterFlow.fill(w, b)
	t.check(w.get_micro(b.x * 2, b.y * 2 + 1, b.z * 2) == VoxelDefs.WATER and w.get_micro(b.x * 2 + 1, b.y * 2, b.z * 2 + 1) == VoxelDefs.GRASS,
		"the half block's upper cells are water now, its lower cells still ground")
	t.check(WaterFlow.wet_cells(w, above) == 0, "and water never rises above its level")
	# A dug block: one cell open beside the water (a lower cell beside deep
	# water, an upper one beside the shallow ring) fills only from the side.
	w.set_block(b.x, b.y, b.z, keep)
	w.set_micro(b.x * 2 + (1 if out.x < 0 else 0), b.y * 2 + (1 if ring else 0), b.z * 2 + (1 if out.z < 0 else 0), VoxelDefs.AIR)
	var dug := WaterFlow.wet_cells(w, b)
	t.check(dug != 0 and (dug & (0x0F if ring else 0xF0)) == 0, "a dug cell beside the water fills (cells %x)" % dug)
	w.set_block(b.x, b.y, b.z, keep)
	var far := b + out
	var keep_far := w.get_block_raw(far.x, far.y, far.z)
	w.set_micro(far.x * 2, far.y * 2 + 1, far.z * 2, VoxelDefs.AIR)
	t.check(WaterFlow.wet_cells(w, far) == 0, "a dug cell away from any water stays dry")
	w.set_block(far.x, far.y, far.z, keep_far)
	w.set_block(b.x, b.y, b.z, keep)
	w.set_block(above.x, above.y, above.z, keep_up)
	w.take_edits()
