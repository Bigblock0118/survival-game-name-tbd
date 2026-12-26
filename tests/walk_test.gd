extends SceneTree
## Frame-time check (asked for by Block, 2026-12-21): boot the real game
## headless on the High preset (300 m view, the most land loaded), stand a
## moment, then walk quickly into land that isn't made yet, and fail if any
## frame takes too long. The smoke test passed while walking froze the game
## for seconds (every column filled looked through every camp, a region built
## in one frame after loading, beaver ponds filled at once), because it never
## timed whole frames of the running game.
##
##   godot --headless --path . -s res://tests/walk_test.gd [-- --walk=S --max-ms=MS --preset=N --threads=N --from=X,Z]
##
## `--preset=N` picks the graphics preset (0 Low, 1 Medium, 2 High; High when
## left out) and `--threads=N` holds the game to N processor threads
## (`WorkerThreads.limit_processors`; none when left out). CI runs it twice:
## on High with every thread, and on Low with 2 threads under `taskset` to two
## cores, as a stand-in for the Minimum tier (Block, question 1617).
## `--from=X,Z` starts the walk at that place in blocks instead of the map's
## start (for the far world: `--from=300,-50000` is 50,000 blocks north), and
## then also checks that the picture stays centred on the camera (WorldOrigin).
## Prints the worst frames, each frame over SLOW_MS with its biggest parts,
## and on a failure the parts of the frame
## (FrameTimes, as in the F10 report) with their worst frame, to name the
## culprit. Ends with "WALK TEST: 0 failed" (or the count) and exits 1 on a
## failure. CI runs it beside the smoke shards (.github/workflows/smoke-test.yml).
##
## Limits are for a 4-core CI machine with no graphics card (no drawing), so
## they catch freezes, not a lower frame rate: a frame over MAX_FRAME_MS, or
## more than MAX_SLOW frames over SLOW_MS, fails. The same limits hold on Low
## with 2 threads, which catches script work that only shows on a slow processor.

const MAX_FRAME_MS := 300.0
const SLOW_MS := 100.0
const MAX_SLOW := 6   # a shared CI machine has the odd slow frame of its own
const WALK_S := 45.0
const WALK_MPS := 6.8   # a sprint (data/animals.json senses sprint_mps), the fastest a player goes on foot
const STAND_S := 4.0

var main: Node
var failed := 0


## The furthest the camera was drawn from the centre, in x or z (m).
var _centre_worst := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _arg(name: String, fallback: float) -> float:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return float(a.split("=")[1])
	return fallback


func _expect(ok: bool, what: String) -> void:
	print("  CHECK %s: %s" % ["ok" if ok else "FAIL", what])
	if not ok:
		failed += 1


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	# Before the game boots, so its worker counts see the smaller machine.
	var threads := int(_arg("threads", 0.0))
	WorkerThreads.limit_processors(threads)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var guard := 0
	while not main._ready_done and guard < 3000:
		await process_frame
		guard += 1
	print("booted in %d ms" % (Time.get_ticks_msec() - t0))
	var cc: CharacterCreator = main.hud.get_node_or_null(CharacterCreator.NODE)
	if cc != null:   # a new world asks for a look first (question 3201)
		cc.persist = false
		cc.choose()
	# High unless told otherwise (as Block plays it); not saved to the settings file.
	var preset := clampi(int(_arg("preset", 2.0)), 0, 2)
	var pname: String = ["Low", "Medium", "High"][preset]
	main.apply_quality(preset, false)
	print("walk test on %s, %s threads (the machine has %d; worker pool max_threads %s)" % [pname, str(WorkerThreads.processors()), OS.get_processor_count(), str(ProjectSettings.get_setting("threading/worker_pool/max_threads", -1))])
	for i in 30:
		await process_frame
	var from := _from()
	if from != Vector2.INF:
		await _start_far(from)
	var max_ms := _arg("max-ms", MAX_FRAME_MS)
	var frames: Array = []
	FrameTimes.start()
	frames.append_array(await _phase("stand", STAND_S, 0.0))
	frames.append_array(await _phase("walk", _arg("walk", WALK_S), WALK_MPS))
	frames.append_array(await _phase("stand after walk", STAND_S, 0.0))
	var parts: Dictionary = FrameTimes.stop()
	var worst := 0.0
	var slow := 0
	for f in frames:
		worst = maxf(worst, float(f))
		if float(f) > SLOW_MS:
			slow += 1
	_expect(worst <= max_ms, "no frame over %.0f ms while walking into new land on %s (worst %.1f ms)" % [max_ms, pname, worst])
	_expect(slow <= MAX_SLOW, "at most %d frames over %.0f ms (%d)" % [MAX_SLOW, SLOW_MS, slow])
	if from != Vector2.INF:
		_expect(_centre_worst <= WorldOrigin.SHIFT_M + 1.0, "what is drawn stayed within %d m of the screen's centre the whole walk (furthest %.0f m)" % [int(WorldOrigin.SHIFT_M), _centre_worst])
		var p: Player = main.player
		_expect(WorldOrigin.world_of(p).distance_to(main.authority.players[main.local_pid]["pos"]) < 0.01 and absf(p.position.x - from.x) < 4000.0, "the player's own position is still its place in the world (%s)" % str(p.position.round()))
	if failed > 0 or OS.get_cmdline_user_args().has("--parts"):
		print("Parts of the frame, average / worst frame (ms):")
		for p in parts.get("parts", []):
			print("  %-46s %7.2f / %.1f" % [String(p[0]), float(p[1]), float(p[2])])
	print("WALK TEST: %d failed" % failed)
	main.queue_free()
	await process_frame
	load("res://tests/exit_cleanup.gd").free_cached_resources()   # a clean end to the log (tests/exit_cleanup.gd)
	quit(1 if failed > 0 else 0)


## `--from=X,Z`: where the walk starts, in blocks (the start of the map when
## left out). Vector2.INF when not given.
func _from() -> Vector2:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--from="):
			var xz := a.split("=")[1].split(",")
			if xz.size() == 2:
				return Vector2(float(xz[0]), float(xz[1]))
	return Vector2.INF


## Start the walk far from the start of the map (the far world, Block,
## 2026-12-26): cross there as the F6 travel buttons do, and check that the
## picture is kept centred on the camera (WorldOrigin) with the player's own
## position still its place in the world.
func _start_far(from: Vector2) -> void:
	var t0 := Time.get_ticks_msec()
	main._jump_far(Vector3(from.x, 0.0, from.y), "Crossing", true)
	for i in 60:
		await process_frame
	var p: Player = main.player
	var origin := WorldOrigin.at()
	var drawn: Vector3 = p.camera.global_position
	print("started %d, %d blocks from the map's start in %d ms: latitude %.1f, origin %s, camera drawn at %s" % [
		int(from.x), int(from.y), Time.get_ticks_msec() - t0, WorldGenerator.latitude_deg(from.y), str(origin), str(drawn.round())])
	_expect(absf(p.position.x - from.x) < 1.0 and absf(p.position.z - from.y) < 1.0, "the player stands where asked, in world coordinates")
	_expect(origin != Vector3.ZERO and fmod(origin.x, WorldOrigin.STEP) == 0.0 and fmod(origin.z, WorldOrigin.STEP) == 0.0 and origin.y == 0.0, "the origin moved there in whole steps (%s)" % str(origin))
	_expect(maxf(absf(drawn.x), absf(drawn.z)) <= WorldOrigin.SHIFT_M, "the camera is drawn near the centre (%s)" % str(drawn.round()))
	_expect(main.world.ground_height_at(p.position.x, p.position.z, 300.0) > 0.0 and main.world.gen.is_built(WorldGenerator.region_of_column(Vector2i(floori(p.position.x / VoxelDefs.CHUNK), floori(p.position.z / VoxelDefs.CHUNK)))), "the land there is made")


## A frame over SLOW_MS: print its biggest parts (FrameTimes), so a failure
## names what each slow frame spent its time on, not only each part's worst.
func _slow_frame(label: String, ms: float, at: Vector3) -> void:
	if not Engine.has_meta(FrameTimes.META):
		return
	var cur: Dictionary = Engine.get_meta(FrameTimes.META)["cur"]
	var parts: Array = []
	for k in cur:
		parts.append([String(k), int(cur[k]) / 1000.0])
	parts.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]))
	var bits: Array[String] = []
	for i in mini(4, parts.size()):
		bits.append("%s %.0f" % [parts[i][0], float(parts[i][1])])
	print("  slow frame (%s) %.0f ms at %s: %s" % [label, ms, at.round(), ", ".join(bits)])


## One phase: `secs` of game time at `speed` m/s (0 stands still), moving
## the player straight east-north-east over the ground. Returns each frame's
## real length in ms.
func _phase(label: String, secs: float, speed: float) -> Array:
	var p: Player = main.player
	var dir := Vector3(1, 0, 0.35).normalized()
	var out: Array = []
	var el := 0.0
	var last := Time.get_ticks_usec()
	while el < secs:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		if ms > SLOW_MS:
			_slow_frame(label, ms, p.position)
		FrameTimes.next_frame()
		out.append(ms)
		var drawn: Vector3 = p.camera.global_position
		_centre_worst = maxf(_centre_worst, maxf(absf(drawn.x), absf(drawn.z)))
		# Real time, but at least a 60 fps step, so a slow machine still
		# covers the distance.
		var dt := maxf(ms / 1000.0, 1.0 / 60.0)
		el += dt
		if speed > 0.0:
			var np: Vector3 = p.position + dir * speed * dt
			np.y = float(main.world.ground_height_at(np.x, np.z, np.y + 4.0)) + 0.05
			p.position = np
			p.velocity = Vector3.ZERO
			p.yaw = atan2(-dir.x, -dir.z)
			main.authority.players[main.local_pid]["pos"] = np
	var sorted := out.duplicate()
	sorted.sort()
	var tot := 0.0
	for f in out:
		tot += float(f)
	print("== %s: %d frames, avg %.1f ms, p99 %.1f, worst %.1f ms, at %s" % [label, out.size(), tot / maxf(1.0, out.size()),
		float(sorted[int(sorted.size() * 0.99)]) if not sorted.is_empty() else 0.0, float(sorted[-1]) if not sorted.is_empty() else 0.0, p.position.round()])
	return out
