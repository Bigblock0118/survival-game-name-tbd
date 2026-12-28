extends RefCounted
## Floating things and the tide (Block, 2026-12-28: "items placed with q are
## invisible and floating"). A bundle of thatch set down on a flat the falling
## tide has bared lay in cells that are still water in the world, so it was
## lifted to their top and drawn at the lowered sea, under the sand: nothing
## showed, and its aim box hung in the air. Now an item floats only where the
## sea as drawn stands over the bed: it lies on the bed when the tide has left
## it, comes up with the water, and settles again as the tide goes out.
## Own file; makes its own world with a sea (as smoke_sea does).


static func run(t) -> void:
	print("-- floating items and the tide: a bared flat keeps what is set down on it")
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
	var x := floori(lk.x + toward.x * 300.0)
	var z := floori(lk.y + toward.y * 300.0)
	t.check(Sea.at(w, x, z), "found a place out at sea")
	var level := Basins.SEA_LEVEL
	# A sand flat: the bed's top at the sea's level, one block of water over it at high water.
	for y in range(level - 8, level):
		w.set_block(x, y, z, VoxelDefs.SAND)
	var world_was: VoxelWorld = a.world
	var pos_was: Vector3 = a.players[1]["pos"]
	var clock_was: float = a.clock.hours
	a.world = w
	a.survival_frozen = true
	t._clear_inv()
	a.update_player_position(1, Vector3(x + 0.5, level + 1.0, z + 1.5))
	var bed := float(level)
	var top := level + 1.0
	w.tide_m = -1.0
	t.check(Sea.surface_shift(w, x + 0.5, z + 0.5) < -0.9 and Sea.water_left(w, x * 2, level * 2 + 1, z * 2) == false,
		"the tide is out: the sea stands a metre down and the cells over the flat are water only in name")
	a.give(1, "thatch_bundle", 3)
	var addr: String = t._addr_of("thatch_bundle")
	var r := a.request_drop(1, addr, -1, Vector3(x + 0.5, bed, z + 0.5))
	var id := int(r.get("id", -1))
	var e: Dictionary = a.entities.get_entity(id)
	t.check(r.get("ok", false) and not e.is_empty() and FloatingItems.floats(e), "Q sets thatch down on the flat (%s) and thatch floats" % str(r.get("reason", "")))
	if e.is_empty():
		_leave(t, a, w, world_was, pos_was, clock_was, -1)
		return
	_step(a)
	e = a.entities.get_entity(id)
	t.check(absf((e["pos"] as Vector3).y - bed) < 0.02 and FloatingItems.wave_anchor(w, e) == Vector3.INF,
		"at low tide it lies on the bed, not lifted to the water's top and not drawn riding the sea (y %.2f, bed %.2f)" % [(e["pos"] as Vector3).y, bed])
	w.tide_m = 0.0
	_step(a)
	e = a.entities.get_entity(id)
	t.check(absf((e["pos"] as Vector3).y - (top - FloatingItems.SINK)) < 0.02,
		"when the tide comes in it floats up to the water (y %.2f, surface %.2f)" % [(e["pos"] as Vector3).y, top])
	w.tide_m = -1.0
	_step(a)
	e = a.entities.get_entity(id)
	t.check(absf((e["pos"] as Vector3).y - bed) < 0.02 and FloatingItems.wave_anchor(w, e) == Vector3.INF,
		"and comes back down to the bed as the tide goes out again (y %.2f)" % (e["pos"] as Vector3).y)
	_leave(t, a, w, world_was, pos_was, clock_was, id)


## One float step's worth of game time, with every item looked at.
static func _step(a: GameAuthority) -> void:
	for i in 2:   # the first call only starts the float clock
		a.clock.hours += 0.2
		FloatingItems.step_all(a, -1)


static func _leave(t, a: GameAuthority, w: VoxelWorld, world_was: VoxelWorld, pos_was: Vector3, clock_was: float, id: int) -> void:
	if id >= 0:
		a.entities.remove(id)
	t._clear_inv()
	a.world = world_was
	a.update_player_position(1, pos_was)
	a.clock.hours = clock_was
	a.floated_until = clock_was
	a.survival_frozen = false
	w.free()
