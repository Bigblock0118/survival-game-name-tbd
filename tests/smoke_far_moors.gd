extends RefCounted


static func run(t: SceneTree) -> void:
	var sd: int = t.world.world_seed
	var strata: FastNoiseLite = Geology.noises(sd)[0]
	var found := 0
	var rich := false
	for side: int in [-1, 1]:
		for tile: int in range(3, 7):
			var point := Vector2(side * (tile + 0.5), -side * 4.5) * Geology.FAR_TILE * Geology.REGION
			var d := Geology.nearest_dome(sd, point)
			if d.distance_to(Vector2.ONE * Basins.FIRST * 0.5) < 20000.0 or d.x * side <= 0:
				continue
			var r := Vector2i((d / Geology.REGION).floor())
			var dome := Geology.dome_of(r.x, r.y, sd)
			if dome.is_empty():
				continue
			found += 1
			t.check(Vector2(dome[0], dome[1]) == d and Geology.moor(d.x, d.y, sd, strata) > 0.9, "far region and F6 agree at " + str(d))
			t.check(Geology.vent_of(r.x, r.y, sd).is_empty(), "no vent under a distant moor")
			t.check(Panning._domes(sd, d, Geology.REGION).has(d), "panning sees the distant dome")
			for dx: int in range(1, Geology.REGION):
				if Panning.tin_vein(dome, int(d.x) + dx, int(d.y), strata) > 0.0:
					rich = true
					break
			break
	t.check(found == 2 and rich, "distant granite moors on both sides of the map carry tin")
	t.check(Geology.domes_near(sd, Vector2.ONE * Basins.FIRST * 0.5, 5000.0) == Geology.domes(sd), "nearby dome list and order unchanged")
	# The list of nearby domes is kept once found: asking wider never adds to it.
	var kept := Geology.domes(sd).size()
	Geology.domes_near(sd, Vector2.ONE * Basins.FIRST * 0.5, 40000.0)
	t.check(Geology.domes(sd).size() == kept and Geology.domes(sd + 1) != Geology.domes(sd), "the kept list of domes stays its own seed's, as found (%d)" % (kept / 3))
