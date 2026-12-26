extends SceneTree
## TEST BUILD ONLY (never merge): an unattended look at the sea drafts on a
## real graphics card. Run windowed (not headless), for example:
##   Godot_console.exe --rendering-driver d3d12 --path game -s res://tests/gpu_tour4.gd
## Writes JPEG shots and tour.log into user://gpu_tour/ (the game's own user
## folder), with frame times for each spot, then quits.

const SPECIES := ["harbour_porpoise", "white_beaked_dolphin", "basking_shark", "minke_whale", "orca",
	"lions_mane_jellyfish", "moon_jellyfish", "common_stingray", "conger_eel", "veined_squid", "curled_octopus",
	"grey_seal", "harbour_seal", "walrus", "eurasian_otter", "cod", "herring", "lobster"]
const ON_LAND := ["grey_seal", "harbour_seal", "walrus", "eurasian_otter"]

var main: Node
var _log: FileAccess
var _n := 0
var _dir := "user://gpu_tour4"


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
	p.y -= Player.EYE   # p is where the eye goes; the player's position is the feet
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
	_w("GPU TOUR 4 on %s, %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_driver_name()])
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

	# The sea: swimmers seen from under water.
	main._debug_action("to_sea")
	await _loaded()
	main.hud.visible = false
	var shore := Vector2(main.player.position.x, main.player.position.z)
	var out := _seaward(shore)
	var side := Vector2(-out.y, out.x)
	var sea_y := float(Basins.SEA_LEVEL)
	# Real deep water: the nearest column 12 m or more under the sea, on rings round the shore.
	var deep_at := Vector2.INF
	for r in range(20, 900, 10):
		for i in 36:
			var q := shore + Vector2(cos(TAU * i / 36.0), sin(TAU * i / 36.0)) * float(r)
			if float(main.world.gen_height(floori(q.x), floori(q.y))) < sea_y - 12.0:
				deep_at = q
				break
		if deep_at != Vector2.INF:
			break
	if deep_at == Vector2.INF:
		_w("no water 12 m deep within 900 m")
	else:
		main._jump_far(Vector3(deep_at.x, sea_y + 3.0, deep_at.y), "Deep water", true)
		await _loaded()
		main.hud.visible = false
		var bed := float(main.world.gen_height(floori(deep_at.x), floori(deep_at.y)))
		_w("deep water at %s: bed y %.0f, sea %.0f" % [deep_at, bed, sea_y])
		var sw := ["basking_shark", "minke_whale", "orca", "veined_squid", "cod", "herring", "harbour_porpoise"]
		for sp: String in sw:
			var big: bool = sp in ["basking_shark", "minke_whale", "orca"]
			var at := Vector3(deep_at.x, sea_y - 5.0, deep_at.y)
			var back := 14.0 if big else 2.5
			var cam := at + Vector3(side.x, 0, side.y) * back + Vector3(0, 0.5 if big else 0.2, 0)
			var e := Animals.make(sp, at)
			var id := int(main.authority.entities.add(e))
			var to := Vector2(at.x - cam.x, at.z - cam.z).normalized()
			await _look(cam, to, -atan2(cam.y - at.y, Vector2(at.x - cam.x, at.z - cam.z).length()))
			await _wait(40)
			await _shot("deep_" + sp)
			main.authority.entities.remove(id)
		# 869 far sea: horizons from several heights and directions, Bloom on (normal settings).
		var dirs := [out, side, -side, (out + side).normalized(), (out - side).normalized()]
		var k := 0
		for h: float in [2.0, 15.0, 40.0]:
			for dv in dirs:
				var d: Vector2 = dv
				await _look(Vector3(deep_at.x, sea_y + h, deep_at.y), d, -0.02)
				await _wait(30)
				await _shot("far_sea_h%d_%d" % [int(h), k % 5])
				k += 1
		await _time("far sea")
		main.authority.debug_skip_hours(main.local_pid, 8.0)
		for dv in dirs:
			var d: Vector2 = dv
			await _look(Vector3(deep_at.x, sea_y + 15.0, deep_at.y), d, -0.02)
			await _wait(30)
			await _shot("far_sea_later_%d" % k)
			k += 1
	_w("TOUR DONE, %d shots" % _n)
	quit(0)
