extends RefCounted
## Smoke checks for river mouths as deltas (Kyle, 2026-12-28: "River mouths:
## wide, muddy deltas with reeds, birds and lots of fish"; Deltas). Found by
## itself (see CLAUDE.md); run it alone with `-- --only=smoke_deltas`.


static func run(t) -> void:
	print("-- river mouths: muddy deltas with reeds, birds and fish")
	var seed: int = t.world.world_seed
	var w := VoxelWorld.new()
	w.set_span(12, 12, 12, 12)
	w.generate(seed, true, [Vector3(500, 0, 500)])
	# Down from the start lake to the river that runs into the sea.
	var b := Vector2i.ZERO
	while not Basins.is_sea(Basins.spills_to(w.gen, b), seed) and Basins.spills_to(w.gen, b) != b:
		b = Basins.spills_to(w.gen, b)
	var river: Dictionary = {}
	var branches: Array = []
	for ch in w.gen._basin(b)["chans"]:
		if ch.has("delta"):
			river = ch
		if ch.has("branch"):
			branches.append(ch)
	t.check(not river.is_empty() and branches.size() >= 1, "the river from the start ends in a delta with side channels (%d)" % branches.size())
	if river.is_empty():
		w.free()
		return
	var d: Vector4 = river["delta"]
	var m := Vector3(d.x, 0.0, d.y)
	w.ensure_regions_near([m], d.z + 20.0)
	var flats := 0
	var mud := 0
	var deep := 0
	var land := 0
	var high := 0
	for dz in range(-int(d.z), int(d.z) + 1, 3):
		for dx in range(-int(d.z), int(d.z) + 1, 3):
			var x := floori(d.x) + dx
			var z := floori(d.y) + dz
			if Deltas.at(w, x + 0.5, z + 0.5) < 0.6:
				continue
			var top := w.water_surface(x, z)
			var h := w.gen_height(x, z)
			if top < 0:
				land += 1
				if h > Basins.SEA_LEVEL + 3:
					high += 1
			elif Sea.at(w, x, z) and w.flow_at(x, z).length() < 0.05:
				flats += 1
				if top - h > 1:
					deep += 1
				if w.soil_at(x, z).x == w.gen._mud:
					mud += 1
	t.check(flats > 100 and deep == 0, "round its mouth lie wide flats, 1.5 m deep at most (%d places, %d deeper)" % [flats, deep])
	t.check(mud * 10 >= flats * 8, "of mud (%d of %d)" % [mud, flats])
	t.check(land > 30 and high * 10 <= land, "the land beside it is low (%d places, %d high)" % [land, high])
	var wet := 0
	var runs := 0
	for ch in branches:
		var pts: PackedVector2Array = ch["pts"]
		for k in [pts.size() / 3, pts.size() / 2, pts.size() * 3 / 4]:
			var x := floori(pts[k].x)
			var z := floori(pts[k].y)
			wet += int(w.water_surface(x, z) == Basins.SEA_LEVEL and w.water_surface(x, z) - w.gen_height(x, z) >= 1)
			runs += int(w.flow_at(x, z).dot(pts[k + 2] - pts[k - 2]) > 0.0)
	t.check(wet == branches.size() * 3 and runs == wet, "its side channels run out to sea across them (%d wet, %d running, of %d)" % [wet, runs, branches.size() * 3])
	var plants := {}
	for e in w.generated_entities:
		var p: Vector3 = (e as Dictionary).get("pos", Vector3.ZERO)
		if str((e as Dictionary).get("type", "")) == "plant" and Vector2(p.x - d.x, p.z - d.y).length() < d.z:
			plants[e["species"]] = int(plants.get(e["species"], 0)) + 1
	t.check(int(plants.get("reeds", 0)) >= 30 and int(plants.get("cattail", 0)) + int(plants.get("rushes", 0)) >= 10,
		"reeds, cattails and rushes stand on it (%d, %d, %d)" % [plants.get("reeds", 0), plants.get("cattail", 0), plants.get("rushes", 0)])
	# Birds gather there and fish are thicker; away from it nothing changes.
	var far := m + Vector3(d.z * 3.0, 0.0, 0.0)
	t.check(Deltas.fish_mult(w, m) >= 1.9 and Deltas.fish_mult(w, far) == 1.0 and Deltas.gather_mult(w, "duck", m) >= 1.9
		and Deltas.gather_mult(w, "red_deer", m) == 1.0, "ducks and fish are twice as many at the mouth, deer aren't")
	var odds := Deltas.odds(w, {"eel": 0.1, "hare": 0.1}, m)
	t.check(float(odds["eel"]) > 0.19 and float(odds["hare"]) == 0.1, "a trap there catches fish twice as fast, and nothing else")
	w.free()
