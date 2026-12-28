extends RefCounted
## Smoke checks for the short cuts that made the open sea cheap to ask about
## (Kyle, 2026-12-28: "why am i running very slow in the ocean"; his F10 run
## at sea had the main thread at 22 ms a frame, animals 4.6 ms of it, and
## frames of 180 to 230 ms when porpoises fled). Each short cut gives the
## answer the long way round does.
## Run from smoke_test.gd with `t` = the smoke test.


static func run(t) -> void:
	print("-- the sea asked about cheaply (sheets kept per chunk column, the bed from the generator, the floating look's rounds)")
	var seed: int = t.world.world_seed
	var sb := Basins._near_sea(seed)
	var lk := Basins.lake(sb, seed)
	_sheets_kept(t, seed, lk)
	_bed(t, seed, lk)
	_floating_rounds(t)


## `Basins.sea_dist_at` keeps each chunk column's sheets: the same answer as
## working them out for the column each time, and kept after the first ask.
static func _sheets_kept(t, seed: int, lk: Vector4) -> void:
	var worst := 0.0
	var same_inf := true
	for i in 600:
		var ang := i * 0.61
		var rad := lk.z + (float(i % 60) - 30.0) * 24.0
		var x := lk.x + cos(ang) * rad
		var z := lk.y + sin(ang) * rad
		var rect := Rect2(floorf(x / 16.0) * 16.0, floorf(z / 16.0) * 16.0, 16.0, 16.0)
		for isles in [true, false]:
			var by_col := Basins.sea_dist(Basins.seas_for(rect, seed), x, z, seed, isles)
			var by_place := Basins.sea_dist_at(x, z, seed, isles)
			if is_finite(by_col) != is_finite(by_place):
				same_inf = false
			elif is_finite(by_col):
				worst = maxf(worst, absf(by_col - by_place))
	t.check(same_inf and worst == 0.0, "the shore's distance at a place is its chunk column's, to the last digit (off by %s m at most)" % str(worst))
	var x0 := lk.x + 33.3
	var z0 := lk.y - 71.7
	Basins.sea_dist_at(x0, z0, seed)
	var kept = Basins._memo_get("near", Vector2i(floori(x0) >> 4, floori(z0) >> 4), seed)
	t.check(kept != null and (kept as PackedVector4Array) == Basins.seas_for(Rect2((floori(x0) >> 4) * 16.0, (floori(z0) >> 4) * 16.0, 16.0, 16.0), seed),
		"the main thread keeps a chunk column's sheets of sea after the first ask")
	t.check(Basins._memo_get("near", Vector2i(floori(x0) >> 4, floori(z0) >> 4), seed + 1) == null, "and never hands them to another seed")


## `FishHabits.sea_bed` reads the sea's bed from the generator's height where
## the bed still lies as generated, and stands back where it was changed.
static func _bed(t, seed: int, lk: Vector4) -> void:
	var a: GameAuthority = t.authority
	var was: VoxelWorld = a.world
	var w := VoxelWorld.new()
	w.set_span(WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS + 2, WorldGenerator.SPAN_REGIONS + 2)
	# Out from the shore toward the sea's middle, where it is a few metres deep.
	var toward := (Vector2(512.0, 512.0) - Vector2(lk.x, lk.y)).normalized()
	var at := Vector2(lk.x, lk.y)
	for i in 400:
		at = Vector2(lk.x, lk.y) + toward * (i * 4.0)
		if Basins.sea_dist_at(at.x, at.y, seed, false) >= -60.0:
			break
	w.generate(seed, true, [Vector3(at.x, 0, at.y)])
	w.ensure_regions_near([Vector3(at.x, 0, at.y)], 120.0)
	a.world = w
	var top_y := float(w.size_blocks.y) - 1.0
	var looked := 0
	var short := 0
	var wrong := 0
	var deepest := 0.0
	for dz in range(-40, 41, 5):
		for dx in range(-40, 41, 5):
			var x := at.x + dx + 0.3
			var z := at.y + dz + 0.7
			if not Sea.at(w, floori(x), floori(z)):
				continue
			var long := w.ground_height_at(x, z, top_y)   # fills the column
			var bed := FishHabits.sea_bed(w, x, z, top_y)
			looked += 1
			if bed >= 0.0:
				short += 1
				if bed != long:
					wrong += 1
			var wh := FishHabits.water_here(a, x, z)
			if wh.y != long:
				wrong += 1
			deepest = maxf(deepest, wh.x)
	t.check(looked > 50 and short > looked / 2 and wrong == 0,
		"the sea's bed read from the generator's height is the one found by looking down through the water (%d of %d columns read so, %d wrong, deepest %.1f m)" % [short, looked, wrong, deepest])
	# A block set on the bed, and a column never filled: both are left to the long way.
	var bx := floori(at.x) - 30
	var bz := floori(at.y)
	var changed_ok := false
	for k in 40:
		var x := float(bx - k) + 0.3
		var z := float(bz) + 0.3
		if not Sea.at(w, floori(x), floori(z)) or FishHabits.sea_bed(w, x, z, top_y) < 0.0:
			continue
		var g := w.gen_height(floori(x), floori(z))
		w.set_micro(floori(x * 2.0), g * 2 + 2, floori(z * 2.0), VoxelDefs.LIMESTONE)
		var after := FishHabits.sea_bed(w, x, z, top_y)
		var wh := FishHabits.water_here(a, x, z)
		changed_ok = after < 0.0 and wh.y == w.ground_height_at(x, z, top_y) and wh.y == g + 1.5
		break
	t.check(changed_ok, "where a stone was set on the bed the fish look down through the water again, and find it")
	var far := Vector2(at.x, at.y) - toward * 4000.0
	t.check(FishHabits.sea_bed(w, far.x, far.y, top_y) < 0.0 and not w.filled.has(Vector2i(floori(far.x) >> 4, floori(far.y) >> 4)),
		"land no one has filled is not read, and not filled for it")
	t.check(FishHabits.sea_bed(w, at.x - 20.0, at.y, 1.0) < 0.0, "nor a bed above where the fish asks from")
	a.world = was
	_surge_walk(t, w, at)


## With no surge to lay, the storm surge's walk round a player only takes
## water away, and looks only where its water can stand: where a chunk at
## its height was changed (a save brings the flood back in those) or the
## host laid some (smoke_storm_surge drains that). Everywhere else it reads
## no cell.
static func _surge_walk(t, w: VoxelWorld, at: Vector2) -> void:
	var a := GameAuthority.new()
	var em := EntityManager.new()
	var clock := GameClock.new()
	a.setup(w, em, clock)
	a.wildlife = false
	a.people = false
	a.add_player(1, Vector3(at.x, Basins.SEA_LEVEL + 1.0, at.y))
	w.prefill(w.columns_near(Vector3(at.x, 0.0, at.y), 64.0))
	var base := StormSurge.base_cell()
	var cy := (base + 1) >> 5
	# Two sea columns in different chunk columns no one has changed.
	var cols: Array[Vector2i] = []
	for dx in [6, 40, -40, 24, -24]:
		var x := floori(at.x) + int(dx)
		var z := floori(at.y) + 3
		var ch := w.chunk_at(Vector3i(x >> 4, cy, z >> 4))
		if ch == null or ch.modified or StormSurge._kind(w, x, z) != 1:
			continue
		if cols.is_empty() or (cols[0].x >> 4) != (x >> 4):
			cols.append(Vector2i(x, z))
		if cols.size() == 2:
			break
	t.check(cols.size() == 2, "the test sea has two untouched sea columns in different chunk columns")
	if cols.size() < 2:
		a.free()
		return
	for c in cols:
		StormSurge.set_cells(w, c.x, c.y, 2)   # the flood's water, as a save would bring it back
	w.chunk_at(Vector3i(cols[0].x >> 4, cy, cols[0].y >> 4)).modified = true   # only this one was ever changed
	StormSurge.force(0.0)
	clock.hours += float(StormSurge.cfg()["update_h"]) + 0.01
	var steps := 0
	for i in 4000:
		StormSurge.step(a)
		steps += 1
		if i > 0 and int((a.surge.get(1, {}) as Dictionary).get("i", -1)) < 0:
			break
	StormSurge.force(NAN)
	var left_changed := w.get_micro(cols[0].x * 2, base + 1, cols[0].y * 2) == VoxelDefs.WATER
	var left_plain := w.get_micro(cols[1].x * 2, base + 1, cols[1].y * 2) == VoxelDefs.WATER
	t.check(steps < 4000 and not left_changed, "a walk with no surge still drains the flood out of a chunk that was changed (%d steps)" % steps)
	t.check(left_plain, "and passes over land no one changed, where none of its water can stand")
	StormSurge.set_cells(w, cols[1].x, cols[1].y, 0)
	a.free()


## At the end of a round the floating look waits for the next second
## instead of going round the active area's cells again at once (with no
## item near, out at sea, it did that for its whole budget every frame).
static func _floating_rounds(t) -> void:
	var a: GameAuthority = t.authority
	var cells: Array = ActiveArea.cells(a)
	var sc := FloatingItems._new_scan()
	sc["cells"] = cells
	sc["ci"] = cells.size()   # a round's last cell is done
	sc["t"] = Time.get_ticks_usec()
	sc["round_t"] = Time.get_ticks_usec()   # and it began just now
	for i in 5:
		FloatingItems._scan(a, sc, 1000000)
	t.check(not cells.is_empty() and int(sc["ci"]) == cells.size() and (sc["ids"] as Array).is_empty(),
		"the floating items' look waits at the end of a round begun under a second ago (%d cells)" % cells.size())
	var before := Time.get_ticks_usec() - int(FloatingItems.SCAN_PERIOD_S * 1000000.0) - 1000
	sc["round_t"] = before
	FloatingItems._scan(a, sc, 1000000)
	t.check(int(sc["round_t"]) > before and int(sc["ci"]) >= 1 and int(sc["ci"]) < cells.size() + 1,
		"and starts the next round once that second has passed")
