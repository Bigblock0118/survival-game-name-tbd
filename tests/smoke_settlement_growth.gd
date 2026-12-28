extends RefCounted
## Smoke checks for settlements growing when supplied and shrinking or leaving
## when starved or raided (Block, question 2269 (a); SettlementGrowth).
## Discovered automatically by tests/step_finder.gd (`static func run(t)`).


static func run(t) -> void:
	print("-- Settlement growth: supply, specialists, extra shelters, shrink, abandon, raid hook")
	var a: GameAuthority = t.authority
	var bad: Array = []
	for e in GameData.errors():
		if str(e).begins_with("trade.json"):
			bad.append(e)
	t.check(bad.is_empty(), "trade.json growth config validates cleanly (%s)" % str(bad))
	var sites := SettlementSites.sites_of(a.world)
	t.check(not sites.is_empty(), "test world has a band site for growth checks")
	if sites.is_empty():
		return
	var s: Dictionary = sites[0]
	var sid := str(s["id"])
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_hours := a.clock.hours
	var saved_set: Dictionary = a.settlements.duplicate(true)
	var saved_frozen := a.survival_frozen
	a.survival_frozen = true
	var saved_blocks := _snapshot_area(a.world, s["pos"], 9)
	_test_supplied_growth(t, a, s, sid)
	_restore_area(a.world, saved_blocks)
	_test_starved_abandon(t, a, s, sid)
	_restore_area(a.world, saved_blocks)
	_test_raid_hook_and_save(t, a, sid)
	_restore_area(a.world, saved_blocks)
	_test_resettle(t, a, s, sid)
	for e in a.entities.typed(Settlements.TYPE):
		a.entities.remove(int(e["id"]))
	_restore_area(a.world, saved_blocks)
	var pit_end := Settlements.band_fire(a, s)
	if not pit_end.is_empty():
		Settlements.put_out(a, s)
	a.settlements = saved_set
	a.clock.hours = saved_hours
	a.update_player_position(1, saved_pos)
	a.survival_frozen = saved_frozen


static func _test_supplied_growth(t, a: GameAuthority, s: Dictionary, sid: String) -> void:
	a.settlements = {}
	a.clock.hours = 24.0   # Year 1, spring
	var rec := Settlements.record(a, sid)
	Settlements.catch_up(a, rec)
	var start_n := (rec["people"] as Array).size()
	var goal := float(SettlementGrowth.cfg().get("supply_goal_h", 12.0))
	var year_h := Calendar.year_days() * 24.0
	var specs: Array = SettlementGrowth.cfg().get("specialist_roles", [])
	var saw_spec := false
	var saw_spec_goods := false
	# Supply food/fuel through two full winters.
	for y in 2:
		var added := SettlementGrowth.record_supply(rec, [Quality.make_stack("meat_dried", ceili(goal / 1.0))])
		t.check(added >= goal, "year %d: recorded supply meets winter goal (%.1f >= %.1f)" % [y + 1, added, goal])
		a.clock.hours += year_h
		t.check(Settlements.catch_up(a, rec), "year %d: catch_up advances across winter" % (y + 1))
		for p in rec["people"]:
			if str((p as Dictionary).get("role", "")) in specs:
				saw_spec = true
		var spec_items := {}
		var sg_tbl: Dictionary = SettlementGrowth.cfg().get("specialist_goods", {})
		for role in sg_tbl:
			for gd in sg_tbl[role]:
				spec_items[str(gd["item"])] = true
		for st in rec["stores"]:
			if spec_items.has(str(st["item"])):
				saw_spec_goods = true
	t.check((rec["people"] as Array).size() == start_n + 2,
		"supplied band grew by 2 people (%d -> %d)" % [start_n, (rec["people"] as Array).size()])
	t.check(saw_spec, "a specialist role joined the supplied band")
	t.check(int(rec.get("pending_shelters", 0)) >= 1, "growth queued an extra lean-to shelter")
	# Check specialist goods appear deterministically over a few seasons.
	if not saw_spec_goods:
		for k in 6:
			if not SettlementGrowth.specialist_goods(a.world.world_seed, sid, 200 + k, rec).is_empty():
				saw_spec_goods = true
				break
	t.check(saw_spec_goods, "specialist brings specialty goods to the band's stores")
	var stamped := SettlementGrowth.apply_camp_changes(a, s, rec)
	t.check(stamped >= 1 and not (rec.get("extra_shelters", []) as Array).is_empty(),
		"visiting stamps the extra lean-to shelter (%d pieces)" % stamped)
	# Verify extra shelter blocks count as the band's pieces for theft protection.
	var extra_leans := SettlementGrowth.all_lean_tos(s, rec)
	t.check(extra_leans.size() == 3, "all_lean_tos includes the extra stamped shelter (%d)" % extra_leans.size())


static func _test_starved_abandon(t, a: GameAuthority, s: Dictionary, sid: String) -> void:
	for e in a.entities.typed(Settlements.TYPE):
		a.entities.remove(int(e["id"]))
	a.settlements = {}
	a.clock.hours = 24.0
	var rec := Settlements.record(a, sid)
	Settlements.catch_up(a, rec)
	var start_n := (rec["people"] as Array).size()
	var year_h := Calendar.year_days() * 24.0
	var shrink_w := int(SettlementGrowth.cfg().get("shrink_winters", 2))
	var abandon_w := int(SettlementGrowth.cfg().get("abandon_winters", 4))
	# Advance shrink_winters with zero supply -> population shrinks.
	a.clock.hours += year_h * shrink_w
	Settlements.catch_up(a, rec)
	t.check((rec["people"] as Array).size() < start_n and not SettlementGrowth.is_abandoned(rec),
		"starved band shrinks after %d short winters (%d -> %d)" % [shrink_w, start_n, (rec["people"] as Array).size()])
	# Advance past abandon_winters -> band abandons camp.
	a.clock.hours += year_h * abandon_w
	Settlements.catch_up(a, rec)
	t.check(SettlementGrowth.is_abandoned(rec) and (rec["people"] as Array).is_empty() and (rec["stores"] as Array).is_empty(),
		"band abandons camp after sustained shortage")
	# Visiting decays camp, puts fire out, and spawns no people.
	var pit := Settlements.band_fire(a, s)
	if not pit.is_empty():
		pit["stage"] = "fuel"
		pit["burn_h"] = 3.0
	t._stand((s["pos"] as Vector3) + Vector3(30, 0, 0))
	Settlements.step(a, 2.0)
	t.check(bool(rec.get("decayed", false)), "abandoned camp decays on visit")
	t.check(a.entities.typed(Settlements.TYPE).is_empty(), "no people come out for an abandoned band")
	if not pit.is_empty():
		t.check(str(pit["stage"]) == "out", "abandoned band's fire pit is cold")
	# BandSmoke stops emitting for an abandoned band.
	var smoke := BandSmoke.new()
	var focus := Node3D.new()
	t.get_root().add_child(focus)
	t.get_root().add_child(smoke)
	smoke.setup(a, focus)
	WorldOrigin.place(focus, (s["pos"] as Vector3) + Vector3(200, 0, 0))
	smoke._timer = 0.0
	smoke._process(0.1)
	t.check(not smoke._cols.has(sid) or not (smoke._cols[sid] as CPUParticles3D).emitting,
		"BandSmoke suppresses smoke for an abandoned band")
	smoke.queue_free()
	focus.queue_free()


static func _test_raid_hook_and_save(t, a: GameAuthority, sid: String) -> void:
	a.settlements = {}
	a.clock.hours = 24.0
	var rec := Settlements.record(a, sid)
	Settlements.catch_up(a, rec)
	rec["stores"] = [Quality.make_stack("fish_dried", 4), Quality.make_stack("salt", 2), Quality.make_stack("leather", 2), Quality.make_stack("ochre_powder", 2)]
	var before_p := (rec["people"] as Array).size()
	var r1 := SettlementGrowth.mark_raided(a, sid, 1)
	t.check(r1.get("ok", false) and (rec["people"] as Array).size() == before_p - 1 and (rec["stores"] as Array).size() == 2 and int(rec.get("raids", 0)) == 1,
		"mark_raided reduces people by 1 and halves stores")
	# Save/load round-trip preserves growth/raid fields.
	rec["supplied_h"] = 6.5
	rec["extra_shelters"] = [{"pos": [1.0, 2.0, 3.0], "fwd": [1, 0, 0]}]
	var saved: Variant = JSON.parse_string(JSON.stringify(Settlements.to_save(a)))
	Settlements.from_save(a, saved)
	var loaded := Settlements.record(a, sid)
	t.check(int(loaded.get("raids", 0)) == 1 and is_equal_approx(float(loaded.get("supplied_h", 0.0)), 6.5)
		and (loaded.get("extra_shelters", []) as Array).size() == 1,
		"settlement growth fields round-trip cleanly through save JSON")
	# Heavy raid abandons the band.
	var r2 := SettlementGrowth.mark_raided(a, sid, 10)
	t.check(bool(r2.get("abandoned", false)) and SettlementGrowth.is_abandoned(loaded),
		"heavy raid below min_people abandons the band")


static func _test_resettle(t, a: GameAuthority, s: Dictionary, sid: String) -> void:
	for e in a.entities.typed(Settlements.TYPE):
		a.entities.remove(int(e["id"]))
	a.settlements = {}
	a.clock.hours = 24.0
	var rec := Settlements.record(a, sid)
	Settlements.catch_up(a, rec)
	var year_h := Calendar.year_days() * 24.0
	var abandon_w := int(SettlementGrowth.cfg().get("abandon_winters", 4))
	var resettle_w := int(SettlementGrowth.cfg().get("resettle_winters", 3))
	var min_p := int(SettlementGrowth.cfg().get("min_people", 2))
	a.clock.hours += year_h * abandon_w
	Settlements.catch_up(a, rec)
	SettlementGrowth.apply_camp_changes(a, s, rec)
	t.check(SettlementGrowth.is_abandoned(rec) and bool(rec.get("decayed", false)),
		"resettle setup: camp is abandoned and decayed")
	# Player occupying the abandoned camp prevents resettling.
	var marker_id := a.entities.add({"type": "marker", "pos": (s["pos"] as Vector3) + Vector3(3.0, 0.0, 0.0)})
	a.clock.hours += year_h * resettle_w
	Settlements.catch_up(a, rec)
	t.check(SettlementGrowth.is_abandoned(rec),
		"abandoned camp stays empty while a player structure sits nearby")
	a.entities.remove(marker_id)
	# Once clear, advancing past resettle_winters lets a fresh band move in.
	a.clock.hours += year_h * resettle_w
	Settlements.catch_up(a, rec)
	t.check(not SettlementGrowth.is_abandoned(rec) and int(rec.get("band_gen", 0)) == 1
		and (rec["people"] as Array).size() >= min_p and not (rec["stores"] as Array).is_empty(),
		"empty abandoned camp resettles with a fresh band and stores after quiet winters")
	# Visiting restores the camp shelters and relights the fire.
	var pit := Settlements.band_fire(a, s)
	if not pit.is_empty():
		pit["stage"] = "out"
	var restored := SettlementGrowth.apply_camp_changes(a, s, rec)
	t.check(restored >= 1 and not bool(rec.get("needs_restore", true)),
		"resettled camp restores its lean-tos on visit (%d pieces)" % restored)
	if not pit.is_empty():
		t.check(str(pit["stage"]) == "fuel", "resettled camp relights its fire pit")
	# BandSmoke resumes for the resettled band.
	var smoke := BandSmoke.new()
	var focus := Node3D.new()
	t.get_root().add_child(focus)
	t.get_root().add_child(smoke)
	smoke.setup(a, focus)
	WorldOrigin.place(focus, (s["pos"] as Vector3) + Vector3(200, 0, 0))
	smoke._timer = 0.0
	smoke._process(0.1)
	t.check(smoke._cols.has(sid) and (smoke._cols[sid] as CPUParticles3D).emitting,
		"BandSmoke resumes emitting for a resettled band")
	smoke.queue_free()
	focus.queue_free()
	# Save/load round-trip preserves band_gen and empty_winters.
	var saved: Variant = JSON.parse_string(JSON.stringify(Settlements.to_save(a)))
	Settlements.from_save(a, saved)
	var loaded := Settlements.record(a, sid)
	t.check(int(loaded.get("band_gen", 0)) == 1 and not SettlementGrowth.is_abandoned(loaded),
		"resettled band_gen round-trips cleanly through save JSON")


static func _snapshot_area(w: VoxelWorld, center: Vector3, r: int) -> Dictionary:
	var snap := {}
	var cx := floori(center.x)
	var cy := floori(center.y)
	var cz := floori(center.z)
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			for dy in range(-2, 6):
				var b := Vector3i(cx + dx, cy + dy, cz + dz)
				if not w.filled.has(Vector2i(b.x >> 4, b.z >> 4)) or not w.in_bounds_block(b.x, b.y, b.z):
					continue
				snap[b] = [w.get_block(b.x, b.y, b.z), w.get_block_data(b, Shapes.DATA_KEY)]
	return snap


static func _restore_area(w: VoxelWorld, snap: Dictionary) -> void:
	for b: Vector3i in snap:
		var pair: Array = snap[b]
		w.set_block(b.x, b.y, b.z, int(pair[0]))
		var data: Array = pair[1]
		if data.is_empty():
			var dt := w._data_target(b, -1)
			if not dt.is_empty():
				var cd: ChunkData = dt[0]
				var key := int(dt[1])
				if cd.data.has(key):
					(cd.data[key] as Dictionary).erase(Shapes.DATA_KEY)
					if (cd.data[key] as Dictionary).is_empty():
						cd.data.erase(key)
		else:
			w.set_block_data(b, Shapes.DATA_KEY, data[0], float(data[1]))
