extends RefCounted
## Smoke checks for the map past its first 1024 m (world generation phase 2,
## step 3): regions open west and north of the start too (negative
## coordinates), rivers keep running south with the land tilting, and a
## save keeps the map's span. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func _sig(list: Array, r: Vector2i) -> Dictionary:
	var out := {}
	for e in list:
		var p: Vector3 = e["pos"]
		if Vector2i(floori(p.x / WorldGenerator.REGION), floori(p.z / WorldGenerator.REGION)) == r:
			out[int(e["id"])] = str(e["type"]) + str(e.get("species", "")) + str(e.get("item", "")) + str(p)
	return out


static func run(t) -> void:
	print("-- world generation phase 2: the map past its first 1024 m")
	var seed: int = t.world.world_seed
	var w := VoxelWorld.new()
	w.set_span(1, 1, 2, 2)
	t.check(w.min_blocks == Vector3i(-512, 0, -512) and w.in_map_xz(-1, -1) and w.in_map_xz(1023, 1023)
		and not w.in_map_xz(-513, 0) and not w.in_map_xz(0, 1024),
		"a map can open regions west and north of the start (negative coordinates)")
	w.generate(seed, true, [Vector3(100, 0, 100)])
	t.check(w.gen.is_built(Vector2i(0, 0)) and w.gen.is_built(Vector2i(-1, -1)) and not w.gen.is_built(Vector2i(1, 1)),
		"starting near the corner makes the regions west and north of it too")
	# Ground and rock at negative coordinates.
	var h := w.gen_height(-200, -150)
	var top := w.get_block(-200, h, -150)
	var low := w.get_block(-200, 2, -150)
	t.check(h > 0 and h < 120 and top != VoxelDefs.AIR and VoxelDefs.solid(low) and w.get_block(-200, h + 3, -150) == VoxelDefs.AIR,
		"the ground at negative coordinates has soil over rock and air above (height %d)" % h)
	t.check(w.is_solid_micro(-1025 * 2, 40, 10) and not w.is_solid_micro(-200 * 2, (h + 3) * 2, -150 * 2),
		"the map's new west edge is a wall, the ground inside it is open")
	# Rivers keep running south; the land tilts with them.
	t.check(WorldGenerator.river_level(-2000) > WorldGenerator.river_level(0) and WorldGenerator.river_level(0) > WorldGenerator.river_level(3000)
		and WorldGenerator.river_level(5000) > 0,
		"rivers keep dropping from north to south past the old map (%d, %d, %d, %d)" % [WorldGenerator.river_level(-2000),
			WorldGenerator.river_level(0), WorldGenerator.river_level(3000), WorldGenerator.river_level(5000)])
	# Drainage basins (Block, question 161): the land slopes down to each
	# basin's lake; the first map stays flat as it was.
	t.check(Basins.tilt_at(500.0, -3000.0, seed) > Basins.tilt_at(500.0, -500.0, seed) and Basins.tilt_at(500.0, -500.0, seed) > 0.0
		and Basins.tilt_at(10.0, 10.0, seed) == 0.0 and Basins.tilt_at(1000.0, 1000.0, seed) == 0.0,
		"the land rises north of the first map and the first map stays as it was")
	var far_s := (WorldGenerator.SPAN_REGIONS + 2) * WorldGenerator.REGION
	var hi := 0.0
	for p in [Vector2(far_s, far_s), Vector2(-far_s, -far_s), Vector2(-far_s, far_s), Vector2(far_s, -far_s), Vector2(0, far_s)]:
		hi = maxf(hi, Basins.tilt_at(p.x, p.y, seed))
	t.check(WorldGenerator.river_level(far_s) >= 4 and hi < 20.0,
		"out at the span's ends rivers stay above the map floor and the hills under its roof (tilt %.1f)" % hi)
	# Latitude in three bands each way (Block, questions 91000, 91005 and
	# 91007): the temperate band's 10,000 blocks drift evenly from the start's
	# climate to LAT_EDGE_DEG at its edge, the middle band holds for the next
	# 30,000 and the far one to the border, north colder and south warmer,
	# each change between bands spread over the first 3,000 blocks of the next.
	var mid := WorldGenerator.TILT_SOUTH * 0.5
	var lat := func(north_m: float) -> float: return WorldGenerator.latitude_deg(mid - north_m)
	var lat_n: float = lat.call(11500.0)
	var lat_s: float = lat.call(-11500.0)
	var edge := WorldGenerator.LAT_EDGE_DEG
	t.check(lat.call(0.0) == 0.0 and is_equal_approx(lat.call(5000.0), edge * 0.5) and is_equal_approx(lat.call(-5000.0), -edge * 0.5)
		and is_equal_approx(lat.call(10000.0), edge) and is_equal_approx(lat.call(-10000.0), -edge) and absf(lat.call(512.0)) < 0.5,
		"latitude drifts evenly across the temperate band, 0 at the start to %.1f at its edges, and hardly at all in the first map" % edge)
	var temp := Climate.cfg("temperature")
	var winter_c: float = edge * (float(temp["c_per_lat_deg"]) + float(temp["amp_per_lat_deg"]))
	var coldest: float = float(temp["mean_c"]) - float(temp["amplitude_c"]) - float(temp["winter_dip_c"])
	t.check(absf(winter_c - 5.0) < 0.25 and absf(coldest + 5.0) < 0.01,
		"the coldest day's mean is %.1f at the start and %.1f colder or warmer at the band's edges (Block, question 91007)" % [coldest, winter_c])
	t.check(lat_n > edge and lat_n < WorldGenerator.LAT_MIDDLE_DEG and is_equal_approx(lat_s, -lat_n)
		and lat.call(13000.0) == WorldGenerator.LAT_MIDDLE_DEG and lat.call(20000.0) == lat.call(39000.0)
		and lat.call(-20000.0) == -WorldGenerator.LAT_MIDDLE_DEG,
		"it rises north and falls south into the middle band, and holds across it (%.1f, %.1f)" % [lat_n, lat_s])
	t.check(lat.call(41500.0) > WorldGenerator.LAT_MIDDLE_DEG and lat.call(41500.0) < WorldGenerator.LAT_FAR_DEG
		and lat.call(43000.0) == WorldGenerator.LAT_FAR_DEG and lat.call(50000.0) == lat.call(65000.0)
		and lat.call(-60000.0) == -WorldGenerator.LAT_FAR_DEG
		and WorldGenerator.SPAN_REGIONS * WorldGenerator.REGION > WorldGenerator.BAND_TEMPERATE_M + WorldGenerator.BAND_MIDDLE_M + WorldGenerator.BAND_BLEND_M + 2000,
		"and again into the far band, which holds to the border where the land goes on")
	# No step anywhere on the way out: the latitude never jumps between rows.
	var worst_step := 0.0
	for d in range(0, 65000, 50):
		worst_step = maxf(worst_step, absf(lat.call(float(d + 50)) - lat.call(float(d))))
	t.check(worst_step < 0.3, "the latitude changes smoothly all the way out (at most %.2f degrees in 50 blocks)" % worst_step)
	# The bands' sizes as Block chose them (question 91005), and the border.
	t.check(WorldGenerator.BAND_TEMPERATE_M == 10000.0 and WorldGenerator.BAND_MIDDLE_M == 30000.0
		and WorldGenerator.SPAN_REGIONS * WorldGenerator.REGION == 65536,
		"the bands are 10,000 and 30,000 blocks deep and the border is 65,536 blocks out, leaving 25,536 for the far band")
	# Degrees turned back into a distance: where a biome placed by latitude begins.
	var ok_back := WorldGenerator.z_of_latitude(0.0) == mid
	for deg in [-25.0, -15.0, -10.0, -7.6, -4.0, 3.0, 6.0, 7.6, 10.0, 15.0, 25.0]:
		ok_back = ok_back and absf(WorldGenerator.latitude_deg(WorldGenerator.z_of_latitude(deg)) - deg) < 0.001
	t.check(ok_back and absf(mid - WorldGenerator.z_of_latitude(3.0) - 5000.0) < 0.01 and absf(mid - WorldGenerator.z_of_latitude(7.6) - 11200.0) < 0.01
		and absf(mid - WorldGenerator.z_of_latitude(15.0) - 41000.0) < 0.01 and absf(WorldGenerator.z_of_latitude(-7.6) - mid - 11200.0) < 0.01,
		"z_of_latitude finds where each latitude begins (3 degrees 5,000 blocks out, 7.6 degrees 11,200, 15 degrees 41,000)")
	t.check(WorldGenerator.WILDWOOD_FROM_DEG > WorldGenerator.LAT_EDGE_DEG, "the wildwood begins past the temperate band's edge")
	# The F6 jumps into the bands land inside the map, in the band they name.
	var jumps_ok := DebugMenu.BAND_JUMPS.size() == 4
	for what in DebugMenu.BAND_JUMPS:
		var spot := DebugMenu.band_spot(what, 300.0)
		var want: float = DebugMenu.BAND_JUMPS[what][0]
		jumps_ok = jumps_ok and WorldGenerator.latitude_deg(spot.z) == want and absf(spot.z) < WorldGenerator.SPAN_REGIONS * WorldGenerator.REGION - 1000 and spot.x == 300.0
	t.check(jumps_ok, "the F6 climate band jumps land well inside the map, each in its band")
	var wet := 0
	var tried := 0
	for ch in w.gen._chans_of(Vector2i(-1, -1)) + w.gen._chans_of(Vector2i(-1, 0)):
		if int(ch["kind"]) != Basins.RIVER:
			continue
		var pts: PackedVector2Array = ch["pts"]
		var lev: PackedInt32Array = ch["lev"]
		var k := pts.size() / 2
		var px := floori(pts[k].x)
		var pz := floori(pts[k].y)
		if px >= 0 or not w.in_map_xz(px, pz):
			continue
		tried += 1
		if w.get_block(px, lev[k], pz) == VoxelDefs.WATER and w.wdist(px, pz) < 2.0:
			wet += 1
	t.check(tried > 0 and wet == tried, "regions west of the start have basin rivers with water in them (%d of %d)" % [wet, tried])
	# Region (-1, 0): streams, springs and entities with ids from their columns.
	var springs_west := 0
	for sp in w.springs:
		if sp.x < 0.0:
			springs_west += 1
	var west := _sig(w.generated_entities, Vector2i(-1, 0))
	var ids_ok := true
	for id in west:
		if not GeneratedEntities.is_generated_id(int(id)):
			ids_ok = false
	t.check(springs_west >= 3 and west.size() > 500 and ids_ok,
		"regions west of the start get streams, springs and generated things (%d springs, %d things)" % [springs_west, west.size()])
	# Order doesn't matter at negative coordinates either.
	var w2 := VoxelWorld.new()
	w2.set_span(1, 1, 2, 2)
	w2.generate(seed, true, [Vector3(-400, 0, -400)])
	w2.ensure_regions_near([Vector3(-100, 0, 100)], 40.0)
	t.check(_sig(w2.generated_entities, Vector2i(-1, -1)) == _sig(w.generated_entities, Vector2i(-1, -1))
		and _sig(w2.generated_entities, Vector2i(-1, 0)) == _sig(w.generated_entities, Vector2i(-1, 0)),
		"regions west and north come out the same whatever order they are made in")
	# A save keeps the span.
	var em := EntityManager.new()
	GeneratedEntities.spawn_all(w, em)
	var snap := SaveSystem.snapshot(w, em, t.authority, t.clock)
	t.check(snap.get("span", []) == [-32, -32, 64, 64] and SaveSystem.snapshot(t.world, t.entities, t.authority, t.clock)["span"] == [0, 0, 64, 64],
		"a save keeps the map's span")
	em.free()
	w.free()
	w2.free()
