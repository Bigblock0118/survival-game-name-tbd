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
## How many of the slowest frames are kept whole, with every part's time in
## each (Block, question 1850): a part's own worst frame can't say which
## parts made the same slow frame.
const SLOWEST := 5
## Parts whose key starts with this are spans of the whole frame (the
## benchmark's _process, drawing and between-frames spans); a frame's length
## is their sum.
const SPAN_PREFIX := "= "


## Start recording (clears what was recorded before).
static func start() -> void:
	Engine.set_meta(META, {"sum": {}, "worst": {}, "cur": {}, "frames": 0, "slow": []})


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
	Crumb.s = key
	if not Engine.has_meta(META):
		return t0
	var now := Time.get_ticks_usec()
	var cur: Dictionary = Engine.get_meta(META)["cur"]
	cur[key] = int(cur.get(key, 0)) + now - t0
	return now


## End this frame: fold its parts into the sums and each part's worst frame.
## `frame_us` is the frame's whole length when the caller knows it (the
## benchmark: from one frame's start to the next); otherwise the sum of its
## SPAN_PREFIX spans.
static func next_frame(frame_us := -1) -> void:
	if not Engine.has_meta(META):
		return
	var d: Dictionary = Engine.get_meta(META)
	var sum: Dictionary = d["sum"]
	var worst: Dictionary = d["worst"]
	var cur: Dictionary = d["cur"]
	var spans := 0
	for k in cur:
		var us: int = cur[k]
		sum[k] = int(sum.get(k, 0)) + us
		worst[k] = maxi(int(worst.get(k, 0)), us)
		if String(k).begins_with(SPAN_PREFIX):
			spans += us
	if frame_us < 0:
		frame_us = spans
	_keep_if_slow(d["slow"], frame_us, int(d["frames"]), cur)
	cur.clear()
	d["frames"] = int(d["frames"]) + 1


## Keep this frame whole if it is among the SLOWEST so far (slowest first).
static func _keep_if_slow(slow: Array, frame_us: int, index: int, cur: Dictionary) -> void:
	if frame_us <= 0 or (slow.size() >= SLOWEST and frame_us <= int(slow[-1]["us"])):
		return
	var at := slow.size()
	for i in slow.size():
		if frame_us > int(slow[i]["us"]):
			at = i
			break
	slow.insert(at, {"us": frame_us, "frame": index, "parts": cur.duplicate()})
	if slow.size() > SLOWEST:
		slow.pop_back()


## Stop recording: {"frames", "parts": [[key, avg_ms, worst_ms], ...] most
## time first, "slowest": [{"ms", "frame", "parts": [[key, ms], ...] most
## time first}, ...] slowest frame first}.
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
	var slowest: Array = []
	for f in d["slow"]:
		var fp: Array = []
		var fd: Dictionary = f["parts"]
		for k in fd:
			fp.append([String(k), float(fd[k]) / 1000.0])
		fp.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]))
		slowest.append({"ms": float(f["us"]) / 1000.0, "frame": int(f["frame"]), "parts": fp})
	return {"frames": int(d["frames"]), "parts": parts, "slowest": slowest}
