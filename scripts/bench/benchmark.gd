class_name Benchmark
extends Node
## In-game benchmark (F10). Measures edit->remesh cost on this machine and
## frame rate during a 20 s camera sweep at the current quality preset, then
## writes a text report to the user data folder.

signal finished(report_path: String, summary: String)

const SWEEP_SECONDS := 20.0
const EDIT_SAMPLES := 100
const SCALING_CHUNKS := 96

var main: Node
var running := false


func run(m: Node) -> void:
	if running:
		return
	running = true
	main = m
	var lines: Array[String] = []
	lines.append("Survival Crafting - Milestone 1 benchmark")
	lines.append("Date: %s" % Time.get_datetime_string_from_system())
	lines.append("OS: %s   CPU: %s (%d threads)" % [OS.get_name(), OS.get_processor_name(), OS.get_processor_count()])
	lines.append("GPU: %s (%s)" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()])
	lines.append("Renderer: %s   Window: %s   Quality preset: %s" % [
		ProjectSettings.get_setting("rendering/renderer/rendering_method"),
		str(get_viewport().get_visible_rect().size), main.quality_name()])
	if WorkerThreads.debugger_attached():
		lines.append("Godot debugger: ATTACHED (run from the editor). Worker threads are serialized by the")
		lines.append("  debugger, so the game uses 1 worker and the scaling table below will be flat.")
		lines.append("  Launch without the debugger for real multi-thread figures (see REPORT.md).")
	else:
		lines.append("Godot debugger: not attached (normal threaded figures)")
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
	var fps := await _sweep()
	lines.append("Frame rate during %.0f s camera sweep (vsync off):" % SWEEP_SECONDS)
	lines.append("  avg %.1f FPS   1%% low %.1f FPS   worst frame %.1f ms" % [fps["avg_fps"], fps["low1_fps"], fps["worst_ms"]])
	lines.append("  draw calls %d   primitives %d" % [fps["draw_calls"], fps["primitives"]])
	if fps["render_gpu_ms"] > 0.0:
		lines.append("  render time per frame: CPU %.2f ms   GPU %.2f ms (avg)   GPU-bound limit ~%.0f FPS" % [
			fps["render_cpu_ms"], fps["render_gpu_ms"], 1000.0 / fps["render_gpu_ms"]])
	else:
		lines.append("  render time per frame: not available on this renderer")
	var hz := DisplayServer.screen_get_refresh_rate()
	if hz > 0.0 and absf(fps["avg_fps"] - hz) < 2.0:
		lines.append("  NOTE: average FPS matches the monitor refresh rate (%.0f Hz). A driver setting" % hz)
		lines.append("  (forced vsync, G-Sync or a frame cap) is probably limiting it; use the GPU time above.")
	lines.append("")
	lines.append("Memory: static %.1f MB   video %.1f MB" % [
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	lines.append("Terrain triangles: %d in %d chunk meshes" % [main.renderer.total_tris, main.renderer.chunk_mesh_count()])
	var path := "user://benchmark_%s.txt" % Time.get_datetime_string_from_system().replace(":", "-")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(lines) + "\n")
		f.close()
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
		return {"samples": 0, "avg": 0.0, "p95": 0.0, "max": 0.0}
	var total := 0.0
	for t in times:
		total += t
	return {"samples": times.size(), "avg": total / times.size(),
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


func _sweep() -> Dictionary:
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
	player.input_enabled = false
	var frames: Array[float] = []
	var elapsed := 0.0
	var draw := 0
	var prims := 0
	while elapsed < SWEEP_SECONDS:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		elapsed += dt
		frames.append(dt * 1000.0)
		player.yaw = yaw0 + elapsed / SWEEP_SECONDS * TAU
		player.pitch = -0.15
		player._apply_look()
		draw = maxi(draw, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		prims = maxi(prims, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		if elapsed > 0.5:
			rcpu += RenderingServer.viewport_get_measured_render_time_cpu(vp_rid) + RenderingServer.get_frame_setup_time_cpu()
			rgpu += RenderingServer.viewport_get_measured_render_time_gpu(vp_rid)
			rn += 1
	player.yaw = yaw0
	player.pitch = pitch0
	player._apply_look()
	player.input_enabled = true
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
		"render_cpu_ms": rcpu / maxf(1.0, rn), "render_gpu_ms": rgpu / maxf(1.0, rn)}
