extends RefCounted
## Smoke checks for the stutter when new land loads (asked for by Block,
## 2026-12-28): the search for a rock face to carve fills every column it
## reads before it starts, so it never fills one on the main thread mid-search
## (the round set of columns it filled before left the corners of its square
## search out, 20 ms a column), and a region step that must not run beside the
## fill workers lets them run out instead of waiting for them in its frame
## (`VoxelWorld.fills_quiet`). A found step (tests/smoke_NAME.gd).


static func run(t) -> void:
	print("-- new land: carving search columns, region steps beside fill workers")
	var w := VoxelWorld.new()
	w.set_span(1, 1, 2, 2)
	w.generate(t.world.world_seed, true, [Vector3(100, 0, 100)])
	_search_columns(t, w)
	_no_fill_mid_search(t, w)
	_fills_quiet(t, w)
	w.prefill_poll(true)
	if w.gen.job_region() != null:
		w.gen.step_job(-1.0)
	w.free()


## Every block the search can read (the square search_m out each way, and 2
## blocks past it) is in a column of `search_columns`, and so is every column
## of the old round set.
static func _search_columns(t, w: VoxelWorld) -> void:
	var oc := Vector2(100.4, 90.7)
	var cols := {}
	for cc in Carvings.search_columns(w, oc):
		cols[cc] = true
	var reach := Carvings.search_m() + 2
	var cx := floori(oc.x)
	var cz := floori(oc.y)
	var missing := 0
	for p in [Vector2i(cx - reach, cz - reach), Vector2i(cx + reach, cz - reach), Vector2i(cx - reach, cz + reach), Vector2i(cx + reach, cz + reach), Vector2i(cx, cz)]:
		if not cols.has(Vector2i(p.x >> 4, p.y >> 4)):
			missing += 1
	for cc in w.columns_near(Vector3(oc.x, 0.0, oc.y), reach):
		if not cols.has(cc):
			missing += 1
	t.check(missing == 0 and w._carve_columns(oc).size() == cols.size(),
		"a carving search's columns cover its whole square, corners too (%d columns, %d missing)" % [cols.size(), missing])


## With its columns filled first, a whole search fills nothing more.
static func _no_fill_mid_search(t, w: VoxelWorld) -> void:
	var tried := 0
	var extra := 0
	for i in mini(4, w.outcrops.size()):
		var oc: Vector2 = w.outcrops[i]
		var cols := Carvings.search_columns(w, oc)
		if not w.regions_ready(cols):
			continue
		tried += 1
		w.prefill(cols)
		var before := w.filled.size()
		Carvings.find_face(w, oc, Carvings.search_m())
		extra += w.filled.size() - before
	t.check(tried > 0 and extra == 0, "a carving search fills no column of its own once its columns are in (%d outcrops, %d filled mid-search)" % [tried, extra])


## fills_quiet: true at once with no fill workers out; with some, false (and
## the renderer holds its next batch) until they are done or it has waited
## FILL_HOLD_CALLS calls, then true with none left.
static func _fills_quiet(t, w: VoxelWorld) -> void:
	w.prefill_poll(true)
	t.check(w.fills_quiet() and not w.fills_held(), "with no fill workers out, a region step goes on at once")
	var todo: Array = []
	for cc in w.columns_near(Vector3(100, 0, 100), 200.0):
		if not w.filled.has(cc) and w.region_ready(cc):
			todo.append(cc)
		if todo.size() >= 24:
			break
	var started := w.prefill_start(todo)
	var calls := 0
	var held := false
	while not w.fills_quiet():
		held = held or w.fills_held()
		calls += 1
		if calls > VoxelWorld.FILL_HOLD_CALLS + 1:
			break
	t.check(started > 0 and calls <= VoxelWorld.FILL_HOLD_CALLS and w._async_jobs.is_empty() and not w.fills_held() and (calls == 0 or held),
		"with fill workers out, a region step waits at most %d calls, holding the renderer's batches meanwhile, then none are left (%d started, %d calls)" % [VoxelWorld.FILL_HOLD_CALLS, started, calls])
