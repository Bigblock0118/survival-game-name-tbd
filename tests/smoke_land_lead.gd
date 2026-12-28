extends RefCounted
## The land builder's lead (question 3450 (a), Block): regions are queued
## further ahead, and made at once only close to a player, never further out
## than keep_m.


static func run(t) -> void:
	print("-- world streaming: how far ahead land is queued")
	t.check(GameAuthority.REGION_AHEAD_M >= 512.0, "regions are queued keep_m + 512 m round a player")
	t.check(GameAuthority.ENSURE_NOW_M <= VoxelWorld.KEEP_M, "and made at once only within keep_m")
	var w := VoxelWorld.new()
	w.set_span(WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS + 2, WorldGenerator.SPAN_REGIONS + 2)   # a whole map, so the queue isn't cut at its edge
	var at := Vector3(100, 0, 100)
	w.generate(t.world.world_seed, true, [at])
	var reach := w.keep_m + GameAuthority.REGION_AHEAD_M
	w.queue_regions_near([at], reach)
	var rs := float(WorldGenerator.REGION)
	var far := 0.0
	for r in w._region_queue:
		var dx := maxf(0.0, maxf(r.x * rs - at.x, at.x - (r.x + 1) * rs))
		var dz := maxf(0.0, maxf(r.y * rs - at.z, at.z - (r.y + 1) * rs))
		far = maxf(far, Vector2(dx, dz).length())
	t.check(far > w.keep_m + 320.0 and far <= reach, "the queue reaches past the old 320 m (%.0f m of %.0f)" % [far, reach])
	w.queue_regions_near([at], w.keep_m + Benchmark.LAND_AHEAD_M)
	var near := 0.0
	for r in w._region_queue:
		var dx := maxf(0.0, maxf(r.x * rs - at.x, at.x - (r.x + 1) * rs))
		var dz := maxf(0.0, maxf(r.y * rs - at.z, at.z - (r.y + 1) * rs))
		near = maxf(near, Vector2(dx, dz).length())
	t.check(Benchmark.LAND_AHEAD_M < GameAuthority.REGION_AHEAD_M and near <= w.keep_m + Benchmark.LAND_AHEAD_M,
		"F10 drops the further band from the queue while it measures (%.0f m)" % near)
	w.free()
