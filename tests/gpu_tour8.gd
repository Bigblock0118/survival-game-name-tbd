extends SceneTree
## TEST BUILD ONLY (never merge): an unattended look at the sea drafts on a
## real graphics card. Run windowed (not headless), for example:
##   Godot_console.exe --rendering-driver d3d12 --path game -s res://tests/gpu_tour8.gd
## Writes JPEG shots and tour.log into user://gpu_tour/ (the game's own user
## folder), with frame times for each spot, then quits.

const SPECIES := ["harbour_porpoise", "white_beaked_dolphin", "basking_shark", "minke_whale", "orca",
	"lions_mane_jellyfish", "moon_jellyfish", "common_stingray", "conger_eel", "veined_squid", "curled_octopus",
	"grey_seal", "harbour_seal", "walrus", "eurasian_otter", "cod", "herring", "lobster"]
const ON_LAND := ["grey_seal", "harbour_seal", "walrus", "eurasian_otter"]

var main: Node
var _log: FileAccess
var _n := 0
var _dir := "user://gpu_tour8"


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


func _ground(x: float, z: float) -> float:
	return float(main.world.gen_height(floori(x), floori(z)))


## Hours to skip so the tide is at its lowest within the next 13 hours.
func _to_low_tide() -> void:
	var h0: float = main.clock.hours
	var best := 0.0
	var low := INF
	for i in 160:
		var dh := float(i) * 13.0 / 160.0
		var t := Sea.tide_m(h0 + dh)
		if t < low:
			low = t
			best = dh
	if best > 0.05:
		main.authority.debug_skip_hours(main.local_pid, best)
	var tw := Time.get_ticks_msec()
	while Time.get_ticks_msec() - tw < 45000 and absf(main.world.tide_m - Sea.tide_m(main.clock.hours)) > 0.05:
		await process_frame
	_w("  low tide: target %.2f m, world %.2f m" % [Sea.tide_m(main.clock.hours), main.world.tide_m])


func _hud_only() -> void:
	main.hud.visible = true
	await _wait(20)


func _setup_new() -> void:
	main.hud.visible = false
	main.authority.debug_set_weather(main.local_pid, "clear")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_log = FileAccess.open(_dir + "/tour.log", FileAccess.WRITE)
	_w("GPU TOUR 8 on %s, %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_driver_name()])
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
	_setup_new()
	main.authority.wildlife = false
	var pid: int = main.local_pid
	var spawn_at: Vector3 = main.player.position
	var sea_y := float(Basins.SEA_LEVEL)
	main.authority.debug_skip_hours(main.local_pid, fposmod(11.0 - fmod(main.clock.hours, 24.0), 24.0))
	await _time("spawn, noon")

	# A. 1048: red ochre and pyrite lying on stone.
	var seen := {}
	for e0 in main.entities.within_xz(spawn_at, 900.0, ["plant"]):
		var e: Dictionary = e0 if e0 is Dictionary else main.entities.entities[e0]
		var sp := str(e.get("species", ""))
		if not (sp == "ochre_seam" or sp == "pyrite_nodules") or seen.get(sp, 0) >= 2:
			continue
		seen[sp] = int(seen.get(sp, 0)) + 1
		var p: Vector3 = e["pos"]
		_w("A. %s at %s, block under it: %s" % [sp, p, BlockRegistry.state_name(main.world.get_block_raw(floori(p.x), floori(p.y) - 1, floori(p.z)))])
		main._jump_far(p + Vector3(0, 3, 0), sp, true)
		await _loaded()
		_setup_new()
		await _wait(60)
		await _look(p + Vector3(1.2, 1.0, 0.4), Vector2(-1.2, -0.4).normalized(), -0.6)
		await _shot("A_%s_%d_close" % [sp, seen[sp]])
		await _look(p + Vector3(5.0, 3.0, 1.5), Vector2(-5.0, -1.5).normalized(), -0.45)
		await _shot("A_%s_%d_wide" % [sp, seen[sp]])
	if seen.is_empty():
		_w("A. no ochre or pyrite within 900 m")

	# B. 1034: bandits come (god on).
	main._jump_far(spawn_at + Vector3(0, 3, 0), "Spawn", true)
	await _loaded()
	_setup_new()
	main.player.flying = false
	await _wait(60)
	var ids: Array = Bandits.come(main.authority, pid)
	_w("B. bandits spawned: %d" % ids.size())
	main.authority.wildlife = true
	main.hud.visible = true
	for k in 8:
		var tb := Time.get_ticks_msec()
		while Time.get_ticks_msec() - tb < 6000:
			await process_frame
		var near := 9999.0
		var states := []
		var bp := Vector3.ZERO
		for id in ids:
			var be: Dictionary = main.entities.get_entity(int(id))
			if be.is_empty():
				continue
			bp = be["pos"]
			near = minf(near, bp.distance_to(main.player.position))
			states.append(str(be.get("fight", "")))
		_w("  after %d s: nearest %.1f m, states %s, health %.1f" % [(k + 1) * 6, near, str(states), float(main.authority.players[pid]["vitals"].get("health", 0))])
		if bp != Vector3.ZERO:
			var d := Vector2(bp.x - main.player.position.x, bp.z - main.player.position.z).normalized()
			main.player.yaw = atan2(-d.x, -d.y)
			main.player.pitch = -0.1
			main.player._apply_look()
			await _wait(5)
		await _shot("B_bandits_%ds" % ((k + 1) * 6))
	main.hud.visible = false
	for id in ids:
		if not main.entities.get_entity(int(id)).is_empty():
			main.authority.entities.remove(int(id))
	main.authority.wildlife = false

	# C. 1020: the waterfall sheet right after arriving.
	var me := Vector2i(floori(spawn_at.x), floori(spawn_at.z))
	var fall := Vector2i(1 << 30, 0)
	for k in main.world.falls:
		var c: Vector2i = k
		if (c - me).length_squared() < (fall - me).length_squared():
			fall = c
	if fall.x != 1 << 30:
		var fh := _ground(fall.x, fall.y)
		var d := Vector2(1, 0)
		var at := Vector2(fall.x + 0.5, fall.y + 0.5) - d * 12.0
		main._jump_far(Vector3(at.x, 0.0, at.y), "Waterfall", true)
		await _loaded()
		_setup_new()
		await _look(Vector3(at.x, maxf(_ground(at.x, at.y) + 1.7, fh - 3.0), at.y), d, 0.0)
		await _shot("C_waterfall_on_arrival")
		var tc := Time.get_ticks_msec()
		while Time.get_ticks_msec() - tc < 1500:
			await process_frame
		await _shot("C_waterfall_after_2s")
		for i in [4, 8, 12]:
			var d2 := Vector2(cos(TAU * i / 16.0), sin(TAU * i / 16.0))
			var at2 := Vector2(fall.x + 0.5, fall.y + 0.5) - d2 * 12.0
			await _look(Vector3(at2.x, maxf(_ground(at2.x, at2.y) + 1.7, fh - 3.0), at2.y), d2, 0.0)
			await _shot("C_waterfall_%02d" % i)
	else:
		_w("C. no waterfall")

	# D. Shore: 1046 tide pools at low tide, 994 gale fly-by.
	main._debug_action("to_sea")
	await _loaded()
	_setup_new()
	var shore := Vector2(main.player.position.x, main.player.position.z)
	var out := _seaward(shore)
	var side := Vector2(-out.y, out.x)
	await _to_low_tide()
	var pool := Vector2.INF
	for r in range(0, 260, 3):
		for k in 24:
			var q := shore + Vector2(cos(TAU * k / 24.0), sin(TAU * k / 24.0)) * float(r)
			if TidePools.at(main.world, floori(q.x), floori(q.y)):
				pool = q
				break
		if pool != Vector2.INF:
			break
	if pool == Vector2.INF:
		_w("D. no tide pool within 260 m of %s" % shore)
	else:
		_w("D. tide pool at %s, tide %.2f m" % [pool, main.world.tide_m])
		main._jump_far(Vector3(pool.x, 0, pool.y), "Tide pool", true)
		await _loaded()
		_setup_new()
		await _wait(60)
		var g := _ground(pool.x, pool.y)
		await _look(Vector3(pool.x - 3.0, g + 3.5, pool.y - 1.0), Vector2(3.0, 1.0).normalized(), -0.7)
		await _shot("D_tide_pool_low_tide_a")
		await _look(Vector3(pool.x + 2.0, g + 2.0, pool.y + 2.5), Vector2(-2.0, -2.5).normalized(), -0.6)
		await _shot("D_tide_pool_low_tide_b")
		main._jump_far(Vector3(shore.x, 0, shore.y), "Shore", true)
		await _loaded()
		_setup_new()
	main.authority.debug_set_weather(main.local_pid, "gale")
	var tg := Time.get_ticks_msec()
	while Time.get_ticks_msec() - tg < 8000:
		await process_frame
	var fly0 := Vector3(shore.x, sea_y + 4.0, shore.y) + Vector3(out.x, 0, out.y) * 8.0
	var t_f := 0.0
	var k_f := 0
	while t_f < 6.0:
		var p := fly0 + Vector3(side.x, 0, side.y) * (t_f * 30.0)
		main.player.flying = true
		main.player.position = p - Vector3(0, Player.EYE, 0)
		main.authority.update_player_position(main.local_pid, main.player.position)
		main.player.yaw = atan2(-side.x, -side.y)
		main.player.pitch = -0.2
		main.player._apply_look()
		var tq := Time.get_ticks_usec()
		await process_frame
		t_f += float(Time.get_ticks_usec() - tq) / 1000000.0
		if t_f >= float(k_f):
			await _shot("D_gale_flyby_%d" % k_f)
			k_f += 1
	# Look back along the way flown: walls of water left behind?
	await _look(fly0 + Vector3(side.x, 0, side.y) * 200.0 + Vector3(0, 6, 0), -side, -0.2)
	await _shot("D_gale_look_back")
	main.authority.debug_set_weather(main.local_pid, "clear")

	# E. 1049 under water, near the shore.
	var wat := Vector3.INF
	for k in range(4, 200, 2):
		var q := shore + out * float(k)
		var dep: float = sea_y + 1.0 + main.world.tide_m - _ground(q.x, q.y) - 1.0
		if dep >= 4.0:
			wat = Vector3(q.x, sea_y + main.world.tide_m - 1.2, q.y)
			break
	if wat == Vector3.INF:
		_w("E. no 4 m deep water within 200 m")
	else:
		main._jump_far(Vector3(wat.x, sea_y + 3.0, wat.z), "Under water", true)
		await _loaded()
		_setup_new()
		await _look(wat, side, -0.25)
		await _wait(120)
		await _shot("E_underwater_side")
		await _look(wat, out, -0.35)
		await _wait(30)
		await _shot("E_underwater_out")
		await _look(wat, -out, 0.35)
		await _wait(30)
		await _shot("E_underwater_up_to_shore")
		await _time("under water")
		await _look(wat + Vector3(0, 3.0, 0), out, -0.3)
		await _shot("E_just_above")

	# F. 1045 sea biomes: fishing bank, boulder reef, lagoon (frame times).
	for what in ["to_bank", "to_boulders", "to_lagoon"]:
		main._debug_action(what)
		await _loaded()
		_setup_new()
		await _wait(120)
		var pp: Vector3 = main.player.position + Vector3(0, Player.EYE, 0)
		_w("F. %s at %s, ground %.1f" % [what, pp, _ground(pp.x, pp.z)])
		for i in 3:
			var d := Vector2(cos(TAU * i / 3.0), sin(TAU * i / 3.0))
			await _look(pp + Vector3(0, 10.0, 0), d, -0.35)
			await _shot("F_%s_from_above_%d" % [what, i])
		await _time("%s, from above" % what, 180)
		var uy: float = sea_y + main.world.tide_m - 1.5
		if what != "to_lagoon" and _ground(pp.x, pp.z) < uy - 1.0:
			for i in 2:
				var d := Vector2(cos(TAU * i / 2.0 + 0.4), sin(TAU * i / 2.0 + 0.4))
				await _look(Vector3(pp.x, uy, pp.z), d, -0.3)
				await _wait(60)
				await _shot("F_%s_under_%d" % [what, i])
			await _time("%s, under water" % what, 180)

	_w("TOUR DONE, %d shots" % _n)
	quit(0)
