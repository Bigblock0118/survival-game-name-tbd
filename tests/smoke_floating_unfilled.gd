extends RefCounted
## Smoke check for the floating items' look (2026-12-28): an item lying in a
## stream whose land no one has filled is left alone, and its column is not
## filled to look at it. Reading its cells filled the column on the main
## thread, a frame of 12 to 400 ms early in the Low walk. Once the land is
## filled, the item is found in the water as before.


static func run(t) -> void:
	print("-- floating items leave unfilled land alone")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	w.prefill_poll(true)
	var at: Vector3 = a.players[1]["pos"]
	var found := Vector2i(-1000000, 0)
	var top := -1
	for r in range(2, 40):
		for k in 16:
			var ang := TAU * float(k) / 16.0
			var x := floori(at.x + cos(ang) * r * 16.0)
			var z := floori(at.z + sin(ang) * r * 16.0)
			if not w.in_bounds_block(x, 0, z):
				continue
			var ws := w.water_surface(x, z)
			if ws < 0:
				continue
			var cc := Vector2i(x >> 4, z >> 4)
			var touched := false
			for cy in w.size_chunks.y:
				if w.filled.has(cc) and w.chunk_at(Vector3i(cc.x, cy, cc.y)).modified:
					touched = true
			if touched:
				continue
			found = Vector2i(x, z)
			top = ws
			break
		if top >= 0:
			break
	t.check(top >= 0, "found a stream column no one has changed")
	if top < 0:
		return
	var cc := Vector2i(found.x >> 4, found.y >> 4)
	if w.filled.has(cc):
		w._reset_column(cc)   # as unload_far drops it
	var p := Vector3(found.x + 0.5, top + 1.0 - FloatingItems.SINK, found.y + 0.5)
	var e := {"type": "item", "item": "stick", "pos": p, "state": {"parts": [{"material": "oak"}]}}
	var fills := w.filled.size()
	var wet := FloatingItems._in_water(a, e)
	t.check(not wet and w.filled.size() == fills and not w.filled.has(cc),
		"the look at an item in unfilled water fills no land (filled before %d, after %d)" % [fills, w.filled.size()])
	w.get_micro(found.x * 2, top * 2, found.y * 2)   # a player comes near: the land is filled
	var in_water := w.get_micro(floori(p.x * 2.0), floori((p.y + 0.05) * 2.0), floori(p.z * 2.0)) == VoxelDefs.WATER
	t.check(w.filled.has(cc) and FloatingItems._in_water(a, e) == in_water,
		"once its land is filled the item is looked at as before (in water: %s)" % in_water)
