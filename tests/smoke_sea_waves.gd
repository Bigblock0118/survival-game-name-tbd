extends RefCounted
## Smoke checks for the waves on the deep sea (asked for by Kyle,
## 2026-12-23): the sea's surface rises and falls with wave trains that grow
## with the wind into a storm sea, stand full height only over deep water,
## and can be read by game code at any spot (swimming, breath, boats
## later). Own file so parallel branches don't collide in smoke_sea.gd;
## run from smoke_test.gd with `t` = the smoke test. Makes its own world.


static func run(t) -> void:
	print("-- sea waves: storm seas over deep water, read by swimming")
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
	# The shape of the sea state, from the numbers alone.
	var tr := SeaWaves.trains()
	var c := SeaWaves.cfg()
	var shortest := 1e9
	for l in tr["len"]:
		shortest = minf(shortest, l)
	t.check((tr["kx"] as PackedFloat32Array).size() == SeaWaves.N and shortest >= 8.0,
		"the sea has %d wave trains, none shorter than the water's mesh can show (shortest %.0f m)" % [SeaWaves.N, shortest])
	var calm := SeaWaves.total_m(0.0)
	var gale := SeaWaves.total_m(1.0)
	var storm := SeaWaves.total_m(0.8)
	t.check(calm < 0.15 and gale >= 2.5 and storm > 1.8 and storm > calm * 5.0 and storm < gale and SeaWaves.total_m(0.4) < storm,
		"crests grow with the wind: %.2f m in calm weather, %.2f m in a thunderstorm's wind, %.2f m in a gale" % [calm, storm, gale])
	var steep := 0.0
	var sums_ok := true
	var with_wind := true
	for deg in range(0, 360, 15):
		var dir := Vector2(cos(deg_to_rad(deg)), sin(deg_to_rad(deg)))
		var a := SeaWaves.amps(tr, 1.0, dir)
		var sum := 0.0
		var along := Vector2.ZERO
		for i in SeaWaves.N:
			sum += a[i]
			var k := Vector2(tr["kx"][i], tr["kz"][i])
			steep = maxf(steep, a[i] * k.length())
			along += k.normalized() * a[i]
		if absf(sum - gale) > 0.001:
			sums_ok = false
		if along.dot(dir) < 0.6 * sum:
			with_wind = false
	t.check(sums_ok and with_wind, "whichever way the wind blows the trains running with it carry the whole height")
	t.check(steep < 0.4, "no train stands steeper than a wave can (steepest %.2f)" % steep)
	t.check(SeaWaves.deep_share(float(c["deep_from_m"])) == 0.0 and SeaWaves.deep_share(float(c["deep_full_m"])) == 1.0
		and float(c["deep_full_m"]) <= ChunkMesher.WATER_DEEP and SeaWaves.deep_share(4.0) > 0.0 and SeaWaves.deep_share(4.0) < 1.0,
		"waves stand full height over deep water and fade to none in the shallows")
	# A fixed climate (tests) has a flat sea.
	var deep_at := Vector2.ZERO
	var deep_d := 0.0
	var shallow_at := Vector2.ZERO
	for i in range(1, 60):
		var q := shore - toward * (i * 5.0)
		var d := SeaWaves.sea_depth(w, q.x, q.y)
		if d * SeaWaves.share_at(w, q.x, q.y) > deep_d:
			deep_d = d * SeaWaves.share_at(w, q.x, q.y)   # deep, and clear of the shallows
			deep_at = q
		if shallow_at == Vector2.ZERO and d > 0.2 and d <= float(c["deep_from_m"]):
			shallow_at = q
	t.check(deep_d >= float(c["deep_full_m"]) - 0.01 and shallow_at != Vector2.ZERO,
		"the sea shelves from shallows to deep water out from the shore (deepest read %.1f blocks)" % deep_d)
	var inland := shore + toward * 200.0
	t.check(SeaWaves.sea_depth(w, inland.x, inland.y) == 0.0 and SeaWaves.sea_depth(t.world, 500.5, 500.5) == 0.0, "land and fresh water read as no sea depth")
	Sea.refresh(w, 100.0)
	t.check(not Climate.is_fixed() or (w.wave_hours < 0.0 and SeaWaves.height(w, deep_at.x, deep_at.y) == 0.0), "a fixed climate has no waves")
	# A storm against calm weather, by the F6 weather presets.
	var was_fixed := Climate.is_fixed()
	var was_override := Climate.weather_override()
	Climate.set_fixed(false)
	var top := {}
	var low := {}
	var shallow_top := 0.0
	var inland_any := false
	var moved := 0.0
	for kind in ["clear", "storm", "gale"]:
		Climate.set_weather_override(kind)
		var hi := -9.0
		var lo := 9.0
		var prev := 0.0
		for i in 600:
			var hours := 200.0 + i * 0.0005   # a 16th of a real second a step
			Sea.refresh(w, hours)
			var h := SeaWaves.height(w, deep_at.x, deep_at.y)
			hi = maxf(hi, h)
			lo = minf(lo, h)
			if i > 0 and kind == "gale":
				moved = maxf(moved, absf(h - prev))
			prev = h
			shallow_top = maxf(shallow_top, absf(SeaWaves.height(w, shallow_at.x, shallow_at.y)))
			if SeaWaves.height(w, inland.x, inland.y) != 0.0:
				inland_any = true
		top[kind] = hi
		low[kind] = lo
	var rough := SeaWaves.roughness(w, deep_at.x, deep_at.y)
	t.check(float(top["clear"]) < 0.2 and float(top["storm"]) > 0.3 and float(top["gale"]) > float(top["storm"]) and float(top["gale"]) <= gale + 0.001
		and float(top["gale"]) > 1.5 and float(low["gale"]) < -1.5,
		"over deep water a storm's waves stand far higher than a calm day's (crests %.2f m clear, %.2f m thunderstorm, %.2f m gale; gale troughs %.2f m)" % [top["clear"], top["storm"], top["gale"], low["gale"]])
	t.check(shallow_top == 0.0 and not inland_any, "the shallows by the shore and the land have no waves, storm or not")
	t.check(moved > 0.0 and moved < 0.35, "the surface moves smoothly from moment to moment (%.3f m at most in a 16th of a second)" % moved)
	t.check(absf(rough - gale) < 0.001, "the sea's roughness over deep water in a gale is the gale's crest height")
	# Swimming and breath follow the waves (still Climate gale).
	var flat := Basins.SEA_LEVEL + 1.0
	var crest_h := -9.0
	var crest_hours := 0.0
	var trough_h := 9.0
	var trough_hours := 0.0
	for i in 600:
		var hours := 200.0 + i * 0.0005
		Sea.refresh(w, hours)
		var h := SeaWaves.height(w, deep_at.x, deep_at.y)
		if h > crest_h:
			crest_h = h
			crest_hours = hours
		if h < trough_h:
			trough_h = h
			trough_hours = hours
	var feet := Vector3(deep_at.x, flat - 5.5, deep_at.y)   # under the deepest trough
	Sea.refresh(w, crest_hours)
	var crest_top := flat + Sea.surface_shift(w, deep_at.x, deep_at.y) + crest_h   # (the tide moves the still surface)
	var at_crest := Swimming.surface_at(w, feet)
	var over_blocks := Swimming.surface_at(w, Vector3(deep_at.x, crest_top - crest_h * 0.5, deep_at.y))
	var over_crest := Swimming.surface_at(w, Vector3(deep_at.x, crest_top + 0.1, deep_at.y))
	Sea.refresh(w, trough_hours)
	var trough_top := flat + Sea.surface_shift(w, deep_at.x, deep_at.y) + trough_h
	var at_trough := Swimming.surface_at(w, feet)
	t.check(absf(at_crest - crest_top) < 0.001 and absf(at_trough - trough_top) < 0.001 and at_crest - at_trough > 0.8,
		"a swimmer's water surface rises on a crest and drops in a trough (%.2f m between them)" % (at_crest - at_trough))
	t.check(absf(over_blocks - crest_top) < 0.001 and over_crest == -INF,
		"inside a crest you are still in the water, and above it you aren't")
	_steep_shore(t, w, deep_at)
	_bad_weather(t, w, shore, toward)
	_swimmer(t, w, deep_at)
	_fish(t, w, deep_at)
	_canoe(t, w, deep_at, shallow_at)
	_floating_item(t, w, deep_at, shallow_at)
	Climate.set_weather_override(was_override)
	Climate.set_fixed(was_fixed)
	Sea.refresh(w, 100.0)
	w.free()


## Waves die down before a steep bank (Kyle, 2026-12-26: a row of spikes off
## a beach): a wall of land put in deep water, then taken away again.
static func _steep_shore(t, w: VoxelWorld, deep_at: Vector2) -> void:
	var cc := Vector2i(floori(deep_at.x) >> 4, floori(deep_at.y) >> 4)
	var col: Array = w.column(cc)
	var was: PackedInt32Array = col[0]
	var land := was.duplicate()
	for i in 256:
		if (i & 15) < 4:
			land[i] = Basins.SEA_LEVEL + 1
	col[0] = land
	_forget(w)
	var edge := cc.x * 16 + 4.0
	var z := cc.y * 16 + 8.5
	var near := 0.0
	var step := 0.0
	var prev := 0.0
	for i in 64:
		var share := SeaWaves.share_at(w, edge + i * 0.5, z)
		if i <= 4:
			near = maxf(near, share)
		step = maxf(step, absf(share - prev))
		prev = share
	t.check(near < 0.1 and step <= 0.05 and prev > 0.9,
		"off a wall of land in deep water the waves die down over a stretch, not in one block (%.2f of them 2 m off, %.3f more a half metre at most, %.2f at 32 m)" % [near, step, prev])
	# The renderer's map, spread row by row, holds what the game reads.
	var n := 32   # squares: 8 chunk columns a side
	var map := PackedFloat32Array()
	map.resize(n * n)
	var from := cc - Vector2i(4, 4)
	for k in n * n:
		var bed := SeaWaves.bed_shares(w, from + Vector2i((k % n) >> 2, (k / n) >> 2))
		map[k] = bed[(k % n & 3) + (k / n & 3) * 4] if not bed.is_empty() else 1.0
	for row in n * 2:
		SeaWaves.spread_calm(map, n, row)
	var off := 0.0
	for gz in range(10, 22):
		for gx in range(10, 22):
			off = maxf(off, absf(SeaWaves.eased(map[gx + gz * n]) - SeaWaves._open_cell(w, from * 4 + Vector2i(gx, gz))))
	t.check(off < 0.001, "the water is drawn with the same dying down that swimmers and boats feel (off by %.4f)" % off)
	col[0] = was
	_forget(w)


static func _forget(w: VoxelWorld) -> void:
	w.wave_open.clear()
	w.wave_beds.clear()
	w.wave_depths.clear()


## Bad weather makes a big sea (Kyle, 2026-12-26), and even its deepest
## troughs at the lowest tide leave water over the bed.
static func _bad_weather(t, w: VoxelWorld, shore: Vector2, toward: Vector2) -> void:
	var gale := SeaWaves.total_m(1.0)
	var low := float(GameData.climate("tides")["spring_range_m"])
	var least := 9.0
	for i in range(1, 160):
		var q := shore - toward * (i * 2.0)
		var d := SeaWaves.sea_depth(w, q.x, q.y)
		var share := SeaWaves.deep_share(d)
		if share > 0.0 and d - low > 0.25:
			least = minf(least, d - low - share * gale)
	t.check(least > 0.0 and least < 9.0, "a gale's deepest trough at the lowest tide never bares the sea's bed (%.2f m left at least)" % least)


## A swimmer rides a gale's sea: floating with no keys pressed, the water
## lifts and drops them with it and their eyes stay out of it nearly always.
static func _swimmer(t, w: VoxelWorld, at: Vector2) -> void:
	Climate.set_weather_override("gale")
	var mover := VoxelMover.new(w, EntityManager.new())
	Sea.refresh(w, 200.0)
	var still := Basins.SEA_LEVEL + 1.0 + Sea.surface_shift(w, at.x, at.y)
	var pos := Vector3(at.x, still + SeaWaves.height(w, at.x, at.y) - float(Swimming.cfg()["chest_m"]), at.y)
	var vel := Vector3.ZERO
	var under := 0
	var out := 0
	var hi := -INF
	var lo := INF
	var dt := 1.0 / 60.0
	for i in 3600:
		Sea.refresh(w, 200.0 + i * dt / SeaWaves.SECONDS_PER_HOUR)
		var s := Swimming.surface_at(w, pos)
		if s == -INF:
			out += 1
			pos.y -= dt * 3.0
			continue
		if s > pos.y + Player.EYE:
			under += 1
		var r := Swimming.step(mover, w, pos, vel, false, Vector3.ZERO, false, false, 1.0, dt)
		pos = r["pos"]
		vel = r["vel"]
		hi = maxf(hi, pos.y)
		lo = minf(lo, pos.y)
	t.check(hi - lo > 2.0 and under < 180 and out < 60,
		"a swimmer floating in a gale rides the waves (%.1f m up and down in a minute; eyes under %.1f s, dropped clear of the water %.1f s)" % [hi - lo, under * dt, out * dt])


## Fish and other swimming sea animals ride a gale's waves with the water:
## at every depth they stay under its surface and over the bed, and the box
## that aims at them goes where they are drawn. Crabs stay on the bed.
static func _fish(t, w: VoxelWorld, at: Vector2) -> void:
	Climate.set_weather_override("gale")
	var closest := INF
	var dug := INF
	var top_moves := 0.0
	var boxed := 0.0
	var depth := SeaWaves.sea_depth(w, at.x, at.y)
	var bed := Basins.SEA_LEVEL + 1.0 - depth
	var crab := Animals.make("edible_crab", Vector3(at.x, bed + 0.1, at.y))
	var trout := Animals.make("trout", Vector3(at.x, bed + 4.0, at.y))
	var others := 0.0
	for i in 600:
		Sea.refresh(w, 200.0 + i * 0.0005)
		var still := Basins.SEA_LEVEL + 1.0 + w.tide_m
		var surface := still + SeaWaves.height(w, at.x, at.y)
		for d in [0.4, 1.0, 2.0, 3.0]:
			var her := Animals.make("herring", Vector3(at.x, still - float(d), at.y))
			if her["pos"].y < bed + 0.2:
				continue
			var lift := SeaWaves.lift_of(her)
			closest = minf(closest, surface - (her["pos"].y + lift))
			dug = minf(dug, her["pos"].y + lift - bed)
			top_moves = maxf(top_moves, absf(lift))
			boxed = maxf(boxed, absf(Animals.aabb_of(her).position.y - her["pos"].y - lift))
		others = maxf(others, maxf(absf(SeaWaves.lift_of(crab)), absf(SeaWaves.lift_of(trout))))
	t.check(closest > 0.1 and dug > 0.1 and top_moves > 1.5,
		"in a gale fish ride the waves and stay in the water (%.2f m under it at the nearest, %.2f m over the bed, moved %.1f m at most)" % [closest, dug, top_moves])
	t.check(boxed < 0.001 and others == 0.0, "the box that aims at a fish rides with it; a crab on the bed and fresh water fish stay")
	var her2 := Animals.make("herring", Vector3(at.x, Basins.SEA_LEVEL - 1.0, at.y))
	var t0 := Time.get_ticks_usec()
	for i in 1000:
		SeaWaves.lift_of(her2)
	print("  sea animals' lift in a gale: %.1f us each" % ((Time.get_ticks_usec() - t0) / 1000.0))
	Climate.set_weather_override("clear")
	Sea.refresh(w, 200.0)
	t.check(SeaWaves.lift_of(her2) == 0.0, "a calm sea leaves fish where they are")


## A canoe rides the waves, and big ones from the side roll it (Kyle,
## 2026-12-23): measured over deep water through each kind of weather, for
## a canoe lying each way round the compass.
static func _canoe(t, w: VoxelWorld, deep_at: Vector2, shallow_at: Vector2) -> void:
	var draft := float(Canoes.cfg().get("draft_m", 0.15))
	var worst := {}
	var tips := {}
	var lifted := 0.0
	var ridden := 0.0
	var leaned := 0.0
	for kind in ["clear", "storm", "gale"]:
		Climate.set_weather_override(kind)
		var by_way := PackedFloat32Array()
		by_way.resize(16)
		var tipped := PackedInt32Array()
		tipped.resize(16)
		for i in 1200:
			var hours := 200.0 + i * 0.004
			Sea.refresh(w, hours)
			var y := Basins.SEA_LEVEL + 1.0 + Sea.surface_shift(w, deep_at.x, deep_at.y) - draft
			var h := SeaWaves.height(w, deep_at.x, deep_at.y)
			for d in 16:
				var e := {"pos": Vector3(deep_at.x, y, deep_at.y), "yaw": TAU * d / 16.0}
				var r := Canoes.ride(w, e)
				by_way[d] = maxf(by_way[d], absf(float(r["beam"])))
				if Canoes.roll_state(w, e) == "tip":
					tipped[d] += 1
				if kind == "gale" and d == 0:
					lifted = maxf(lifted, absf(float(r["lift"]) - h))
					leaned = maxf(leaned, maxf(absf(float(r["pitch"])), absf(float(r["roll"]))))
					# Paddled, its place already rides the wave: no lift on top.
					var e2 := {"pos": Vector3(deep_at.x, y + h, deep_at.y), "yaw": 0.0, "rider": 1}
					ridden = maxf(ridden, absf(float(Canoes.ride(w, e2)["lift"])))
					var s := Canoes.surface(w, deep_at.x, deep_at.y, y + h, true)
					lifted = maxf(lifted, absf(s - (y + draft + h)))
		worst[kind] = by_way
		tips[kind] = tipped
	var hi := 0
	var lo := 0
	var gale_w: PackedFloat32Array = worst["gale"]
	for d in 16:
		if gale_w[d] > gale_w[hi]:
			hi = d
		if gale_w[d] < gale_w[lo]:
			lo = d
	var gale_t: PackedInt32Array = tips["gale"]
	var storm_t: PackedInt32Array = tips["storm"]
	var clear_t: PackedInt32Array = tips["clear"]
	var calm_any := 0
	for d in 16:
		calm_any += clear_t[d]
	t.check(lifted < 0.001 and ridden == 0.0 and leaned > 0.1,
		"a canoe on the deep sea rises and falls with the waves and leans with their slope (up to %.0f degrees in a gale)" % rad_to_deg(leaned))
	t.check(gale_t[hi] > 0 and storm_t[hi] > 0 and gale_t[hi] > storm_t[hi],
		"a gale's waves from the side roll a canoe over, a thunderstorm's less often (%d and %d moments of 1200)" % [gale_t[hi], storm_t[hi]])
	t.check(gale_t[lo] == 0 and storm_t[lo] == 0,
		"bow on to the same waves it is never rolled over (slope across it %.2f against %.2f from the side)" % [gale_w[lo], gale_w[hi]])
	t.check(calm_any == 0, "a calm sea never rolls a canoe over")
	Climate.set_weather_override("gale")
	Sea.refresh(w, 200.0)
	var sy := Basins.SEA_LEVEL + 1.0 + Sea.surface_shift(w, shallow_at.x, shallow_at.y) - draft
	var bed := w.ground_height_at(shallow_at.x, shallow_at.y, Basins.SEA_LEVEL + 1.0)
	var still := true
	for d in 16:
		var e3 := {"pos": Vector3(shallow_at.x, sy, shallow_at.y), "yaw": TAU * d / 16.0}
		var r3 := Canoes.ride(w, e3)
		still = still and absf(sy + float(r3["lift"]) - maxf(bed, sy)) < 0.001 and float(r3["beam"]) == 0.0 and Canoes.roll_state(w, e3) == ""
	var hitched := {"pos": Vector3(deep_at.x, Basins.SEA_LEVEL + 1.0 - draft, deep_at.y), "yaw": 0.0, "hitched": 1}
	t.check(still and float(Canoes.ride(w, hitched)["lift"]) == 0.0, "in the shallows by the shore, and hitched up, a canoe lies still in a gale")
	# Left empty at one tide, it is found on the water at every other one.
	var off := 0.0
	var box_off := 0.0
	var low := 0.0
	var parked := {"pos": Vector3(deep_at.x, Basins.SEA_LEVEL + 1.0 - draft, deep_at.y), "yaw": 0.4}
	var beached := {"pos": Vector3(shallow_at.x, Basins.SEA_LEVEL + 1.0 - draft, shallow_at.y), "yaw": 0.4}
	for i in 400:
		Sea.refresh(w, 200.0 + i * 0.9)
		w.tide_m = Sea.tide_m(200.0 + i * 0.9)   # the whole tide at once, not eased after the skip
		low = minf(low, w.tide_m)
		var top := Canoes.surface(w, deep_at.x, deep_at.y, Basins.SEA_LEVEL + 0.5, true)
		off = maxf(off, absf(Canoes.place_now(parked).y + draft - top))
		box_off = maxf(box_off, absf(Canoes.aabb(parked).position.y + draft - top))
		var want := maxf(bed, Canoes.surface(w, shallow_at.x, shallow_at.y, Basins.SEA_LEVEL + 0.5, true) - draft)
		off = maxf(off, absf(Canoes.place_now(beached).y - want))
	t.check(low < -1.5 and off < 0.01 and box_off < 0.01,
		"an empty canoe goes up and down with the tide and the waves, and lies on the bed where the ebb leaves it (tide down to %.1f, off by %.3f and %.3f)" % [low, off, box_off])


static func _floating_item(t: SceneTree, w: VoxelWorld, deep: Vector2, shallow: Vector2) -> void:
	Climate.set_weather_override("gale")
	for at: Vector2 in [deep, shallow]:
		var p := Vector3(at.x, Basins.SEA_LEVEL + 1.0 - FloatingItems.SINK, at.y)
		var e := {"pos": p, "state": {"parts": [{"material": "oak"}]}}
		var follows := FloatingItems.wave_anchor(w, e) == p
		var peak := 0.0
		for i in 64:
			Sea.refresh(w, 200.0 + i * 0.004)
			var lift := FloatingItems.draw_lift(w, p) - Sea.surface_shift(w, at.x, at.y)
			follows = follows and is_equal_approx(lift, SeaWaves.height(w, at.x, at.y))
			peak = maxf(peak, absf(lift))
		t.check(follows and e["pos"] == p and (peak > 0.1 if at == deep else peak == 0.0),
			"floating wood follows gale waves offshore" if at == deep else "floating wood stays level in the shallows")
