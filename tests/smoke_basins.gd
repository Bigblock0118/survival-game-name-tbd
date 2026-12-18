extends RefCounted
## Smoke checks for drainage basins (world generation phase 2, Block,
## question 161): every 2 km basin has a lake at its low point, its rivers
## and streams run downhill into it from springs below the ridges, and the
## first 1024 m map keeps its layout with its two rivers draining into the
## start basin's lake. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- drainage basins: lakes, rivers and streams running into them")
	var seed: int = t.world.world_seed
	var w := VoxelWorld.new()
	w.set_span(2, 2, 4, 4)
	w.generate(seed, true, [Vector3(500, 0, 500)])
	var gen := w.gen
	# Lakes sit at their basin's low point, inside its cell.
	var lakes_ok := 0
	var downhill := 0
	var uphill := 0
	var mouths_ok := 0
	var mouths := 0
	var chans := 0
	for bz in range(-1, 2):
		for bx in range(-1, 2):
			var b := Vector2i(bx, bz)
			var bas: Dictionary = gen._basin(b)
			var lk: Vector4 = bas["lake"]
			var cm := Basins.cell_min(b)
			if Rect2(cm, Vector2(Basins.CELL, Basins.CELL)).has_point(Vector2(lk.x, lk.y)) \
					and Basins.tilt_at(lk.x, lk.y, seed) <= Basins.tilt_at(lk.x + 400.0, lk.y, seed) \
					and Basins.tilt_at(lk.x, lk.y, seed) <= Basins.tilt_at(lk.x, lk.y - 400.0, seed):
				lakes_ok += 1
			var list: Array = bas["chans"]
			for ch in list:
				chans += 1
				var lev: PackedInt32Array = ch["lev"]
				# (the start basin's tails carry on the first map's river from its south edge)
				var tail := b == Vector2i.ZERO and absf((ch["pts"] as PackedVector2Array)[0].y - Basins.FIRST) < 0.5
				var good := lev[0] > int(lk.w) or (tail and lev[0] == maxi(WorldGenerator.river_level(Basins.FIRST), int(lk.w)))
				for i in lev.size() - 1:
					if lev[i + 1] > lev[i]:
						good = false
				if good:
					downhill += 1
				else:
					uphill += 1
				# Its mouth meets the water it runs into at that water's level or above.
				var parent: int = ch["parent"]
				var mouth := lev[lev.size() - 1]
				var into := int(lk.w)
				if parent >= 0:
					into = ((list[parent] as Dictionary)["lev"] as PackedInt32Array)[int(ch["at"])]
				elif b == Vector2i.ZERO and (ch["pts"] as PackedVector2Array)[lev.size() - 1].y >= -0.5 \
						and (ch["pts"] as PackedVector2Array)[lev.size() - 1].y <= 0.5:
					into = WorldGenerator.river_level(0)   # a start head joining the first map's river
				mouths += 1
				if mouth >= into and mouth - into <= 2:
					mouths_ok += 1
	t.check(lakes_ok == 9, "every basin has its lake inside it at its low point (%d of 9)" % lakes_ok)
	t.check(chans >= 9 * 4 and uphill == 0, "basin rivers and streams only ever run downhill from springs above their lake (%d channels, %d uphill)" % [chans, uphill])
	t.check(mouths_ok == mouths, "every river and stream meets the water it runs into at its level (%d of %d)" % [mouths_ok, mouths])
	# The start basin: the first map's two rivers run on south into its lake.
	var start: Dictionary = gen._basin(Vector2i.ZERO)
	var sl: Vector4 = start["lake"]
	var into_lake := 0
	var west_side := false
	var east_side := false
	for ch in start["chans"]:
		var pts: PackedVector2Array = ch["pts"]
		var e := pts[pts.size() - 1]
		if int(ch["kind"]) == Basins.RIVER and int(ch["parent"]) < 0 and e.distance_to(Vector2(sl.x, sl.y)) < sl.z:
			into_lake += 1
		if int(ch["kind"]) == Basins.RIVER and pts[0].x < -100.0:
			west_side = true
		if int(ch["kind"]) == Basins.RIVER and pts[0].x > Basins.FIRST + 100.0:
			east_side = true
	t.check(into_lake == 2 and west_side and east_side and sl.y > Basins.FIRST and int(sl.w) <= WorldGenerator.river_level(Basins.FIRST - 1),
		"the first map's two rivers run into the start basin's lake south of it, with side rivers west and east (lake level %d)" % int(sl.w))
	var flat := true
	for z in range(0, Basins.FIRST, 64):
		for x in range(0, Basins.FIRST, 64):
			if Basins.tilt_at(float(x), float(z), seed) != 0.0:
				flat = false
	t.check(flat, "the first map keeps its ground: no basin tilt inside it")
	# Water: the lake holds water at its level and the channels have water in them.
	var lx := floori(sl.x)
	var lz := floori(sl.y)
	t.check(w.get_block(lx, int(sl.w), lz) == VoxelDefs.WATER and w.get_block(lx, int(sl.w) + 1, lz) == VoxelDefs.AIR,
		"the start lake holds water up to its level")
	var tried := 0
	var wet := 0
	for ch in start["chans"]:
		var pts: PackedVector2Array = ch["pts"]
		var lev: PackedInt32Array = ch["lev"]
		for k in [pts.size() / 3, pts.size() * 2 / 3]:
			var px := floori(pts[k].x)
			var pz := floori(pts[k].y)
			if not w.in_map_xz(px, pz) or (px >= 0 and px < Basins.FIRST and pz >= 0 and pz < Basins.FIRST):
				continue
			tried += 1
			if w.get_block(px, lev[k], pz) == VoxelDefs.WATER:
				wet += 1
	t.check(tried >= 10 and wet >= tried - 1, "the start basin's rivers and streams have water in them (%d of %d points)" % [wet, tried])
	# Springs out in the basins are in the world's springs, with water.
	var basin_springs := 0
	for sp in w.springs:
		if not (sp.x >= 0.0 and sp.x < Basins.FIRST and sp.z >= 0.0 and sp.z < Basins.FIRST):
			basin_springs += 1
	t.check(basin_springs >= 10, "basin streams and rivers start at springs (%d)" % basin_springs)
	# Laid out the same every time.
	var again := Basins.layout(gen, Vector2i(1, 0))
	var first: Dictionary = gen._basin(Vector2i(1, 0))
	t.check(again["lake"] == first["lake"] and (again["chans"] as Array).size() == (first["chans"] as Array).size()
		and (again["chans"][0]["pts"] as PackedVector2Array) == (first["chans"][0]["pts"] as PackedVector2Array),
		"a basin is laid out the same every time from the seed")
	w.free()
