extends RefCounted
## Smoke checks for the shared frame budget for background work (FrameBudget;
## asked for by Block, 2026-12-21: "Fill up to the frame target"). Own file so
## parallel branches don't collide in smoke_test.gd; run from there with `t` =
## the smoke test.


static func run(t) -> void:
	print("-- frame budget: background work fills up to the frame target")
	var was: Variant = Engine.get_meta(FrameBudget.META) if Engine.has_meta(FrameBudget.META) else null
	FrameBudget.uninstall()
	t.check(FrameBudget.take(2500) == 2500, "with no frame measured (tests, loading) a part gets its own cap")
	var target := 16666
	t.check(FrameBudget.pool_for(target, 4000.0, false) == target - 4000 - FrameBudget.SAFETY_US, "a fast frame leaves the rest of the target for background work")
	t.check(FrameBudget.pool_for(target, 30000.0, false) == FrameBudget.MIN_US, "a slow frame still gives background work its floor")
	t.check(FrameBudget.pool_for(target, 0.0, false) == FrameBudget.MAX_US, "an idle frame gives at most the cap")
	FrameBudget.install(RID())
	var old_fps := Engine.max_fps
	Engine.max_fps = 0
	t.check(FrameBudget.target_us() == int(1000000.0 / FrameBudget.TARGET_FPS), "no frame limit: aim at %d FPS" % FrameBudget.TARGET_FPS)
	Engine.max_fps = 30
	t.check(FrameBudget.target_us() == 33333, "a frame limit sets the target")
	Engine.max_fps = 0
	# Two frames 10 ms apart, 2 ms of it background work: the rest is 8 ms.
	FrameBudget.begin_frame(1000000, 0, 0)
	var t0 := Time.get_ticks_usec()
	FrameBudget.spend(t0 - 2000)
	FrameBudget.begin_frame(1010000, 0, 0)
	t.check(absi(FrameBudget.pool() - FrameBudget.pool_for(FrameBudget.target_us(), 8000.0, false)) <= 100, "the pool is the target less the measured rest of the frame (%d)" % FrameBudget.pool())
	var pool := FrameBudget.pool()
	t.check(FrameBudget.take(1000) == 1000, "a part gets its cap while the pool lasts")
	FrameBudget.spend(Time.get_ticks_usec() - (pool - 500))
	t.check(FrameBudget.left() <= 500, "what a part spends comes off the pool")
	t.check(FrameBudget.take(4000) == maxi(FrameBudget.CALL_MIN_US, FrameBudget.left()), "a later part gets what is left")
	FrameBudget.spend(Time.get_ticks_usec() - 5000)
	t.check(FrameBudget.take(4000) == FrameBudget.CALL_MIN_US, "a spent pool still lets each part move on a little")
	t.check(FrameBudget.take_region(3000) == FrameBudget.CALL_MIN_US, "the region builder keeps to the pool when nothing is urgent")
	FrameBudget.set_urgent(true)
	t.check(FrameBudget.take_region(3000) == FrameBudget.URGENT_REGION_US, "land a player is about to reach gets the region builder its urgent time")
	FrameBudget.set_urgent(true, true)
	t.check(FrameBudget.take_region(3000) == FrameBudget.PRESSING_REGION_US, "land a player has almost reached gets it the pressing time")
	FrameBudget.set_urgent(true)
	t.check(FrameBudget.take_region(3000) == FrameBudget.URGENT_REGION_US, "and the urgent time again once it isn't pressing")
	FrameBudget.uninstall()
	Engine.max_fps = old_fps
	if was != null:
		Engine.set_meta(FrameBudget.META, was)
