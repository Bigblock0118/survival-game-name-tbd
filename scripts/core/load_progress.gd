class_name LoadProgress
extends RefCounted
## How far a load has come (the loading screen; asked for by Kyle,
## 2026-12-22). Making or loading a world holds the main thread for many
## seconds, so nothing on screen could move. The long loops on the main thread
## now say where they are, and whoever is listening (LoadingScreen) draws a
## frame from inside them, up to 25 times a second.
##
## A load is a list of stages, each with a weight (about its seconds). Work
## inside a stage reports a share 0..1 with `at`, or waits for its worker
## threads with `wait_group`; `split` gives a job done several times (regions)
## its own part of the stage. With no load running every call returns at once,
## and the game's own background work never reports.
## Main thread only. Kept in Engine metadata (see CLAUDE.md on static vars).

const META := "load_progress"
const EVERY_US := 40000   # the least time between two frames drawn while loading
const LONGEST_US := 500000   # but one slow frame never stops the picture for longer than this
const SHARE_OF_LOAD := 6  # and at least this many times what the last one took: a slow machine draws fewer frames, so the picture never adds more than about a sixth to the load


## Start a load: `stages` is [[id, weight], ...] in order; `draw` is called
## as draw(id, share of the whole load) whenever a frame is due.
static func begin(stages: Array, draw: Callable) -> void:
	var total := 0.0
	for s in stages:
		total += float(s[1])
	Engine.set_meta(META, {"stages": stages, "total": maxf(total, 0.001), "draw": draw, "id": "",
		"from": 0.0, "to": 0.0, "lo": 0.0, "hi": 1.0, "share": 0.0, "last": 0, "cost": 0})


static func active() -> bool:
	return Engine.has_meta(META)


## The load is over (or given up): nothing draws from inside loops any more.
static func end() -> void:
	if active():
		Engine.remove_meta(META)


## The next part of the load has begun: draws at once. An id the load doesn't
## list is passed over.
static func stage(id: String) -> void:
	if not active():
		return
	var s: Dictionary = Engine.get_meta(META)
	var sum := 0.0
	for st in s["stages"]:
		if str(st[0]) == id:
			s["id"] = id
			s["from"] = sum / float(s["total"])
			s["to"] = (sum + float(st[1])) / float(s["total"])
			s["lo"] = 0.0
			s["hi"] = 1.0
			s["last"] = 0
			at(0.0)
			return
		sum += float(st[1])


## What follows is job `i` of `n` equal ones in this stage: `at` counts
## inside it until the next `split` or `stage`.
static func split(i: int, n: int) -> void:
	if not active():
		return
	var s: Dictionary = Engine.get_meta(META)
	s["lo"] = clampf(float(i) / maxi(n, 1), 0.0, 1.0)
	s["hi"] = clampf(float(i + 1) / maxi(n, 1), 0.0, 1.0)


## `f` (0..1) of the current job is done. Cheap: draws only when a frame is
## due. The load's share never goes back.
static func at(f: float) -> void:
	if not active():
		return
	var s: Dictionary = Engine.get_meta(META)
	var now := Time.get_ticks_usec()
	if now - int(s["last"]) < clampi(int(s["cost"]) * SHARE_OF_LOAD, EVERY_US, LONGEST_US):
		return
	var inside := lerpf(float(s["lo"]), float(s["hi"]), clampf(f, 0.0, 1.0))
	s["share"] = maxf(float(s["share"]), lerpf(float(s["from"]), float(s["to"]), inside))
	(s["draw"] as Callable).call(str(s["id"]), float(s["share"]))
	s["last"] = Time.get_ticks_usec()
	s["cost"] = int(s["last"]) - now


## Wait for a WorkerThreadPool group of `n` elements, as
## wait_for_group_task_completion does; while loading, frames are drawn
## meanwhile and its elements count from `from` to `to` of the current job.
static func wait_group(gid: int, n: int, from := 0.0, to := 1.0) -> void:
	if active():
		while not WorkerThreadPool.is_group_task_completed(gid):
			at(lerpf(from, to, float(WorkerThreadPool.get_group_processed_element_count(gid)) / maxi(n, 1)))
			OS.delay_usec(500)
	WorkerThreadPool.wait_for_group_task_completion(gid)
