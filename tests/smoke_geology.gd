extends RefCounted
## Smoke checks for the rock under the soil (world generation phase 2, step
## 3; Block, Q36 and Q162): beds of granite, sandstone, shale and limestone,
## folded and faulted, with copper ore. Own file so parallel branches don't
## collide in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- world generation phase 2: folded and faulted rock, sandstone, shale, copper ore")
	var w: VoxelWorld = t.world
	var gen: WorldGenerator = w.gen
	var ids := Geology.ids()
	var sand := ids[0]
	var shale := ids[1]
	var ore := ids[2]
	t.check(sand >= 0 and shale >= 0 and ore >= 0 and sand < BlockRegistry.IDENTITY_MAX and ore < BlockRegistry.IDENTITY_MAX,
		"sandstone, shale and copper ore are blocks in every chunk's identity palette")
	# Beds keep their order upward in every column: granite, sandstone,
	# shale, limestone (ore and chert sit inside them), then in a coal basin
	# the coal measures over the limestone (shale, sandstone and coal;
	# question 100601).
	var rank := {VoxelDefs.GRANITE: 0, sand: 1, shale: 2, VoxelDefs.LIMESTONE: 3}
	var counts := {}
	var out_of_order := 0
	var ore_near := 0
	var ore_far := 0
	var near_cols := 0
	var far_cols := 0
	var noises := Geology.noises(gen.seed)
	var lo := 1e9
	var hi := -1e9
	for k in 900:
		var x := int(WorldGenerator.hash3(k, 11, 0, 5) * (w.size_blocks.x - 2)) + 1
		var z := int(WorldGenerator.hash3(k, 12, 0, 5) * (w.size_blocks.z - 2)) + 1
		if w.erratics.has(Vector2i(x, z)):
			continue   # a boulder is another rock set over the beds (MarkerStones)
		var beds := Geology.column(x, z, gen.seed, noises[0], noises[1])
		lo = minf(lo, beds.x)
		hi = maxf(hi, beds.x)
		var last := 0
		var h := w.gen_height(x, z)
		for y in range(1, h + 1):
			var b := gen.gen_block(x, y, z)
			counts[b] = int(counts.get(b, 0)) + 1
			if b == ore:
				if beds.y > 0.0:
					ore_near += 1
				else:
					ore_far += 1
			var r := int(rank.get(b, -1))
			if Geology.coal_in(beds) > 0.0 and y >= ceili(beds.x + Geology.LIMESTONE_FROM) and (b == sand or b == shale or b == ids[10]):
				r = 4
			if r >= 0:
				if r < last:
					out_of_order += 1
				last = maxi(last, r)
		if beds.y > 0.0:
			near_cols += 1
		else:
			far_cols += 1
	t.check(out_of_order == 0, "the rock beds keep their order upward in every column (%d out of order)" % out_of_order)
	t.check(int(counts.get(sand, 0)) > 100 and int(counts.get(shale, 0)) > 100 and int(counts.get(VoxelDefs.LIMESTONE, 0)) > 100
		and int(counts.get(VoxelDefs.GRANITE, 0)) > 100,
		"the ground holds granite, sandstone, shale and limestone (%d, %d, %d, %d)" % [counts.get(VoxelDefs.GRANITE, 0), counts.get(sand, 0), counts.get(shale, 0), counts.get(VoxelDefs.LIMESTONE, 0)])
	t.check(hi - lo >= Geology.FOLD_AMP * 1.5, "folds lift and drop the beds (their base runs from %d to %d)" % [int(lo), int(hi)])
	# Copper ore: in the sandstone and shale, far richer at faults.
	t.check(int(counts.get(ore, 0)) > 0, "copper ore lies in the rock (%d blocks in the sample)" % int(counts.get(ore, 0)))
	var dn := float(ore_near) / maxf(1.0, near_cols)
	var df := float(ore_far) / maxf(1.0, far_cols)
	t.check(near_cols > 0 and dn > df * 3.0, "copper ore is far richer along faults (%.2f vs %.2f a column)" % [dn, df])
	# The faults: each region's offsets the beds across its plane.
	var offsets := []
	for rz in 2:
		for rx in 2:
			var f := Geology.fault_of(rx, rz, gen.seed)
			var nx := -f[3]
			var nz := f[2]
			var a := Geology.column(int(f[0] + nx * 3.0), int(f[1] + nz * 3.0), gen.seed, noises[0], noises[1])
			var b := Geology.column(int(f[0] - nx * 3.0), int(f[1] - nz * 3.0), gen.seed, noises[0], noises[1])
			offsets.append(snappedf(a.x - b.x, 0.1))
	var stepped := true
	for o in offsets:
		if absf(float(o)) < float(Geology.FAULT_THROW[0]) * 0.7:
			stepped = false
	t.check(stepped, "each region's fault drops or lifts the beds on one side (%s blocks)" % str(offsets))
	var f00 := Geology.fault_of(0, 0, gen.seed)
	var far_col := Geology.column(int(f00[0] + Geology.FAULT_REACH + 20.0), int(f00[1]), gen.seed, noises[0], noises[1])
	t.check(far_col.y == 0.0, "a fault dies out within its reach")
	# Faults stay inside their region, so a column needs only its own region's.
	var inside := true
	for rz in 3:
		for rx in 3:
			var f := Geology.fault_of(rx, rz, gen.seed)
			if f[0] - Geology.FAULT_REACH < rx * Geology.REGION or f[0] + Geology.FAULT_REACH > (rx + 1) * Geology.REGION \
					or f[1] - Geology.FAULT_REACH < rz * Geology.REGION or f[1] + Geology.FAULT_REACH > (rz + 1) * Geology.REGION:
				inside = false
	t.check(inside, "every fault's reach stays inside its 512 m region")
	# Digging: each new rock breaks to its own rubble, ore to copper ore.
	var sr := BlockRegistry.id("sandstone_rubble")
	var hr := BlockRegistry.id("shale_rubble")
	var orr := BlockRegistry.id("copper_ore_rubble")
	t.check(VoxelDefs.breaks_to(sand) == sr and VoxelDefs.breaks_to(shale) == hr and VoxelDefs.breaks_to(ore) == orr
		and VoxelDefs.harvest_class(sand) == VoxelDefs.CLASS_STONE and VoxelDefs.harvest_class(ore) == VoxelDefs.CLASS_STONE,
		"sandstone, shale and copper ore break with a hammerstone into their own rubble")
	t.check(ItemDefs.places_cell("sandstone_rubble") == sr and ItemDefs.places_cell("shale_rubble") == hr and ItemDefs.places_cell("copper_ore") == orr,
		"their rubble is collected as sandstone rubble, shale rubble and copper ore")
	t.check(BlockTextures.is_textured(sand, 0) and BlockTextures.is_textured(shale, 2) and BlockTextures.is_textured(ore, 0)
		and BlockTextures.is_textured(sr, 0) and BlockTextures.is_textured(orr, 0),
		"the new rocks and their rubble have textures")
	# A filled chunk matches the generator's rock.
	var x0 := int(f00[0])
	var z0 := int(f00[1])
	var same := true
	for y in range(1, w.gen_height(x0, z0) + 1):
		if w.get_block_raw(x0, y, z0) != gen.gen_block(x0, y, z0):
			same = false
	t.check(same, "filled blocks at a fault match the generator's rock")
