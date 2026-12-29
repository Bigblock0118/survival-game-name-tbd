extends RefCounted
## Smoke checks for the spike pass (asked for by Block, 2026-12-23, after his
## F10 runs: storms, water flow, floating items, co-op and animals each held
## single frames). Lightning reads no land no one has filled and skips air
## layers without changing what it hits; water flow looks at edits a slice a
## frame; floating items are found a slice a frame; beaver dams laid with the
## land aren't edits; a host with nobody connected gathers nothing; animals
## past the animal distance aren't drawn. Own file so parallel branches don't
## collide in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- spike pass: storms, water flow, floating items, co-op, animals")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	_lightning(t, a, w, site)
	_water_flow(t, a, w, site)
	_floating(t, a, w)
	_floating_no_items(t, a)
	_beaver_dams(t, w)
	_coop(t, a, w, site)
	_animals(t)
	_slow_frame_animals(t, a, site)


## The highest block over min_height_m in each column, read block by block as
## Lightning.target did before the pass (filled columns only).
static func _slow_top(w: VoxelWorld, x: float, z: float) -> float:
	var c := Lightning.cfg()
	var attract := float(c["attract_m"])
	var best := -INF
	var r := ceili(attract)
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var cx := floori(x) + dx
			var cz := floori(z) + dz
			if Vector2(cx + 0.5 - x, cz + 0.5 - z).length() > attract or not w.in_map_xz(cx, cz) or w.gen_height(cx, cz) < 0:
				continue
			if not w.filled.has(Vector2i(cx >> 4, cz >> 4)):
				continue
			var lo := int(Lightning.ground_y(w, cx, cz) + float(c["min_height_m"]))
			for y in range(lo + int(c["scan_m"]), lo - 1, -1):
				if not w.in_bounds_block(cx, y, cz):
					continue
				var s := w.get_block(cx, y, cz)
				if s == VoxelDefs.AIR or s == VoxelDefs.WATER:
					continue
				best = maxf(best, float(y + 1))
				break
	return best


static func _lightning(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	# A pillar 7 m tall beside the site: the quick read finds the same top.
	var x := site.x + 5
	var z := site.z - 3
	var g := int(Lightning.ground_y(w, x, z))
	var granite := BlockRegistry.id("granite")
	for y in range(g, g + 7):
		w.set_block(x, y, z, granite)
	var hit := Lightning.target(w, null, float(x) + 0.5, float(z) + 0.5)
	t.check(not hit.is_empty() and str(hit["kind"]) == "block" and float(hit["top"]) == float(g + 7) and hit["at"] == Vector3i(x, g + 6, z),
		"a strike skipping air layers still hits the top of a 7 m pillar (%s)" % str(hit))
	var same := true
	for p: Vector2 in [Vector2(x + 0.5, z + 0.5), Vector2(x + 9.5, z + 4.5), Vector2(site.x + 0.5, site.z + 0.5), Vector2(site.x - 14.5, site.z + 11.5)]:
		var h := Lightning.target(w, null, p.x, p.y)
		var top := float(h["top"]) if not h.is_empty() else -INF
		if top != _slow_top(w, p.x, p.y):
			same = false
	t.check(same, "the quick read finds the same tallest block as reading every block")
	# Land no one has filled yet is the generator's, nothing tall: a strike
	# doesn't read it (reading would fill it on this thread). Shown here by
	# taking the pillar's column off the filled list for a moment (the test
	# world is filled whole).
	var cc := Vector2i(x >> 4, z >> 4)
	w.filled.erase(cc)
	var off := Lightning.target(w, null, float(x) + 0.5, float(z) + 0.5)
	var grass := Lightning.grass_candidate(a, float(x) + 0.5, float(z) + 0.5)
	w.filled[cc] = true
	t.check(off.is_empty() or (off["at"] as Vector3i) != Vector3i(x, g + 6, z), "a strike doesn't read land no one has filled (%s)" % str(off))
	t.check(grass.is_empty(), "nor look for dry grass there")
	for y in range(g, g + 7):
		w.set_block(x, y, z, VoxelDefs.AIR)


static func _water_flow(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	# A big batch of edits is looked at a slice at a time with a budget, in
	# order, keeping the hour it fills at; at once without one.
	var before := a.flow.duplicate()
	w.take_edits()
	# Nor edits left waiting by an earlier step: a load in one (smoke_jimbo)
	# puts the edits its save kept back in the queue.
	WaterFlow.pending_from_save(a, [])
	var due := a.clock.hours + float(GameData.survival_cfg("water")["fill_minutes"]) / 60.0
	for i in WaterFlow.EDIT_SLICE * 4:
		w.edit_log.append(Vector3i(site.x + 30 + i % 8, site.y, site.z + 30 + floori(i / 8.0)))
	WaterFlow.note_edits(a, 0)
	var q: Array = a.get_meta(WaterFlow.PENDING_META) if a.has_meta(WaterFlow.PENDING_META) else []
	t.check(q.size() == 1 and int(q[0][2]) == WaterFlow.EDIT_SLICE and is_equal_approx(float(q[0][1]), due),
		"with no time left a slice of the edits is looked at and the rest wait, with their fill hour")
	WaterFlow.note_edits(a, -1)
	t.check(not a.has_meta(WaterFlow.PENDING_META), "without a budget every waiting edit is looked at")
	t.check(a.flow == before, "dry ground edits queue no water (%d)" % (a.flow.size() - before.size()))


static func _floating(t, a: GameAuthority, w: VoxelWorld) -> void:
	# The look finds an item in the river a slice a frame; the step moves only those.
	var spot := Vector3.ZERO
	var found := false
	var c: Vector3 = (a.players[1]["pos"] as Vector3)
	for r in range(0, 400, 4):
		for k in 16:
			var ang := TAU * k / 16.0
			var x := floori(c.x + cos(ang) * r)
			var z := floori(c.z + sin(ang) * r)
			var s := w.water_surface(x, z)
			if s >= 0 and w.filled.has(Vector2i(x >> 4, z >> 4)) and w.flow_at(x, z).length() > 0.05 and w.get_block(x, s, z) == VoxelDefs.WATER:
				spot = Vector3(x + 0.5, s + 0.6, z + 0.5)
				found = true
				break
		if found:
			break
	if not found:
		t.check(true, "(no running water near the test player: floating look not checked)")
		return
	var id := a._spawn_item(Quality.make_stack("stick", 1), spot)
	var sc := FloatingItems._new_scan()
	sc["ids"] = [id]
	FloatingItems._scan(a, sc, 0)
	t.check((sc["wet"] as Dictionary).has(id), "the look finds a stick lying in the river")
	a.set_meta(FloatingItems.SCAN_META, sc)
	a.floated_until = a.clock.hours - 2.0 * float(GameData.survival_cfg("water")["float_step_minutes"]) / 60.0
	FloatingItems.step_all(a, 100000)
	var p: Vector3 = a.entities.get_entity(id)["pos"]
	t.check(p.distance_to(spot) > 0.01, "a stick found in the river drifts at the next step (%s -> %s)" % [str(spot), str(p)])
	a.entities.remove(id)
	a.floated_until = a.clock.hours - 2.0 * float(GameData.survival_cfg("water")["float_step_minutes"]) / 60.0
	FloatingItems.step_all(a, 100000)
	t.check(not (sc["wet"] as Dictionary).has(id), "a stick no longer there is dropped from the list")
	# Paced: a call looks at about the share of last round's items its time is
	# of SCAN_PERIOD_S, never fewer than SCAN_MIN.
	var paced := FloatingItems._new_scan()
	paced["ids"] = range(1000000, 1000400)
	paced["n"] = 400
	paced["t"] = Time.get_ticks_usec() - 100000
	FloatingItems._scan(a, paced, 100000)
	t.check(int(paced["i"]) >= 30 and int(paced["i"]) <= 60, "a tenth of a second looks at about a tenth of the items (%d of 400)" % int(paced["i"]))
	a.remove_meta(FloatingItems.SCAN_META)


## With no item anywhere in the active area (far out at sea) the look ends:
## it went round the empty cells for ever, and the game hung (the bug hunt,
## 2026-12-24). Before the fix this check never came back.
static func _floating_no_items(t, a: GameAuthority) -> void:
	var was: Vector3 = a.players[1]["pos"]
	a.players[1]["pos"] = Vector3(60000.5, 20.0, 60000.5)   # no land made there, so no items
	var n := 0
	for cell in ActiveArea.cells(a):
		n += a.entities.item_ids_in_square(Vector2(cell) * ActiveArea.CELL, ActiveArea.CELL).size()
	var sc := FloatingItems._new_scan()
	var t0 := Time.get_ticks_usec()
	FloatingItems._scan(a, sc, 1000)
	FloatingItems._scan(a, sc, 0)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	t.check(n == 0 and (sc["wet"] as Dictionary).is_empty() and ms < 100.0,
		"with no item in the active area the floating look ends (%d items, %.1f ms)" % [n, ms])
	# A few items left over from the place before, then an area with none
	# (Kyle's freeze on a beach, 2026-12-24): counting those first must not
	# let the walk over the empty cells go on for ever.
	var left := FloatingItems._new_scan()
	left["ids"] = [1000000, 1000001, 1000002]
	left["n"] = 400
	left["t"] = Time.get_ticks_usec() - 250000
	t0 = Time.get_ticks_usec()
	FloatingItems._scan(a, left, 100000)
	ms = (Time.get_ticks_usec() - t0) / 1000.0
	t.check(int(left["i"]) == 0 and (left["ids"] as Array).is_empty() and ms < 100.0,
		"a few items left from the last place, then an area with none: the look ends (%.1f ms)" % ms)
	a.players[1]["pos"] = was


static func _beaver_dams(t, w: VoxelWorld) -> void:
	w.take_edits()
	BeaverDams.stamp(w)
	t.check(w.edit_log.is_empty() and not w.quiet_edits, "beaver dams laid with the land aren't logged as edits (water flow, dams)")


static func _coop(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	var sync := NetSync.new(w, t.entities, a, t.clock)
	sync._dirty[123456] = true
	sync._removed[654321] = true
	var had_net := w.net_track
	w.net_track = true
	w.set_block(site.x + 3, site.y + 6, site.z + 3, BlockRegistry.id("granite"))
	w.set_block(site.x + 3, site.y + 6, site.z + 3, VoxelDefs.AIR)
	w.net_track = had_net
	t.check(not w.net_dirty.is_empty(), "an edit marks its chunk for co-op")
	sync.drop_changes()
	t.check(sync._dirty.is_empty() and sync._removed.is_empty() and w.net_dirty.is_empty(),
		"a host with nobody connected drops what changed instead of gathering it")
	t.check(sync._trails_whole, "and sends trails whole to whoever joins next")
	w.take_edits()


static func _animals(t) -> void:
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	views.set_animal_distance(128.0)
	t.check(views.animal_drawn(Vector3(100, 0, 0), Vector3.ZERO) and not views.animal_drawn(Vector3(140, 0, 0), Vector3.ZERO),
		"animals are drawn within the animal distance and not past it")
	t.check(views.animal_drawn(Vector3(9000, 0, 0), Vector3(INF, INF, INF)), "with no camera known every animal is drawn")
	views.set_animal_distance(1.0)
	t.check(views.animal_drawn(Vector3(AnimalFar.FAR_M - 1.0, 0, 0), Vector3.ZERO), "the animal distance is never under the joined-mesh distance")
	views.free()
	ents.free()
	var p: Array = GameSettings.PRESETS
	t.check(int(p[0]["animal_m"]) < int(p[1]["animal_m"]) and int(p[1]["animal_m"]) < int(p[2]["animal_m"]),
		"Low draws animals the shortest way, High the furthest")
	t.check(Animals.FAR_BUDGET_US > 0, "far and calm animal steps keep to a frame budget")


## A frame as long as a far step or longer (Animals.FAR_WILD_STEP_S): far
## animals still step as far ones, within the frame budget, each the frame's
## time or waiting with it banked. They stepped as near ones, all at once, so
## the frame after a slow frame was slow too (the walk check, 2026-12-29).
static func _slow_frame_animals(t, a: GameAuthority, site: Vector3i) -> void:
	var saved_pos: Vector3 = a.players[1]["pos"]
	var gy := a.world.ground_height_at(site.x + 0.5, site.z + 0.5, site.y + 3.0)
	var start := Vector3(site.x + 0.5, gy, site.z + 0.5)
	a.players[1]["pos"] = start + Vector3(Animals.FAR_WILD_M + 20.0, 0, 0)
	if a.has_meta(Animals.FAR_META):
		a.remove_meta(Animals.FAR_META)
	var ids: Array[int] = []
	for i in 40:
		var at := start + Vector3(0, 0, float(i) * 0.5)
		var e := Animals.make("red_deer", at)
		e["state"] = "walk"
		e["goal"] = at + Vector3(0, 0, 3.0)
		e["until_h"] = a.clock.hours + 1.0
		ids.append(a.entities.add(e))
	var dt := Animals.FAR_WILD_STEP_S * 1.5
	Animals.step_all(a, dt)
	var fm: Dictionary = a.get_meta(Animals.FAR_META) if a.has_meta(Animals.FAR_META) else {}
	var far := 0
	var timed := 0
	for id in ids:
		if not fm.has(id):
			continue
		far += 1
		var phase := fposmod(float(id) * 0.618, 1.0) * Animals.FAR_WILD_STEP_S
		var left := float(fm[id])
		if absf(left - phase) < 0.001 or absf(left - (phase + dt)) < 0.001:
			timed += 1
	t.check(far == ids.size(), "after a %.2f s frame every far animal still steps as a far one, within the frame budget (%d of %d)" % [dt, far, ids.size()])
	t.check(timed == ids.size(), "each stepped the frame's time or waits with it banked (%d of %d)" % [timed, ids.size()])
	for id in ids:
		a.entities.remove(id)
	if a.has_meta(Animals.FAR_META):
		a.remove_meta(Animals.FAR_META)
	a.players[1]["pos"] = saved_pos
