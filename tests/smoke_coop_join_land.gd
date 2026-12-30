extends RefCounted
## Smoke checks for the land a co-op join makes at once (2026-12-28, the co-op
## join freezes): taking the host's world (`NetSession._h_welcome`) made every
## region within keep_m of the joining player (view + 160 m, at least 384 m, 256 m on a short view)
## in one frame, where a load makes only the regions the first view draws
## (`WorldStart.start_reach`, view + 48 m) and begins the rest in the
## background. A join now does as a load does, and drawing another player far
## off (RemotePlayers) no longer makes the land under them. Own file, found by
## the step finder; `t` = the smoke test.


static func run(t) -> void:
	print("-- Co-op: a join makes only the view's land at once, as a load does")
	var src := (load("res://scripts/net/net_session.gd") as GDScript).source_code
	var snap := src.get_slice("func _h_welcome", 1).get_slice("\nfunc ", 0)
	t.check(snap.contains("world.keep_m = minf(keep, WorldStart.start_reach())")
		and snap.find("world.keep_m = minf(keep, WorldStart.start_reach())") < snap.find("SaveSystem.apply_snapshot(")
		and snap.find("world.keep_m = keep") > snap.find("SaveSystem.apply_snapshot("),
		"the snapshot is applied with the load's reach, and keep_m is put back after")
	var replica := (load("res://scripts/net/replica_authority.gd") as GDScript).source_code
	t.check(replica.contains("world.queue_regions_near(at, world.keep_m + region_ahead_m)") and not snap.contains("ensure_regions_near"),
		"the rest of the land round the joined player is begun in the background, nothing more made at once")
	# The same reach made land the way a load does: within it at once, the
	# rest queued.
	var seed: int = t.world.world_seed
	var p := Vector3(700, 40, 700)
	var keep := 460.0   # a High view (300 m) keeps view + 160 m
	var w := VoxelWorld.new()
	w.set_span(2, 2, 3, 3)
	w.keep_m = minf(keep, WorldStart.start_reach())
	w.generate(seed, true, [p])
	var made_now := w.gen.built_regions().size()
	w.keep_m = keep
	var queued := w.queue_regions_near([p], keep)
	t.check(WorldStart.start_reach() < keep and made_now >= 1 and queued >= 1,
		"a join at a region's edge makes %d regions at once and leaves %d to the background" % [made_now, queued])
	# Drawing another player far off (the host, seen by a game that has
	# just joined) asks whether they are swimming: that read made the land
	# under them, region and all, in the same frame.
	var far := Vector3(1300, 120, -900)
	var fcc := Vector2i(floori(far.x / 16.0), floori(far.z / 16.0))
	var rf := WorldGenerator.region_of_column(fcc)
	var a := GameAuthority.new()
	a.world = w
	var rp := RemotePlayers.new()
	rp.authority = a
	var deep: bool = rp._deep(far)   # gdlint:ignore = private-method-call
	t.check(w.gen.region_in_map(rf) and not deep and not w.gen.is_built(rf) and not w.filled.has(fcc),
		"drawing a player on land not filled here makes none of it")
	rp.free()
	a.free()
	if w.gen.job_region() != null:
		w.gen.step_job(-1.0)
	w.prefill_poll(true)
	w.free()
