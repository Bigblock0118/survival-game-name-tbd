class_name FrameBudget
extends RefCounted
## One time budget a frame for the game's background work (asked for by
## Block, 2026-12-21: "Fill up to the frame target").
##
## Background work is what the world does a little each frame so that new
## land, models, grass and snow come in without a hitch: building regions and
## their carvings, entities joining, tree tiles and models, grass and snow
## scans, the water flow map, beaver ponds settling. Each part used to have
## its own fixed budget; together they could add up to about 26 ms in one
## frame, and on a slow frame they still took all of it.
##
## Now each part asks `take(its_cap)` before its loop and says what it spent
## with `spend(t0)`. The frame's pool is what is left of the frame target
## after the rest of the last frames (the game's own work, physics and the
## renderer's CPU time), between MIN_US and MAX_US: a fast PC gets new land
## in quicker, a slow one never loses more than MIN_US a frame to it. Parts
## that run later in a frame get what the earlier ones left.
##
## Land a player is about to walk into is urgent (`set_urgent`): the region
## builder then gets URGENT_REGION_US whatever the pool says, so a sprinting
## player doesn't reach a region still being made (which then had to be made
## in one frame: 7 s). When a player is almost at land still being made it
## is pressing: the builder gets PRESSING_REGION_US, frames of about 30 ms
## for a moment in place of a stop of seconds. The other parts keep to the
## pool.
##
## With no frame begun (tests, the loading screen) `take` returns the cap,
## the parts' old fixed budgets. Kept in Engine metadata, like FrameTimes.

const META := "survival_frame_budget"
const TARGET_FPS := 60          # the frame target when no frame limit is set and the option isn't known (the Graphics option "Frame target" defaults to it; question 903)
const MIN_US := 3000            # background work always gets this much a frame
const MAX_US := 14000           # and never more than this
const SAFETY_US := 1500         # left free for input, sound and the unexpected
const CALL_MIN_US := 200        # each part gets at least this when it asks, so it moves on
const URGENT_REGION_US := 8000  # the region builder's time while land ahead isn't ready
const PRESSING_REGION_US := 20000  # and while a player is almost at land still being made: slower frames for a moment, not a stop of seconds (Kyle, 2026-12-23)
const SMOOTH := 0.15            # how fast the measured rest of the frame follows a change


## Start measuring frames: from now on main calls `begin_frame` at the start
## of every frame. `viewport` is the RID whose render time counts.
static func install(viewport: RID) -> void:
	if viewport.is_valid():
		RenderingServer.viewport_set_measure_render_time(viewport, true)
	Engine.set_meta(META, {
		"vp": viewport, "start": 0, "left": 0, "used": 0, "rest": 0.0,
		"pool": MAX_US, "urgent": false, "frames": 0,
	})


## Stop (leaving the world): `take` gives the caps again.
static func uninstall() -> void:
	if Engine.has_meta(META):
		Engine.remove_meta(META)


## True while a frame is being measured.
static func active() -> bool:
	return Engine.has_meta(META)


## The frame time to aim for, in microseconds: the frame limit if one is set,
## else the Graphics option "Frame target" (60 FPS unless changed; Block,
## question 903: a separate option for the rate background work fills up to).
static func target_us() -> int:
	var fps := Engine.max_fps
	if fps <= 0:
		fps = target_fps()
	return int(1000000.0 / float(fps))


## The frame rate the Graphics option "Frame target" asks background work to
## fill up to when no frame limit is set.
static func target_fps() -> int:
	var fps := int(GameSettings.get_value("graphics", "frame_target"))
	return fps if fps > 0 else TARGET_FPS


## A new frame: work out its pool from how long the rest of the last frame
## took. `now` (Time.get_ticks_usec) is the frame's start; `render_us` and
## `physics_us` are the last frame's renderer CPU and physics time (read
## from the engine when left at -1).
static func begin_frame(now: int = -1, render_us: int = -1, physics_us: int = -1) -> void:
	if not Engine.has_meta(META):
		return
	if now < 0:
		now = Time.get_ticks_usec()
	var d: Dictionary = Engine.get_meta(META)
	var start: int = d["start"]
	if start > 0:
		var vp: RID = d["vp"]
		if render_us < 0:
			render_us = 0
			if vp.is_valid():
				render_us = int((RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()) * 1000.0)
		if physics_us < 0:
			physics_us = int(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000000.0)
		# The last frame's own work: its process time less what background
		# work spent. A frame limit's or vsync's wait isn't counted (`mark_end`
		# closes the process time where the drawing starts).
		var end: int = d.get("end", 0)
		if end <= start:
			end = now
		var rest := maxi(0, end - start - int(d["used"])) + maxi(0, render_us) + maxi(0, physics_us)
		var r: float = d["rest"]
		r = float(rest) if int(d["frames"]) == 0 else r + (float(rest) - r) * SMOOTH
		d["rest"] = r
		d["frames"] = int(d["frames"]) + 1
	d["pool"] = pool_for(target_us(), float(d["rest"]), bool(d["urgent"]))
	d["start"] = now
	d["end"] = 0
	d["used"] = 0
	d["left"] = d["pool"]


## The pool for a frame aiming at `target` when the rest of it takes `rest`.
static func pool_for(target: int, rest: float, urgent: bool) -> int:
	return clampi(target - int(rest) - SAFETY_US, MIN_US, MAX_US)


## The frame's process step is over (drawing starts): its time stops here.
static func mark_end() -> void:
	if not Engine.has_meta(META):
		return
	var d: Dictionary = Engine.get_meta(META)
	d["end"] = Time.get_ticks_usec()


## Land a player is about to walk into isn't made yet (VoxelWorld).
static func set_urgent(on: bool, pressing: bool = false) -> void:
	if Engine.has_meta(META):
		Engine.get_meta(META)["urgent"] = on
		Engine.get_meta(META)["pressing"] = pressing


static func urgent() -> bool:
	return Engine.has_meta(META) and bool(Engine.get_meta(META)["urgent"])


## Microseconds a part may spend now: what is left of the frame's pool, at
## most `cap_us` and at least CALL_MIN_US. With no frame begun, `cap_us`.
static func take(cap_us: int) -> int:
	if not Engine.has_meta(META):
		return cap_us
	var left: int = Engine.get_meta(META)["left"]
	return clampi(left, CALL_MIN_US, maxi(CALL_MIN_US, cap_us))


## The region builder's time: as `take`, but URGENT_REGION_US while land
## ahead isn't ready.
static func take_region(cap_us: int) -> int:
	if Engine.has_meta(META) and bool(Engine.get_meta(META).get("pressing", false)):
		return maxi(PRESSING_REGION_US, take(cap_us))
	if urgent():
		return maxi(URGENT_REGION_US, take(cap_us))
	return take(cap_us)


## A part spent the time since `t0` (Time.get_ticks_usec).
static func spend(t0: int) -> void:
	if not Engine.has_meta(META):
		return
	var d: Dictionary = Engine.get_meta(META)
	var us := Time.get_ticks_usec() - t0
	d["used"] = int(d["used"]) + us
	d["left"] = int(d["left"]) - us


## This frame's pool and what is left of it, in microseconds (tests, F10).
static func pool() -> int:
	return int(Engine.get_meta(META)["pool"]) if Engine.has_meta(META) else 0


static func left() -> int:
	return int(Engine.get_meta(META)["left"]) if Engine.has_meta(META) else 0
