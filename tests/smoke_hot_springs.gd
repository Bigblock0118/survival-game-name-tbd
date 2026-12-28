extends RefCounted
## Smoke checks for hot springs and steaming ground in the volcanic fields
## (Block, 2026-12-27; HotSprings, SteamViews; questions 98301 to 98306). Own
## file, a found step; builds its own world and authority so it leaves the
## shared test state alone.


static func _top_cell(w: VoxelWorld, x: int, z: int) -> int:
	for y in range(160 + Basins.LIFT * 2, 0, -1):
		var m := w.get_micro(x * 2, y, z * 2)
		if m != VoxelDefs.AIR:
			return m
	return VoxelDefs.AIR


static func run(t) -> void:
	print("-- Hot springs: a warm pool and steam vents on every volcanic field's flank")
	var sd := 20261215
	var w := VoxelWorld.new()
	w.generate(sd, true, [Vector3(500, 0, 500)])
	var gen := w.gen
	var sinter_id := BlockRegistry.id("sinter_crust")
	var sulphur_id := BlockRegistry.id("sulphur_crust")
	t.check(sinter_id > 0 and sulphur_id > 0 and BlockRegistry.id("sinter_crust_half") > 0 and BlockRegistry.id("sulphur_crust_half") > 0,
		"the springs' ground has its blocks and half blocks")

	# Layout: one group on the first map's volcanic field, on its flank.
	var g := PackedFloat32Array()
	var field := PackedFloat32Array()
	for r in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		field = Geology.vent_of(r.x, r.y, sd)
		if not field.is_empty():
			g = HotSprings.of_region(gen, r)
			break
	t.check(not g.is_empty(), "the first map's volcanic field has a hot spring group")
	if g.is_empty():
		w.free()
		return
	var strata: FastNoiseLite = Geology.noises(sd)[0]
	var vt := Geology.volcanic(g[0], g[1], sd, strata)
	t.check(vt > 0.05 and vt < 0.5, "the pool lies on the field's flank, not at its vent (%.2f deep)" % vt)
	t.check(g[4] >= 38.0 and g[4] <= 42.0, "the pool's water is 38 to 42 degrees (%.1f)" % g[4])
	var vents := (g.size() - HotSprings.HEAD) / HotSprings.STRIDE
	t.check(vents >= 2 and vents <= 4, "two to four steam vents (%d)" % vents)
	var apart := true
	var i := HotSprings.HEAD
	while i + HotSprings.STRIDE <= g.size():
		var j := i + HotSprings.STRIDE
		while j + HotSprings.STRIDE <= g.size():
			if Vector2(g[i] - g[j], g[i + 1] - g[j + 1]).length() < HotSprings.VENT_APART - 0.01:
				apart = false
			j += HotSprings.STRIDE
		if Vector2(g[i] - g[0], g[i + 1] - g[1]).length() < g[2] + HotSprings.VENT_FROM_POOL:
			apart = false
		i += HotSprings.STRIDE
	t.check(apart, "the vents lie apart from each other and from the pool")
	# Laid out from the seed alone: the same again after the cache is cleared.
	var r0 := WorldGenerator.region_of_column(Vector2i(floori(g[0]) >> 4, floori(g[1]) >> 4))
	gen._net_hot.clear()
	t.check(HotSprings.of_region(gen, r0) == g, "the group comes out the same when laid out again")
	# Every field of a wide world gets a group about as often as one fits.
	var wide := VoxelWorld.new()
	wide.set_span(2, 2, 4, 4)
	wide.generate(sd, true, [Vector3(500, 0, 500)])
	var fields := 0
	var groups := 0
	for rz in range(-2, 4):
		for rx in range(-2, 4):
			var r := Vector2i(rx, rz)
			if not wide.gen.region_in_map(r) or Geology.vent_of(rx, rz, sd).is_empty():
				continue
			fields += 1
			if not HotSprings.of_region(wide.gen, r).is_empty():
				groups += 1
	t.check(fields >= 3 and groups * 3 >= fields * 2, "most volcanic fields have a hot spring group (%d of %d)" % [groups, fields])
	wide.free()

	# The ground as generated: a pool of water ringed by sinter, sulphur at a vent.
	var cx := floori(g[0])
	var cz := floori(g[1])
	var water := 0
	var sinter := 0
	var sinter_in_pool := 0
	var rr := ceili(g[2] + HotSprings.SINTER_M + HotSprings.SINTER_WOBBLE + 1.0)
	for dz in range(-rr, rr + 1):
		for dx in range(-rr, rr + 1):
			var x := cx + dx
			var z := cz + dz
			var top := _top_cell(w, x, z)
			var d := Vector2(x + 0.5 - g[0], z + 0.5 - g[1]).length() - g[2]
			if top == VoxelDefs.WATER and d < 0.0:
				water += 1
			var gb := w.get_block(x, w.surface_block_y(x, z), z)
			if top == sinter_id or gb == sinter_id or gb == BlockRegistry.id("sinter_crust_half"):
				if d < -0.6:
					sinter_in_pool += 1
				else:
					sinter += 1
	t.check(water >= 20, "the pool is a body of still water (%d columns)" % water)
	t.check(sinter >= 40 and sinter_in_pool == 0, "pale sinter rings the pool, none of it under the water (%d)" % sinter)
	var vx := g[HotSprings.HEAD]
	var vz := g[HotSprings.HEAD + 1]
	var sulphur := 0
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			var x := floori(vx) + dx
			var z := floori(vz) + dz
			var gb := w.get_block(x, w.surface_block_y(x, z), z)
			if gb == sulphur_id or gb == BlockRegistry.id("sulphur_crust_half"):
				sulphur += 1
	t.check(sulphur >= 4, "yellow sulphur ground lies round a vent (%d columns)" % sulphur)

	# The crusts' edges are frayed column by column, not a clean line.
	var gmin := 1.0
	var gmax := -1.0
	for gz in 20:
		for gx in 20:
			gmin = minf(gmin, HotSprings.grain(gx, gz))
			gmax = maxf(gmax, HotSprings.grain(gx, gz))
	t.check(gmin >= -1.0 and gmax <= 1.0 and gmax - gmin > 1.5 and HotSprings.grain(7, 9) == HotSprings.grain(7, 9), "the grain is a steady number from -1 to 1 for each column")
	t.check(HotSprings.sulphur(0.5, 1.0, 1.0) and not HotSprings.sulphur(0.5, 1.0, -1.0) and HotSprings.sinter(HotSprings.SINTER_M + 0.5, 0.0, 1.0)
			and not HotSprings.sinter(HotSprings.SINTER_M + 0.5, 0.0, -1.0), "the grain pushes a crust's edge out or in by under a metre")

	# Lookups: the pool's water is hot, nothing a little way off is.
	t.check(is_equal_approx(HotSprings.water_c_at(w, cx, cz), g[4]) and HotSprings.water_c_at(w, cx + 25, cz) == 0.0,
		"the pool's water is hot and the ground a little way off is not")
	t.check(is_equal_approx(ColdWater.water_c(w, Vector3(cx + 0.5, 90.0, cz + 0.5), 100.0), g[4]), "water_c reads the pool's own temperature all year")
	t.check(HotSprings.warm_at(w, g[0] + g[2] + 2.0, g[1]) and not HotSprings.warm_at(w, g[0] + g[2] + HotSprings.WARM_M + 3.0, g[1]),
		"the ground by the pool is warm, further off it isn't")

	# Soaking warms instead of chilling, and overheats in a hot summer.
	var cold := Survival.new_vitals()
	cold["core"] = 34.0
	var air := {"air_c": -5.0, "water_depth_m": 1.4, "head_under": false, "water_c": g[4]}
	for k in 60:
		Survival.step(cold, 1.0 / 60.0, air)
	t.check(float(cold["core"]) > 36.5, "an hour's soak in the pool in a -5 degree winter warms a cold body (%.1f)" % float(cold["core"]))
	var chilled := Survival.new_vitals()
	chilled["core"] = 36.9
	for k in 60:
		Survival.step(chilled, 1.0 / 60.0, {"air_c": -5.0, "water_depth_m": 1.4, "head_under": false, "water_c": 5.0})
	t.check(float(chilled["core"]) < 36.0, "an hour in 5 degree water chills (%.1f)" % float(chilled["core"]))
	var hot := Survival.new_vitals()
	for k in 120:
		Survival.step(hot, 1.0 / 60.0, {"air_c": 29.0, "water_depth_m": 1.4, "head_under": false, "water_c": g[4], "activity": 0.0})
	t.check(float(hot["core"]) > float(Survival.cfg("body")["normal_c"]) + 0.2, "a long soak on a hot summer's day overheats (%.1f)" % float(hot["core"]))
	t.check(Survival.water_warm_per_hour(0.0, g[4]) == 0.0 and Survival.water_warm_per_hour(1.4, 20.0) == 0.0, "no warming out of the water or in cool water")

	# The authority: no drinking or filling from the pool, vents burn, the pool doesn't.
	var a := GameAuthority.new()
	var em := EntityManager.new()
	var clock := GameClock.new()
	a.setup(w, em, clock)
	var pool_y: float = g[3] + 0.5
	a.add_player(1, Vector3(g[0] + g[2] + 0.8, pool_y + 0.6, g[1]))
	var mc := Vector3i(floori(g[0] * 2.0), int((g[3] + 0.5) * 2.0), floori(g[1] * 2.0))
	t.check(w.get_micro(mc.x, mc.y, mc.z) == VoxelDefs.WATER, "the pool's middle cell is water")
	var res := PlayerSurvival.drink(a, 1, mc)
	t.check(not bool(res.get("ok", false)), "the pool's water can't be drunk")
	var ground := float(w.gen_height(floori(vx), floori(vz)))
	var p: Dictionary = a.players[1]
	var health0 := Survival.health(p["vitals"])
	p["pos"] = Vector3(g[0] + g[2] + 2.0, pool_y + 1.0, g[1])
	HotSprings.hurt_players(a, 1.0 / 60.0)
	t.check(is_equal_approx(Survival.health(p["vitals"]), health0), "standing by the pool doesn't burn")
	p["pos"] = Vector3(vx, ground, vz)
	HotSprings.hurt_players(a, 1.0 / 60.0)
	t.check(Survival.health(p["vitals"]) < health0 - 1.0 and bool(p["vitals"].get(FireBurns.MARK, false)), "standing on a steam vent burns (%.1f health lost)" % (health0 - Survival.health(p["vitals"])))
	p["pos"] = Vector3(vx + g[HotSprings.HEAD + 2] + 3.0, ground, vz)
	var h1 := Survival.health(p["vitals"])
	HotSprings.hurt_players(a, 1.0 / 60.0)
	t.check(is_equal_approx(Survival.health(p["vitals"]), h1), "stepping off the yellow ground stops the burning")
	a.free()

	# Steam over the pool and vents, thicker in the cold.
	var src := SteamViews.sources_for(w, Vector3(g[0] + 30.0, 90.0, g[1]))
	var kinds := {}
	for s in src:
		kinds[s["kind"]] = int(kinds.get(s["kind"], 0)) + 1
	t.check(int(kinds.get("pool", 0)) == 1 and int(kinds.get("vent", 0)) == vents, "steam rises from the pool and every vent (%s)" % str(kinds))
	t.check(src.size() > 1 and float(src[0]["d"]) <= float(src[1]["d"]), "the nearest source comes first")
	t.check(SteamViews.density(-5.0) > SteamViews.density(10.0) and SteamViews.density(10.0) > SteamViews.density(30.0), "steam is thicker in the cold")
	t.check(SteamViews.sources_for(w, Vector3(g[0] + 3000.0, 90.0, g[1])).is_empty(), "no steam is drawn from far away")
	var night := SteamViews.night_tint(0.0)
	var noon := SteamViews.night_tint(1.0)
	t.check(night.r < 0.6 and night.a < noon.a and noon.is_equal_approx(Color.WHITE), "the steam is dim and cool at night, white at noon")
	var m1 := SteamViews.mouth(11)
	var m2 := SteamViews.mouth(12)
	t.check(m1.get_child_count() == 2 and (m1.get_child(0) as MeshInstance3D).mesh == (m2.get_child(0) as MeshInstance3D).mesh,
		"a vent's mouth is a ring and a hole, the meshes shared by every vent")
	m1.free()
	m2.free()
	var col := SteamViews.column("pool", 3.0, 5, SteamViews.puff_mesh("pool"))
	SteamViews.tune(col, SteamViews.density(-5.0), Vector3(0.05, 0.0, 0.0))
	t.check(is_equal_approx(col.color.a, SteamViews.density(-5.0)) and col.gravity.x > 0.0, "a column takes the air's thickness and the wind's lean")
	col.free()
	w.free()
