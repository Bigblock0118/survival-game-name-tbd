extends RefCounted
## Smoke checks that lying snow shows on the sea flats the tide leaves near
## the camera (Kyle, 2026-12-26: "snow starts far away and is not close to
## the player", standing on the flats at low water). SnowView's cover map
## took the sea's water as cover, so the flats near the camera were bare
## while beyond the map every top face had its snow. Now the cover map
## carries the share of the tide each column's cover takes, and the block
## shader lowers the cover by the tide. Makes its own world at the shore of
## the sea nearest the start, as smoke_tidal_weir does.


static func run(t) -> void:
	print("-- snow on the tide flats: the cover map's sea water moves with the tide")
	var seed: int = t.world.world_seed
	var sb := Basins._near_sea(seed)
	var lk := Basins.lake(sb, seed)
	var toward := (Vector2(512.0, 512.0) - Vector2(lk.x, lk.y)).normalized()
	var shore := Vector2(lk.x, lk.y)
	for i in 400:
		shore = Vector2(lk.x, lk.y) + toward * (i * 4.0)
		if Basins.sea_dist_at(shore.x, shore.y, seed) >= 0.0:
			break
	var w := VoxelWorld.new()
	w.set_span(WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS + 2, WorldGenerator.SPAN_REGIONS + 2)
	w.generate(seed, true, [Vector3(shore.x, 0, shore.y)])
	w.ensure_regions_near([Vector3(shore.x, 0, shore.y)], 200.0)
	# Sea flats a metre deep at high water, and dry land up the shore.
	var flat := Vector2i(1 << 30, 0)
	for i in range(4, 120):
		var p := shore - toward * (i * 1.0)
		var x := floori(p.x)
		var z := floori(p.y)
		if Sea.at(w, x, z) and w.water_surface(x, z) - w.surface_block_y(x, z) == 1:
			flat = Vector2i(x, z)
			break
	var dry := Vector2i(1 << 30, 0)
	for i in range(8, 200):
		var p := shore + toward * (i * 1.0)
		var x := floori(p.x)
		var z := floori(p.y)
		if w.water_surface(x, z) < 0 and Basins.sea_dist_at(x + 0.5, z + 0.5, seed) > Sea.TIDE_REACH:
			dry = Vector2i(x, z)
			break
	t.check(flat.x != 1 << 30 and dry.x != 1 << 30, "found sea flats a metre deep and dry land near the shore")
	if flat.x != 1 << 30:
		var cv := SnowView.cover_at(w, flat.x, flat.y)
		var bed := float(w.surface_block_y(flat.x, flat.y) + 1)   # the flats' top face
		t.check(t._approx(cv.x, float(w.water_surface(flat.x, flat.y) + 1), 0.001) and t._approx(cv.y, 1.0, 0.001),
			"the sea's water covers the flats at high water and takes the whole tide")
		t.check(t._approx(cv.z, 1.0, 0.001), "the cover map marks the sea's water, which takes no raised snow layer")
		t.check(bed < cv.x - 0.02, "at high water the flats get no snow")
		t.check(bed >= cv.x + cv.y * -1.0 - 0.02, "with the tide a metre out the flats are open to the sky")
	if dry.x != 1 << 30:
		var cd := SnowView.cover_at(w, dry.x, dry.y)
		t.check(cd.y == 0.0 and cd.z == 0.0 and t._approx(cd.x, SnowView.cover_height(w, dry.x, dry.y), 0.0001), "dry land's cover takes no tide")
	w.free()
