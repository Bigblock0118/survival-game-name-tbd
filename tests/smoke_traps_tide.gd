extends RefCounted
## Smoke checks for sea traps following the tide (Block, question 2457):
## basket fish traps and baited gorge lines set in sea water catch nothing
## while the ebb leaves them dry, start catching again when the sea covers
## them, and show as stranded in their target hint on bared sand. Freshwater
## traps do not change. Also verifies authority-side filling and drinking
## refuse tide-drained sea cells. Own file, auto-discovered by step_finder.


static func run(t) -> void:
	print("-- traps and the tide: sea traps stop when bare, resume when covered, hint stranded")
	var a: GameAuthority = t.authority
	var seed: int = t.world.world_seed
	var lk := Basins.lake(Basins._near_sea(seed), seed)
	var toward := (Vector2(512.0, 512.0) - Vector2(lk.x, lk.y)).normalized()
	var shore := Vector2(lk.x, lk.y)
	for i in 400:
		shore = Vector2(lk.x, lk.y) + toward * (i * 4.0)
		if Basins.sea_dist_at(shore.x, shore.y, seed, false) >= 0.0:
			break
	var w := VoxelWorld.new()
	w.set_span(WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS + 2, WorldGenerator.SPAN_REGIONS + 2)
	w.generate(seed, true, [Vector3(shore.x, 0, shore.y)])
	w.ensure_regions_near([Vector3(shore.x, 0, shore.y)], 200.0)
	var world_was: VoxelWorld = a.world
	var pos_was: Vector3 = a.players[1]["pos"]
	var clock_was: float = a.clock.hours
	var fixed_was: bool = Climate.is_fixed()
	var frozen_was: bool = a.survival_frozen
	var water_was: float = float(a.vitals(1)["water"])
	var created_ids: Array[int] = []
	a.world = w
	a.survival_frozen = true
	Climate.set_fixed(true)
	t._clear_inv()
	_run_checks(t, a, w, lk, toward, shore, created_ids)
	for tid in created_ids:
		a.entities.remove(tid)
	t._clear_inv()
	a.vitals(1)["water"] = water_was
	a.world = world_was
	a.update_player_position(1, pos_was)
	a.clock.hours = clock_was
	Climate.set_fixed(fixed_was)
	a.survival_frozen = frozen_was
	w.free()


static func _run_checks(t, a: GameAuthority, w: VoxelWorld, lk: Vector4, toward: Vector2, shore: Vector2, created_ids: Array[int]) -> void:
	# Find a sea column for a controlled 1 m deep flat, and a deeper 3 m column.
	var sx: int = floori(lk.x + toward.x * 300.0)
	var sz: int = floori(lk.y + toward.y * 300.0)
	var dx: int = sx + 6
	var dz: int = sz
	t.check(Sea.at(w, sx, sz) and Sea.at(w, dx, dz), "found sea columns for trap tide test")
	var level: int = Basins.SEA_LEVEL
	# Make sx, sz a 1 m deep flat (bed top at level, water block at level).
	for y in range(level - 8, level):
		w.set_block(sx, y, sz, VoxelDefs.SAND)
	w.set_block(sx, level, sz, VoxelDefs.WATER)
	for y in range(level + 1, level + 4):
		w.set_block(sx, y, sz, VoxelDefs.AIR)
	# Make dx, dz a 3 m deep spot (bed top at level - 2, water at level - 2..level).
	for y in range(level - 8, level - 2):
		w.set_block(dx, y, dz, VoxelDefs.SAND)
	for y in range(level - 2, level + 1):
		w.set_block(dx, y, dz, VoxelDefs.WATER)
	for y in range(level + 1, level + 4):
		w.set_block(dx, y, dz, VoxelDefs.AIR)
	var flat_pos := Vector3(sx + 0.5, float(level) + 0.5, sz + 0.5)
	var deep_pos := Vector3(dx + 0.5, float(level) - 0.5, dz + 0.5)
	# Land/freshwater column (synthetic water inland, not Sea.at).
	var fx: int = floori(shore.x + toward.x * 80.0)
	var fz: int = floori(shore.y + toward.y * 80.0)
	t.check(not Sea.at(w, fx, fz), "found non-sea column for freshwater trap check")
	var fbed: int = maxi(4, w.surface_block_y(fx, fz))
	w.set_block(fx, fbed, fz, VoxelDefs.SAND)
	w.set_block(fx, fbed + 1, fz, VoxelDefs.WATER)
	for y in range(fbed + 2, fbed + 5):
		w.set_block(fx, y, fz, VoxelDefs.AIR)
	var fresh_pos := Vector3(fx + 0.5, float(fbed) + 1.5, fz + 0.5)

	# 1. Authority-side fill & drink follow the tide on the flat's top cell.
	a.update_player_position(1, Vector3(sx + 0.5, float(level) + 1.0, sz + 1.5))
	a.vitals(1)["water"] = 50.0
	a.give(1, "clay_pot", 1)
	var cup_addr: String = t._addr_of("clay_pot")
	var top_mc := Vector3i(sx * 2, level * 2 + 1, sz * 2)
	var water_target := {"kind": "water", "micro": top_mc, "position": Vector3(sx + 0.5, float(level) + 1.0, sz + 0.5)}
	w.tide_m = 0.0
	var fill_hi: Dictionary = WaterContainers.fill(a, 1, cup_addr, water_target)
	t.check(fill_hi.get("ok", false) and str(fill_hi.get("action", "")) == "fill_brine",
		"filling from the sea works at high water (%s)" % str(fill_hi))
	var drink_hi: Dictionary = PlayerSurvival.drink(a, 1, top_mc)
	t.check(not drink_hi.get("ok", false) and str(drink_hi.get("reason", "")).contains("salt"),
		"drinking sea water at high water is refused as salty (%s)" % str(drink_hi.get("reason", "")))
	t._clear_inv()
	a.give(1, "clay_pot", 1)
	cup_addr = t._addr_of("clay_pot")
	w.tide_m = -1.0
	var fill_lo: Dictionary = WaterContainers.fill(a, 1, cup_addr, water_target)
	var drink_lo: Dictionary = PlayerSurvival.drink(a, 1, top_mc)
	t.check(not fill_lo.get("ok", false) and str(fill_lo.get("reason", "")).contains("tide"),
		"filling from a tide-bared sea cell is refused (%s)" % str(fill_lo.get("reason", "")))
	t.check(not drink_lo.get("ok", false) and str(drink_lo.get("reason", "")).contains("tide"),
		"drinking from a tide-bared sea cell is refused (%s)" % str(drink_lo.get("reason", "")))
	t._clear_inv()

	# 2. Place a basket fish trap and a gorge line on the sea flat at high water.
	w.tide_m = 0.0
	a.give(1, "fish_trap", 1)
	var ft_res: Dictionary = Traps.set_trap(a, 1, t._addr_of("fish_trap"), water_target)
	t.check(ft_res.get("ok", false), "basket fish trap sets on sea flat at high tide (%s)" % str(ft_res.get("reason", "")))
	var ft_id: int = int(ft_res.get("id", -1))
	if ft_id >= 0:
		created_ids.append(ft_id)
	var ft_e: Dictionary = a.entities.get_entity(ft_id)
	if ft_e.is_empty():
		return
	var gl_e := {"type": "trap", "kind": "gorge_line", "pos": flat_pos, "rolled_h": 0.0, "catch": "", "caught_h": -1.0}
	var gl_id: int = a.entities.add(gl_e, true)
	created_ids.append(gl_id)
	var deep_e := {"type": "trap", "kind": "fish_trap", "pos": deep_pos, "rolled_h": 0.0, "catch": "", "caught_h": -1.0}
	var fresh_e := {"type": "trap", "kind": "fish_trap", "pos": fresh_pos, "rolled_h": 0.0, "catch": "", "caught_h": -1.0}

	# 3. Stranded state and target hint across low and high tide.
	var ctx := HintCtx.new()
	ctx.bind(a, a.entities, w, a.clock, 1)
	w.tide_m = 0.0
	var box_hi := HintBox.new()
	AnimalHints.trap(ctx, ft_e, box_hi)
	t.check(not Traps.stranded(a, ft_e) and not Traps.stranded(a, gl_e) and box_hi.info == "",
		"at high tide sea trap and gorge line are covered and hint is not stranded")
	w.tide_m = -1.0
	var box_lo := HintBox.new()
	AnimalHints.trap(ctx, ft_e, box_lo)
	t.check(Traps.stranded(a, ft_e) and Traps.stranded(a, gl_e),
		"at low tide sea basket trap and gorge line are stranded")
	t.check(box_lo.info.to_lower().contains("stranded"),
		"target hint marks a tide-bared sea trap as stranded (%s)" % box_lo.info)
	t.check(WalkIns.trap_odds(a, ft_e, "eel", 22.0) == 0.0,
		"walk-ins cannot catch in a stranded sea trap")
	w.tide_m = -2.0
	t.check(not Traps.stranded(a, deep_e), "a deep sea trap stays covered at lowest spring tide")
	t.check(not Traps.stranded(a, fresh_e), "a freshwater trap is never stranded by the tide")
	w.tide_m = 0.0
	t.check(not Traps.stranded(a, ft_e) and WalkIns.trap_odds(a, ft_e, "eel", 22.0) > 0.0,
		"when the sea comes back in, the trap is covered and walk-ins can catch again")

	# 4. Catch rolls follow tide_m in fixed climate (out -> 0, in -> catches, out -> 0).
	w.tide_m = -1.0
	var dry_ft: int = _count_catches(a, ft_id, ft_e, 400)
	var dry_gl: int = _count_catches(a, gl_id, gl_e, 400)
	t.check(dry_ft == 0 and dry_gl == 0,
		"stranded sea basket trap and gorge line catch nothing (ft=%d, gl=%d)" % [dry_ft, dry_gl])
	w.tide_m = 0.0
	var wet_ft: int = _count_catches(a, ft_id, ft_e, 400)
	var wet_gl: int = _count_catches(a, gl_id, gl_e, 400)
	t.check(wet_ft > 0 and wet_gl > 0,
		"covered sea basket trap and gorge line catch again (ft=%d, gl=%d)" % [wet_ft, wet_gl])
	w.tide_m = -1.0
	var dry_fresh: int = _count_catches(a, 55001, fresh_e, 400)
	t.check(dry_fresh > 0,
		"freshwater trap still catches when the sea tide is out (%d)" % dry_fresh)

	# 5. Live clock tide (Climate.is_fixed() == false): step catches only on covered hours.
	Climate.set_fixed(false)
	var dry_h: Array[float] = []
	var wet_h: Array[float] = []
	for i in range(1, 3000):
		var h: float = float(i)
		if Sea.tide_m(h) <= -1.0 and dry_h.size() < 400:
			dry_h.append(h)
		elif Sea.tide_m(h) >= -0.25 and wet_h.size() < 400:
			wet_h.append(h)
		if dry_h.size() >= 400 and wet_h.size() >= 400:
			break
	t.check(dry_h.size() >= 200 and wet_h.size() >= 200,
		"found live-clock dry and covered hours (dry=%d, wet=%d)" % [dry_h.size(), wet_h.size()])
	w.tide_m = 0.0   # even if cached tide_m is high, past dry hours catch nothing
	var live_dry: int = _count_catches_at(a, ft_id, ft_e, dry_h)
	w.tide_m = -1.0  # even if cached tide_m is low, past covered hours still catch
	var live_wet: int = _count_catches_at(a, ft_id, ft_e, wet_h)
	t.check(live_dry == 0 and live_wet > 0,
		"live-clock catch rolls follow each hour's tide (dry=%d, wet=%d)" % [live_dry, live_wet])
	Climate.set_fixed(true)


static func _count_catches(a: GameAuthority, id: int, e: Dictionary, hours: int) -> int:
	var n: int = 0
	var keep_h: float = a.clock.hours
	for i in range(hours):
		var h: float = float(i + 1)
		e["catch"] = ""
		e["rolled_h"] = h - 1.0
		a.clock.hours = h
		if Traps.step(a, id, e):
			n += 1
	e["catch"] = ""
	a.clock.hours = keep_h
	return n


static func _count_catches_at(a: GameAuthority, id: int, e: Dictionary, hours: Array[float]) -> int:
	var n: int = 0
	var keep_h: float = a.clock.hours
	for h in hours:
		e["catch"] = ""
		e["rolled_h"] = h - 1.0
		a.clock.hours = h
		if Traps.step(a, id, e):
			n += 1
	e["catch"] = ""
	a.clock.hours = keep_h
	return n
