extends RefCounted
## Smoke checks for the sea animals out at sea (asked for by Kyle,
## 2026-12-24): harbour porpoises and white-beaked dolphins that rise to
## breathe, the basking shark only in summer, whales seen far out
## (WhaleSightings) and dead whales washed up on a beach (Strandings),
## butchered for blubber, meat and bone; blubber and shark liver in a fat
## lamp. Own file so parallel branches don't collide in smoke_test.gd; run
## from there with `t` = the smoke test. Makes its own world at the shore of
## the sea nearest the start.

const SWIMMERS := ["harbour_porpoise", "white_beaked_dolphin", "basking_shark"]

const SeaShore := preload("res://tests/sea_shore.gd")

static func run(t) -> void:
	print("-- sea animals: porpoises, dolphins, basking sharks, whales")
	_data(t)
	var seed: int = t.world.world_seed
	# An open stretch of coast, then spots out from it.
	var coast := SeaShore.open_shore(seed)
	var shore := coast[0]
	var toward := coast[1]
	var w := VoxelWorld.new()
	w.set_span(WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS + 2, WorldGenerator.SPAN_REGIONS + 2)
	w.generate(seed, true, [Vector3(shore.x, 0, shore.y)])
	w.ensure_regions_near([Vector3(shore.x, 0, shore.y)], 200.0)
	var a: GameAuthority = t.authority
	var was: VoxelWorld = a.world
	a.world = w
	w.tide_m = 0.0
	_surfacing(t, a, shore, toward)
	_cruising(t, a, shore, toward)
	_sinking(t, a, shore, toward)
	_strandings(t, a, shore, toward)
	_sightings(t, w, shore, toward)
	a.world = was
	w.free()


## Jellyfish and fish near the top go down with the falling tide instead of
## hanging over the water (Kyle, 2026-12-28).
static func _sinking(t, a: GameAuthority, shore: Vector2, toward: Vector2) -> void:
	var spot := Vector3.INF
	for i in range(4, 200):
		var p := shore - toward * (i * 2.0)
		var wh := FishHabits.water_here(a, p.x, p.y)
		if wh.x >= 3.0 and Sea.at(a.world, floori(p.x), floori(p.y)):
			spot = Vector3(p.x, wh.y + wh.x - 0.2, p.y)
			break
	t.check(spot != Vector3.INF, "there is sea 3 m deep near the shore")
	if spot == Vector3.INF:
		return
	var e := Animals.make("moon_jellyfish", spot)
	var id := a.entities.add(e)
	var deep := Animals.make("moon_jellyfish", spot - Vector3(0, 2.2, 0))
	var deep_id := a.entities.add(deep)
	var tide := a.world.tide_m
	var ok := true
	for fall in [0.0, 0.3, 0.8, 1.2]:
		a.world.tide_m = tide - fall
		FishHabits.sink_with_tide(a, e)
		FishHabits.sink_with_tide(a, deep)
		var wh := FishHabits.water_here(a, spot.x, spot.z)
		ok = ok and absf((e["pos"] as Vector3).y - (wh.y + wh.x - FishHabits.UNDER_M)) < 0.03
	t.check(ok, "a jellyfish near the top stays %.1f m under the surface as the tide falls" % FishHabits.UNDER_M)
	t.check(absf((deep["pos"] as Vector3).y - (spot.y - 2.2)) < 0.01, "one already deep enough keeps its height")
	a.world.tide_m = tide
	a.entities.remove(id)
	a.entities.remove(deep_id)


static func _data(t) -> void:
	var sp: Dictionary = Animals.cfg("species")
	var ok := true
	for s in SWIMMERS + ["minke_whale"]:
		var d: Dictionary = sp.get(s, {})
		if d.is_empty() or str(d.get("waters", "")) != "sea" or not AnimalModels.has_model(s) \
				or Butchery.carcass_cfg(str(d.get("carcass", ""))).is_empty():
			ok = false
	t.check(ok, "porpoise, dolphin, basking shark and minke whale are sea animals with models and carcasses")
	t.check(sp["harbour_porpoise"].has("surfaces") and sp["white_beaked_dolphin"].has("surfaces"),
		"porpoises and dolphins rise to breathe")
	t.check(not bool(sp["minke_whale"].get("spawns", true)), "whales never spawn as animals near the shore")
	# The basking shark only from late spring to early autumn.
	var a: GameAuthority = t.authority
	var month_h := Calendar.month_days() * 24.0
	var summer := Animals.night_on_day(a, "basking_shark", month_h * 4.5)
	var winter := Animals.night_on_day(a, "basking_shark", month_h * 10.5)
	t.check(summer and not winter, "basking sharks come in summer, not in winter")
	t.check(Animals.night_on_day(a, "salmon", month_h * 10.5), "months kept by water (river fish) are left to FishWaters")
	t.check(FishWaters.suits(a, "basking_shark", 0.0, 0.0, true) == FishWaters.in_months([2, 6], Calendar.month(a.clock.hours)), "the basking shark spawns only in its sea months")
	# Butchery gives what a whale is good for.
	var gives := {}
	for st in Butchery.carcass_cfg("minke_whale")["steps"]:
		for g in st["gives"]:
			gives[str(g[0])] = int(gives.get(str(g[0]), 0)) + int(g[1])
	t.check(int(gives.get("blubber", 0)) >= 15 and int(gives.get("meat_raw", 0)) >= 20 and int(gives.get("bone", 0)) >= 8,
		"a stranded whale gives a lot of blubber, meat and bone")
	t.check(Lights.is_fuel("blubber") and Lights.is_fuel("shark_liver"), "blubber and shark liver burn in a fat lamp")
	t.check(GameData.item("blubber").has("food"), "blubber is food")


## A porpoise comes up to the surface now and then and keeps its depth between.
static func _surfacing(t, a: GameAuthority, shore: Vector2, toward: Vector2) -> void:
	var spot = null
	for i in range(4, 200):
		var p := shore - toward * (i * 2.0)
		spot = Animals.habitat_spot(a, "harbour_porpoise", p.x, p.y)
		if spot != null:
			break
	t.check(spot != null, "a porpoise finds water deep enough near the shore")
	if spot == null:
		return
	var p: Vector3 = spot
	t.check(Animals.habitat_spot(a, "harbour_porpoise", shore.x + toward.x * 60.0, shore.y + toward.y * 60.0) == null,
		"no porpoise on land or in fresh water")
	var e := Animals.make("harbour_porpoise", p)
	var id := a.entities.add(e)
	var sf: Dictionary = Animals.spec("harbour_porpoise")["surfaces"]
	var wh := FishHabits.water_here(a, p.x, p.z)
	var surface := wh.y + wh.x
	var was_h := a.clock.hours
	var saw_up := false
	var saw_down := false
	var lowest := INF
	for k in 160:
		a.clock.hours = was_h + float(k) * 0.25 * 24.0 / GameClock.REAL_SECONDS_PER_DAY
		SeaSurfacing.step(a, e)
		var y := (e["pos"] as Vector3).y
		if SeaSurfacing.up(id, sf, a.clock.hours):
			saw_up = saw_up or absf(y - (surface - SeaSurfacing.UNDER_M)) < 0.05
		else:
			saw_down = true
			lowest = minf(lowest, y)
	a.clock.hours = was_h
	t.check(saw_up and saw_down and lowest < surface - 0.5, "a porpoise rises to the surface to breathe and dives again")
	a.entities.remove(id)


## A basking shark cruises just under the surface (Kyle, 2026-12-26: "basking
## shark is just sitting at the top of the water"): only its fin and tail tip
## out, following the tide, and it keeps swimming.
static func _cruising(t, a: GameAuthority, shore: Vector2, toward: Vector2) -> void:
	var spot := Vector3.INF
	for i in range(4, 200):
		var p := shore - toward * (i * 2.0)
		var wh := FishHabits.water_here(a, p.x, p.y)
		if FishHabits.depth_fits("basking_shark", wh.x - 1.0) and Sea.at(a.world, floori(p.x), floori(p.y)):
			spot = Vector3(p.x, SeaSurfacing.cruise_y("basking_shark", wh), p.y)
			break
	t.check(spot != Vector3.INF, "a basking shark finds deep enough sea near the shore")
	if spot == Vector3.INF:
		return
	var under := float(Animals.spec("basking_shark")["cruises"]["under_m"])
	var surface := func(p: Vector3) -> float:
		var wh := FishHabits.water_here(a, p.x, p.z, p.y + 1.0)
		return wh.y + wh.x
	t.check(absf(spot.y - (surface.call(spot) - under)) < 0.01, "a basking shark's middle keeps %.2f m under the surface" % under)
	# Its back (the body's top, about 0.55 m over its middle) is under, its
	# dorsal fin (about 1.27 m over) out.
	t.check(spot.y + 0.55 < surface.call(spot) and spot.y + 1.27 > surface.call(spot), "only its dorsal fin and tail tip show over the water")
	var e := Animals.make("basking_shark", spot + Vector3(0, 1.5, 0))
	var id := a.entities.add(e)
	SeaSurfacing.step(a, e)
	t.check(absf((e["pos"] as Vector3).y - (surface.call(e["pos"]) - under)) < 0.03, "a shark left too high goes back under the surface")
	var tide := a.world.tide_m
	a.world.tide_m = tide - 0.9
	SeaSurfacing.step(a, e)
	var low_ok := absf((e["pos"] as Vector3).y - (surface.call(e["pos"]) - under)) < 0.03
	a.world.tide_m = tide
	SeaSurfacing.step(a, e)
	t.check(low_ok and absf((e["pos"] as Vector3).y - (surface.call(e["pos"]) - under)) < 0.03, "it follows the tide down and up")
	# It swims on and never stops for long.
	var pl: Dictionary = a.players[1]
	var was_pp: Vector3 = pl["pos"]
	pl["pos"] = spot + Vector3(500, 0, 500)
	var was_h := a.clock.hours
	var start: Vector3 = e["pos"]
	var idle_steps := 0
	for k in 300:
		a.clock.hours = was_h + float(k) * 0.1 * 24.0 / GameClock.REAL_SECONDS_PER_DAY
		Animals.step(a, e, 0.1)
		if str(e["state"]) == "idle":
			idle_steps += 1
	var moved := Vector2(start.x, start.z).distance_to(Vector2((e["pos"] as Vector3).x, (e["pos"] as Vector3).z))
	a.clock.hours = was_h
	pl["pos"] = was_pp
	t.check(moved > 5.0 and idle_steps < 30, "a basking shark keeps swimming slowly (%.1f m in 30 s, idle %d of 300 steps)" % [moved, idle_steps])
	var p2: Vector3 = e["pos"]
	t.check(not Animals._water_at(a, p2) or absf(p2.y - (surface.call(p2) - under)) < 0.05, "and stays just under the surface as it goes")
	a.entities.remove(id)


## Gulls gather round a dead whale (Kyle, 2026-12-26: "dead wails should
## bring in meat eating birds like seaguls"), stay by it and keep their
## number as the population pass runs.
static func _gulls(t, a: GameAuthority, cr: Dictionary) -> void:
	var cid := int(cr["id"])
	var at: Vector3 = cr["pos"]
	var mine := func() -> Array:
		var out: Array = []
		for g in a.entities.typed_shared("animal"):
			if int(g.get("carcass_of", -1)) == cid:
				out.append(g)
		return out
	var flock: Array = mine.call()
	var c := CarcassGulls.cfg()
	var ring: Array = c["ring_m"]
	var close := true
	for g: Dictionary in flock:
		close = close and str(g["species"]) == "gull" and Vector2(g["pos"].x, g["pos"].z).distance_to(Vector2(at.x, at.z)) <= float(ring[1]) + 0.5
	t.check(flock.size() >= 4 and flock.size() <= int(c["count"][1]) and close,
		"gulls gather round the dead whale as it washes up (%d)" % flock.size())
	t.check(Butchery.describe(cr).contains("gull"), "its description says gulls are picking at it")
	CarcassGulls.gather(a)
	t.check(mine.call().size() == flock.size(), "the population pass doesn't put down more than the flock")
	if not flock.is_empty():
		var one: Dictionary = flock[0]
		a.entities.remove(int(one["id"]))
		CarcassGulls.gather(a)
		t.check(mine.call().size() >= flock.size() - 1 and mine.call().size() <= CarcassGulls.flock_size(cid), "the flock keeps its number while the whale lies there")
	var g2: Array = mine.call()
	if not g2.is_empty():
		var near := true
		var moved := false
		for k in 6:
			a.clock.hours += 0.05
			var goal = CarcassGulls.goal(a, g2[0])
			near = near and goal != null and Vector2((goal as Vector3).x, (goal as Vector3).z).distance_to(Vector2(at.x, at.z)) <= maxf(float(c["stay_m"]), float(ring[1])) + 0.5
			moved = moved or (goal != null and (goal as Vector3) != (g2[0]["pos"] as Vector3))
		t.check(near and moved, "a gull wanders and pecks within %s of the whale" % Units.length(float(c["stay_m"]), 0))


## A dead whale on the beach: placed on dry land by the sea, gulls tell the
## player, and it butchers in many steps.
static func _strandings(t, a: GameAuthority, shore: Vector2, toward: Vector2) -> void:
	var pid := 1
	var pl: Dictionary = a.players[pid]
	var was_pos: Vector3 = pl["pos"]
	var land := shore + toward * 20.0
	pl["pos"] = Vector3(land.x, a.world.ground_height_at(land.x, land.y, float(a.world.size_blocks.y) - 1.0), land.y)
	var heard := []
	var cb := func(p: int, msg: String) -> void:
		if p == pid:
			heard.append(msg)
	a.feedback.connect(cb)
	var id := -1
	for s in 8:
		id = Strandings.strand_near(a, pid, s)
		if id >= 0:
			break
	a.feedback.disconnect(cb)
	t.check(id >= 0, "a whale washes up on a beach near the player")
	if id >= 0:
		var e := a.entities.get_entity(id)
		var p: Vector3 = e["pos"]
		var sd := Sea.shore_dist(a.world, p.x, p.z)
		t.check(e["type"] == "carcass" and str(e["species"]) == "minke_whale" and sd >= 1.0 and sd <= 7.0
			and not Animals._water_at(a, p + Vector3(0, 0.1, 0)), "it lies on dry land a few metres up from the water")
		t.check(float(e["spoil"]) > 0.0 and float(e["spoil"]) < 1.0, "it has been dead a while but isn't rotten yet")
		var gulls := false
		for m in heard:
			gulls = gulls or str(m).contains("Gulls")
		t.check(gulls, "the player hears the gulls over it")
		t.check(Butchery.describe(e).contains("Minke whale") and Butchery.describe(e).contains("flense"),
			"its description says what it is and what comes next")
		t.check(Butchery.steps(e).size() >= 5, "a whale takes many butchery steps")
		_gulls(t, a, e)
		a.entities.remove(id)
		CarcassGulls.gather(a)
		var left := 0
		for g in a.entities.typed_shared("animal"):
			left += 1 if int(g.get("carcass_of", -1)) == id else 0
		t.check(left == 0, "its gulls fly off once the whale is gone")
	# The F6 button washes one up close by, through the authority.
	var n_before := a.entities.typed_shared("carcass").size()
	a.debug_strand_whale(pid)
	var made: Array = a.entities.typed_shared("carcass").duplicate()
	t.check(made.size() == n_before + 1, "the F6 button washes a whale up on the nearest beach")
	for ce: Dictionary in made:
		if ce.get("stranded", false):
			t.check(Vector2(ce["pos"].x, ce["pos"].z).distance_to(Vector2(pl["pos"].x, pl["pos"].z)) <= 151.0,
				"the F6 whale lies within reach of the player")
			a.entities.remove(int(ce["id"]))
	t.check(ReplicaAuthority.args_ok("debug_strand_whale", []), "a co-op client's F6 button reaches the host")
	# The F6 crab button (Kyle, 2026-12-28, testing crabs): one on the sea
	# bed near the player, where a crab can live.
	var crab_id := Animals.debug_spawn_near(a, pid, "edible_crab")
	var crab := a.entities.get_entity(crab_id) if crab_id >= 0 else {}
	t.check(not crab.is_empty() and crab["species"] == "edible_crab"
		and Animals.habitat_spot(a, "edible_crab", crab["pos"].x, crab["pos"].z) != null
		and Vector2(crab["pos"].x, crab["pos"].z).distance_to(Vector2(pl["pos"].x, pl["pos"].z)) <= 62.0
		and ReplicaAuthority.args_ok("debug_spawn_crab", []),
		"the F6 button puts an edible crab on the sea bed near the player, for clients too")
	if crab_id >= 0:
		a.entities.remove(crab_id)
	var sc := Strandings.cfg()
	t.check(float(sc["after_storm_chance"]) > float(sc["chance_per_day"]) * 4.0,
		"whales wash up most often after a storm")
	t.check(not Strandings.stormy_day(a, a.players[pid]["pos"], a.clock.hours), "the tests' still weather brings no storm")
	# The daily roll: never twice on the same day, and only near the sea.
	var day := int(floor(a.clock.hours / 24.0))
	a.set_meta(Strandings.META, day)
	var n0 := a.entities.typed_shared("carcass").size()
	Strandings.step(a)
	t.check(a.entities.typed_shared("carcass").size() == n0, "no stranding is rolled twice in one day")
	a.remove_meta(Strandings.META)
	pl["pos"] = was_pos


## The whale sightings view finds open sea well out from the shore.
static func _sightings(t, w: VoxelWorld, shore: Vector2, toward: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var at := Vector3(shore.x - toward.x * 10.0, 20.0, shore.y - toward.y * 10.0)
	var found := Vector2.INF
	for k in 20:
		found = WhaleSightings.pick_spot(w, at, rng)
		if found != Vector2.INF:
			break
	t.check(found != Vector2.INF and Sea.shore_dist(w, found.x, found.y) < -float(WhaleSightings.cfg()["open_m"]),
		"whales are seen over open sea well out from the shore")
	# Inland is farther from any sea than a whale is ever looked for: the seas
	# are wide, so straight on from one shore can come out at another.
	var clear := float((WhaleSightings.cfg()["dist_m"] as Array)[1]) + 80.0
	var inland := Vector3.INF
	for m in range(300, 6000, 50):
		var p := shore + toward * float(m)
		if Sea.shore_dist(w, p.x, p.y) > clear:
			inland = Vector3(p.x, 20.0, p.y)
			break
	t.check(inland != Vector3.INF, "there is land far from any sea")
	t.check(inland != Vector3.INF and WhaleSightings.pick_spot(w, inland, rng) == Vector2.INF, "no whale is seen from far inland")
