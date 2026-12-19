class_name FrameTimes
extends RefCounted
## Where each frame's main-thread time goes, for the F10 benchmark (asked for
## by Block, 2026-12-19: his clean run showed about 17 ms a frame of main-
## thread time outside drawing that the report couldn't name).
##
## Game code marks its big per-frame parts with `add(name, t0)` or `lap`;
## they record only while the benchmark's camera sweep runs (`start` ..
## `stop`), so otherwise each mark costs one Engine metadata lookup. The
## sweep folds each frame's marks with `next_frame`. Kept in Engine metadata
## (plain dictionaries only), like GameData's tables.

const META := "survival_frame_times"


## Start recording (clears what was recorded before).
static func start() -> void:
	Engine.set_meta(META, {"sum": {}, "worst": {}, "cur": {}, "frames": 0})


## True while recording.
static func recording() -> bool:
	return Engine.has_meta(META)


## Add the time since t0 (Time.get_ticks_usec) to part `key` of this frame.
static func add(key: String, t0: int) -> void:
	if not Engine.has_meta(META):
		return
	var cur: Dictionary = Engine.get_meta(META)["cur"]
	cur[key] = int(cur.get(key, 0)) + Time.get_ticks_usec() - t0


## `add` for one of several parts in a row: returns the time now, for the
## next part's t0.
static func lap(key: String, t0: int) -> int:
	if not Engine.has_meta(META):
		return t0
	var now := Time.get_ticks_usec()
	var cur: Dictionary = Engine.get_meta(META)["cur"]
	cur[key] = int(cur.get(key, 0)) + now - t0
	return now


## End this frame: fold its parts into the sums and each part's worst frame.
static func next_frame() -> void:
	if not Engine.has_meta(META):
		return
	var d: Dictionary = Engine.get_meta(META)
	var sum: Dictionary = d["sum"]
	var worst: Dictionary = d["worst"]
	var cur: Dictionary = d["cur"]
	for k in cur:
		var us: int = cur[k]
		sum[k] = int(sum.get(k, 0)) + us
		worst[k] = maxi(int(worst.get(k, 0)), us)
	cur.clear()
	d["frames"] = int(d["frames"]) + 1


## Stop recording: {"frames", "parts": [[key, avg_ms, worst_ms], ...] most
## time first}.
static func stop() -> Dictionary:
	if not Engine.has_meta(META):
		return {"frames": 0, "parts": []}
	var d: Dictionary = Engine.get_meta(META)
	Engine.remove_meta(META)
	var n := maxi(1, int(d["frames"]))
	var parts: Array = []
	for k in d["sum"]:
		parts.append([String(k), float(d["sum"][k]) / 1000.0 / float(n), float(d["worst"][k]) / 1000.0])
	parts.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]))
	return {"frames": int(d["frames"]), "parts": parts}
