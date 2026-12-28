extends RefCounted
## Smoke checks for chalk and its flint bands (Block, 2026-12-27, questions
## 98601 to 98603; docs/roadmap/chalk-and-flint.md): chalk belts in the upper
## limestone beds, a band of flint in every few blocks of chalk, chalk rubble
## burned to lime or ground to a white powder. Own file; run from smoke_test.gd.


static func run(t) -> void:
	print("-- chalk downs and flint bands")
	var w: VoxelWorld = t.world
	var gen: WorldGenerator = w.gen
	var ids := Geology.ids()
	var chalk := ids[8]
	var band := ids[9]
	t.check(chalk == BlockRegistry.id("chalk") and band == BlockRegistry.id("flint_band") and chalk > 0 and band > 0,
		"chalk and flint_band are blocks (states %d and %d)" % [chalk, band])
	var halves_ok := true
	for pair in [["chalk", "chalk_half"], ["flint_band", "flint_band_half"]]:
		var h := BlockRegistry.id(str(pair[1]))
		halves_ok = halves_ok and h > 0 and gen._half_variant[BlockRegistry.id(str(pair[0]))] == h
	t.check(halves_ok, "chalk and the flint band have half blocks for the half-metre steps")
	var tabs := BlockRegistry.tables()
	t.check(int(tabs["breaks_to"][chalk]) == BlockRegistry.id("chalk_rubble") and int(tabs["breaks_to"][band]) == BlockRegistry.id("chalk_rubble"),
		"chalk and the flint band break to chalk rubble")
	t.check(float(tabs["toughness"][chalk]) < float(tabs["toughness"][VoxelDefs.LIMESTONE]),
		"chalk is softer than limestone")

	# Belts: a share of the first map is chalk, never over a volcanic field or a moor.
	var noises := Geology.noises(gen.seed)
	var tot := 0
	var in_chalk := 0
	for k in 2000:
		var x := int(WorldGenerator.hash3(k, 21, 0, 5) * 1000.0) + 10
		var z := int(WorldGenerator.hash3(k, 22, 0, 5) * 1000.0) + 10
		tot += 1
		if Geology.chalk(x, z, gen.seed, noises[0], noises[1]) > 0.0:
			in_chalk += 1
	t.check(in_chalk > tot / 20 and in_chalk < tot / 2, "chalk belts cover a good share of the first map (%d of %d columns)" % [in_chalk, tot])

	# The rock itself: chalk where a belt is over limestone, flint bands in it, nothing above or below the beds.
	var chalk_n := 0
	var band_n := 0
	var lime_n := 0
	var below_ok := true
	var spacing_ok := true
	var cols := 0
	for k in 3000:
		var x := int(WorldGenerator.hash3(k, 23, 0, 5) * 1000.0) + 10
		var z := int(WorldGenerator.hash3(k, 24, 0, 5) * 1000.0) + 10
		var ch := Geology.chalk(x, z, gen.seed, noises[0], noises[1])
		if ch <= 0.0:
			continue
		var beds := Geology.column(x, z, gen.seed, noises[0], noises[1])
		if beds.z != 0.0:
			continue
		cols += 1
		var h := w.gen_height(x, z)
		var last_band := -100
		for y in range(maxi(1, int(beds.x) - 4), h + 1):
			var b := gen.gen_block(x, y, z)
			var s := float(y) - beds.x
			if b == chalk:
				chalk_n += 1
				if s < Geology.LIMESTONE_FROM:
					below_ok = false
			elif b == band:
				band_n += 1
				if s < Geology.LIMESTONE_FROM:
					below_ok = false
				if y - last_band < 2:
					spacing_ok = false
				last_band = y
			elif b == VoxelDefs.LIMESTONE and s >= Geology.LIMESTONE_FROM and y < h:
				lime_n += 1
	t.check(chalk_n > 200 and band_n > 20, "chalk belts hold chalk and flint bands (%d chalk, %d band blocks in %d columns)" % [chalk_n, band_n, cols])
	t.check(lime_n == 0, "the upper beds in a chalk belt are chalk, not limestone (%d limestone blocks left under the ground)" % lime_n)
	t.check(below_ok, "chalk lies only in the upper limestone beds")
	t.check(spacing_ok, "flint bands are one block thick with chalk between")
	t.check(band_n * 4 < chalk_n, "flint bands are a minority of the chalk (%d of %d)" % [band_n, chalk_n + band_n])

	# Bands wander and break up (Block, 2026-12-28: level dotted rows looked like a domino): across a
	# face the first band sits at several heights, and it is neither one solid run nor all gaps.
	var heights := {}
	var filled := 0
	var cells := 0
	for xx in 60:
		var found := -1
		for kk in range(0, 6):
			if Geology.chalk_rock(3000 + xx, 0, 4000, 99, kk, ids) == band:
				found = kk
				break
		cells += 1
		if found >= 0:
			filled += 1
			heights[found] = true
	t.check(heights.size() >= 3, "a flint band rises and falls along a face (%d heights over 60 blocks)" % heights.size())
	t.check(filled > cells / 4 and filled < cells * 9 / 10, "a flint band is patchy along a face (%d of %d columns hold it)" % [filled, cells])

	# Flint from the bands and from plain chalk, more than limestone gives; the rubble's uses.
	var chances := {}
	for qd: Dictionary in Salvage.quarry_entries(GameData.item("chert_nodule")):
		chances[str(qd.get("from", ""))] = float(qd.get("chance", 0.0))
	t.check(chances.get("flint_band", 0.0) > 0.4 and chances.get("chalk", 0.0) > chances.get("limestone", 0.0)
		and chances.get("flint_band", 0.0) > chances.get("chalk", 0.0),
		"flint bands free flint far more often than plain chalk, and plain chalk more than limestone")
	t.check(Kiln.is_lime("chalk_rubble") and Kiln.is_lime("limestone_rubble") and not Kiln.is_lime("clay"),
		"chalk rubble burns to lime in the kiln like limestone")
	t.check(Mortars.grinds("chalk_rubble") and str(GameData.item("chalk_rubble")["grinds_into"]) == "chalk_powder",
		"chalk rubble grinds in the mortar to chalk powder")
	t.check(Paint.water_of("white_water_paint").has("fade_days") and not Paint.paint_cfg("white_paint").is_empty(),
		"chalk powder makes white water paint and white fat paint")
	t.check(str(GameData.item("chalk_powder")["water_paint"]["makes"]) == "white_water_paint"
		and GameData.recipes().has("white_paint") and GameData.recipes().has("limewash_chalk"),
		"white paint and the chalk limewash have recipes")
