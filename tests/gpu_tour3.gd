extends SceneTree
## TEST BUILD ONLY (never merge): an unattended look at the sea drafts on a
## real graphics card. Run windowed (not headless), for example:
##   Godot_console.exe --rendering-driver d3d12 --path game -s res://tests/gpu_tour3.gd
## Writes JPEG shots and tour.log into user://gpu_tour/ (the game's own user
## folder), with frame times for each spot, then quits.

const SPECIES := ["harbour_porpoise", "white_beaked_dolphin", "basking_shark", "minke_whale", "orca",
	"lions_mane_jellyfish", "moon_jellyfish", "common_stingray", "conger_eel", "veined_squid", "curled_octopus",
	"grey_seal", "harbour_seal", "walrus", "eurasian_otter", "cod", "herring", "lobster"]
const ON_LAND := ["grey_seal", "harbour_seal", "walrus", "eurasian_otter"]

var main: Node
var _log: FileAccess
var _n := 0
var _dir := "user://gpu_tour3"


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
	_w("GPU TOUR 3 on %s, %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_driver_name()])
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
	main.authority.wildlife = false
	var spawn_at: Vector3 = main.player.position

	# 731 log ends: the nearest fallen log lying on level ground.
	var best_log := {}
	var bd := INF
	for e0 in main.entities.of_type("log"):
		var e: Dictionary = e0
		var lp: Vector3 = e["pos"]
		var le: Vector3 = lp + (e["dir"] as Vector3) * float(e["length"])
		var h0: int = main.world.gen_height(floori(lp.x), floori(lp.z))
		var h1: int = main.world.gen_height(floori(le.x), floori(le.z))
		var hm: int = main.world.gen_height(floori(lp.x + (e["dir"] as Vector3).x * 4.0), floori(lp.z + (e["dir"] as Vector3).z * 4.0))
		if h0 != h1 or h0 != hm:
			continue
		var dd: float = lp.distance_to(spawn_at)
		if dd < bd:
			bd = dd
			best_log = e
	if best_log.is_empty():
		_w("no level fallen log")
	else:
		var lp: Vector3 = best_log["pos"]
		var ld: Vector3 = best_log["dir"]
		var ln := float(best_log["length"])
		var l2 := Vector2(ld.x, ld.z).normalized()
		_w("log %s %s, %.0f m from spawn, length %.1f" % [best_log.get("species", "?"), best_log.get("condition", "?"), bd, ln])
		main._jump_far(lp + Vector3(0, 3, 0), "Log", true)
		await _loaded()
		main.hud.visible = false
		await _wait(200)
		await _look(lp - Vector3(l2.x, 0, l2.y) * 1.4 + Vector3(0, 0.35, 0), l2, -0.2)
		await _shot("log_end_start")
		var lend := lp + ld * ln
		await _look(lend + Vector3(l2.x, 0, l2.y) * 1.4 + Vector3(0, 0.35, 0), -l2, -0.2)
		await _shot("log_end_far")
		var sd := Vector2(-l2.y, l2.x)
		var mid := lp + ld * ln * 0.5
		await _look(mid + Vector3(sd.x, 0, sd.y) * 3.0 + Vector3(0, 1.2, 0), -sd, -0.35)
		await _shot("log_side")

	# 714 waterfall face on, lower and further back.
	var me := Vector2i(floori(spawn_at.x), floori(spawn_at.z))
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
		for i in 8:
			var d := Vector2(cos(TAU * i / 8.0), sin(TAU * i / 8.0))
			var at := Vector2(fall.x + 0.5, fall.y + 0.5) - d * 16.0
			var gy := float(main.world.gen_height(floori(at.x), floori(at.y)))
			await _look(Vector3(at.x, maxf(gy + 1.7, fh - 4.0), at.y), d, 0.05)
			await _shot("waterfall_low_%d" % i)

	# The sea: swimmers seen from under water.
	main._debug_action("to_sea")
	await _loaded()
	main.hud.visible = false
	var shore := Vector2(main.player.position.x, main.player.position.z)
	var out := _seaward(shore)
	var side := Vector2(-out.y, out.x)
	var sea_y := float(Basins.SEA_LEVEL)
	var deep := 30.0
	for k in range(10, 200, 2):
		var q := shore + out * float(k)
		if float(main.world.gen_height(floori(q.x), floori(q.y))) < sea_y - 8.0:
			deep = float(k) + 6.0
			break
	_w("water 8 m deep at %.0f m out" % deep)
	for sp: String in SPECIES:
		if sp in ON_LAND:
			continue
		var at := Vector3(shore.x, 0.0, shore.y) + Vector3(out.x, 0, out.y) * deep
		var bed := float(main.world.gen_height(floori(at.x), floori(at.z)))
		at.y = bed + 0.6 if sp in ["lobster", "common_stingray", "curled_octopus", "conger_eel"] else sea_y - 3.0
		var big: bool = sp in ["basking_shark", "minke_whale", "orca"]
		var back := 16.0 if big else 4.5
		var cam := at + Vector3(side.x, 0, side.y) * back
		cam.y = at.y + (1.5 if big else 0.8)
		var e := Animals.make(sp, at)
		var id := int(main.authority.entities.add(e))
		var to := Vector2(at.x - cam.x, at.z - cam.z).normalized()
		await _look(cam, to, -atan2(cam.y - at.y, Vector2(at.x - cam.x, at.z - cam.z).length()))
		await _wait(40)
		await _shot("under_" + sp)
		main.authority.entities.remove(id)

	# 875 smooth tide: the eased tide over 24 s after a 6 h skip.
	var cam_t := Vector3(shore.x, sea_y + 3.0, shore.y) - Vector3(out.x, 0, out.y) * 6.0
	await _look(cam_t, (out + side * 0.6).normalized(), -0.25)
	await _shot("tide_before")
	_w("  tide target %.2f m, world %.2f m" % [Sea.tide_m(main.clock.hours), main.world.tide_m])
	main.authority.debug_skip_hours(main.local_pid, 6.0)
	var ts := Time.get_ticks_msec()
	for k in 7:
		while Time.get_ticks_msec() - ts < k * 4000:
			await process_frame
		await _shot("tide_after_%ds" % (k * 4))
		_w("  %d s: tide target %.2f m, world %.2f m" % [k * 4, Sea.tide_m(main.clock.hours), main.world.tide_m])

	# 743 taiga: its trees, from the ground near the nearest one.
	main._debug_action("to_taiga")
	await _loaded()
	main.hud.visible = false
	var tg: Vector3 = main.player.position
	var near_t := {}
	var td := INF
	for e0 in main.entities.within_xz(tg, 400.0, ["tree"]):
		var e: Dictionary = e0 if e0 is Dictionary else main.entities.entities[e0]
		var dd: float = (e["pos"] as Vector3).distance_to(tg)
		if dd < td:
			td = dd
			near_t = e
	if near_t.is_empty():
		_w("no tree within 400 m of the taiga spot at %s" % tg)
	else:
		var tp: Vector3 = near_t["pos"]
		_w("taiga tree %s %.0f m from the spot" % [near_t.get("species", "?"), td])
		main._jump_far(tp + Vector3(0, 3, 0), "Taiga tree", true)
		await _loaded()
		main.hud.visible = false
		await _wait(200)
		for i in 3:
			var d := Vector2(cos(TAU * i / 3.0), sin(TAU * i / 3.0))
			var at := Vector2(tp.x, tp.z) - d * 14.0
			var gy := float(main.world.gen_height(floori(at.x), floori(at.y)))
			await _look(Vector3(at.x, gy + 1.7, at.y), d, 0.1)
			await _shot("taiga_%d" % i)
		await _time("taiga")
	_w("TOUR DONE, %d shots" % _n)
	quit(0)
