class_name Benchmark
extends Node
## In-game benchmark (F10). Measures edit->remesh cost on this machine and
## frame rate during a 20 s camera sweep at the current quality preset, then
## writes a text report to the user data folder.

signal finished(report_path: String, summary: String)

const SWEEP_SECONDS := 20.0
const EDIT_SAMPLES := 100
const SCALING_CHUNKS := 96
## Before measuring, F10 waits until land is no longer loading (Block,
## question 1921: the ASUS and M8 High runs started while land for the
## longer view was still loading, so they measured the loading, not High):
## loading has to stay idle for LOAD_IDLE_S, and it waits LOAD_MAX_S at most.
const LOAD_IDLE_S := 3.0
const LOAD_MAX_S := 120.0
## How far past the kept land F10 has land made while it waits and measures:
## the lead the game had before question 3450. The further band is made once
## the run ends, so the wait stays within Block's two minutes (question 1921).
const LAND_AHEAD_M := 320.0

var main: Node
var running := false


func run(m: Node) -> void:
	if running:
		return
	running = true
	main = m
	# A paused game (Block's Medium run, 2026-12-20) skips the game's own
	# work and keeps the old view's chunks, so the sweep runs unpaused.
	var was_paused := get_tree().paused
	get_tree().paused = false
	# Controls stay off for the whole run, the settling gaps between sweeps
	# too: Block walked between the settings rows (2026-12-21), so each row
	# was measured in a different place, some with new land loading.
	main.player.input_enabled = false
	var lines: Array[String] = []
	lines.append("Stone and Embers - Milestone 1 benchmark")
	lines.append("Date: %s" % Time.get_datetime_string_from_system())
	lines.append("OS: %s   CPU: %s (%d threads)" % [OS.get_name(), OS.get_processor_name(), OS.get_processor_count()])
	lines.append("GPU: %s (%s)" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()])
	lines.append("Renderer: %s   Window: %s   Quality preset: %s" % [
		ProjectSettings.get_setting("rendering/renderer/rendering_method"),
		str(get_viewport().get_visible_rect().size), main.quality_name()])
	lines.append("GPU kind: %s" % gpu_kind())
	lines.append(BuildInfo.line())
	if was_paused:
		lines.append("The game was paused when F10 was pressed; the benchmark ran it unpaused.")
	if WorkerThreads.debugger_attached():
		lines.append("Godot debugger: ATTACHED (run from the editor). Worker threads are serialized by the")
		lines.append("  debugger, so the game uses 1 worker and the scaling table below will be flat.")
		lines.append("  Launch without the debugger for real multi-thread figures (see REPORT.md).")
	else:
		lines.append("Godot debugger: not attached (normal threaded figures)")
	lines.append(CoopBench.line(main.net))   # solo, host or client (Block, question 2090)
	_show_step("waiting for the land to finish loading (up to %.0f s)" % LOAD_MAX_S, 8.0)
	lines.append_array(await wait_for_loading())
	_show_step("timing chunk meshing", 3.0)
	lines.append("")
	lines.append("World generation: %s" % str(main.world.gen_stats))
	lines.append("Initial meshing: %s" % str(main.startup_mesh_stats))
	var ms: Dictionary = main.startup_mesh_stats
	lines.append("  CPU per chunk during startup meshing: %.2f ms (worker threads: %d)" % [
		float(ms.get("cpu_ms_total", 0.0)) / maxf(1.0, float(ms.get("chunks_meshed", 1))), WorkerThreads.count()])
	lines.append("")
	lines.append("Meshing thread scaling (same %d chunks each run):" % SCALING_CHUNKS)
	for r in thread_scaling(main.world, SCALING_CHUNKS):
		lines.append("  %d thread(s): wall %.0f ms   CPU per chunk %.2f ms   speed-up x%.2f" % [
			r["threads"], r["wall_ms"], r["cpu_per_chunk"], r["speedup"]])
	lines.append("")
	var edit := edit_test(main.world, main.player.position, EDIT_SAMPLES)
	lines.append("Single-chunk remesh after a micro edit (%d samples, one thread):" % edit["samples"])
	lines.append("  avg %.2f ms   p95 %.2f ms   max %.2f ms" % [edit["avg"], edit["p95"], edit["max"]])
	lines.append("")
	var sky0 := sky_line()
	_show_step("camera sweep (%.0f s)" % SWEEP_SECONDS, SWEEP_SECONDS)
	var fps := await _sweep()
	lines.append("Frame rate during %.0f s camera sweep (vsync off):" % SWEEP_SECONDS)
	lines.append("  game time at the start: %s" % sky0)
	lines.append("  game time at the end:   %s" % sky_line())
	lines.append("  avg %.1f FPS   1%% low %.1f FPS   worst frame %.1f ms" % [fps["avg_fps"], fps["low1_fps"], fps["worst_ms"]])
	lines.append("  draw calls %d   primitives %d" % [fps["draw_calls"], fps["primitives"]])
	if fps["render_gpu_ms"] > 0.0:
		lines.append("  render time per frame: CPU %.2f ms   GPU %.2f ms (avg)   GPU-bound limit ~%.0f FPS" % [
			fps["render_cpu_ms"], fps["render_gpu_ms"], 1000.0 / fps["render_gpu_ms"]])
	else:
		lines.append("  render time per frame: not available on this renderer")
	lines.append(shadow_pass_line(fps))
	if not CoopBench.traffic_line(fps.get("coop", {})).is_empty():
		lines.append(CoopBench.traffic_line(fps["coop"]))
	lines.append_array(breakdown_lines(fps))
	lines.append_array(slowest_lines(fps))
	var hz := DisplayServer.screen_get_refresh_rate()
	if hz > 0.0 and absf(fps["avg_fps"] - hz) < 2.0:
		lines.append("  NOTE: average FPS matches the monitor refresh rate (%.0f Hz). A driver setting" % hz)
		lines.append("  (forced vsync, G-Sync or a frame cap) is probably limiting it; use the GPU time above.")
	lines.append("")
	lines.append_array(await settings_sweep())
	lines.append("  game time at the end of the settings rows: %s" % sky_line())
	lines.append("")
	lines.append("Memory: static %.1f MB   video %.1f MB" % [
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	# Video memory by kind (the video memory pass, 2026-12-21): textures (picture
	# files, the screen's render buffers and shadow maps), mesh and MultiMesh
	# buffers, and the rest the driver holds.
	var vid := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
	var tex := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
	var buf := Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED)
	lines.append("  video by kind: textures and render targets %.1f MB   meshes %.1f MB   other %.1f MB" % [
		tex / 1048576.0, buf / 1048576.0, maxf(0.0, vid - tex - buf) / 1048576.0])
	lines.append("Terrain triangles: %d in %d chunk meshes" % [main.renderer.total_tris, main.renderer.chunk_mesh_count()])
	var path := "user://benchmark_%s.txt" % Time.get_datetime_string_from_system().replace(":", "-")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(lines) + "\n")
		f.close()
	get_tree().paused = was_paused
	hold_far_land(false)
	main.player.input_enabled = true
	running = false
	finished.emit(ProjectSettings.globalize_path(path),
		"avg %.0f FPS, 1%% low %.0f, remesh avg %.1f ms" % [fps["avg_fps"], fps["low1_fps"], edit["avg"]])


## Removes one surface micro cell at random spots, times a synchronous
## remesh of its chunk, then restores the cell. Leaves the world unchanged.
static func edit_test(world: VoxelWorld, around: Vector3, samples: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var times: Array[float] = []
	var tries := 0
	while times.size() < samples and tries < samples * 10:
		tries += 1
		var bx := clampi(floori(around.x) + rng.randi_range(-20, 20), world.min_blocks.x + 1, world.size_blocks.x - 2)
		var bz := clampi(floori(around.z) + rng.randi_range(-20, 20), world.min_blocks.z + 1, world.size_blocks.z - 2)
		var by := world.surface_block_y(bx, bz)
		var mx := bx * 2 + rng.randi_range(0, 1)
		var mz := bz * 2 + rng.randi_range(0, 1)
		var my := by * 2 + 1
		var original := world.get_micro(mx, my, mz)
		if not VoxelDefs.solid(original):
			continue
		var was_modified := world.chunk_at(Vector3i(bx >> 4, by >> 4, bz >> 4)).modified
		var block_before := world.get_block(bx, by, bz)
		world.set_micro(mx, my, mz, VoxelDefs.AIR)
		var res := ChunkMesher.build(world.snapshot_for_mesh(Vector3i(bx >> 4, by >> 4, bz >> 4)))
		times.append(res["ms"])
		if block_before != VoxelDefs.SUBDIV:
			world.set_block(bx, by, bz, block_before)
		else:
			world.set_micro(mx, my, mz, original)
		world.chunk_at(Vector3i(bx >> 4, by >> 4, bz >> 4)).modified = was_modified
	times.sort()
	if times.is_empty():
		return {"samples": 0, "avg": 0.0, "median": 0.0, "p95": 0.0, "max": 0.0}
	var total := 0.0
	for t in times:
		total += t
	# The median stays put when a busy machine slows a few samples, which the
	# average doesn't (the smoke test judges the remesh by it; question 3453).
	var mid := times.size() / 2
	var median: float = times[mid] if times.size() % 2 == 1 else (times[mid - 1] + times[mid]) * 0.5
	return {"samples": times.size(), "avg": total / times.size(), "median": median,
		"p95": times[int(times.size() * 0.95) - 1 if times.size() > 1 else 0], "max": times[-1]}


## Meshes the same chunks with 1, 2, 4 and 8 worker threads. If CPU per
## chunk climbs steeply with thread count, threads are contending.
static func thread_scaling(world: VoxelWorld, count: int) -> Array:
	var snaps: Array = []
	for c in world.chunks.values():
		var cd: ChunkData = c
		if snaps.size() >= count:
			break
		if world.chunk_needs_mesh(cd.coord):
			snaps.append(world.snapshot_for_mesh(cd.coord))
	var out: Array = []
	var base_wall := 0.0
	for threads in [1, 2, 4, 8]:
		if threads > OS.get_processor_count():
			break
		var results: Array = []
		results.resize(snaps.size())
		var job := func(i: int) -> void:
			results[i] = ChunkMesher.build(snaps[i])
		var t0 := Time.get_ticks_usec()
		var gid := WorkerThreadPool.add_group_task(job, snaps.size(), threads, true, "mesh_scaling")
		WorkerThreadPool.wait_for_group_task_completion(gid)
		var wall := (Time.get_ticks_usec() - t0) / 1000.0
		var cpu := 0.0
		for r in results:
			cpu += r["ms"]
		if threads == 1:
			base_wall = wall
		out.append({"threads": threads, "wall_ms": wall, "cpu_per_chunk": cpu / maxf(1.0, snaps.size()),
			"speedup": base_wall / maxf(0.001, wall)})
	return out


func _sweep(seconds := SWEEP_SECONDS) -> Dictionary:
	var player: Player = main.player
	var old_vsync := DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var old_max_fps := Engine.max_fps
	Engine.max_fps = 0
	var vp_rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp_rid, true)
	var rcpu := 0.0
	var rgpu := 0.0
	var rn := 0
	var yaw0 := player.yaw
	var pitch0 := player.pitch
	var input0 := player.input_enabled
	player.input_enabled = false
	var frames: Array[float] = []
	var elapsed := 0.0
	var draw := 0
	var prims := 0
	# Where each frame's main-thread time goes (FrameTimes): the game's own
	# parts mark themselves, and three spans are timed from the engine's
	# signals: every node's _process, drawing, and the time between frames.
	FrameTimes.start()
	CoopBench.traffic_start(main.net)
	var t_start := Time.get_ticks_usec()
	var marks := {"proc": 0, "pre": 0, "post": 0}
	var on_proc := func() -> void:   # a new frame's _process starts: the last frame is complete
		var last := int(marks["proc"])
		marks["proc"] = Time.get_ticks_usec()
		if int(marks["post"]) > 0:
			FrameTimes.add(SPAN_BETWEEN, int(marks["post"]))
		FrameTimes.next_frame(int(marks["proc"]) - last if last > 0 else 0)
	var on_pre := func() -> void:
		marks["pre"] = Time.get_ticks_usec()
		if int(marks["proc"]) > 0:
			FrameTimes.add(SPAN_PROCESS, int(marks["proc"]))
	var on_post := func() -> void:
		if int(marks["pre"]) > 0:
			FrameTimes.add(SPAN_DRAW, int(marks["pre"]))
		marks["post"] = Time.get_ticks_usec()
	get_tree().process_frame.connect(on_proc)
	RenderingServer.frame_pre_draw.connect(on_pre)
	RenderingServer.frame_post_draw.connect(on_post)
	var phys_s := 0.0
	var mon_n := 0
	# The sun's (or moon's) shadow pass on its own (question 1911): the
	# viewport counts its draws and triangles apart from the camera's.
	var sh_calls := 0.0
	var sh_prims := 0.0
	while elapsed < seconds:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		elapsed += dt
		frames.append(dt * 1000.0)
		player.yaw = yaw0 + elapsed / seconds * TAU
		player.pitch = -0.15
		player._apply_look()
		draw = maxi(draw, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		prims = maxi(prims, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		phys_s += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		mon_n += 1
		if elapsed > 0.5:
			rcpu += RenderingServer.viewport_get_measured_render_time_cpu(vp_rid) + RenderingServer.get_frame_setup_time_cpu()
			rgpu += RenderingServer.viewport_get_measured_render_time_gpu(vp_rid)
			sh_calls += RenderingServer.viewport_get_render_info(vp_rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW,
				RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
			sh_prims += RenderingServer.viewport_get_render_info(vp_rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW,
				RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
			rn += 1
	get_tree().process_frame.disconnect(on_proc)
	RenderingServer.frame_pre_draw.disconnect(on_pre)
	RenderingServer.frame_post_draw.disconnect(on_post)
	var parts := FrameTimes.stop()
	var coop := CoopBench.traffic(main.net, (Time.get_ticks_usec() - t_start) / 1000000.0)
	player.yaw = yaw0
	player.pitch = pitch0
	player._apply_look()
	player.input_enabled = input0
	DisplayServer.window_set_vsync_mode(old_vsync)
	Engine.max_fps = old_max_fps
	RenderingServer.viewport_set_measure_render_time(vp_rid, false)
	frames.remove_at(0)
	var total := 0.0
	for f in frames:
		total += f
	var sorted := frames.duplicate()
	sorted.sort()
	var worst_count := maxi(1, int(sorted.size() * 0.01))
	var worst_total := 0.0
	for k in worst_count:
		worst_total += sorted[sorted.size() - 1 - k]
	return {"avg_fps": 1000.0 / (total / frames.size()), "low1_fps": 1000.0 / (worst_total / worst_count),
		"worst_ms": sorted[-1], "draw_calls": draw, "primitives": prims,
		"render_cpu_ms": rcpu / maxf(1.0, rn), "render_gpu_ms": rgpu / maxf(1.0, rn),
		"frame_ms": total / frames.size(), "parts": parts,
		"physics_ms": phys_s * 1000.0 / maxf(1.0, mon_n),
		"shadow_calls": sh_calls / maxf(1.0, rn), "shadow_prims": sh_prims / maxf(1.0, rn), "coop": coop}


const SPAN_PROCESS := "= every node's _process"
const SPAN_DRAW := "= drawing (the renderer's work on the main thread)"
const SPAN_BETWEEN := "= between frames (physics, input, the window, waiting on the GPU)"
const TICK_PREFIX := "tick: "


## The report's lines on where the sweep's frame time went (FrameTimes).
func breakdown_lines(fps: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var parts: Array = fps.get("parts", {}).get("parts", [])
	if parts.is_empty():
		return out
	var by := {}
	for p in parts:
		by[String(p[0])] = p
	out.append("")
	out.append("Where each frame's time goes on the main thread (ms per frame, average / worst frame):")
	out.append("  whole frame                 %6.2f" % float(fps.get("frame_ms", 0.0)))
	for k in [SPAN_PROCESS, SPAN_DRAW, SPAN_BETWEEN]:
		if by.has(k):
			out.append("  %s   %.2f / %.1f" % [k.trim_prefix("= "), by[k][1], by[k][2]])
	out.append("    of which the physics engine (its own monitor)   %.2f" % float(fps.get("physics_ms", 0.0)))
	# Work ENet hands over between frames (co-op, question 2090).
	for p in parts:
		if String(p[0]).begins_with(CoopBench.BETWEEN_PREFIX):
			out.append("    of which %-40s %.2f / %.1f" % [String(p[0]).trim_prefix(CoopBench.BETWEEN_PREFIX), p[1], p[2]])
	out.append("  Parts of _process, most time first:")
	var named := 0.0
	for p in parts:
		var k := String(p[0])
		if k.begins_with("= ") or k.begins_with(TICK_PREFIX) or k.begins_with(CoopBench.BETWEEN_PREFIX):
			continue
		out.append("    %-44s %6.2f / %.1f" % [k, p[1], p[2]])
		if k != "player physics step":
			named += float(p[1])
		if k.begins_with("game tick"):
			for q in parts:
				var qk := String(q[0])
				if not qk.begins_with(TICK_PREFIX) or _tick_parent(qk) != "":
					continue
				out.append("      %-42s %6.2f / %.1f" % [qk.trim_prefix(TICK_PREFIX), q[1], q[2]])
				# Its own parts ("tick: animals: senses" under "tick: animals"; question 1920).
				for r in parts:
					if _tick_parent(String(r[0])) == qk:
						out.append("        %-40s %6.2f / %.1f" % [String(r[0]).trim_prefix(qk + ": "), r[1], r[2]])
	if by.has(SPAN_PROCESS):
		out.append("    %-44s %6.2f" % ["not named above (other nodes, the engine)", maxf(0.0, float(by[SPAN_PROCESS][1]) - named)])
	out.append("  (player physics step runs in the physics part, between frames.)")
	out.append(counts_line())
	out.append(settings_line())
	return out


## The tick part a "tick: A: B" part belongs to ("tick: A"), or "".
static func _tick_parent(key: String) -> String:
	if not key.begins_with(TICK_PREFIX):
		return ""
	var i := key.find(": ", TICK_PREFIX.length())
	return key.left(i) if i >= 0 else ""


## The sweep's slowest frames whole, with every part's time in each (Block,
## question 1850): which parts made the same slow frame.
func slowest_lines(fps: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var pd: Dictionary = fps.get("parts", {})
	var slow: Array = pd.get("slowest", [])
	if slow.is_empty():
		return out
	out.append("")
	out.append("The %d slowest frames of the sweep, every part's time in ms (spans first; the parts are inside _process):" % slow.size())
	for f in slow:
		out.append("  frame %d of %d: %.1f ms" % [int(f["frame"]), int(pd.get("frames", 0)), float(f["ms"])])
		var fparts: Array = f["parts"]
		for p in fparts:
			if String(p[0]).begins_with("= "):
				out.append("    %-60s %7.2f" % [String(p[0]).trim_prefix("= "), float(p[1])])
		for p in fparts:
			if String(p[0]).begins_with(CoopBench.BETWEEN_PREFIX) and float(p[1]) >= 0.005:
				out.append("      %-58s %7.2f" % ["of which " + String(p[0]).trim_prefix(CoopBench.BETWEEN_PREFIX), float(p[1])])
		for row in _part_tree(fparts):
			if float(row[2]) >= 0.005:
				out.append("%s%-*s %7.2f" % ["      " + "  ".repeat(int(row[0])), 58 - 2 * int(row[0]), row[1], float(row[2])])
	return out


## Parts as the breakdown shows them: [depth, label, ms], the main parts
## most time first, the game tick's parts under it and their own parts
## under those ("tick: animals: senses" under "tick: animals").
static func _part_tree(parts: Array) -> Array:
	var rows: Array = []
	for p in parts:
		var k := String(p[0])
		if k.begins_with("= ") or k.begins_with(TICK_PREFIX) or k.begins_with(CoopBench.BETWEEN_PREFIX):
			continue
		rows.append([0, k, float(p[1])])
		if not k.begins_with("game tick"):
			continue
		for q in parts:
			var qk := String(q[0])
			if not qk.begins_with(TICK_PREFIX) or _tick_parent(qk) != "":
				continue
			rows.append([1, qk.trim_prefix(TICK_PREFIX), float(q[1])])
			for r in parts:
				if _tick_parent(String(r[0])) == qk:
					rows.append([2, String(r[0]).trim_prefix(qk + ": "), float(r[1])])
	return rows


## The sun's shadow pass during the sweep (question 1911).
static func shadow_pass_line(fps: Dictionary) -> String:
	return "  sun shadow pass alone: %d draw calls   %.2f M triangles a frame (average; in the counts above)" % [
		int(fps.get("shadow_calls", 0.0)), float(fps.get("shadow_prims", 0.0)) / 1000000.0]


## The game time and the light that casts the shadows (question 1911: a low
## sun draws about 1.7 times the shadow triangles of a high one).
func sky_line() -> String:
	var txt: String = main.clock.label() if main.clock != null else "no clock"
	var last: Dictionary = {}
	if main.lighting != null:
		last = main.lighting.last
	if last.is_empty():
		return txt
	var elev := float(last.get("elev", 0.0))
	var by := "the moon casts the shadows" if bool(last.get("light_is_moon", false)) else "the sun casts the shadows"
	return "%s, sun %.1f degrees above the horizon (%s)" % [txt, elev, by]


## Is the graphics card integrated or a card of its own (question 1912)?
static func gpu_kind() -> String:
	match RenderingServer.get_video_adapter_type():
		RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
			return "integrated"
		RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
			return "discrete"
		RenderingDevice.DEVICE_TYPE_VIRTUAL_GPU:
			return "virtual"
		RenderingDevice.DEVICE_TYPE_CPU:
			return "software (drawn on the processor)"
	return "unknown"


## What is still loading: new land (regions made in the background, their
## carvings, their entities joining), chunk meshes and tree tiles. Empty
## when all of it is idle.
func loading_now() -> Array[String]:
	var out: Array[String] = []
	var w: VoxelWorld = main.world
	if not w._region_queue.is_empty() or not w._carve_todo.is_empty() or (w.gen != null and w.gen.job_region() != null):
		out.append("new land (%d regions queued)" % w._region_queue.size())
	var joining: Array = w.get_meta(GeneratedEntities.QUEUE) if w.has_meta(GeneratedEntities.QUEUE) else []
	if not joining.is_empty():
		out.append("new land's entities joining")
	if main.renderer.pending_count() > 0:
		out.append("chunk meshes (%d queued)" % main.renderer.pending_count())
	if not main.views._dirty_tiles.is_empty():
		out.append("tree tiles (%d)" % main.views._dirty_tiles.size())
	return out


## Narrow the land made ahead of the players to LAND_AHEAD_M, or give the
## game its own lead back.
func hold_far_land(on: bool) -> void:
	main.authority.region_ahead_m = LAND_AHEAD_M if on else GameAuthority.REGION_AHEAD_M


## Wait until loading has been idle for LOAD_IDLE_S (LOAD_MAX_S at most),
## and say how long that took (Block, question 1921).
func wait_for_loading() -> Array[String]:
	hold_far_land(true)
	var t0 := Time.get_ticks_msec()
	var idle_since := -1
	var busy: Array[String] = loading_now()
	while true:
		var now := Time.get_ticks_msec()
		busy = loading_now()
		if busy.is_empty():
			if idle_since < 0:
				idle_since = now
			elif now - idle_since >= int(LOAD_IDLE_S * 1000.0):
				break
		else:
			idle_since = -1
		if now - t0 >= int(LOAD_MAX_S * 1000.0):
			break
		await get_tree().process_frame
	var waited := float(Time.get_ticks_msec() - t0) / 1000.0
	var out: Array[String] = []
	if busy.is_empty():
		out.append("Waited %.1f s for loading to finish (new land, chunk meshes, tree tiles idle for %.0f s) before measuring" % [waited, LOAD_IDLE_S])
	else:
		out.append("Waited %.0f s and land was still loading, measured anyway: %s" % [waited, ", ".join(busy)])
	return out


## How much there is to step and draw, for reading the times above.
func counts_line() -> String:
	var animals: int = main.entities.typed("animal").size()
	return "Counts: %d entities (%d animals), %d nodes, %d chunk meshes, %d chunks in memory, physics %d ticks/s, %d active bodies, %d collision pairs" % [
		main.entities.entities.size(), animals, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		main.renderer.chunk_mesh_count(), main.world.chunks.size(), Engine.physics_ticks_per_second,
		int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)), int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS))]


## The graphics options the run used.
func settings_line() -> String:
	var keys := ["view_m", "grass_m", "grass_detail_m", "tree_m", "animal_m", "shadows", "shadow_m", "msaa", "render_scale", "scaling_mode", "ssao", "bloom", "light_shadows", "fov", "window"]
	var bits: Array[String] = []
	for k in keys:
		bits.append("%s %s" % [k, GameSettings.value_text("graphics", k)])
	return "Settings: " + ", ".join(bits) + " (vsync and frame limit off for the sweep)"


## One graphics option changed at a time from the player's own settings,
## each with a short sweep (asked for by Block, 2026-12-20, question 900: his
## High run spent 18.8 ms of a 27 ms frame drawing, and only 5.3 ms of it
## was the renderer's own measured time). [label, key, value]; an option
## already at that value is skipped. Nothing is saved: every option is put
## back afterwards.
const SETTING_STEPS := [
	["view distance 160 m", "view_m", 160],
	["view distance 96 m", "view_m", 96],
	["shadows off", "shadows", false],
	["shadow distance 60 m", "shadow_m", 60],
	["firelight shadows off", "light_shadows", false],
	["ambient occlusion off", "ssao", false],
	["anti-aliasing off", "msaa", 0],
	["render scale 75%", "render_scale", 75],
	["bloom off", "bloom", false],
	["tree detail 30 m", "tree_m", 30],
	["animal distance 96 m", "animal_m", 96],   # Low's value (Block, 2026-12-23: animals not drawn too far)
	["full grass detail to 6 m", "grass_detail_m", 6],   # Low's value (question 1711)
	["grass distance 70 m", "grass_m", 70],   # last: grass coming back afterwards would blur the next row
	["grass distance 46 m", "grass_m", 46],
	["grass distance 24 m", "grass_m", 24],   # Low's value (question 1611)
]
const SETTING_SWEEP_S := 8.0
const SETTING_SETTLE_S := 3.0


## The settings sweep's report lines.
func settings_sweep() -> Array[String]:
	var out: Array[String] = []
	var keys: Array[String] = ["preset"]
	for st in SETTING_STEPS:
		if not keys.has(String(st[1])):
			keys.append(String(st[1]))
	var saved := {}
	for k in keys:
		saved[k] = GameSettings.get_value("graphics", k)
	out.append("")
	out.append("One setting changed at a time (%.0f s sweeps after %.0f s to settle; ms per frame):" % [SETTING_SWEEP_S, SETTING_SETTLE_S])
	out.append("  %-26s %7s %6s %8s %8s %6s %7s %6s %7s %6s" % ["", "frame", "FPS", "drawing", "rendCPU", "GPU", "calls", "Mtris", "shCalls", "shMtri"])
	var rows := 1
	for st in SETTING_STEPS:
		if GameSettings.get_value("graphics", String(st[1])) != st[2]:
			rows += 1
	var row_s := SETTING_SETTLE_S + SETTING_SWEEP_S
	_show_step("settings row 1 of %d: as set (%.0f s)" % [rows, row_s], row_s)
	var as_set := await _short_sweep()
	var no_shadows := {}
	out.append(_setting_row("as set (short sweep)", as_set))
	var row_n := 1
	for st in SETTING_STEPS:
		var k := String(st[1])
		if GameSettings.get_value("graphics", k) == st[2]:
			continue
		row_n += 1
		_show_step("settings row %d of %d: %s (%.0f s)" % [row_n, rows, String(st[0]), row_s], row_s)
		GameSettings.set_value("graphics", k, st[2], false)
		main.apply_graphics()
		var row := await _short_sweep()
		if k == "shadows":
			no_shadows = row
		out.append(_setting_row(String(st[0]), row))
		GameSettings.set_value("graphics", k, saved[k], false)
		main.apply_graphics()
	for k in keys:
		if k != "preset":
			GameSettings.set_value("graphics", k, saved[k], false)
	GameSettings.set_value("graphics", "preset", saved["preset"], false)
	main.apply_graphics()
	out.append("  (drawing = the engine's whole draw step on the main thread; rendCPU = the renderer's own measured part of it;")
	out.append("   shCalls and shMtri = the sun's shadow pass alone, already counted in calls and Mtris.)")
	out.append(shadow_cost_line(as_set, no_shadows))
	return out


## What the sun's shadows cost (question 1911): the "as set" row minus the
## "shadows off" row, measured a few seconds apart in the same place.
static func shadow_cost_line(on: Dictionary, off: Dictionary) -> String:
	if off.is_empty():
		return "  Shadow cost: shadows are off in these settings, so there is no shadows-off row to compare."
	var draw_on := 0.0
	var draw_off := 0.0
	for p in on.get("parts", {}).get("parts", []):
		if String(p[0]) == SPAN_DRAW:
			draw_on = float(p[1])
	for p in off.get("parts", {}).get("parts", []):
		if String(p[0]) == SPAN_DRAW:
			draw_off = float(p[1])
	return "  Shadow cost (as set minus shadows off): frame %.2f ms, drawing %.2f ms, GPU %.2f ms, %d draw calls, %.2f M triangles" % [
		float(on.get("frame_ms", 0.0)) - float(off.get("frame_ms", 0.0)), draw_on - draw_off,
		float(on.get("render_gpu_ms", 0.0)) - float(off.get("render_gpu_ms", 0.0)),
		int(on.get("draw_calls", 0)) - int(off.get("draw_calls", 0)),
		(float(on.get("primitives", 0)) - float(off.get("primitives", 0))) / 1000000.0]


## Say on screen which step the run is on (Block, 2026-12-23: the run takes
## about 3 to 5 minutes, and the old message said about 25 s), shown for
## about as long as the step takes.
func _show_step(what: String, seconds: float) -> void:
	if main == null or not ("hud" in main) or main.hud == null:
		return
	main.hud.message("Benchmark: %s..." % what, seconds)


func _short_sweep() -> Dictionary:
	var t := 0.0
	while t < SETTING_SETTLE_S:
		await get_tree().process_frame
		t += get_process_delta_time()
	return await _sweep(SETTING_SWEEP_S)


func _setting_row(label: String, fps: Dictionary) -> String:
	var draw_ms := 0.0
	for p in fps.get("parts", {}).get("parts", []):
		if String(p[0]) == SPAN_DRAW:
			draw_ms = float(p[1])
	return "  %-26s %7.2f %6.1f %8.2f %8.2f %6.2f %7d %6.2f %7d %6.2f" % [label, float(fps.get("frame_ms", 0.0)), float(fps["avg_fps"]),
		draw_ms, float(fps["render_cpu_ms"]), float(fps["render_gpu_ms"]), int(fps["draw_calls"]), float(fps["primitives"]) / 1000000.0,
		int(fps.get("shadow_calls", 0.0)), float(fps.get("shadow_prims", 0.0)) / 1000000.0]
