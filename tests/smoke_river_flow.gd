extends RefCounted
## Smoke checks for the current of the rivers that lead to the sea (Kyle,
## 2026-12-28: "the rivers that lead to the sea should always flow towards
## where its connected to the ocean"): from the start lake on, down every
## river, meeting pool and lake to the sea, and in the side rivers that join
## them, the water moves toward the mouth. Found by itself (see CLAUDE.md);
## run it alone with `-- --only=smoke_river_flow`.


static func run(t) -> void:
	print("-- rivers to the sea: the current always runs toward the sea")
	var seed: int = t.world.world_seed
	var w := VoxelWorld.new()
	w.set_span(12, 12, 12, 12)
	w.generate(seed, true, [Vector3(500, 0, 500)])
	var gen := w.gen
	t.check(Basins.reaches_sea(gen, Vector2i.ZERO), "the test world's start lake runs on to the sea")
	var b := Vector2i.ZERO
	var on_river := [0, 0]   # places looked at, and those that run downstream
	var on_side := [0, 0]
	var through := [0, 0]    # lakes and pools
	var metres := 0.0
	var widths: Array[float] = []
	while not Basins.is_sea(b, seed):
		var bas: Dictionary = gen._basin(b)
		var lk: Vector4 = bas["lake"]
		var main: Dictionary = {}
		for ch in bas["chans"]:
			if ch.has("outflow"):
				main = ch
		if main.is_empty():
			break
		var pts: PackedVector2Array = main["pts"]
		metres += pts.size() * Basins.STEP
		widths.append(float(main["hw"]) * 2.0)
		for k in 6:
			var i := int(lerpf(8.0, pts.size() - 14.0, k / 5.0))
			_look(w, pts, i, on_river)
		# Across the lake or pool it leaves: toward where the river runs out.
		var c := Vector2(lk.x, lk.y)
		_near(w, c)
		var f := w.flow_at(floori(c.x), floori(c.y))
		through[0] += 1
		if f.length() > 0.02 and f.normalized().dot((pts[0] - c).normalized()) > 0.3:
			through[1] += 1
		for ch in bas["chans"]:
			if int(ch["kind"]) == Basins.RIVER and int(ch["parent"]) == 0 and not (bas["chans"][0] != main):
				_look(w, ch["pts"], (ch["pts"] as PackedVector2Array).size() / 2, on_side)
				_look(w, ch["pts"], (ch["pts"] as PackedVector2Array).size() - 8, on_side)
		b = bas["drains_to"]
	t.check(Basins.is_sea(b, seed) and metres > 3000.0, "following the water from the start lake downstream ends at the sea, %.1f km on" % (metres / 1000.0))
	t.check(on_river[0] >= 12 and on_river[1] == on_river[0], "all along, the current runs downstream (%d of %d places)" % [on_river[1], on_river[0]])
	t.check(through[0] >= 2 and through[1] == through[0], "and in the lakes and pools it moves toward where the river runs out (%d of %d)" % [through[1], through[0]])
	t.check(on_side[1] == on_side[0], "and the side rivers run into the big one (%d of %d places)" % [on_side[1], on_side[0]])
	var wider := true
	for i in range(1, widths.size()):
		if widths[i] < widths[i - 1]:
			wider = false
	t.check(wider and widths[widths.size() - 1] >= 20.0, "the river grows wider toward the sea (%s m)" % [widths])
	w.free()


static func _near(w: VoxelWorld, p: Vector2) -> void:
	w.gen.build_region(Vector2i(floori(p.x / WorldGenerator.REGION), floori(p.y / WorldGenerator.REGION)), true)


## Count one place in the middle of a river, and whether its current runs on
## along its course.
static func _look(w: VoxelWorld, pts: PackedVector2Array, i: int, count: Array) -> void:
	var p := pts[i]
	if not w.in_map_xz(floori(p.x), floori(p.y)):
		return
	_near(w, p)
	count[0] += 1
	var f := w.flow_at(floori(p.x), floori(p.y))
	if f.length() > 0.3 and f.normalized().dot((pts[i + 2] - pts[i - 2]).normalized()) > 0.5:
		count[1] += 1
