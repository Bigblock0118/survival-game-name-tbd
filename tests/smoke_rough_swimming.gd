extends RefCounted


static func run(t) -> void:
	var seed: int = t.world.world_seed
	var lk := Basins.lake(Basins._near_sea(seed), seed)
	# From the sea's middle toward the start: the shore, then spots out from it.
	var toward := (Vector2(512.0, 512.0) - Vector2(lk.x, lk.y)).normalized()
	var shore := Vector2(lk.x, lk.y)
	for i in 400:
		shore = Vector2(lk.x, lk.y) + toward * (i * 4.0)
		if Basins.sea_dist_at(shore.x, shore.y, seed, false) >= 0.0:   # the mainland, not an island on the way
			break
	var mid := shore - toward * 150.0
	var w := VoxelWorld.new()
	w.set_span(WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS + 2, WorldGenerator.SPAN_REGIONS + 2)
	w.generate(seed, true, [Vector3(mid.x, 0, mid.y)])
	w.ensure_regions_near([Vector3(mid.x, 0, mid.y)], 260.0)
	var deep_at := Vector2.ZERO
	var deep_d := 0.0
	var shallow_at := Vector2.ZERO
	for i in range(1, 60):
		var q := shore - toward * (i * 5.0)
		var d := SeaWaves.sea_depth(w, q.x, q.y)
		if d * SeaWaves.share_at(w, q.x, q.y) > deep_d:
			deep_d = d * SeaWaves.share_at(w, q.x, q.y)   # deep, and clear of the shallows
			deep_at = q
		if shallow_at == Vector2.ZERO and d > 0.2 and d <= float(SeaWaves.cfg()["deep_from_m"]):
			shallow_at = q
	var fixed := Climate.is_fixed()
	var weather := Climate.weather_override()
	Climate.set_fixed(false)
	var a := GameAuthority.new()
	var mirror := ReplicaAuthority.new()
	var entities := EntityManager.new()
	var clock := GameClock.new()
	a.setup(w, entities, clock)
	var sync := NetSync.new(w, entities, a, clock)
	var mover := VoxelMover.new(w, entities)
	var calm_kcal := 0.0
	for kind in ["clear", "gale", "clear"]:
		Climate.set_weather_override(kind)
		Sea.refresh(w, 200.0)
		var y := Basins.SEA_LEVEL + 1.0 + Sea.surface_shift(w, deep_at.x, deep_at.y)
		var pos := Vector3(deep_at.x, y + SeaWaves.height(w, deep_at.x, deep_at.y) - 1.3, deep_at.y)
		a.add_player(2, pos)
		var depth := PlayerSurvival.water_depth(a, 2)
		var vit := Survival.new_vitals()
		Survival.step(vit, 0.1, {"burn_mult": PlayerSurvival.swim_burn(a, 2, depth)})
		NetSync.apply_fast(sync.fast(2)[0], entities, mirror, clock, 2)
		var drift := mirror.swim_drift(pos)
		var r := Swimming.step(mover, w, pos, Vector3.ZERO, false, Vector3.ZERO, false, false, 1.0, 0.1, true, drift)
		var moved: Vector3 = r["pos"] - pos
		var across := Vector2(moved.x, moved.z)
		if kind == "clear":
			calm_kcal = float(vit["kcal"])
			t.check(drift == Vector2.ZERO and across.length() < 0.001 and PlayerSurvival.swim_burn(a, 2, depth) == 1.0,
				"calm water adds neither drift nor effort, including after a gale")
		else:
			var dir: Vector2 = SeaWaves.state(w, pos.x, pos.z, w.wave_hours)["dir"]
			t.check(across.dot(dir) > 0.01 and float(vit["kcal"]) < calm_kcal, "a gale carries a swimmer downwind and burns extra food")
			var bank := Vector3(shallow_at.x, y - 1.3, shallow_at.y)
			a.update_player_position(2, bank)
			t.check(shallow_at != Vector2.ZERO and a.swim_drift(bank) == Vector2.ZERO and PlayerSurvival.swim_burn(a, 2, 1.3) == 1.0,
				"the shallows stay calm in a gale")
	Climate.set_weather_override(weather)
	Climate.set_fixed(fixed)
	mirror.free()
	a.free()
	clock.free()
	entities.free()
	w.free()
