extends RefCounted
## Smoke checks for rivers running into lakes (Kyle, 2026-12-28, "broken
## river"): a lake's outflow came down to the next lake's level only at its
## last point, well out in that lake, so it stood there a block above the
## water round it, a loop of water wall. Found by itself (see CLAUDE.md);
## run it alone with `-- --only=smoke_lake_inflow`.


static func run(t) -> void:
	print("-- rivers run into lakes at the lake's level")
	var seed: int = t.world.world_seed
	var w := VoxelWorld.new()
	w.set_span(12, 12, 12, 12)
	w.generate(seed, true, [Vector3(500, 0, 500)])
	# Every channel, by its levels: none stands above a lake it runs into or out of.
	var inflows := 0
	var rivers := 0
	var high := 0
	var into := Vector2i.ZERO   # a lake with an inflow, not the start's
	var way: Dictionary = {}
	for bz in range(-3, 4):
		for bx in range(-3, 4):
			var b := Vector2i(bx, bz)
			for ch in w.gen._basin(b)["chans"]:
				var to: Vector2i = ch.get("outflow", b)
				if Basins.is_sea(to, seed):
					continue
				if ch.has("outflow"):
					inflows += 1
					if way.is_empty() and Basins.level_of(w.gen, b) > Basins.level_of(w.gen, to) and Basins.lake_of(w.gen, to).z > WorldGenerator.LAKE_MIN and maxi(absi(to.x), absi(to.y)) <= 2:
						into = to
						way = ch
				else:
					rivers += 1
				var lk := Basins.lake_of(w.gen, to)
				var level := Basins.level_of(w.gen, to)
				var pts: PackedVector2Array = ch["pts"]
				var lev: PackedInt32Array = ch["lev"]
				for i in pts.size():
					if pts[i].distance_to(Vector2(lk.x, lk.y)) < WorldGenerator.pond_r(lk, pts[i].x, pts[i].y) and lev[i] > level:
						high += 1
						break
	t.check(inflows >= 5 and rivers > 100 and high == 0,
		"no river stands above the lake it runs into (%d outflows, %d others, %d too high)" % [inflows, rivers, high])
	if way.is_empty():
		t.check(false, "a lake near the start takes another's outflow")
		w.free()
		return
	# And in the land itself: one lake that takes an outflow, column by column.
	var lk := Basins.lake_of(w.gen, into)
	var level := Basins.level_of(w.gen, into)
	w.ensure_regions_near([Vector3(lk.x, 0.0, lk.y)], 150.0)
	var c := Vector2(lk.x, lk.y)
	var wet := 0
	var off := 0
	var reach := ceili(lk.z * (1.0 + WorldGenerator.LAKE_LOBE))
	for z in range(floori(lk.y) - reach, floori(lk.y) + reach + 1):
		for x in range(floori(lk.x) - reach, floori(lk.x) + reach + 1):
			if Vector2(x, z).distance_to(c) < WorldGenerator.pond_r(lk, x, z):
				wet += 1
				if w.water_surface(x, z) != level:
					off += 1
	t.check(wet > 5000 and off == 0, "the whole lake lies at one level where the river comes in (%d columns, %d off it)" % [wet, off])
	# The river's current dies away out in the lake, so the ice closes over it there.
	var pts: PackedVector2Array = way["pts"]
	var last := pts[pts.size() - 1]
	var up := pts[maxi(0, Basins._lake_flat_index(pts, lk) - 2)]
	var still := w.flow_at(floori(last.x), floori(last.y)).length()
	var runs := w.flow_at(floori(up.x), floori(up.y)).length()
	t.check(still < 0.15 and runs > 0.5, "its current is gone out in the lake (%.2f m/s, %.2f before the shore)" % [still, runs])
	w.free()
