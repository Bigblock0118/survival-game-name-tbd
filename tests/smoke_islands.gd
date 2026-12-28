extends RefCounted
## Smoke checks for islands (asked for by Kyle, 2026-12-23: "add islands",
## so boats have a reason later): most sea basins hold several islands of mixed sizes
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
	var small := 0
	var large := 0
	var apart := true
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
				for k in list.size():
					for k2 in range(k + 1, list.size()):
						var o := list[k2]
						if Vector2(list[k].x, list[k].y).distance_to(Vector2(o.x, o.y)) < (list[k].z + o.z) * (1.0 + Basins.ISLE_WOBBLE) + Basins.ISLE_GAP - 0.01:
							apart = false
				for c in list:
					isles += 1
					if c.z < Basins.ISLE_SMALL_HI:
						small += 1
					elif c.z >= Basins.ISLE_BIG_LO:
						large += 1
					if Basins.sea_dist_at(c.x, c.y, sd) <= 0.0 or Basins.isle_rise(Basins.seas_for(Rect2(c.x, c.y, 0.0, 0.0), sd), c.x, c.y) < 0.0:
						inside_ok = false
					if sea_checks.mainland_dist(c.x, c.y, sd) > -(c.z * (1.0 + Basins.ISLE_WOBBLE) + Basins.ISLE_SHORE):
						off_shore = false
					var dd := Vector2(c.x, c.y).length()
					if sd == seed and dd < closest_d:
						closest_d = dd
						closest = c
	t.check(seas > 0 and float(with) / seas > 0.85,
		"nearly every sea basin holds islands (%d of %d, %d islands)" % [with, seas, isles])
	# A mix of sizes (Block, question 3511: "we need more larger and smaller
	# islands"): many small ones, a large one in a good share of the basins.
	t.check(small * 4 > isles and large * 5 > seas,
		"islands come in a mix of sizes (%d small, %d large of %d, in %d sea basins)" % [small, large, isles, seas])
	t.check(apart, "no two islands of a basin crowd each other")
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
	# Its beach lies level (Kyle, 2026-12-23: steps up a sloping beach threw
	# zigzag shadows at low sun): no rise within the beach strip, a rise behind.
	var cseas := PackedVector4Array([closest])
	var strip := minf(Basins.ISLE_BEACH, closest.z * Basins.ISLE_BEACH_SHARE)
	var level := true
	var beach_pts := 0
	var climbs := false
	for i in 400:
		var ang2 := i * 0.37
		var rad2 := closest.z * (0.2 + float(i % 40) * 0.03)
		var x2 := closest.x + cos(ang2) * rad2
		var z2 := closest.y + sin(ang2) * rad2
		var d2 := Basins.isle_inside(closest, x2, z2)
		var rise2 := Basins.isle_rise(cseas, x2, z2)
		if d2 > 0.0 and d2 <= strip:
			beach_pts += 1
			if rise2 != 0.0:
				level = false
		elif d2 > strip + 4.0 and rise2 > 0.0:
			climbs = true
	t.check(beach_pts > 10 and level, "an island's beach strip lies level (%d places within %.0f m of its shore)" % [beach_pts, strip])
	t.check(climbs, "and the island climbs behind its beach")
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
				# A rock shelf on a rocky island shore lies at the sea's level, as on the mainland (TidePools).
				if TidePools.shelf(x + 0.5, z + 0.5, seed, d):
					continue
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
	_memo(t, seed)
	_shoals(t, seed)
	_skerries(t, seed)


## The main thread keeps each basin's islands and shoals once worked out
## (Basins._memo_get; Kyle's all-pull-requests save, 2026-12-25: Sea.at cost
## 0.2 to 0.3 ms a call): the kept answers are the ones worked out afresh, and
## looking them up costs far less than working them out.
static func _memo(t, seed: int) -> void:
	var sb := Basins._near_sea(seed)
	var same := true
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var b := sb + Vector2i(dx, dz)
			Basins.islands_of(b, seed)
			Basins.shoals_of(b, seed)
			Basins.skerries_of(b, seed)
			same = same and Basins.skerries_of(b, seed) == Basins._skerries_of(b, seed) and Basins.islands_of(b, seed) == Basins._islands_of(b, seed) \
				and Basins.shoals_of(b, seed) == Basins._shoals_of(b, seed)
	t.check(same, "a basin's kept islands, shoals and skerries are the ones worked out afresh")
	var n := 300
	var t0 := Time.get_ticks_usec()
	for i in n:
		Basins.islands_of(sb, seed)
		Basins.shoals_of(sb, seed)
	var kept := float(Time.get_ticks_usec() - t0) / n
	t0 = Time.get_ticks_usec()
	for i in n:
		Basins._islands_of(sb, seed)
		Basins._shoals_of(sb, seed)
	var fresh := float(Time.get_ticks_usec() - t0) / n
	t.check(kept < fresh * 0.5, "the kept ones cost far less than working them out (%.1f us, against %.1f)" % [kept, fresh])


## Shoals (asked for by Kyle, 2026-12-23: "shoals on the beach that have
## smaller islands", "shoals beaches as well"): a sandbank a wade deep from
## the mainland's beach out to small sandy islets.
static func _shoals(t, seed: int) -> void:
	var seas := 0
	var with := 0
	var small := true
	var best := Vector4.ZERO
	var bank := PackedVector4Array()
	var bd := INF
	for bz in range(-6, 7):
		for bx in range(-6, 7):
			var b := Vector2i(bx, bz)
			var list := Basins.shoals_of(b, seed)
			if Basins.is_sea(b, seed) and not Basins._land_sides(b, seed).is_empty():   # (the open sea has no shore)
				seas += 1
				if not list.is_empty():
					with += 1
			for c in list:
				if c.w > 0.0:
					if c.z >= Basins.ISLE_R_LO:
						small = false
					var d := Vector2(c.x, c.y).length()
					if d < bd:
						bd = d
						best = c
						bank = list
	t.check(seas > 0 and with * 2 > seas, "most sea basins beside land have a shoal off their beach (%d of %d)" % [with, seas])
	t.check(small, "a shoal's islets are small, smaller than any island out at sea")
	if bd == INF:
		t.check(false, "the test seed has a shoal to look at")
		return
	# The bank disc nearest half way between the islet and the mainland.
	var w := VoxelWorld.new()
	var mid := Vector3(best.x, 0.0, best.y)
	w.set_span(WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS + 2, WorldGenerator.SPAN_REGIONS + 2)
	w.generate(seed, true, [mid])
	w.ensure_regions_near([mid], 160.0)
	var x0 := floori(best.x)
	var z0 := floori(best.y)
	t.check(w.water_surface(x0, z0) < 0 and w.gen_height(x0, z0) >= Basins.SEA_LEVEL + 1,
		"a shoal's islet is dry land (%.0f m round)" % best.z)
	var islet_sand := 0
	for i in 24:
		var ang := i * TAU / 24.0
		var x := floori(best.x + cos(ang) * best.z * 0.8)
		var z := floori(best.y + sin(ang) * best.z * 0.8)
		if w.water_surface(x, z) < 0 and w.soil_at(x, z).x == VoxelDefs.SAND:
			islet_sand += 1
	t.check(islet_sand >= 6, "the islet has a sand beach (%d of 24 places)" % islet_sand)
	# Along the bank: water a wade deep over sand, never a swim.
	var wade := 0
	var deep := 0
	var sand := 0
	for c in bank:
		if c.w >= 0.0 or Vector2(c.x, c.y).distance_to(Vector2(best.x, best.y)) > 150.0:
			continue
		var x := floori(c.x)
		var z := floori(c.y)
		var water := w.water_surface(x, z)
		if water < 0:
			continue   # (the bank's first discs lie on the beach, or on the islet)
		if Basins.sea_dist_at(x + 0.5, z + 0.5, seed) > -2.0:
			continue
		if TidePools.shelf(x + 0.5, z + 0.5, seed, Basins.sea_dist_at(x + 0.5, z + 0.5, seed)):
			continue   # (where the bank meets a rocky shore's shelf)
		if water - w.gen_height(x, z) <= 0:
			wade += 1
		else:
			deep += 1
		if w.soil_at(x, z).x == VoxelDefs.SAND:
			sand += 1
	t.check(wade >= 3 and deep == 0, "the sandbank is a wade deep all along (%d places, %d deeper)" % [wade, deep])
	t.check(sand == wade + deep, "and sandy (%d of %d)" % [sand, wade + deep])
	w.free()


## Skerries and sea stacks (Kyle, 2026-12-23): bare rock islets on a reef a
## boat must steer round, and tall rock pillars close to the shore.
static func _skerries(t, seed: int) -> void:
	var seas := 0
	var with := 0
	var stacks := 0
	var best := Vector4.ZERO
	var stack := Vector4.ZERO
	for bz in range(-6, 7):
		for bx in range(-6, 7):
			var b := Vector2i(bx, bz)
			var list := Basins.skerries_of(b, seed)
			if Basins.is_sea(b, seed) and not Basins._land_sides(b, seed).is_empty():   # (the open sea has no shore)
				seas += 1
				for c in list:
					if c.w < -1.5:
						with += 1
						break
			for c in list:
				if c.w >= Basins.STACK_W:
					stacks += 1
					if stack.z == 0.0 or Vector2(c.x, c.y).length() < Vector2(stack.x, stack.y).length():
						stack = c
				elif c.w >= Basins.SKERRY_W and (best.z == 0.0 or c.z > best.z and Vector2(c.x, c.y).length() < 6000.0):
					best = c
	t.check(seas > 0 and with * 2 >= seas and stacks > 0,
		"most sea basins beside land have skerries on a reef, and some sea stacks (%d of %d basins, %d stacks)" % [with, seas, stacks])
	if best.z == 0.0 or stack.z == 0.0:
		t.check(false, "the test seed has a skerry and a sea stack to look at")
		return
	for c in [best, stack]:
		var w := VoxelWorld.new()
		var mid := Vector3(c.x, 0.0, c.y)
		w.set_span(WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS + 2, WorldGenerator.SPAN_REGIONS + 2)
		w.generate(seed, true, [mid])
		w.ensure_regions_near([mid], 120.0)
		var dry := 0
		var bare := 0
		var top := -1
		for i in 16:
			var ang := i * TAU / 16.0
			for f in [0.0, 0.4]:
				var x := floori(c.x + cos(ang) * c.z * f)
				var z := floori(c.y + sin(ang) * c.z * f)
				if w.water_surface(x, z) < 0:
					dry += 1
					if w.soil_at(x, z).x == 0:
						bare += 1
					top = maxi(top, w.gen_height(x, z))
		if c.w >= Basins.STACK_W:
			t.check(dry > 0 and bare == dry and top >= Basins.SEA_LEVEL + 7,
				"a sea stack is a tall pillar of bare rock (%d m over the sea)" % (top - Basins.SEA_LEVEL))
		else:
			t.check(dry > 0 and bare == dry, "a skerry is bare rock, no beach or soil (%d of %d places)" % [bare, dry])
			# The reef round the cluster: rock tops a metre or less under the sea.
			var reef := Vector4.ZERO
			for r in Basins.seas_for(Rect2(c.x, c.y, 0.0, 0.0), seed):
				if r.w < -1.5:
					reef = r
			var shallow := 0
			for i in 64:
				var ang := i * 0.71
				var x := floori(reef.x + cos(ang) * reef.z * 0.5 * float(i % 8) / 8.0)
				var z := floori(reef.y + sin(ang) * reef.z * 0.5 * float(i % 8) / 8.0)
				var water := w.water_surface(x, z)
				if water >= 0 and water - w.gen_height(x, z) <= 1:
					shallow += 1
			t.check(reef.z > 0.0 and shallow >= 16, "a reef lies a metre or less under the sea round the skerries (%d of 64 places)" % shallow)
		w.free()
