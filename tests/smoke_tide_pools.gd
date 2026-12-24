extends RefCounted
## Smoke checks for rock shelves and tide pools (TidePools; asked for by
## Kyle, 2026-12-24, question 4957): about SHARE of the low coast is a rock
## shelf; its seaward part lies a metre deep over bare rock, its landward part
## at high water with pools in it; a pool is a block of sea water over rock
## that takes no tide, is salt, and holds weed and shore crabs. Makes its own
## world at a stretch of rocky shore near the start. Own file; run from
## smoke_test.gd with `t` = the smoke test.


static func run(t) -> void:
	print("-- rock shelves and tide pools (question 4957)")
	var seed: int = t.world.world_seed
	var n := 0
	var rk := 0
	for i in 4000:
		var x := WorldGenerator.hash3(i, 3, 1, seed) * 8000.0 - 4000.0
		var z := WorldGenerator.hash3(i, 3, 2, seed) * 8000.0 - 4000.0
		n += 1
		if TidePools.rocky(x, z, seed) > TidePools.ROCKY_FROM:
			rk += 1
	var share := float(rk) / float(n)
	t.check(share > TidePools.SHARE * 0.6 and share < TidePools.SHARE * 1.5, "about %d%% of the shore is rocky (%d%%)" % [int(TidePools.SHARE * 100.0), int(share * 100.0)])
	# A shore point on a rocky stretch near the start's sea.
	var sb := Basins._near_sea(seed)
	var lk := Basins.lake(sb, seed)
	var at := Vector2.INF
	for i in 20000:
		var ang := i * 0.0007 * TAU
		var rr := 100.0 + (i % 200) * 12.0
		var p := Vector2(lk.x, lk.y) + Vector2(cos(ang), sin(ang)) * rr
		var d := mainland_dist(p.x, p.y, seed)
		if absf(d) < 1.5 and TidePools.rocky(p.x, p.y, seed) > TidePools.ROCKY_FROM + 0.06:
			at = p
			break
	t.check(TidePools.POOL_FROM_M >= ChunkRenderer.SEA_EDGE_M + 1.5, "pools lie clear of the shore cells the water shader treats as sea")
	t.check(at != Vector2.INF, "found a rocky stretch of shore")
	if at == Vector2.INF:
		return
	var w := VoxelWorld.new()
	w.set_span(WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS + 2, WorldGenerator.SPAN_REGIONS + 2)
	w.generate(seed, true, [Vector3(at.x, 0, at.y)])
	w.ensure_regions_near([Vector3(at.x, 0, at.y)], 120.0)
	_shelf(t, w, at)
	w.free()


static func _shelf(t, w: VoxelWorld, at: Vector2) -> void:
	var seed := w.world_seed
	var sl := Basins.SEA_LEVEL
	var pools := []
	var bad_pool := []
	var shelf_land := 0
	var shelf_land_bad := []
	var shelf_sea := 0
	var shelf_sea_bad := []
	for dz in range(-30, 31):
		for dx in range(-30, 31):
			var x := floori(at.x) + dx
			var z := floori(at.y) + dz
			var sdist := Basins.sea_dist_at(x + 0.5, z + 0.5, seed)
			if not TidePools.shelf(x + 0.5, z + 0.5, seed, sdist):
				continue
			if _near_river(w, x, z):
				continue   # a river mouth keeps its own bed and banks
			var h := w.gen_height(x, z)
			if TidePools.pool_depth(x, z, seed, sdist) > 0.0:
				pools.append(Vector2i(x, z))
				var ok := h == sl - 1 and w.get_block(x, sl, z) == VoxelDefs.WATER and w.get_block(x, sl + 1, z) == VoxelDefs.AIR \
					and w.water_surface(x, z) == sl and w.gen.gen_ground(x, h, z) != VoxelDefs.SAND
				if not ok and true:
					bad_pool.append("(%d, %d) h %d top %d" % [x, z, h, w.water_surface(x, z)])
			elif sdist >= 1.0 and sdist <= TidePools.SHELF_IN_M - 1.0:
				shelf_land += 1
				if (h != sl or w.get_block(x, sl + 1, z) != VoxelDefs.AIR or w.gen.gen_ground(x, h, z) == VoxelDefs.SAND) and true:
					shelf_land_bad.append("(%d, %d) h %d" % [x, z, h])
			elif sdist <= -1.5:
				shelf_sea += 1
				var depth := w.water_surface(x, z) - h
				if (depth != 1 or w.gen.gen_ground(x, h, z) == VoxelDefs.SAND) and true:
					shelf_sea_bad.append("(%d, %d) h %d top %d" % [x, z, h, w.water_surface(x, z)])
	# Away from river mouths nearly every column is as described (a steep
	# bank behind can keep its own ground).
	t.check(shelf_land > 20 and shelf_land_bad.size() * 20 < shelf_land, "the shelf's landward part is bare rock level with high water (%d columns, %d not; %s)" % [shelf_land, shelf_land_bad.size(), shelf_land_bad.slice(0, 3)])
	t.check(shelf_sea > 20 and shelf_sea_bad.size() * 20 < shelf_sea, "its seaward part is rock a metre under high water (%d columns, %d not; %s)" % [shelf_sea, shelf_sea_bad.size(), shelf_sea_bad.slice(0, 3)])
	var good_pools := []
	for pc in pools:
		var bad := false
		for b in bad_pool:
			if str(b).begins_with("(%d, %d)" % [pc.x, pc.y]):
				bad = true
		if not bad:
			good_pools.append(pc)
	t.check(good_pools.size() > 4 and bad_pool.size() * 20 < pools.size(), "pools in the shelf hold a block of water over rock (%d columns, %d not; %s)" % [pools.size(), bad_pool.size(), bad_pool.slice(0, 3)])
	pools = good_pools
	if pools.is_empty():
		return
	var pc: Vector2i = pools[0]
	var sea_at := Vector2i(-1, -1)
	for dz in range(-30, 31):
		for dx in range(-30, 31):
			var x := floori(at.x) + dx
			var z := floori(at.y) + dz
			if Basins.sea_dist_at(x + 0.5, z + 0.5, seed) < -8.0:
				sea_at = Vector2i(x, z)
	w.tide_m = -1.0
	t.check(is_equal_approx(Sea.surface_shift(w, pc.x + 0.5, pc.y + 0.5), 0.0) and (sea_at.x < 0 or Sea.surface_shift(w, sea_at.x + 0.5, sea_at.y + 0.5) < -0.9),
		"at low water the sea falls and the pool keeps its water")
	t.check(Sea.water_left(w, pc.x * 2, Basins.SEA_LEVEL * 2, pc.y * 2), "a pool's water is still water with the tide out")
	w.tide_m = 0.0
	t.check(TidePools.at(w, pc.x, pc.y) and Salt.is_brine_water(w, pc.x, pc.y) and Salt.strength_at(w, pc.x, pc.y) > 30.0,
		"a tide pool's water is sea water, salt")
	var in_pools := {}
	for e in w.generated_entities:
		var d: Dictionary = e
		if str(d.get("type", "")) != "plant":
			continue
		var p: Vector3 = d["pos"]
		var x := floori(p.x)
		var z := floori(p.z)
		var sd := Basins.sea_dist_at(x + 0.5, z + 0.5, seed)
		if sd >= 0.0 and TidePools.pool_depth(x, z, seed, sd) > 0.0:
			in_pools[str(d["species"])] = int(in_pools.get(str(d["species"]), 0)) + 1
	var only_sea := true
	for sp in in_pools:
		if not GameData.plant(str(sp)).has("pools"):
			only_sea = false
	t.check(not in_pools.is_empty() and only_sea, "weed and shore crabs grow in the pools, and nothing else does (%s)" % [in_pools])


## A river or stream runs within 3 blocks of (x, z) (its water moves).
static func _near_river(w: VoxelWorld, x: int, z: int) -> bool:
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			if w.flow_at(x + dx, z + dz) != Vector2.ZERO:
				return true
	return false


## The distance from the mainland's shore, islands left out. With islands
## (pull request 627) the first land out from a sea's middle can be an
## island, and sea_dist_at takes a flag to leave them out; main's has none
## yet, so this asks for the flag only where the function takes it.
static func mainland_dist(x: float, z: float, s: int) -> float:
	var sc: Script = Basins
	for m in sc.get_script_method_list():
		if str(m["name"]) == "sea_dist_at" and (m["args"] as Array).size() >= 4:
			return float(sc.callv("sea_dist_at", [x, z, s, false]))
	return Basins.sea_dist_at(x, z, s)
