extends RefCounted
## Smoke checks for the land a co-op join makes at once (2026-12-28, the co-op
## join freezes): taking the host's world (`NetSession._h_welcome`) made every
## region within keep_m of the joining player (view + 160 m, at least 384 m)
## in one frame, where a load makes only the regions the first view draws
## (`WorldStart.ready_regions`, view + 48 m) and begins the rest in the
## background. A join now does as a load does. Own file, found by the step
## finder; `t` = the smoke test.


static func run(t) -> void:
	print("-- Co-op: a join makes only the view's land at once, as a load does")
	var src := (load("res://scripts/net/net_session.gd") as GDScript).source_code
	var snap := src.get_slice("func _h_welcome", 1).get_slice("\nfunc ", 0)
	t.check(snap.contains("world.keep_m = minf(keep, WorldStart.start_reach())")
		and snap.find("world.keep_m = minf(keep, WorldStart.start_reach())") < snap.find("SaveSystem.apply_snapshot(")
		and snap.find("world.keep_m = keep") > snap.find("SaveSystem.apply_snapshot("),
		"the snapshot is applied with the load's reach, and keep_m is put back after")
	t.check(snap.contains("WorldStart.ready_regions(world, near[0])"),
		"the rest of the land round the joined player is begun in the background, as at a load")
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
	if w.gen.job_region() != null:
		w.gen.step_job(-1.0)
	w.prefill_poll(true)
	w.free()
