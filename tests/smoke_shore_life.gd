extends RefCounted
## Smoke checks for the small life of the beaches and tide pools (ShoreLife;
## asked for by Kyle, 2026-12-28): sand eels, sticklebacks and sand gobies
## spawn in the shallows off the beach, hermit crabs in the tide pools and no
## lake fish there; a frightened sand eel buries itself in the sand and a
## hermit crab draws into its shell, and both come out again. Makes its own
## world at a stretch of rocky shore near the start. Own file; run from
## smoke_test.gd with `t` = the smoke test.

const SMALL := ["sand_eel", "stickleback", "sand_goby", "hermit_crab"]


static func run(t) -> void:
	print("-- small life of the beaches and tide pools")
	_data(t)
	_models(t)
	_in_world(t)


static func _data(t) -> void:
	var sp: Dictionary = Animals.cfg("species")
	var fish: Array = Animals.cfg("stocks")["groups"]["fish"]["species"]
	for s: String in SMALL:
		var d: Dictionary = sp[s]
		t.check(fish.has(s) and str(d["waters"]) == "sea" and ShoreLife.validate(s, d).is_empty(), "%s is a sea animal of the fish stock" % s)
		var gives: Array = Butchery.carcass_cfg(s)["steps"][0]["gives"]
		t.check(gives.size() == 1 and int(gives[0][1]) == 1, "a %s is one mouthful" % s)
		var caught := false
		for k in Animals.cfg("traps"):
			if not str(k).begins_with("_"):
				caught = caught or (Animals.cfg("traps")[k].get("catch", {}) as Dictionary).has(s)
		t.check(caught, "some trap catches %s" % s)
	t.check(not ShoreLife.validate("x", {"pools": "maybe", "shore": {"along_m": [1, 2]}, "hides": {"how": "sand"}}).is_empty(),
		"wrong shore life keys are reported")
	t.check(FileAccess.get_file_as_string("res://data/guide/shore_life.json").contains("Hermit crabs"), "the field guide has a page on them")


static func _models(t) -> void:
	for s: String in SMALL:
		var parts := {}
		for id in 3:
			var m := AnimalModels.build({"type": "animal", "species": s, "id": id}) as AnimalRig
			t.check(m != null and m.gait == ("hermit" if s == "hermit_crab" else "fish"), "%s has a moving model" % s)
			if m == null:
				continue
			for mi in m.find_children("*", "MeshInstance3D", true, false):
				parts[(mi as MeshInstance3D).mesh.get_instance_id()] = true
			m.free()
		# Shared meshes: three crabs are three shells, a head and four legs.
		t.check(parts.size() <= (8 if s == "hermit_crab" else 2), "all %ss share their meshes (%d)" % [s, parts.size()])
	var crab := AnimalModels.build({"type": "animal", "species": "hermit_crab", "id": 1}) as AnimalRig
	crab.tucked = true
	for i in 10:
		crab._hermit_step(0.1, 0.0)
	t.check(not crab.head.visible and not crab.legs[0].visible, "drawn in, only its shell shows")
	crab.tucked = false
	for i in 30:
		crab._hermit_step(0.1, 0.0)
	t.check(crab.head.visible and crab.head.scale.x > 0.99, "then it comes all the way out again")
	crab.free()


static func _in_world(t) -> void:
	var sd: int = t.world.world_seed
	var lk := Basins.lake(Basins._near_sea(sd), sd)
	var at := Vector2.INF
	for i in 20000:
		var ang := i * 0.0007 * TAU
		var p := Vector2(lk.x, lk.y) + Vector2(cos(ang), sin(ang)) * (100.0 + (i % 200) * 12.0)
		if absf(Basins.sea_dist_at(p.x, p.y, sd, false)) < 1.5 and absf(Basins.sea_dist_at(p.x, p.y, sd)) < 1.5 \
				and TidePools.rocky(p.x, p.y, sd) > TidePools.ROCKY_FROM + 0.06 and TidePools.cliff_h(p.x, p.y, sd) == 0.0:
			at = p
			break
	t.check(at != Vector2.INF, "found a rocky stretch of shore")
	if at == Vector2.INF:
		return
	var w := VoxelWorld.new()
	w.set_span(WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS + 2, WorldGenerator.SPAN_REGIONS + 2)
	w.generate(sd, true, [Vector3(at.x, 0, at.y)])
	w.ensure_regions_near([Vector3(at.x, 0, at.y)], 160.0)
	var a := GameAuthority.new()
	var em := EntityManager.new()
	var clock := GameClock.new()
	a.setup(w, em, clock)
	a.clock.hours = 12.0
	a.add_player(1, Vector3(at.x, Basins.SEA_LEVEL + 1.0, at.y))
	_spawning(t, a, at)
	_pools(t, a, at)
	_hiding(t, a)
	a.free()
	em.free()
	clock.free()
	w.free()


## Everything of `sp` alive, wiped and spawned afresh over `minutes` game
## minutes for a player at p.
static func _spawn(a: GameAuthority, sp: String, p: Vector2, minutes: int) -> Array:
	for e in a.entities.typed("animal"):
		a.entities.remove(int(e["id"]))
	a.players[1]["pos"] = Vector3(p.x, Basins.SEA_LEVEL + 1.0, p.y)
	var h: float = a.clock.hours
	for i in minutes:
		a.clock.hours = h + i / 60.0
		Animals._spawn_species(a, 1, sp)
	a.clock.hours = h
	return a.entities.typed("animal")


static func _spawning(t, a: GameAuthority, at: Vector2) -> void:
	# The nearest sandy stretch along the shore, for the fish.
	var beach := Vector2.INF
	for i in 4000:
		var p := at + Vector2.from_angle(i * 2.4) * (20.0 + i * 0.03)
		if absf(Basins.sea_dist_at(p.x, p.y, a.world.world_seed)) < 1.0 and TidePools.rocky(p.x, p.y, a.world.world_seed) < TidePools.ROCKY_FROM - 0.1:
			beach = p
			break
	t.check(beach != Vector2.INF, "found a sandy stretch of shore")
	if beach == Vector2.INF:
		return
	for sp: String in ["sand_eel", "stickleback", "sand_goby"]:
		var got := _spawn(a, sp, beach, 10)
		var bad := 0
		for e in got:
			var p: Vector3 = e["pos"]
			var d := Sea.shore_dist(a.world, p.x, p.z)
			if d > 0.0 or d < -20.0 or not Animals._water_at(a, p):
				bad += 1
		t.check(got.size() > 0 and bad == 0, "%s turn up in the shallows off a beach within 10 minutes (%d, %d misplaced)" % [sp, got.size(), bad])
		t.check(got.size() <= int(Animals.spec(sp)["max_near"]), "no more than max_near of them")
	a.players[1]["pos"] = Vector3(beach.x, Basins.SEA_LEVEL + 1.0, beach.y) + Vector3(60, 0, 60)
	Animals._despawn_far(a)
	t.check(a.entities.typed("animal").is_empty(), "left behind, they are let go sooner than big animals")
	var far := ShoreLife.spawn_spot(a, "sand_eel", Vector3(lerpf(at.x, 512.0, 0.5), 0, lerpf(at.y, 512.0, 0.5)), 0) as Vector3
	t.check(far == Vector3.INF or absf(Sea.shore_dist(a.world, lerpf(at.x, 512.0, 0.5), lerpf(at.y, 512.0, 0.5))) <= ShoreLife.SHORE_REACH_M,
		"none are tried for inland")
	t.check(ShoreLife.spawn_spot(a, "cod", Vector3(at.x, 0, at.y), 0) == null, "other fish spawn as before")


static func _pools(t, a: GameAuthority, at: Vector2) -> void:
	var got := _spawn(a, "hermit_crab", at, 20)
	var out := 0
	for e in got:
		var p: Vector3 = e["pos"]
		if not ShoreLife.in_pool(a.world, floori(p.x), floori(p.z)) or not Animals._water_at(a, p):
			out += 1
	t.check(got.size() >= 2 and out == 0, "hermit crabs turn up on the bottom of the tide pools (%d, %d elsewhere)" % [got.size(), out])
	if got.is_empty():
		return
	var pp: Vector3 = got[0]["pos"]
	t.check(Animals.in_waters(a, "stickleback", pp.x, pp.z) and not Animals.in_waters(a, "trout", pp.x, pp.z)
		and not Animals.in_waters(a, "minnow", pp.x, pp.z) and not Animals.in_waters(a, "cod", pp.x, pp.z),
		"sticklebacks may be in a tide pool, lake fish and cod never")
	# Left alone for a while they walk about, and stay in their pool.
	a.players[1]["pos"] = pp + Vector3(0, 30, 0)
	var from := pp
	var went := 0.0
	for i in 1200:
		a.clock.hours += 0.1 * 24.0 / GameClock.REAL_SECONDS_PER_DAY
		for e in got:
			Animals.step(a, e, 0.1)
		went = maxf(went, from.distance_to(got[0]["pos"]))
	out = 0
	for e in got:
		var p: Vector3 = e["pos"]
		if not ShoreLife.in_pool(a.world, floori(p.x), floori(p.z)):
			out += 1
	t.check(went > 0.05 and out == 0, "they creep about and stay in their pool (%.2f m, %d out)" % [went, out])


static func _steps(a: GameAuthority, e: Dictionary, seconds: float) -> void:
	for i in int(seconds * 10.0):
		a.clock.hours += 0.1 * 24.0 / GameClock.REAL_SECONDS_PER_DAY
		Animals.step(a, e, 0.1)


static func _hiding(t, a: GameAuthority) -> void:
	var crabs := a.entities.typed("animal")
	if not crabs.is_empty():
		var c: Dictionary = crabs[0]
		var home: Vector3 = c["pos"]
		a.players[1]["pos"] = home + Vector3(0.5, 0, 0)
		_steps(a, c, 0.3)
		t.check(ShoreLife.hidden(c) and (c["pos"] as Vector3).distance_to(home) < 0.1, "a hermit crab stops and draws into its shell when you come close")
		t.check(Animals.describe(a, c).contains("shell"), "the crosshair box says so")
		a.players[1]["pos"] = home + Vector3(20, 0, 0)
		_steps(a, c, 20.0)
		t.check(not ShoreLife.hidden(c), "once you have gone it comes out again")
	a.clock.hours = 12.0 + 24.0 * ceilf(a.clock.hours / 24.0)
	var shoal := []
	for i in 40:   # an open sandy place in the shallows
		var at: Vector3 = a.players[1]["pos"]
		var p := Vector2(at.x, at.z) + Vector2.from_angle(i * 2.4) * (30.0 + i * 1.5)
		shoal = _spawn(a, "sand_eel", p, 6)
		if not shoal.is_empty():
			break
	t.check(not shoal.is_empty(), "a shoal of sand eels to frighten")
	if shoal.is_empty():
		return
	var e: Dictionary = shoal[0]
	var was: Vector3 = e["pos"]
	a.players[1]["pos"] = was + Vector3(0.8, 0, 0)
	_steps(a, e, 0.3)
	t.check(str(e["state"]) == "flee", "a sand eel darts away first")
	_steps(a, e, 6.0)
	var pos: Vector3 = e["pos"]
	var bed := FishHabits.water_here(a, pos.x, pos.z).y
	t.check(FishHabits.bed_kind(a, pos.x, pos.z, bed) == "sand", "sand on the sea bed counts as sand, not mud")
	t.check(ShoreLife.hidden(e) and pos.y < bed, "then it buries itself in the sand")
	Animals.scare(a, e, was, 0.1)
	t.check(ShoreLife.hidden(e), "a second fright doesn't bring it out")
	a.players[1]["pos"] = pos + Vector3(30, 0, 0)
	_steps(a, e, 45.0)
	t.check(not ShoreLife.hidden(e) and Animals._water_at(a, e["pos"]), "and swims up again when it is quiet")
	print("   it had swum on to a bed of ", FishHabits.bed_kind(a, e["pos"].x, e["pos"].z, FishHabits.water_here(a, e["pos"].x, e["pos"].z).y))
	e["pos"] = Vector3(pos.x, bed + 0.3, pos.z)   # back over the sand it knows: it may have swum on over rock
	a.clock.hours = 24.0 * floorf(a.clock.hours / 24.0) + 23.5
	_steps(a, e, 30.0)
	t.check(ShoreLife.hidden(e), "at night it sleeps in the sand")
