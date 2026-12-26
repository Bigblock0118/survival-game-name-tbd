extends RefCounted
## Smoke checks for stone tidal weirs (asked for by Kyle, 2026-12-24: fish
## traps): dry stone built on the sea flats at low water, in arms leading to
## a basket trap, raise its catch while the tide falls and bring in flounder
## and herring. Makes its own world at the shore of the sea nearest the
## start, as smoke_sea_life does. Own file so parallel branches don't
## collide in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- tidal weirs: dry stone on the sea flats leads fish into a basket on the ebb")
	var c := TidalWeirs.cfg()
	# The tide's ebb and flow from the clock alone.
	var ebb := -1.0
	var flood := -1.0
	for i in range(200):
		var h := 100.0 + i * 0.5
		if ebb < 0.0 and TidalWeirs.ebbing(h):
			ebb = h
		if flood < 0.0 and not TidalWeirs.ebbing(h) and Sea.tide_m(h) > Sea.tide_m(h - 0.25) + 0.001:
			flood = h
	t.check(ebb > 0.0 and flood > 0.0, "the tide falls and rises on the clock")
	var plain := {"eel": 0.05, "edible_crab": 0.06}
	var on := TidalWeirs.catch_at(plain, 2, ebb)
	var one := TidalWeirs.catch_at(plain, 1, ebb)
	var mults: Array = c["mult"]
	t.check(t._approx(float(on["eel"]), 0.05 * float(mults[1]), 0.0001) and t._approx(float(one["eel"]), 0.05 * float(mults[0]), 0.0001),
		"a weir multiplies the catch on the ebb, more with two arms in a V")
	t.check(on.has("flounder") and on.has("herring") and not plain.has("flounder"), "on the ebb the weir brings in flounder and herring")
	t.check(TidalWeirs.catch_at(plain, 2, flood) == plain and TidalWeirs.catch_at(plain, 0, ebb) == plain,
		"on the flood, or with no weir, the catch is as before")
	# A world at the shore.
	var a: GameAuthority = t.authority
	var seed: int = t.world.world_seed
	var sb := Basins._near_sea(seed)
	var lk := Basins.lake(sb, seed)
	# The shore straight out from the sea's middle toward the start, or the
	# nearest stretch of it turned to either side that isn't rocky: a rock
	# shelf or sea cliff (TidePools) has no sand flats to work on.
	var toward := (Vector2(512.0, 512.0) - Vector2(lk.x, lk.y)).normalized()
	var shore := Vector2(lk.x, lk.y)
	var first_dir := toward
	var first_shore := Vector2.INF
	for turn in [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05, 1.4, -1.4, 1.75, -1.75, 2.1, -2.1, 2.45, -2.45, 2.8, -2.8, 3.14]:
		toward = first_dir.rotated(turn)
		for i in 400:
			shore = Vector2(lk.x, lk.y) + toward * (i * 4.0)
			if Basins.sea_dist_at(shore.x, shore.y, seed, false) >= 0.0:   # the mainland, not an island on the way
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
	var was: VoxelWorld = a.world
	var keep_pos: Vector3 = a.players[1]["pos"]
	a.world = w
	_on_shore(t, a, w, shore, toward)
	a.world = was
	a.players[1]["pos"] = keep_pos
	w.free()


static func _on_shore(t, a: GameAuthority, w: VoxelWorld, shore: Vector2, toward: Vector2) -> void:
	# Sea flats: water a metre deep or less at high tide, with sea all round.
	var flat := Vector3.INF
	var deep := Vector3.INF
	# Along the shore too: in places it falls off steeply (rock shelves, cliffs).
	var along := Vector2(-toward.y, toward.x)
	for side: float in [0.0, 25.0, -25.0, 50.0, -50.0, 75.0, -75.0, 100.0, -100.0]:
		if flat != Vector3.INF:
			break
		for i in range(4, 120):
			var p := shore - toward * (i * 1.0) + along * side
			var x := floori(p.x)
			var z := floori(p.y)
			if not Sea.at(w, x, z):
				continue
			var d := w.water_surface(x, z) - w.surface_block_y(x, z)
			var ring := true
			for dx in range(-6, 7, 3):
				for dz in range(-6, 7, 3):
					ring = ring and Sea.at(w, x + dx, z + dz)
			# The bed 2 blocks beside it, where the first stone goes, lies as high and is whole.
			var by_side := w.surface_block_y(x + 2, z)
			ring = ring and by_side == w.surface_block_y(x, z) and VoxelDefs.is_solid(w.get_micro((x + 2) * 2, by_side * 2 + 1, z * 2))
			if flat == Vector3.INF and d >= 1 and d <= 1 and ring:
				flat = Vector3(x + 0.5, w.surface_block_y(x, z) + 1, z + 0.5)
			if deep == Vector3.INF and d >= 3:
				deep = Vector3(x + 0.5, w.surface_block_y(x, z) + 1, z + 0.5)
	t.check(flat != Vector3.INF, "found sea flats a metre deep near the shore")
	if flat == Vector3.INF:
		return
	t.check(TidalWeirs.on_flats(a, flat) and (deep == Vector3.INF or not TidalWeirs.on_flats(a, deep)),
		"the flats the tide covers count for a tidal weir; deep water doesn't")
	t.check(not TidalWeirs.on_flats(a, Vector3(flat.x + toward.x * 200.0, flat.y + 5.0, flat.z + toward.y * 200.0)), "dry land isn't tidal flats")
	# At high water dry stone isn't fitted under the sea; at low water it is.
	var bx := floori(flat.x) + 2
	var bz := floori(flat.z)
	var by := floori(flat.y)
	a.players[1]["pos"] = Vector3(bx + 0.5, by + 0.2, bz + 2.5)
	t._clear_inv()
	a.give(1, "granite_rubble", 4)
	var target := {"kind": "voxel", "micro": Vector3i(bx * 2, by * 2 - 1, bz * 2), "normal": Vector3i(0, 1, 0), "fitted": true}
	w.tide_m = 0.0
	t.tick(5000)
	var r := a.request_place(1, t._addr_of("granite_rubble"), target)
	t.check(not r.get("ok", false) and w.get_micro(bx * 2, by * 2, bz * 2) == VoxelDefs.WATER, "at high water stones can't be fitted on the flats")
	w.tide_m = -1.0
	t.tick(5000)
	r = a.request_place(1, t._addr_of("granite_rubble"), target)
	var ds := BlockRegistry.state_of("dry_stone_granite")
	t.check(r.get("ok", false) and w.get_micro(bx * 2, by * 2, bz * 2) == ds, "at low water stones are fitted on the bared flats (%s)" % r.get("reason", ""))
	w.tide_m = 0.0
	# Two arms of stone in a V, leading to a basket trap at the mouth.
	var stones: Array[Vector3i] = []
	for k in range(1, 6):
		for dir: Vector2i in [Vector2i(1, 1), Vector2i(-1, 1)]:
			var x := floori(flat.x) + dir.x * k
			var z := floori(flat.z) + dir.y * k
			var y := w.surface_block_y(x, z) + 1
			if Sea.at(w, x, z):
				var m := Vector3i(x * 2, y * 2, z * 2)
				w.set_micro(m.x, m.y, m.z, ds)
				stones.append(m)
	var n := TidalWeirs.arms(a, "fish_trap", flat)
	t.check(n == 2, "stone arms meeting in a V make a tidal weir at the trap (%d arms, %d stones)" % [n, stones.size()])
	t.check(TidalWeirs.arms(a, "deadfall", flat) == 0, "only basket traps and nets work with a weir")
	# Hours of trapping on the falling tide: more fish with the weir than without.
	var with_w := _catches(a, flat, 1)
	for m in stones:
		w.set_micro(m.x, m.y, m.z, VoxelDefs.WATER)
	w.set_micro(bx * 2, by * 2, bz * 2, VoxelDefs.WATER)
	var without := _catches(a, flat, 1)
	t.check(TidalWeirs.arms(a, "fish_trap", flat) == 0 and with_w > without * 2,
		"a basket trap at a tidal weir catches more fish (%d vs %d)" % [with_w, without])
	t._clear_inv()


## Fish caught by a basket trap at pos over 600 game hours.
static func _catches(a: GameAuthority, pos: Vector3, seed: int) -> int:
	var e := {"type": "trap", "kind": "fish_trap", "pos": pos, "rolled_h": 0.0, "catch": "", "caught_h": -1.0}
	var n := 0
	var keep_h: float = a.clock.hours
	for i in range(600):
		a.clock.hours = float(i + 1)
		e["catch"] = ""
		if Traps.step(a, 50000 + seed, e):
			n += 1
		e["catch"] = ""
		e["rolled_h"] = float(i + 1)
	a.clock.hours = keep_h
	return n
