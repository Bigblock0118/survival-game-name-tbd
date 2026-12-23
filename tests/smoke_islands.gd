extends RefCounted
## Smoke checks for islands (asked for by Kyle, 2026-12-23: "add islands",
## so boats have a reason later): most sea basins hold one to three islands
## out in the open sea, placed by the seed, each a beach climbing to a low
## top, its shore well out from the mainland's. Own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test. Makes its own world.


static func run(t) -> void:
	print("-- islands: where they lie, their shore, their land")
	var seed: int = t.world.world_seed
	var sea_checks = load("res://tests/smoke_sea.gd")
	var seas := 0
	var with := 0
	var isles := 0
	var inside_ok := true
	var off_shore := true
	var closest := Vector4.ZERO
	var closest_d := INF
	for sd in [seed, 1, 777, 424242, 9001]:
		for bz in range(-6, 7):
			for bx in range(-6, 7):
				var b := Vector2i(bx, bz)
				var list := Basins.islands_of(b, sd)
				if Basins.is_sea(b, sd):
					seas += 1
					if not list.is_empty():
						with += 1
				elif not list.is_empty():
					inside_ok = false   # (land basins never have islands)
				for c in list:
					isles += 1
					if Basins.sea_dist_at(c.x, c.y, sd) <= 0.0 or Basins.isle_rise(Basins.seas_for(Rect2(c.x, c.y, 0.0, 0.0), sd), c.x, c.y) < 0.0:
						inside_ok = false
					if sea_checks.mainland_dist(c.x, c.y, sd) > -(c.z * (1.0 + Basins.ISLE_WOBBLE) + Basins.ISLE_SHORE):
						off_shore = false
					var dd := Vector2(c.x, c.y).length()
					if sd == seed and dd < closest_d:
						closest_d = dd
						closest = c
	t.check(seas > 0 and float(with) / seas > 0.6 and float(with) / seas < 0.95,
		"most sea basins hold islands (%d of %d, %d islands)" % [with, seas, isles])
	t.check(inside_ok, "each island's middle is land, and only sea basins have islands")
	t.check(off_shore, "every island's shore keeps well out from the mainland's")
	if closest_d == INF:
		t.check(false, "the test seed has an island to look at")
		return
	# The shore is the same whether a chunk column works it out or one place does.
	var worst := 0.0
	for i in 200:
		var ang := i * 0.61
		var rad := closest.z * (0.4 + float(i % 20) * 0.08)
		var x := closest.x + cos(ang) * rad
		var z := closest.y + sin(ang) * rad
		var rect := Rect2(floorf(x / 16.0) * 16.0, floorf(z / 16.0) * 16.0, 16.0, 16.0)
		worst = maxf(worst, absf(Basins.sea_dist(Basins.seas_for(rect, seed), x, z, seed) - Basins.sea_dist_at(x, z, seed)))
	t.check(worst < 0.01, "a chunk column and a single place agree on an island's shore (off by %.3f m at most)" % worst)
	# The generated land: dry and above the sea on the island, a beach round
	# it, sea all round it.
	var mid := Vector3(closest.x, 0.0, closest.y)
	var w := VoxelWorld.new()
	w.set_span(WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS + 2, WorldGenerator.SPAN_REGIONS + 2)
	w.generate(seed, true, [mid])
	w.ensure_regions_near([mid], closest.z * 1.4 + 60.0)
	var land := 0
	var land_wrong := 0
	var sand := 0
	var sea := 0
	var sea_wrong := 0
	var top_h := -1
	var reach := int(closest.z * 1.4 + 50.0)
	for dz in range(-reach, reach + 1, 2):
		for dx in range(-reach, reach + 1, 2):
			var x := floori(closest.x) + dx
			var z := floori(closest.y) + dz
			var d := Basins.sea_dist_at(x + 0.5, z + 0.5, seed)
			var water := w.water_surface(x, z)
			var h := w.gen_height(x, z)
			if d > 2.0:
				land += 1
				if water >= 0 or h < Basins.SEA_LEVEL + 1:
					land_wrong += 1
				if d < 8.0 and w.soil_at(x, z).x == VoxelDefs.SAND:
					sand += 1
				top_h = maxi(top_h, h)
			elif d < -2.0:
				sea += 1
				if water < Basins.SEA_LEVEL or h >= water:
					sea_wrong += 1
	t.check(land > 50 and land_wrong == 0, "an island is dry land above the sea (%d columns, %d wrong)" % [land, land_wrong])
	t.check(top_h > Basins.SEA_LEVEL + 1, "it rises from the shore to a top (%d m over the sea)" % (top_h - Basins.SEA_LEVEL))
	t.check(sand > 10, "a sand beach runs round it (%d columns)" % sand)
	t.check(sea > land and sea_wrong == 0, "the sea stands all round it (%d columns, %d wrong)" % [sea, sea_wrong])
	t.check(Sea.at(w, floori(closest.x), floori(closest.y)) == false and Sea.at(w, floori(closest.x + closest.z * 1.4 + 40.0), floori(closest.y)),
		"the island is not sea, and the water round it is")
	var jump := Sea.nearest_island(w, Vector2(closest.x + 900.0, closest.y))
	t.check(jump.x != INF and Basins.sea_dist_at(jump.x, jump.y, seed) > 0.0 and Basins.sea_dist_at(jump.x, jump.y, seed, false) < 0.0,
		"the F6 jump to the nearest island lands on an island's dry land")
	var to_shore := Sea.nearest_shore(w, Vector2(closest.x, closest.y))
	t.check(to_shore.x != INF and Basins.sea_dist_at(to_shore.x, to_shore.y, seed, false) > 0.0,
		"the jump to the nearest sea shore lands on the mainland, never an island")
	w.free()
