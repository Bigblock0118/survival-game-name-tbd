extends RefCounted
## Smoke checks for wild leek carpets in the wildwood (Block, question 3304 (a))
## and reeds and rushes round floodplain oxbows (Block, question 3435 (a)).
## Auto-discovered by tests/step_finder.gd; run alone with
## --only=smoke_leek_and_oxbow_reeds.


static func run(t) -> void:
	print("-- wild leek carpets and oxbow reeds")
	_wildwood_leek_carpets(t)
	_leek_seasons(t)
	_oxbow_reeds_and_rushes(t)


static func _month_hours(m: int) -> float:
	var day := (float(m) + 0.5) * Calendar.month_days()
	return (day - float(Calendar.cfg()["start_day"])) * 24.0 + GameClock.START_HOUR


static func _wildwood_leek_carpets(t) -> void:
	var w := VoxelWorld.new()
	w.set_span(16, 16, 16, 32)
	w.generate((t.world as VoxelWorld).world_seed, true, [Vector3(100, 0, 100)])
	var deep_z := WorldGenerator.z_of_latitude(-WorldGenerator.WILDWOOD_FROM_DEG) + 900.0
	w.ensure_regions_near([Vector3(200, 0, deep_z)], 10.0)
	var region := Vector2i(0, floori(deep_z / WorldGenerator.REGION))
	var ff := BlockRegistry.id("forest_floor")
	var on_floor := 0
	var per_chunk := {}
	var seen_blocks := {}
	var dupes := 0
	for e in w.generated_entities:
		if e["type"] != "plant" or str(e.get("species", "")) != "ramps":
			continue
		var p: Vector3 = e["pos"]
		if floori(p.z / WorldGenerator.REGION) != region.y or floori(p.x / WorldGenerator.REGION) != region.x:
			continue
		var bx := floori(p.x)
		var bz := floori(p.z)
		var bkey := Vector2i(bx, bz)
		if seen_blocks.has(bkey):
			dupes += 1
		seen_blocks[bkey] = true
		if w.gen.gen_ground(bx, w.gen._surface(bx, bz), bz) == ff:
			on_floor += 1
			var cc := Vector2i(bx >> 4, bz >> 4)
			per_chunk[cc] = int(per_chunk.get(cc, 0)) + 1
	var peak := 0
	var patch_chunks := 0
	for cc in per_chunk:
		var c := int(per_chunk[cc])
		peak = maxi(peak, c)
		if c >= 8:
			patch_chunks += 1
	t.check(on_floor >= 100, "wild leek carpets grow on the wildwood floor (%d stands on leaf litter)" % on_floor)
	t.check(patch_chunks >= 5, "wild leeks form wide patches across multiple chunks (%d chunks with 8+ stands)" % patch_chunks)
	t.check(peak <= 64, "per-chunk wild leek counts stay modest (peak %d per 16x16 chunk)" % peak)
	t.check(dupes == 0, "no two wild leek stands share a block (%d duplicates)" % dupes)
	w.free()


static func _leek_seasons(t) -> void:
	var a: GameAuthority = t.authority
	var saved_h: float = a.clock.hours
	var saved_fixed: bool = Climate.is_fixed()
	Climate.set_fixed(false)
	var spot := Vector3(10.5, 40.0, 10.5)
	var e := Gathering.make_plant("ramps", spot)
	for m in [0, 1, 2, 3]:
		t.check(not Mushrooms.hidden(e, _month_hours(m)), "wild leek shows in %s" % Calendar.month_label(m))
	for m in [4, 5, 6, 9, 11]:
		t.check(Mushrooms.hidden(e, _month_hours(m)), "wild leek dies back in %s" % Calendar.month_label(m))
	var crop := e.duplicate()
	crop["crop"] = true
	t.check(not Mushrooms.hidden(crop, _month_hours(4)), "a tended garden crop of ramps stays visible in high summer")
	# Verify gather_plant refuses a died-back wild stand in high summer.
	var id := a.entities.add(Gathering.make_plant("ramps", spot))
	a.clock.hours = _month_hours(4)
	var r := Gathering.gather_plant(a, 1, id, a.entities.get_entity(id))
	t.check(not r.get("ok", true), "a wild leek patch cannot be gathered in high summer (%s)" % str(r.get("reason", "")))
	a.entities.remove(id)
	a.clock.hours = saved_h
	Climate.set_fixed(saved_fixed)


static func _oxbow_reeds_and_rushes(t) -> void:
	var w := VoxelWorld.new()
	t.root.add_child(w)
	w.set_span(4, 2, 4, 2)
	w.keep_m = 10.0
	var region := Vector2i(2, 0)
	var at := Vector3((region.x + 0.5) * WorldGenerator.REGION, 0.0, (region.y + 0.5) * WorldGenerator.REGION)
	w.generate((t.world as VoxelWorld).world_seed, true, [at])
	var near_ponds := w.gen._ponds_near(region)
	var reeds := 0
	var rushes := 0
	var reach := ceili(WorldGenerator.MARSH_M)
	for e in w.generated_entities:
		if e["type"] != "plant":
			continue
		var sp := str(e.get("species", ""))
		if sp != "reeds" and sp != "rushes":
			continue
		var p: Vector3 = e["pos"]
		var bx := floori(p.x)
		var bz := floori(p.z)
		if floori(p.x / WorldGenerator.REGION) != region.x or floori(p.z / WorldGenerator.REGION) != region.y:
			continue
		if not WorldGenerator.on_floodplain(w, bx, bz):
			continue
		var by_oxbow := false
		for dz in range(-reach, reach + 1):
			if by_oxbow:
				break
			for dx in range(-reach, reach + 1):
				if dx * dx + dz * dz > (reach + 1) * (reach + 1):
					continue
				var wx := bx + dx
				var wz := bz + dz
				if w.water_surface(wx, wz) < 0 or w.column_flow(wx, wz) != Vector2.ZERO:
					continue
				var in_listed := false
				for pd in near_ponds:
					if Vector2(wx + 0.5, wz + 0.5).distance_to(Vector2(pd.x, pd.y)) <= WorldGenerator.pond_r(pd, wx + 0.5, wz + 0.5) + 0.5:
						in_listed = true
						break
				if not in_listed:
					by_oxbow = true
					break
		if by_oxbow:
			if sp == "reeds":
				reeds += 1
			else:
				rushes += 1
	t.check(reeds >= 5, "reeds grow along floodplain oxbows (%d stands)" % reeds)
	t.check(rushes >= 5, "rushes grow along floodplain oxbows (%d stands)" % rushes)
	w.queue_free()
