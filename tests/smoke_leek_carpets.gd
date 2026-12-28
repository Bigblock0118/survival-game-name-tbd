extends RefCounted
## Smoke checks for wild leek carpets in the wildwood (Block, question 3304 (a)).
## Auto-discovered by tests/step_finder.gd; run alone with
## --only=smoke_leek_carpets.


static func run(t) -> void:
	print("-- wild leek carpets")
	_wildwood_leek_carpets(t)
	_leek_seasons(t)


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
	var carpet := 0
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
		if bool(e.get("spring_only", false)):
			carpet += 1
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
	t.check(carpet >= 100, "the wildwood's carpet stands are marked as spring only (%d)" % carpet)
	w.free()


static func _leek_seasons(t) -> void:
	var a: GameAuthority = t.authority
	var saved_h: float = a.clock.hours
	var saved_fixed: bool = Climate.is_fixed()
	Climate.set_fixed(false)
	var spot := Vector3(10.5, 40.0, 10.5)
	var e := Gathering.make_plant("ramps", spot)
	for m in [4, 6, 11]:
		t.check(not Mushrooms.hidden(e, _month_hours(m)), "the valley's wild leek stays in %s" % Calendar.month_label(m))
	e["spring_only"] = true
	for m in [0, 1, 2, 3]:
		t.check(not Mushrooms.hidden(e, _month_hours(m)), "wild leek shows in %s" % Calendar.month_label(m))
	for m in [4, 5, 6, 9, 11]:
		t.check(Mushrooms.hidden(e, _month_hours(m)), "wild leek dies back in %s" % Calendar.month_label(m))
	var crop := Gathering.make_plant("ramps", spot)
	crop["crop"] = true
	t.check(not Mushrooms.hidden(crop, _month_hours(4)), "a tended garden crop of ramps stays visible in high summer")
	# Verify gather_plant refuses a died-back wild stand in high summer.
	var id := a.entities.add(e.duplicate())
	a.clock.hours = _month_hours(4)
	var r := Gathering.gather_plant(a, 1, id, a.entities.get_entity(id))
	t.check(not r.get("ok", true), "a wild leek patch cannot be gathered in high summer (%s)" % str(r.get("reason", "")))
	a.entities.remove(id)
	a.clock.hours = saved_h
	Climate.set_fixed(saved_fixed)
