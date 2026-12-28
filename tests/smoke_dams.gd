extends RefCounted
## Smoke checks for dams (asked for by Block; he chose real pools behind a
## closed dam; Dams). Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- dams hold back real pools")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	# Pools already standing and beaver dams still to fill (laid with the
	# world as columns fill) are set aside while this test builds its own.
	var others: Dictionary = a.dams.duplicate(true)
	a.dams.clear()
	t.set_meta("held_dam_seeds", [])
	var spot := _find_stream(w)
	if spot.is_empty():
		t.check(false, "the test map has a narrow running stream to dam")
		return
	var c: Vector2i = spot["c"]
	var level: int = spot["level"]
	var along: Vector2i = spot["along"]      # the way the water runs
	var across := Vector2i(along.y, along.x)
	# A block dropped in the stream that doesn't close it makes no pool.
	var stone := Vector3i(c.x, level, c.y)
	var was := w.get_block_raw(stone.x, stone.y, stone.z)
	w.set_block(stone.x, stone.y, stone.z, VoxelDefs.DIRT)
	_run_hours(t, a, 0.5)
	t.check(a.dams.is_empty(), "a block in the stream that doesn't close it holds back no pool")
	w.set_block(stone.x, stone.y, stone.z, was)
	_run_hours(t, a, 0.1)
	# The dam: a dirt wall across the channel, two blocks above the water,
	# reaching out until the banks are higher than its top.
	var top := level + 2
	var wall: Array[Vector2i] = []
	for way in [1, -1]:
		for k in range(0 if way == 1 else 1, 24):
			var p: Vector2i = c + across * k * way
			wall.append(p)
			if w.gen_height(p.x, p.y) >= top + 1:
				break
	var saved := {}
	for p in wall:
		# A dry half-height bank top is filled up (a block set on it goes into
		# the step), or the pool's water runs through the gap under the wall.
		var g := w.gen_height(p.x, p.y)
		var from := g if w.is_half_block(p.x, g, p.y) and not w.is_wet_half(p.x, g, p.y) else g + 1
		for y in range(from, top + 1):
			saved[Vector3i(p.x, y, p.y)] = w.get_block_raw(p.x, y, p.y)
			w.set_block(p.x, y, p.y, VoxelDefs.DIRT)
	var up: Vector2i = c - along                     # just upstream of the dam
	var hours0: float = t.clock.hours
	var flow_v0 := w.flow_version
	_run_hours(t, a, 0.1)
	t.check(not a.dams.is_empty(), "a wall across running water starts a pool behind it (%d)" % a.dams.size())
	_run_hours(t, a, 2.0)
	var pool_id := -1
	for id in a.dams:
		pool_id = int(id)
	var lvl := int(a.dams[pool_id]["level"]) if pool_id >= 0 else level
	t.check(lvl > level and w.get_block(up.x, lvl, up.y) == VoxelDefs.WATER,
		"the water behind the dam rises over game time (%d -> %d)" % [level, lvl])
	t.check(lvl <= top + 1, "and never stands higher than the dam's top lets it (%d, top %d)" % [lvl, top])
	t.check(w.water_surface(up.x, up.y) == lvl and w.flow_at(up.x, up.y).length() < 0.01,
		"the pool is still water at its new surface")
	t.check(w.flow_version > flow_v0, "the pool tells the water's look it changed")
	var spill := Vector3.ZERO
	for k in a.dams[pool_id]["spill"]:
		var s := w.spill_info((k as Vector2i).x, (k as Vector2i).y)
		if s.y > spill.y:
			spill = s
	t.check(spill.x > 0.0 and spill.y >= 1.0, "a full pool spills over with a head of fall (%.0f m)" % spill.y)
	var sp: Vector2i = a.dams[pool_id]["spill"][0] if not (a.dams[pool_id]["spill"] as Array).is_empty() else c
	var over := WaterPower.wheel_power_w(w, sp.x, sp.y, "overshot", 1.0, 0.5)
	t.check(over > 0.0, "an overshot wheel under the spill makes power from the dam's head (%.0f W)" % over)
	# Saved and loaded, the pool is the same.
	var saved_pool := Dams.to_save(a.dams)
	var copy := a.dams.duplicate(true)
	Dams.from_save(a, saved_pool)
	t.check(a.dams.size() == copy.size() and int(a.dams[pool_id]["level"]) == lvl
		and (a.dams[pool_id]["cols"] as Dictionary).size() == (copy[pool_id]["cols"] as Dictionary).size(),
		"pools come back from a save")
	# Co-op: the host's pools reach clients in the shared state, and a
	# client's mirror follows them both ways (filled and drained).
	var ns := NetSync.new(w, t.entities, a, t.clock)
	var shared_dams: Dictionary = ns.shared_state().get("dams", {})
	t.check(shared_dams.size() == a.dams.size() and NetSync.STATE_EVERY_MS.has("dams"),
		"dams' pools are part of the state co-op players mirror (%d)" % shared_dams.size())
	var sent: Dictionary = ns.collect(0, false).get("state", {})
	t.check(sent.has("dams"), "and the host sends them")
	var spill_n := (a.dams[pool_id]["spill"] as Array).size()
	var fv := w.flow_version
	NetSync.apply({"state": {"dams": {}}}, w, t.entities, a, 1)
	t.check(a.dams.is_empty() and w.water_surface(up.x, up.y) == level and not w.spills.has(sp),
		"a pool gone on the host clears from a client's world (%d)" % w.water_surface(up.x, up.y))
	NetSync.apply({"state": {"dams": shared_dams}}, w, t.entities, a, 1)
	t.check(a.dams.size() == 1 and w.water_surface(up.x, up.y) == lvl and w.flow_at(up.x, up.y).length() < 0.01
		and (a.dams[pool_id]["spill"] as Array).size() == spill_n and w.spill_info(sp.x, sp.y).x > 0.0,
		"a host's pool and its spill show in a client's world")
	t.check(w.flow_version > fv, "and the client's water look re-reads them")
	# Breach the dam: dig the wall out at the channel and the pool drains.
	for y in range(level - 1, top + 1):
		var b := Vector3i(c.x, y, c.y)
		if saved.has(b):
			w.set_block(c.x, y, c.y, VoxelDefs.AIR)
	_run_hours(t, a, 3.0)
	t.check(a.dams.is_empty() and w.get_block(up.x, level + 1, up.y) != VoxelDefs.WATER,
		"a breached dam's pool drains away")
	t.check(w.water_surface(up.x, up.y) == level and w.flow_at(up.x, up.y).length() > 0.01,
		"and the stream runs again at its old level")
	# Put everything back.
	for b in saved:
		var v: Vector3i = b
		w.set_block(v.x, v.y, v.z, int(saved[b]))
	w.take_edits()
	a.flow.clear()
	a.dam_checks.clear()
	a.dams = others
	w.dam_seeds.append_array(t.get_meta("held_dam_seeds"))
	t.remove_meta("held_dam_seeds")
	t.clock.hours = maxf(t.clock.hours, hours0)


static func _run_hours(t, a: GameAuthority, hours: float) -> void:
	var steps := int(ceil(hours * 60.0 / 2.0))
	for i in steps:
		t.clock.hours += 2.0 / 60.0
		(t.get_meta("held_dam_seeds") as Array).append_array(a.world.dam_seeds)
		a.world.dam_seeds.clear()
		WaterFlow.step(a)
		(t.get_meta("held_dam_seeds") as Array).append_array(a.world.dam_seeds)
		a.world.dam_seeds.clear()
		Dams.step(a)


## A running stream column with banks close on both sides (a narrow channel
## away from the river).
static func _find_stream(w: VoxelWorld) -> Dictionary:
	for z in range(40, 500, 3):
		for x in range(20, 500, 2):
			var lv := w.water_surface(x, z)
			if lv < 0:
				continue
			var f := w.flow_at(x, z)
			if f.length() < 0.05:
				continue
			var along := Vector2i(signi(roundi(f.x / f.length())), 0) if absf(f.x) > absf(f.y) else Vector2i(0, signi(roundi(f.y / f.length())))
			if along == Vector2i.ZERO:
				continue
			var across := Vector2i(along.y, along.x)
			var width := 0
			var ok := true
			for way in [1, -1]:
				var k := 1
				while k < 6 and w.water_surface(x + across.x * k * way, z + across.y * k * way) >= 0:
					k += 1
				if k >= 6:
					ok = false
				width += k
			# Upstream and downstream along the same stretch, water too.
			if ok and width <= 8 and w.water_surface(x - along.x, z - along.y) == lv \
					and w.water_surface(x + along.x, z + along.y) >= 0:
				return {"c": Vector2i(x, z), "level": lv, "along": along}
	return {}
