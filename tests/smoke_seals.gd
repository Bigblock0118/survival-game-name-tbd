extends RefCounted
## Smoke checks for the seals, walrus and otters by the sea (asked for by
## Kyle, 2026-12-24): hauled out on the shore (habitat "coast"), they take
## to the sea when a player comes near, swim out, and come back to haul out
## again (HaulOuts); grey seal bulls in the pupping season and walrus stand
## their ground and bite; the walrus lives only far north; skins, blubber
## and tusks from their carcasses. Own file so parallel branches don't
## collide in smoke_test.gd; run from there with `t` = the smoke test.
## Makes its own world at the shore of the sea nearest the start.

const KINDS := ["grey_seal", "harbour_seal", "walrus", "eurasian_otter"]


static func run(t) -> void:
	print("-- seals, walrus and otters")
	_data(t)
	var seed: int = t.world.world_seed
	var sb := Basins._near_sea(seed)
	var lk := Basins.lake(sb, seed)
	# The shore straight out from the sea's middle toward the start, or the
	# nearest stretch of it turned to either side that isn't rocky: a rock
	# shelf or sea cliff (TidePools) has no beach to haul out on.
	var toward := (Vector2(512.0, 512.0) - Vector2(lk.x, lk.y)).normalized()
	var shore := Vector2(lk.x, lk.y)
	var first_dir := toward
	var first_shore := Vector2.INF
	for turn in [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05, 1.4, -1.4, 1.75, -1.75, 2.1, -2.1, 2.45, -2.45, 2.8, -2.8, 3.14]:
		toward = first_dir.rotated(turn)
		for i in 400:
			shore = Vector2(lk.x, lk.y) + toward * (i * 4.0)
			if Basins.sea_dist_at(shore.x, shore.y, seed) >= 0.0:
				break
		if first_shore == Vector2.INF:
			first_shore = shore
		var side := Vector2(-toward.y, toward.x)
		var sandy := true
		for k in range(-4, 5):
			var p := shore + side * (k * 8.0)
			sandy = sandy and TidePools.rocky(p.x, p.y, seed) <= TidePools.ROCKY_FROM - 0.03
		if sandy:
			break
		if turn == 3.14:
			shore = first_shore
			toward = first_dir
	var w := VoxelWorld.new()
	w.set_span(WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS + 2, WorldGenerator.SPAN_REGIONS + 2)
	w.generate(seed, true, [Vector3(shore.x, 0, shore.y)])
	w.ensure_regions_near([Vector3(shore.x, 0, shore.y)], 200.0)
	var a: GameAuthority = t.authority
	var was: VoxelWorld = a.world
	var pl: Dictionary = a.players[1]
	var was_pos: Vector3 = pl["pos"]
	var was_h: float = a.clock.hours
	var was_vitals: Dictionary = (pl["vitals"] as Dictionary).duplicate(true)
	a.world = w
	w.tide_m = 0.0
	var spot = null
	var inland := shore + toward * 30.0
	var from := Vector3(inland.x, w.ground_height_at(inland.x, inland.y, float(w.size_blocks.y) - 1.0), inland.y)
	for s in 16:
		spot = Strandings.beach_spot(a, from, 700 + s, [10.0, 60.0])
		if spot != null:
			break
	t.check(spot != null, "a beach spot for the seals is found by the sea")
	if spot != null:
		_habitat(t, a, spot)
		_flee_and_return(t, a, spot, toward)
		_cornered(t, a, spot, toward)
		_defend(t, a, spot, toward)
	a.world = was
	pl["pos"] = was_pos
	pl["vitals"] = was_vitals
	a.clock.hours = was_h
	w.free()


static func _data(t) -> void:
	var sp: Dictionary = Animals.cfg("species")
	var ok := true
	for k in KINDS:
		var d: Dictionary = sp.get(k, {})
		if d.is_empty() or str(d.get("habitat", "")) != "coast" or not d.has("hauls_out") \
				or not AnimalModels.has_model(k) or Butchery.carcass_cfg(str(d.get("carcass", ""))).is_empty():
			ok = false
	t.check(ok, "seals, walrus and otters live on the coast, haul out, and have models and carcasses")
	t.check(float(sp["walrus"].get("lat_min", 0.0)) >= 15.0, "the walrus lives only far north, where the sea ice is")
	t.check(sp["grey_seal"].has("defends") and sp["grey_seal"]["defends"].has("months") and sp["walrus"].has("defends")
		and not sp["walrus"]["defends"].has("months"), "grey seal bulls defend in the pupping season, walrus all year")
	var gives := {}
	for k in KINDS:
		for st in Butchery.carcass_cfg(str(sp[k]["carcass"]))["steps"]:
			for g in st["gives"]:
				gives[str(g[0])] = true
	t.check(gives.has("seal_skin") and gives.has("blubber") and gives.has("walrus_hide") and gives.has("walrus_tusk")
		and gives.has("otter_pelt"), "seals give skins and blubber, the walrus its hide and tusks, the otter its pelt")
	var r: Dictionary = GameData.recipes()
	t.check(r.has("scrape_seal") and r.has("brain_tan_seal") and r.has("thong_walrus") and r.has("fur_hat_otter")
		and r.has("foot_wraps_seal") and r.has("tusk_scraper_walrus"), "the skins go through the hide work like other pelts")
	t.check(str(GameData.item("seal_skin_brained").get("smokes_into", "")) == "sealskin"
		and str(GameData.item("otter_pelt_scraped").get("dries_into", "")) == "otter_rawhide", "seal skin smokes into sealskin, otter pelt dries into rawhide")
	t.check(not WildStocks.group_of("grey_seal").is_empty(), "seals are a game stock that hunting thins")
	# Seal liver poisons (sea food that poisons you, Kyle, 2026-12-24).
	t.check(gives.has("seal_liver") and str(GameData.item("seal_liver").get("cooks_into", "")) == "seal_liver_cooked", "seals and the walrus give a liver that cooks")
	var v := Survival.new_vitals()
	WildFoods.after_eating(t.authority, 1, v, "seal_liver_cooked")
	t.check(FoodPoisoning.has(v, "vitamin_a"), "eating seal liver, even cooked, starts liver poisoning")
	for i in int(5.5 / Survival.STEP_HOURS):
		Survival.step(v, Survival.STEP_HOURS, {"air_c": 18.0, "activity": 0.0})
	t.check(not FoodPoisoning.is_ill(v), "nothing shows for some hours")
	for i in int(40.0 / Survival.STEP_HOURS):
		v["water"] = 90.0
		v["kcal"] = 2000.0
		Survival.step(v, Survival.STEP_HOURS, {"air_c": 18.0, "activity": 0.0})
	t.check(not FoodPoisoning.has(v, "vitamin_a") and Survival.health(v) < 100.0 and Survival.health(v) > 60.0,
		"one portion costs some health and passes (health %d)" % roundi(Survival.health(v)))


static func _habitat(t, a: GameAuthority, spot: Vector3) -> void:
	t.check(HaulOuts.coast_ok(a, spot), "a beach just up from the water is coast ground")
	t.check((Animals.habitat_spot(a, "grey_seal", spot.x, spot.z) != null) == HaulOuts.colony_here("grey_seal", spot),
		"grey seals haul out there if it is one of their stretches of coast")
	# Seals keep to some stretches of coast and leave the rest (Kyle,
	# 2026-12-25: some beaches were packed with seals and walrus).
	var used := {"grey_seal": 0, "harbour_seal": 0, "walrus": 0}
	for i in 400:
		var q := Vector3(float(i % 20) * 1024.0 + 100.0, 0, float(i / 20) * 1024.0 + 100.0)
		for sp: String in used:
			if HaulOuts.colony_here(sp, q):
				used[sp] += 1
	t.check(used["grey_seal"] > 80 and used["grey_seal"] < 160, "grey seals haul out on about a third of stretches of coast (%d of 400)" % used["grey_seal"])
	t.check(used["walrus"] < used["grey_seal"] / 1.5, "walrus herds are rarer still (%d of 400)" % used["walrus"])
	t.check(Animals.habitat_spot(a, "walrus", spot.x, spot.z) == null, "no walrus this far south")
	var inland := spot - Vector3(HaulOuts._seaward(a, spot).x, 0, HaulOuts._seaward(a, spot).y) * 40.0
	t.check(Animals.habitat_spot(a, "harbour_seal", inland.x, inland.z) == null, "no seal hauls out well inland")


static func _seal(a: GameAuthority, sp: String, spot: Vector3) -> Dictionary:
	var e := Animals.make(sp, spot)
	var id := a.entities.add(e)
	return a.entities.get_entity(id)


static func _run(a: GameAuthority, e: Dictionary, seconds: float) -> void:
	var dt := 0.1
	for i in int(seconds / dt):
		Animals.step(a, e, dt)
		a.clock.hours += dt * 24.0 / GameClock.REAL_SECONDS_PER_DAY


static func _flee_and_return(t, a: GameAuthority, spot: Vector3, toward: Vector2) -> void:
	var pl: Dictionary = a.players[1]
	a.clock.hours = Calendar.month_days() * 24.0 * 1.5   # spring: no bull defends
	var e := _seal(a, "grey_seal", spot)
	pl["pos"] = spot + Vector3(toward.x, 0, toward.y) * 150.0
	_run(a, e, 2.0)
	t.check(str(e.get("haul", "out")) == "out" and (e["pos"] as Vector3).distance_to(spot) < 0.5,
		"with no one near, a seal lies hauled out where it is")
	var land := Vector2(spot.x, spot.z) + toward * 8.0
	pl["pos"] = Vector3(land.x, a.world.ground_height_at(land.x, land.y, float(a.world.size_blocks.y) - 1.0), land.y)
	_run(a, e, 40.0)
	var p: Vector3 = e["pos"]
	t.check(str(e.get("haul", "")) != "out" and HaulOuts._swimmable(a, p.x, p.z),
		"someone comes near and the seal humps down into the sea")
	t.check(Sea.shore_dist(a.world, p.x, p.z) < Sea.shore_dist(a.world, spot.x, spot.z) - 5.0,
		"it swims out from the shore")
	t.check(p.y > FishHabits.water_here(a, p.x, p.z).y, "it swims in the water, not down on the bed")
	# The player leaves; later it comes back in and hauls out again.
	pl["pos"] = spot + Vector3(toward.x, 0, toward.y) * 150.0
	# It may find no beach to land on from where it swam to and look again
	# a quarter hour later (HaulOuts._swim_out): give it a few tries, since
	# where it swims depends on its id and the hour.
	for k in 6:
		a.clock.hours = maxf(a.clock.hours, float(e.get("back_at_h", a.clock.hours)) + 0.01)
		_run(a, e, 60.0)
		if str(e.get("haul", "")) == "out":
			break
	var q: Vector3 = e["pos"]
	t.check(str(e.get("haul", "")) == "out" and HaulOuts.coast_ok(a, q), "once the beach is quiet it comes back and hauls out again")
	a.entities.remove(int(e["id"]))


## Kyle saw seals freeze (2026-12-25): scared seals with no water in reach
## searched for the sea again every frame (about 34 ms each) and lay stuck
## in their flight pose. Now one that finds no way lies still and keeps watch
## for a while before it looks again, and rests once no one is near.
static func _cornered(t, a: GameAuthority, spot: Vector3, toward: Vector2) -> void:
	var pl: Dictionary = a.players[1]
	a.clock.hours = Calendar.month_days() * 24.0 * 1.5
	var inland := Vector2(spot.x, spot.z) + toward * 60.0
	var p0 := Vector3(inland.x, a.world.ground_height_at(inland.x, inland.y, float(a.world.size_blocks.y) - 1.0), inland.y)
	var e := _seal(a, "harbour_seal", p0)
	pl["pos"] = p0 + Vector3(3, 0, 0)
	Animals.step(a, e, 0.1)
	t.check(e["state"] == "idle" and float(e.get("cornered_h", -INF)) > a.clock.hours,
		"a seal scared far from the water, with no sea in reach, lies still and keeps watch")
	var t0 := Time.get_ticks_usec()
	_run(a, e, 10.0)
	var us := float(Time.get_ticks_usec() - t0) / 100.0
	t.check(us < 300.0, "while cornered it doesn't search for the sea every frame (%d us a step)" % roundi(us))
	pl["pos"] = p0 + Vector3(toward.x, 0, toward.y) * 150.0
	a.clock.hours = float(e["cornered_h"]) + 0.01
	_run(a, e, 2.0)
	t.check(e["state"] == "idle", "once no one is near it rests on where it is")
	a.entities.remove(int(e["id"]))


static func _defend(t, a: GameAuthority, spot: Vector3, toward: Vector2) -> void:
	var pl: Dictionary = a.players[1]
	var v: Dictionary = pl["vitals"]
	a.clock.hours = Calendar.month_days() * 24.0 * 1.5
	var e := _seal(a, "walrus", spot)
	var near := Vector2(spot.x, spot.z) + toward * 1.2
	pl["pos"] = Vector3(near.x, a.world.ground_height_at(near.x, near.y, float(a.world.size_blocks.y) - 1.0), near.y)
	var hp0 := Survival.health(v)
	var heard := []
	var cb := func(p: int, msg: String) -> void:
		if p == 1:
			heard.append(msg)
	a.feedback.connect(cb)
	Animals.step(a, e, 0.1)
	a.feedback.disconnect(cb)
	t.check(e["state"] == "defend" and str(e.get("haul", "out")) == "out", "a walrus stands its ground instead of fleeing")
	t.check(Survival.health(v) < hp0, "and its tusks hurt a player who comes too close")
	t.check(heard.size() > 0 and str(heard[0]).contains("walrus"), "the player is told the walrus won't give ground")
	a.entities.remove(int(e["id"]))
	pl["vitals"] = v
	# Grey seal bulls only in autumn, cows never.
	var g := _seal(a, "grey_seal", spot)
	var bull := WorldGenerator.hash3(int(g["id"]), 0, 0, HaulOuts.SALT) < float(Animals.spec("grey_seal")["defends"]["share"])
	a.clock.hours = Calendar.month_days() * 24.0 * 1.5
	t.check(not HaulOuts.defends(a, g), "no grey seal defends in spring")
	a.clock.hours = Calendar.month_days() * 24.0 * 7.5
	t.check(HaulOuts.defends(a, g) == bull, "in the autumn pupping season the bulls stand their ground, the cows don't")
	a.entities.remove(int(g["id"]))
