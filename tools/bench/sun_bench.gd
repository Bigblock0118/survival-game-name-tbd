extends SceneTree
## Sun height and snow bench (question 3322): what the sun's shadow pass and
## falling snow cost on the graphics card, measured in one game copy with no
## keys to press, at the same spots each run.
##
##   godot --path . -s res://tools/bench/sun_bench.gd [-- --preset=N --sweep=S --spots=spawn,forest]
##
## Run it with a window on a real graphics card (not --headless, and with no
## other copy of the game open: a second copy shares the card). It starts a
## world from the test seed that is never saved (no save folder, no autosave,
## the settings file untouched), turns the camera a full circle for each row
## as F10's sweep does (`Benchmark._sweep`), and writes
## user://sun_bench_<date>.txt, the same folder F10's reports go to.
##
## Spots: "spawn" (where a new world starts) and "forest" (the 32 m square with
## the most trees within 256 m of the spawn). Rows at each spot, with the game
## clock held: noon, the sun at 20°, 10° and 4° (below 5° the light casts its
## shadows in one split, question 3310), the 4° sun again with two splits (as
## before pull request 570), the moonlit night clear and snowing, and noon
## snowing; then the noon and 4° rows with shadows off, for the shadow pass's
## share. About 6 minutes with the default 10 s sweeps.

const SETTLE_S := 3.0

var main: Node
var lines: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _arg(name: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.split("=")[1]
	return fallback


func _out(s: String) -> void:
	print(s)
	lines.append(s)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _settle() -> void:
	var t := 0.0
	while t < SETTLE_S:
		await process_frame
		t += root.get_process_delta_time()


## The game hour of today's afternoon when the sun stands `elev` degrees up.
func _hour_for(elev: float) -> float:
	var day0 := floorf(main.clock.hours / 24.0) * 24.0
	if elev >= 90.0:
		return day0 + 12.0
	var best := day0 + 12.0
	var gap := INF
	var h := 12.0
	while h < 23.9:
		var s := SkyLight.state(day0 + h, 1.0, 0.0, main.lighting.declination)
		var d := absf(float(s["elev"]) - elev)
		if d < gap:
			gap = d
			best = day0 + h
		h += 0.01
	return best


## The middle of the 32 m square with the most trees within 256 m of `at`.
func _forest_spot(at: Vector3) -> Vector3:
	var counts := {}
	for e in main.entities.within_xz(at, 256.0, ["tree"]):
		var p: Vector3 = e["pos"]
		var k := Vector2i(floori(p.x / 32.0), floori(p.z / 32.0))
		counts[k] = int(counts.get(k, 0)) + 1
	var best := Vector2i(floori(at.x / 32.0), floori(at.z / 32.0))
	for k in counts:
		if int(counts[k]) > int(counts.get(best, 0)):
			best = k
	var x := best.x * 32 + 16
	var z := best.y * 32 + 16
	return Vector3(x + 0.5, main.world.surface_block_y(x, z) + 1.0, z + 0.5)


func _go(to: Vector3) -> void:
	var p: Player = main.player
	p.position = to
	p.velocity = Vector3.ZERO
	main.authority.update_player_position(main.local_pid, to)
	await _frames(10)
	p.position.y = main.world.surface_block_y(floori(to.x), floori(to.z)) + 1.0
	for l in await main.benchmark.wait_for_loading():
		_out("  " + l.strip_edges())


func _row(label: String, sweep_s: float) -> void:
	main._autosave_timer = 0.0
	await _settle()
	var r: Dictionary = await main.benchmark._sweep(sweep_s)
	var last: Dictionary = main.lighting.last
	var split := "1" if main.sun.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL else "2"
	if not main.sun.shadow_enabled:
		split = "-"
	_out("  %-24s %6.1f %6s %6.1f %7.2f %6d %6.2f %7.0f %6.2f %6.1f" % [label, float(last.get("elev", 0.0)), split,
		r["avg_fps"], r["render_gpu_ms"], r["draw_calls"], r["primitives"] / 1000000.0,
		r["shadow_calls"], r["shadow_prims"] / 1000000.0, r["low1_fps"]])


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	while not main._ready_done:
		await process_frame
	var cc: CharacterCreator = main.hud.get_node_or_null(CharacterCreator.NODE)
	if cc != null:   # a new world asks for a look first (question 3201)
		cc.persist = false
		cc.choose()
	var preset := clampi(int(_arg("preset", "2")), 0, 2)
	main.apply_quality(preset, false)   # not saved to the settings file
	main.clock.paused = true
	main.benchmark.main = main
	main.player.input_enabled = false
	var sweep_s := float(_arg("sweep", "10"))
	var spots := _arg("spots", "spawn,forest").split(",")
	_out("Stone and Embers - sun height and snow bench (question 3322)")
	_out("Date: %s" % Time.get_datetime_string_from_system())
	_out("GPU: %s   Renderer: %s   Window: %s   Quality preset: %s" % [RenderingServer.get_video_adapter_name(),
		ProjectSettings.get_setting("rendering/renderer/rendering_method"), str(root.get_visible_rect().size), main.quality_name()])
	_out(BuildInfo.line())
	_out("Shadow distance %.0f m, %.0f s sweeps after %.0f s to settle, the game clock held." % [
		main.sun.directional_shadow_max_distance, sweep_s, SETTLE_S])
	var below: Dictionary = SkyLight.cfg()["sun"]
	var one_split := float(below.get("one_split_below_deg", 5.0))
	var spawn: Vector3 = main.player.position
	for spot in spots:
		var at := spawn if spot != "forest" else _forest_spot(spawn)
		_out("")
		_out("Spot %s at %s, %d trees within 48 m:" % [spot, str(Vector3i(at)), main.entities.within_xz(at, 48.0, ["tree"]).size()])
		await _go(at)
		_out("  %-24s %6s %6s %6s %7s %6s %6s %7s %6s %6s" % ["", "sun°", "splits", "FPS", "GPU ms", "calls", "Mtris", "shCalls", "shMtri", "1%low"])
		Climate.set_weather_override("clear")
		for elev in [90.0, 20.0, 10.0, 4.0]:
			main.clock.hours = _hour_for(elev)
			await _row("noon" if elev >= 90.0 else "sun %.0f°" % elev, sweep_s)
		below["one_split_below_deg"] = 0.0   # two splits at every height, as before pull request 570
		await _row("sun 4°, two splits", sweep_s)
		below["one_split_below_deg"] = one_split
		main.clock.hours = floorf(main.clock.hours / 24.0) * 24.0 + 21.5   # Block's snow run: 21:26, the moon up
		await _row("night 21:30 clear", sweep_s)
		Climate.set_weather_override("snow")
		await _row("night 21:30 snowing", sweep_s)
		main.clock.hours = _hour_for(90.0)
		await _row("noon snowing", sweep_s)
		Climate.set_weather_override("clear")
		main.lighting.shadows_on = false
		await _row("noon, shadows off", sweep_s)
		main.clock.hours = _hour_for(4.0)
		await _row("sun 4°, shadows off", sweep_s)
		main.lighting.shadows_on = true
	Climate.set_weather_override("")
	_out("")
	_out("(sun° = the light's height at the row's end; splits = the shadow map's splits, - for none;")
	_out(" GPU ms = the graphics card's time a frame; calls and Mtris = every pass's draws and triangles;")
	_out(" shCalls and shMtri = the sun's shadow pass alone, already in calls and Mtris.)")
	var path := "user://sun_bench_%s.txt" % Time.get_datetime_string_from_system().replace(":", "-")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(lines) + "\n")
		f.close()
	print("SUN BENCH DONE: %s" % ProjectSettings.globalize_path(path))
	main.queue_free()
	await process_frame
	load("res://tests/exit_cleanup.gd").free_cached_resources()   # a clean end to the log (tests/exit_cleanup.gd)
	quit(0)
