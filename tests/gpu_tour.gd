extends SceneTree
## TEST BUILD ONLY (never merge): an unattended look at the sea drafts on a
## real graphics card. Run windowed (not headless), for example:
##   Godot_console.exe --rendering-driver d3d12 --path game -s res://tests/gpu_tour.gd
## Writes JPEG shots and tour.log into user://gpu_tour/ (the game's own user
## folder), with frame times for each spot, then quits.

const SPECIES := ["harbour_porpoise", "white_beaked_dolphin", "basking_shark", "minke_whale", "orca",
	"lions_mane_jellyfish", "moon_jellyfish", "common_stingray", "conger_eel", "veined_squid", "curled_octopus",
	"grey_seal", "harbour_seal", "walrus", "eurasian_otter", "cod", "herring", "lobster"]
const ON_LAND := ["grey_seal", "harbour_seal", "walrus", "eurasian_otter"]

var main: Node
var _log: FileAccess
var _n := 0
var _dir := "user://gpu_tour"


func _initialize() -> void:
	_run()


func _w(s: String) -> void:
	print(s)
	_log.store_line(s)
	_log.flush()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


## Frame times over `frames` frames: average and worst in ms.
func _time(tag: String, frames := 120) -> void:
	var worst := 0.0
	var sum := 0.0
	for i in frames:
		var t := Time.get_ticks_usec()
		await process_frame
		var dt := float(Time.get_ticks_usec() - t) / 1000.0
		worst = maxf(worst, dt)
		sum += dt
	_w("  frames %s: avg %.1f ms, worst %.1f ms (%d frames)" % [tag, sum / float(frames), worst, frames])


func _shot(name: String) -> void:
	await _wait(3)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	_n += 1
	if img == null or img.is_empty():
		_w("SHOT %s skipped (no picture: headless?)" % name)
		return
	var path := "%s/%02d_%s.jpg" % [_dir, _n, name]
	img.save_jpg(path, 0.85)
	_w("SHOT %s at %s yaw %.2f pitch %.2f hours %.2f" % [path.get_file(), str(main.player.position), main.player.yaw, main.player.pitch, main.clock.hours])


## Stand (flying) at p looking along d (x, z), pitched by `pitch` radians.
func _look(p: Vector3, d: Vector2, pitch: float) -> void:
	main.player.flying = true
	main.player.velocity = Vector3.ZERO
	main.player.position = p
	main.authority.update_player_position(main.local_pid, p)
	main.player.yaw = atan2(-d.x, -d.y)
	main.player.pitch = pitch
	main.player._apply_look()   # turns the body and camera (benchmark.gd does the same)
	await _wait(20)
	main.player._apply_look()


func _loaded() -> void:
	var t := Time.get_ticks_msec()
	await _wait(10)
	while LoadProgress.active() and Time.get_ticks_msec() - t < 300000:
		await process_frame
	await _wait(120)
	_w("  loaded in %d ms" % (Time.get_ticks_msec() - t))


## The way out to sea from a shore point: toward falling sea distance.
func _seaward(s: Vector2) -> Vector2:
	var seed: int = main.world.world_seed
	var best := Vector2(1, 0)
	var low := INF
	for i in 16:
		var a := TAU * float(i) / 16.0
		var d := Vector2(cos(a), sin(a))
		var q := s + d * 30.0
		var v := Basins.sea_dist_at(q.x, q.y, seed)
		if v < low:
			low = v
			best = d
	return best


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_log = FileAccess.open(_dir + "/tour.log", FileAccess.WRITE)
	_w("GPU TOUR on %s, %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_driver_name()])
	SaveSlots.set_launch({"seed": 515151})
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var t0 := Time.get_ticks_msec()
	while not main._ready_done:
		await process_frame
	_w("BOOT in %d ms" % (Time.get_ticks_msec() - t0))
	var cc = main.hud.get_node_or_null(CharacterCreator.NODE)
	if cc != null:
		cc.queue_free()
	main.get_tree().paused = false
	main.authority.debug_set_god(main.local_pid, true)
	await _loaded()
	main.hud.visible = false
	main.authority.debug_set_weather(main.local_pid, "clear")
	var spawn_at: Vector3 = main.player.position
	await _time("at spawn")
	await _shot("spawn")

	# Waterfalls (714): the nearest generated fall, from four sides.
	var me := Vector2i(floori(main.player.position.x), floori(main.player.position.z))
	var fall := Vector2i(1 << 30, 0)
	for k in main.world.falls:
		var c: Vector2i = k
		if (c - me).length_squared() < (fall - me).length_squared():
			fall = c
	if fall.x != 1 << 30:
		main._jump_far(Vector3(fall.x, 0.0, fall.y), "Waterfall", true)
		await _loaded()
		main.hud.visible = false
		var fh := float(main.world.gen_height(fall.x, fall.y))
		for i in 4:
			var d := Vector2(cos(TAU * i / 4.0), sin(TAU * i / 4.0))
			var at := Vector2(fall.x + 0.5, fall.y + 0.5) - d * 10.0
			await _look(Vector3(at.x, fh + 2.0, at.y), d, -0.15)
			await _shot("waterfall_%d" % i)
		await _time("waterfall")
		# Every preset (714: the sheet solid from the front on each; F2 cycles them).
		var keep_q: int = int(GameSettings.get_value("graphics", "preset"))
		for q in [0, 1, 3]:
			main.apply_quality(q, false)
			await _wait(30)
			for i in 4:
				var d := Vector2(cos(TAU * i / 4.0), sin(TAU * i / 4.0))
				var at := Vector2(fall.x + 0.5, fall.y + 0.5) - d * 10.0
				await _look(Vector3(at.x, fh + 2.0, at.y), d, -0.15)
				await _shot("waterfall_preset%d_%d" % [q, i])
		main.apply_quality(keep_q if keep_q >= 0 else 2, false)
		await _wait(30)
	else:
		_w("no waterfall in the built regions")

	# The sea shore.
	main._debug_action("to_sea")
	await _loaded()
	main.hud.visible = false
	main.authority.wildlife = false
	var shore := Vector2(main.player.position.x, main.player.position.z)
	var out := _seaward(shore)
	var side := Vector2(-out.y, out.x)
	var sea_y := float(Basins.SEA_LEVEL)
	_w("shore %s, out to sea %s" % [str(shore), str(out)])
	await _look(Vector3(shore.x, sea_y + 2.5, shore.y) - Vector3(out.x, 0, out.y) * 4.0, out, -0.05)
	await _time("shore, bloom on")
	await _shot("shore_horizon")
	# Far sea black dots (869), with and without Bloom.
	await _look(Vector3(shore.x, sea_y + 40.0, shore.y), out, -0.08)
	await _shot("horizon_high_bloom_on")
	GameSettings.set_value("graphics", "bloom", false, false)
	main.apply_graphics()
	await _wait(10)
	await _shot("horizon_high_bloom_off")
	GameSettings.set_value("graphics", "bloom", true, false)
	main.apply_graphics()
	# Low preset (897: Low keeps Medium's fog), then back to the player's own.
	var was_preset: int = int(GameSettings.get_value("graphics", "preset"))
	main.apply_quality(0, false)
	await _wait(30)
	await _look(Vector3(shore.x, sea_y + 2.5, shore.y) - Vector3(out.x, 0, out.y) * 4.0, out, -0.05)
	await _time("shore, Low preset")
	await _shot("low_preset_shore")
	await _look(Vector3(shore.x, sea_y + 8.0, shore.y) - Vector3(out.x, 0, out.y) * 30.0, -out, -0.1)
	await _shot("low_preset_inland")
	main.apply_quality(was_preset if was_preset >= 0 else 2, false)   # (not saved: the settings file is untouched)
	await _wait(30)
	# Deep sea (663) from above, and the open sea.
	await _look(Vector3(shore.x, sea_y + 60.0, shore.y) + Vector3(out.x, 0, out.y) * 120.0, out, -0.9)
	await _time("over the open sea")
	await _shot("deep_sea_from_above")
	# Under the water: kelp (665), the sand bed (874), sea biomes (772, 787).
	for dist: float in [15.0, 40.0, 90.0]:
		var p: Vector3 = Vector3(shore.x, sea_y - 1.6, shore.y) + Vector3(out.x, 0, out.y) * dist
		await _look(p, out, -0.5)
		await _shot("under_water_%dm_down" % int(dist))
		await _look(p, side, -0.05)
		await _shot("under_water_%dm_along" % int(dist))
	await _time("under water")
	# The shallows and sand bed from just above (874).
	await _look(Vector3(shore.x, sea_y + 3.0, shore.y) + Vector3(out.x, 0, out.y) * 6.0, out, -0.7)
	await _shot("shallows_bed_from_above")

	# Sea animals (776, 797, 807, 809, 813): one at a time in front of the camera.
	for sp: String in SPECIES:
		var land := sp in ON_LAND
		var dist := 4.0 if land else 14.0
		var cam := Vector3(shore.x, sea_y + 2.0, shore.y) + Vector3(out.x, 0, out.y) * (dist - 7.0 if land else 4.0)
		var at := Vector3(shore.x, 0.0, shore.y) + Vector3(out.x, 0, out.y) * dist
		at.y = float(main.world.gen_height(floori(at.x), floori(at.z))) + 1.0 if land else sea_y - 0.8
		var big: bool = sp in ["basking_shark", "minke_whale", "orca"]
		if big:
			cam = at + Vector3(side.x, 0, side.y) * 22.0 + Vector3(out.x, 0, out.y) * 4.0
			cam.y = sea_y + 4.0
		var e := Animals.make(sp, at)
		var id := int(main.authority.entities.add(e))
		var to := Vector2(at.x - cam.x, at.z - cam.z).normalized()
		await _look(cam, to, -atan2(cam.y - at.y, Vector2(at.x - cam.x, at.z - cam.z).length()))
		await _wait(30)
		await _shot("animal_" + sp)
		main.authority.entities.remove(id)

	# Tide pools and sea cliffs (810): a shelf or cliff near the shore.
	var seed: int = main.world.world_seed
	var found := Vector2.INF
	for r in range(4, 200, 4):
		for i in 24:
			var a := TAU * float(i) / 24.0
			var q := shore + Vector2(cos(a), sin(a)) * float(r)
			var sd := Basins.sea_dist_at(q.x, q.y, seed)
			if absf(sd) < 30.0 and (TidePools.shelf(q.x, q.y, seed, sd) or TidePools.cliff_h(q.x, q.y, seed) >= TidePools.CLIFF_MIN):
				found = q
				break
		if found != Vector2.INF:
			break
	if found != Vector2.INF:
		var o2 := _seaward(found)
		await _look(Vector3(found.x, sea_y + 6.0, found.y) - Vector3(o2.x, 0, o2.y) * 10.0, o2, -0.35)
		await _shot("tide_pools_or_cliff")
		await _look(Vector3(found.x, sea_y + 2.0, found.y) + Vector3(o2.x, 0, o2.y) * 25.0, -o2, -0.05)
		await _shot("cliff_from_sea")
	else:
		_w("no rock shelf or cliff within 200 m")

	# Smooth tide after a 6 hour skip (875): a run of frames along the beach.
	await _look(Vector3(shore.x, sea_y + 3.0, shore.y) - Vector3(out.x, 0, out.y) * 6.0, (out + side * 0.6).normalized(), -0.25)
	await _shot("tide_before_skip")
	_w("  tide now %.2f m, surface shift here %.2f m" % [Sea.tide_m(main.clock.hours), Sea.surface_shift(main.world, shore.x, shore.y)])
	main.authority.debug_skip_hours(main.local_pid, 6.0)
	for k in 6:
		await _wait(20)
		await _shot("tide_after_skip_%d" % k)
		_w("  tide now %.2f m, surface shift here %.2f m" % [Sea.tide_m(main.clock.hours), Sea.surface_shift(main.world, shore.x, shore.y)])
	await _time("after the skip")

	# Weather at sea: fog on a calm morning (789), storm and gale (790 surges).
	var to6 := fmod(30.0 - fmod(main.clock.hours, 24.0), 24.0)
	main.authority.debug_skip_hours(main.local_pid, to6)
	main.authority.debug_set_weather(main.local_pid, "clear")
	await _look(Vector3(shore.x, sea_y + 3.0, shore.y) - Vector3(out.x, 0, out.y) * 6.0, out, -0.05)
	await _wait(60)
	await _shot("morning_6am_fog")
	for wk in ["storm", "gale"]:
		main.authority.debug_set_weather(main.local_pid, wk)
		await _wait(120)
		await _time("weather " + wk)
		await _shot("weather_" + wk)
	main.authority.debug_set_weather(main.local_pid, "")
	# Night at sea (775 glowing sea is notes only; how the night sea looks).
	main.authority.debug_skip_hours(main.local_pid, 17.0)
	await _wait(60)
	await _shot("night_sea")

	# An island (627, 638, 659, 732).
	main.authority.debug_set_weather(main.local_pid, "clear")
	main.authority.debug_skip_hours(main.local_pid, 14.0)
	main._debug_action("to_island")
	await _loaded()
	main.hud.visible = false
	var isle := Vector2(main.player.position.x, main.player.position.z)
	var o3 := _seaward(isle)
	await _look(Vector3(isle.x, sea_y + 25.0, isle.y) + Vector3(o3.x, 0, o3.y) * 40.0, -o3, -0.35)
	await _time("island")
	await _shot("island")

	# Ground textures close up (628, 707, 874: random variants, no checkerboard).
	await _look(Vector3(isle.x, sea_y + 3.0, isle.y) - Vector3(o3.x, 0, o3.y) * 2.0, o3, -1.2)
	await _shot("beach_ground_down")

	# Back at the spawn: open ground looking down, and the end of a fallen log
	# (722 bark, 731 log ends).
	main._jump_far(Vector3(spawn_at.x, 0.0, spawn_at.z), "Spawn", true)
	await _loaded()
	main.hud.visible = false
	await _look(spawn_at + Vector3(0, 4, 0), Vector2(0, -1), -1.2)
	await _shot("open_ground_down")
	await _look(spawn_at + Vector3(0, 12, 0), Vector2(0, -1), -0.6)
	await _shot("open_ground_slope")
	var best_log := {}
	var bd := INF
	for e0 in main.entities.of_type("log"):
		var e: Dictionary = e0
		var dd: float = (e["pos"] as Vector3).distance_to(spawn_at)
		if dd < bd:
			bd = dd
			best_log = e
	if best_log.is_empty():
		_w("no fallen log near the spawn")
	else:
		var lp: Vector3 = best_log["pos"]
		var ld: Vector3 = best_log["dir"]
		var ln := float(best_log["length"])
		var l2 := Vector2(ld.x, ld.z).normalized()
		_w("log %s at %s, %.0f m away" % [best_log.get("species", "?"), lp, bd])
		await _look(lp - Vector3(l2.x, 0, l2.y) * 1.6 + Vector3(0, 0.3, 0), l2, -0.15)
		await _shot("log_end_start")
		var lend := lp + ld * ln
		await _look(lend + Vector3(l2.x, 0, l2.y) * 1.6 + Vector3(0, 0.3, 0), -l2, -0.15)
		await _shot("log_end_far")
		var sd := Vector2(-l2.y, l2.x)
		var mid := lp + ld * ln * 0.5
		await _look(mid + Vector3(sd.x, 0, sd.y) * 3.0 + Vector3(0, 1.0, 0), -sd, -0.25)
		await _shot("log_side")

	# The taiga (743).
	main._debug_action("to_taiga")
	await _loaded()
	main.hud.visible = false
	var tg: Vector3 = main.player.position
	for i in 2:
		var d := Vector2(cos(PI * i), sin(PI * i))
		await _look(tg + Vector3(0, 6, 0), d, -0.2)
		await _shot("taiga_%d" % i)
	await _time("taiga")
	_w("TOUR DONE, %d shots" % _n)
	quit(0)
