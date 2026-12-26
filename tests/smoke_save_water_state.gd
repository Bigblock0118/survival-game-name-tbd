extends RefCounted
## Smoke checks that a save keeps the water and dam work still in progress,
## and that a load (F9 too) leaves nothing behind of the world it replaced
## (Grok's save review, fixed for Block, 2026-12-25): the columns waiting
## to be looked at for a new dam, edits whose water wasn't looked at yet,
## the hour lightning last started a fire, and the pools standing before
## the load. Found by tests/step_finder.gd; `t` is the smoke test.


const NONE := Vector2i(-1000000, 0)


static func run(t) -> void:
	print("-- saves keep water and dam work in progress; loads leave none behind")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var keep_p: Dictionary = a.players   # from_save swaps in a copy; the run keeps a hold on player 1
	var keep_checks: Dictionary = a.dam_checks.duplicate()
	var c := _stream(t, a, w)
	if c == NONE:
		t.check(false, "the test map has running water with no pool on it")
		return
	var level := w.water_surface(c.x, c.y)

	# A dam check waiting for its time is saved and comes back.
	var due: float = t.clock.hours + 5.0
	a.dam_checks[c] = due
	var d := a.to_save()
	t.check((d.get("dam_checks", {}) as Dictionary).has(var_to_str(c)),
		"a save keeps the columns waiting to be looked at for a new dam")
	a.dam_checks.clear()
	a.from_save(d)
	t.check(a.dam_checks.has(c) and is_equal_approx(float(a.dam_checks[c]), due),
		"and they come back on load with their time")
	Dams.checks_from_save(a, {"Object(Node,\"script\":null)": 1.0, "Vector2i(1, 2)": "x", "Vector2i(3, 4)": 2.5,
		"Vector2i(5, 6)": INF})
	t.check(a.dam_checks.size() == 1 and a.dam_checks.has(Vector2i(3, 4)),
		"a saved dam check is read only as a column and a game hour (%d kept)" % a.dam_checks.size())

	# Edits beside running water still waiting to be looked at are saved
	# (the queue and the world's edit log), saving changes nothing, and a
	# load puts them back in place of the ones the world before had.
	a.dam_checks.clear()
	var v := Vector3i(c.x, level + 3, c.y)   # open air over the stream
	a.set_meta(WaterFlow.PENDING_META, [[[v], t.clock.hours + 1.0, 0]])
	w.edit_log.append(v + Vector3i(0, 1, 0))
	d = a.to_save()
	var sp_list: Array = d.get("flow_pending", [])
	t.check(sp_list.size() == 2 and (a.get_meta(WaterFlow.PENDING_META) as Array).size() == 1 and w.edit_log.size() == 1,
		"a save keeps the edits whose water wasn't looked at yet, and changes nothing (%d)" % sp_list.size())
	a.set_meta(WaterFlow.PENDING_META, [[[v + Vector3i(0, 2, 0)], t.clock.hours, 0]])
	a.set_meta(Dams.SETTLE_META, [[987654, 16]])
	a.from_save(d)
	var q: Array = a.get_meta(WaterFlow.PENDING_META) if a.has_meta(WaterFlow.PENDING_META) else []
	t.check(q.size() == 2 and (q[0][0] as Array) == [v] and (q[1][0] as Array) == [v + Vector3i(0, 1, 0)],
		"a load puts the saved edits back in place of the ones the world before it had")
	t.check(not a.has_meta(Dams.SETTLE_META) or (a.get_meta(Dams.SETTLE_META) as Array).is_empty(),
		"and drops the beaver ponds that world was still filling, by its pool ids")
	WaterFlow.note_edits(a, -1)
	t.check(a.dam_checks.has(c) and not a.has_meta(WaterFlow.PENDING_META),
		"once looked at after the load, they make the dam check they would have")
	WaterFlow.pending_from_save(a, [{"due": "x", "blocks": PackedInt32Array([1, 2, 3])},
		{"due": 1.0, "blocks": [1, 2, 3]}, {"due": INF, "blocks": PackedInt32Array([1, 2, 3])}])
	t.check(not a.has_meta(WaterFlow.PENDING_META), "saved edits are read only as a game hour and whole block numbers")

	# Lightning's one fire an hour holds through a load.
	var hour := Lightning.hour_now(a)
	a.set_meta(Lightning.FIRE_HOUR_KEY, hour)
	d = a.to_save()
	a.remove_meta(Lightning.FIRE_HOUR_KEY)
	a.set_meta(Lightning.MINUTE_KEY, floori(t.clock.hours * 60.0) + 600)
	a.from_save(d)
	t.check(int(a.get_meta(Lightning.FIRE_HOUR_KEY, -1)) == hour and not Lightning.may_light(a, 0.0),
		"an hour whose fire lightning already started stays spent after a load")
	t.check(not a.has_meta(Lightning.MINUTE_KEY),
		"and a load forgets the last strike minute, so going back in time doesn't skip strikes")
	var old := d.duplicate()
	old.erase("lightning")
	a.from_save(old)
	t.check(not a.has_meta(Lightning.FIRE_HOUR_KEY), "a save with no lightning hour loads with none")

	# The pools standing before a load give their water back (F9 to a save
	# made before the pool was).
	var others: Dictionary = a.dams
	var gen_flow := w.flow_at(c.x, c.y)
	var sp := c + Vector2i(1, 0)
	a.dams = {987654: {"seed": c, "base": level, "level": level + 1, "q": 0.0, "due": INF,
		"cols": {c: [level, gen_flow, level + 1]}, "spill": [sp]}}
	w.set_water_over(c.x, c.y, level + 1, Vector2.ZERO)
	var had_spill := w.spills.has(sp)
	var spill_was = w.spills.get(sp)
	w.spills[sp] = Vector3(1.0, 1.0, 0.1)
	t.check(w.water_surface(c.x, c.y) == level + 1, "a test pool stands over the stream")
	var r := Dams.clear_pools(a)
	t.check(a.dams.is_empty() and w.water_surface(c.x, c.y) == level
		and w.flow_at(c.x, c.y).distance_to(gen_flow) < 0.01 and not w.spills.has(sp),
		"clearing the pools before a load puts the stream's own water and current back, and its spill goes")
	t.check(r.has_point(c) and r.has_point(sp), "and names the columns the water look must read again")
	if had_spill:
		w.spills[sp] = spill_was
	a.dams = others

	a.dam_checks = keep_checks
	a.players = keep_p


## A column of running water no pool stands on, or NONE.
static func _stream(_t, a: GameAuthority, w: VoxelWorld) -> Vector2i:
	for z in range(40, 500, 3):
		for x in range(20, 500, 3):
			if w.water_surface(x, z) < 0 or w.flow_at(x, z).length() <= 0.01:
				continue
			var c := Vector2i(x, z)
			if Dams._pool_at(a, c) < 0 and not w.spills.has(c + Vector2i(1, 0)):
				return c
	return NONE
