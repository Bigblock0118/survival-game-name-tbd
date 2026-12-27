extends RefCounted
## Smoke checks for slate belts and the ironstone bed (Block, 2026-12-27,
## questions 98201 (a) and 98202 (a); docs/roadmap/iron-ore-and-slate.md):
## winding slate belts where the shale beds are slate, one crossing the first
## map in every world, and a patchy red hematite bed in the shale that is
## brown limonite near the ground. Found by tests/step_finder.gd.


static func run(t) -> void:
	print("-- slate belts and the ironstone bed")
	var w: VoxelWorld = t.world
	var gen: WorldGenerator = w.gen
	var ids := Geology.ids()
	var shale := ids[1]
	var slate := ids[5]
	var hem := ids[6]
	var lim := ids[7]
	t.check(slate > 0 and hem > 0 and lim > 0 and slate != shale, "slate, hematite and limonite are blocks")

	# Every world has a slate belt crossing the first map, and belts are only
	# a share of the land.
	for sd in [gen.seed, 11, 2024, 777]:
		var nz := Geology.noises(sd)
		var in_belt := 0
		var n := 0
		for gx in range(8, Basins.FIRST, 16):
			for gz in range(8, Basins.FIRST, 16):
				n += 1
				if int(Geology.column(gx, gz, sd, nz[0], nz[1], nz[2]).w) & 1:
					in_belt += 1
		var share := float(in_belt) / float(n)
		t.check(share > 0.03 and share < 0.4, "seed %d: a slate belt crosses the first map, %.0f%% of it (between 3%% and 40%%)" % [sd, share * 100.0])

	# A belt is about 150 to 300 m wide: walk straight lines across the first
	# map and measure the runs of slate they cross.
	var nz0 := Geology.noises(gen.seed)
	var runs: Array[float] = []
	for line in 16:
		var z := 32 + line * 60
		var run := 0
		for x in range(-2000, 3000, 2):
			if int(Geology.column(x, z, gen.seed, nz0[0], nz0[1], nz0[2]).w) & 1:
				run += 2
			elif run > 0:
				if run >= 20:
					runs.append(float(run))
				run = 0
	runs.sort()
	var mid := runs[runs.size() / 2] if not runs.is_empty() else 0.0
	t.check(runs.size() >= 4 and mid > 100.0 and mid < 700.0,
		"slate belts cross the land in bands a few hundred metres wide (%d crossings, middle %.0f m along an east-west line)" % [runs.size(), mid])

	# The rock a column gives: shale turns slate in a belt; the ironstone bed
	# is hematite deep down and limonite within LIMONITE_DEPTH of the ground.
	var base := 20.0
	var bed_y := int(base) + Geology.IRON_FROM
	var deep_h := bed_y + 20
	var near_h := bed_y + Geology.LIMONITE_DEPTH - 1
	var shale_y := int(base) + Geology.IRON_FROM - 2
	t.check(Geology.rock(5, shale_y, 5, gen.seed, Vector4(base, 0.0, 0.0, 0.0), ids, deep_h) == shale
		and Geology.rock(5, shale_y, 5, gen.seed, Vector4(base, 0.0, 0.0, 1.0), ids, deep_h) == slate,
		"outside a belt the bed is shale; inside it, slate")
	t.check(Geology.rock(5, bed_y, 5, gen.seed, Vector4(base, 0.0, 0.0, 2.0), ids, deep_h) == hem
		and Geology.rock(5, bed_y, 5, gen.seed, Vector4(base, 0.0, 0.0, 3.0), ids, deep_h) == hem,
		"the ironstone bed is hematite deep in the shale and in the slate")
	t.check(Geology.rock(5, bed_y, 5, gen.seed, Vector4(base, 0.0, 0.0, 2.0), ids, near_h) == lim,
		"within %d blocks of the ground the bed is limonite" % Geology.LIMONITE_DEPTH)
	t.check(Geology.rock(5, bed_y, 5, gen.seed, Vector4(base, 0.0, 0.0, 0.0), ids, deep_h) == shale
		and Geology.rock(5, bed_y + 1, 5, gen.seed, Vector4(base, 0.0, 0.0, 2.0), ids, deep_h) == shale
		and Geology.rock(5, bed_y + 1, 5, gen.seed, Vector4(base, 0.0, 0.0, 4.0), ids, deep_h) == hem,
		"where the bed has thinned out there is none; it is one block thick, or two where the patch is strong")

	# In the generated world: find slate, hematite and limonite, and check a
	# filled column matches the generator.
	var got := {slate: 0, hem: 0, lim: 0}
	var match_col := Vector2i(-1, -1)
	for k in 1500:
		var x := int(WorldGenerator.hash3(k, 31, 0, 9) * (w.size_blocks.x - 2)) + 1
		var z := int(WorldGenerator.hash3(k, 32, 0, 9) * (w.size_blocks.z - 2)) + 1
		var bits := int(Geology.column(x, z, gen.seed, nz0[0], nz0[1], nz0[2]).w)
		if bits < 1:
			continue
		var h := w.gen_height(x, z)
		for y in range(1, h + 1):
			var b := gen.gen_block(x, y, z)
			if got.has(b):
				got[b] = int(got[b]) + 1
				if b == hem and match_col.x < 0 and w.in_map_xz(x, z):
					match_col = Vector2i(x, z)
	t.check(int(got[slate]) > 50 and int(got[hem]) > 5 and int(got[lim]) > 0,
		"the generated ground holds slate, hematite and limonite (%d, %d, %d blocks in the sample)" % [got[slate], got[hem], got[lim]])
	if match_col.x >= 0:
		var same := true
		var seen := false
		for y in range(1, w.gen_height(match_col.x, match_col.y) + 1):
			var raw := w.get_block_raw(match_col.x, y, match_col.y)
			if raw == hem:
				seen = true
			if raw != gen.gen_block(match_col.x, y, match_col.y):
				same = false
		t.check(same and seen, "a filled column through the ironstone bed matches the generator's rock (hematite there: %s)" % str(seen))

	# Breaking and collecting, slabs and hearths.
	var sr := BlockRegistry.id("slate_rubble")
	var hr := BlockRegistry.id("hematite_ore_rubble")
	var lr := BlockRegistry.id("limonite_ore_rubble")
	t.check(VoxelDefs.breaks_to(slate) == sr and VoxelDefs.breaks_to(hem) == hr and VoxelDefs.breaks_to(lim) == lr
		and VoxelDefs.harvest_class(slate) == VoxelDefs.CLASS_STONE and VoxelDefs.harvest_class(hem) == VoxelDefs.CLASS_STONE,
		"slate and the iron ores break with a hammerstone into their own rubble")
	t.check(ItemDefs.places_cell("slate_rubble") == sr and ItemDefs.places_cell("hematite_ore") == hr and ItemDefs.places_cell("limonite_ore") == lr,
		"their rubble is collected as slate rubble, hematite and limonite")
	t.check(str(GameData.item("slate_slab").get("quarried", {}).get("from", "")) == "slate"
		and float(GameData.item("slate_slab")["quarried"]["chance"]) > float(GameData.item("shale_slab")["quarried"]["chance"]),
		"slate splits off slabs, more often than shale")
	t.check(BrickHearths.is_paving(GameData.voxel_id("SLATE_PAVING")), "slate paving makes a hearth, like shale paving")
	t.check(BlockRegistry.id("slate_half") > 0 and BlockRegistry.id("hematite_ore_half") > 0 and BlockRegistry.id("limonite_ore_half") > 0,
		"slate and both ores have half blocks for the half-metre steps")
	var textured := true
	for b in [slate, hem, lim, sr, hr, lr, BlockRegistry.id("dry_stone_slate")]:
		textured = textured and BlockTextures.is_textured(b, 0) and BlockTextures.is_textured(b, 2)
	t.check(textured, "slate, the ores, their rubble and slate dry stone have textures")
	var modelled := true
	for it in ["hematite_ore", "limonite_ore", "slate_rubble", "slate_slab"]:
		modelled = modelled and VoxelItems.has_model(it)
	t.check(modelled, "the four new items have their voxel models on the ground")
