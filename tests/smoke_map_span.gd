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
	t.check(WorldGenerator.tilt(-3000.0) > 4.0 and WorldGenerator.tilt(500.0) == 0.0 and WorldGenerator.tilt(4000.0) < -4.0,
		"the land rises north of the first map and falls south of it, and the first map stays as it was")
	var far_s := (WorldGenerator.SPAN_REGIONS + 2) * WorldGenerator.REGION
	t.check(WorldGenerator.river_level(far_s) >= 4 and WorldGenerator.tilt(-far_s) < 20.0,
		"out at the span's ends rivers stay above the map floor and the hills under its roof (river %d)" % WorldGenerator.river_level(far_s))
	# Latitude (Block, questions 160 and 164): about 5 km each way, north
	# colder, held at its ends past that while the land keeps going.
	var lat_n := WorldGenerator.latitude_deg(-4000.0)
	var lat_s := WorldGenerator.latitude_deg(5000.0)
	t.check(absf(WorldGenerator.latitude_deg(512.0)) < 0.01 and lat_n > 0.0 and lat_s < 0.0
		and WorldGenerator.latitude_deg(-7000.0) == WorldGenerator.latitude_deg(-6000.0)
		and WorldGenerator.latitude_deg(-7000.0) > lat_n and WorldGenerator.latitude_deg(9000.0) == WorldGenerator.latitude_deg(8000.0)
		and WorldGenerator.SPAN_REGIONS * WorldGenerator.REGION > WorldGenerator.LATITUDE_M + 2000,
		"latitude is 0 at the start, rises north and falls south, and holds past 5 km where the land goes on (%.1f, %.1f)" % [lat_n, lat_s])
	var n := w.gen._noises()
	var rz := -300
	var rx := floori(WorldGenerator.river_center(rz, seed, n["river"], -1))
	var bed_water := w.get_block(rx, WorldGenerator.river_level(rz), rz) == VoxelDefs.WATER
	t.check(bed_water and w.wdist(rx, rz) < 2.0, "region (-1, -1) has its own river with water in it (x %d)" % rx)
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
