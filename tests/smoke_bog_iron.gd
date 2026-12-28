extends RefCounted
## Smoke checks for bog iron (Block, 2026-12-27, "Its own bog iron ore" on a
## card; Kyle's question 3105 (a); docs/roadmap/iron-ore-and-slate.md): in some
## of a fen's bare peat hollows a block of bog iron lies under the three blocks
## of peat, a hard crust that a bronze pick breaks into loose nodules, collected
## as bog iron.
## Found by tests/step_finder.gd.


static func run(t) -> void:
	print("-- bog iron under the fen's peat")
	var bog := BlockRegistry.id("bog_iron")
	var loose := BlockRegistry.id("loose_bog_iron")
	var peat := BlockRegistry.id("peat")
	t.check(bog > 0 and loose > 0, "bog iron and loose bog iron are blocks")
	t.check(VoxelDefs.breaks_to(bog) == loose and VoxelDefs.harvest_class(bog) == VoxelDefs.CLASS_STONE and IronGate.is_ore(bog),
		"bog iron is a hard crust broken with a bronze pick into loose bog iron (Block, 2026-12-28, question 107101)")
	t.check(ItemDefs.places_cell("bog_iron_ore") == loose and str(GameData.item("bog_iron_ore").get("category", "")) == "bulk",
		"loose bog iron is collected as the bog iron item, a bulk ore")
	t.check(str(GameData.item("bog_iron_ore").get("material", "")) == "bog_iron" and not GameData.material("bog_iron").is_empty(),
		"bog iron is its own material")
	t.check(BlockTextures.is_textured(bog, 0) and BlockTextures.is_textured(bog, 2) and BlockTextures.is_textured(loose, 0),
		"bog iron and loose bog iron have textures")
	t.check(VoxelItems.has_model("bog_iron_ore") and VoxelItems.has_model("roasted_bog_iron"), "bog iron and roasted bog iron have their voxel models on the ground")
	# The bloomery takes it: leaner than limonite raw and roasted, and roasting helps (question 98703 (a)).
	t.check(Bloomery.is_ore("bog_iron_ore") and Bloomery.is_ore("roasted_bog_iron"), "the bloomery takes bog iron, raw or roasted")
	t.check(Bloomery.charge_kg("bog_iron_ore") > 0.0 and Bloomery.charge_kg("bog_iron_ore") < Bloomery.charge_kg("limonite_ore")
		and Bloomery.charge_kg("roasted_bog_iron") > Bloomery.charge_kg("bog_iron_ore") and Bloomery.charge_kg("roasted_bog_iron") < Bloomery.charge_kg("roasted_limonite"),
		"bog iron is a leaner charge than limonite, and roasting it gives more iron")
	t.check(OreRoasting.into("bog_iron_ore") == "roasted_bog_iron", "bog iron roasts in an open fire into roasted bog iron")
	# The nearest fen to the start in the test world, made in a world of its own.
	var sd: int = t.world.world_seed
	var pick := Vector2i.ZERO
	var pick_d := INF
	for by in range(-4, 5):
		for bx in range(-4, 5):
			var b := Vector2i(bx, by)
			if Fens.of_basin(b, sd).is_empty():
				continue
			var l := Basins.lake(b, sd)
			var d := Vector2(l.x, l.y).length()
			if d < pick_d:
				pick_d = d
				pick = b
	t.check(pick_d < INF, "the test world has a fen to look in")
	if pick_d == INF:
		return
	var f := Fens.of_basin(pick, sd)
	var l := Basins.lake(pick, sd)
	var w := VoxelWorld.new()
	w.set_span(16, 16, 16, 16)
	w.generate(sd, true, [Vector3(l.x, 0, l.y)])
	var gen := w.gen
	var reach := int(l.z * (1.0 + WorldGenerator.LAKE_LOBE) + Fens.reach(f))
	var hollows := 0
	var iron := 0
	var bad := 0
	var cols: Array[Vector2i] = []
	for dz in range(-reach, reach + 1, 2):
		for dx in range(-reach, reach + 1, 2):
			var x := floori(l.x) + dx
			var z := floori(l.y) + dz
			if not w.in_map_xz(x, z):
				continue
			var y := gen._surface(x, z)
			if gen.gen_ground(x, y, z) != peat:
				continue
			hollows += 1
			var under := gen.gen_block(x, y - 3, z)
			if under == bog:
				iron += 1
				cols.append(Vector2i(x, z))
				if gen.gen_block(x, y - 1, z) != peat or gen.gen_block(x, y - 2, z) != peat or gen.gen_block(x, y - 4, z) == bog:
					bad += 1
			elif under != peat and gen.gen_block(x, y - 1, z) == bog:
				bad += 1
	print("   fen of basin %s: %d peat hollow columns, %d with bog iron under them" % [str(pick), hollows, iron])
	t.check(hollows > 30, "the fen has bare peat hollows (%d columns)" % hollows)
	t.check(iron > hollows * 0.15 and iron < hollows * 0.85, "bog iron lies under some of them, in patches (%d of %d)" % [iron, hollows])
	t.check(bad == 0, "always one block of bog iron under three of peat (%d wrong)" % bad)
	# The same block whichever way it is read: the filled chunk and the generator's answer.
	var same := 0
	var n := mini(30, cols.size())
	for i in n:
		var c := cols[i * cols.size() / n]
		var y := gen._surface(c.x, c.y)
		if w.get_block(c.x, y - 3, c.y) == bog and w.get_block(c.x, y - 1, c.y) == peat:
			same += 1
	t.check(n > 0 and same == n, "filled chunks hold the same bog iron under the peat (%d of %d)" % [same, n])
	# Nowhere else: no bog iron on the surface or under the moor's peat in the first map.
	var stray := 0
	var g0: WorldGenerator = t.world.gen
	for z in range(0, 1024, 16):
		for x in range(0, 1024, 16):
			var y := g0._surface(x, z)
			for k in 5:
				if g0.gen_block(x, y - k, z) == bog:
					stray += 1
	t.check(stray == 0, "no bog iron in the first map, which has no fen (%d)" % stray)
