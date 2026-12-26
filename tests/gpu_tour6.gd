extends SceneTree
## TEST BUILD ONLY (never merge): an unattended look at the sea drafts on a
## real graphics card. Run windowed (not headless), for example:
##   Godot_console.exe --rendering-driver d3d12 --path game -s res://tests/gpu_tour6.gd
## Writes JPEG shots and tour.log into user://gpu_tour/ (the game's own user
## folder), with frame times for each spot, then quits.

const SPECIES := ["harbour_porpoise", "white_beaked_dolphin", "basking_shark", "minke_whale", "orca",
	"lions_mane_jellyfish", "moon_jellyfish", "common_stingray", "conger_eel", "veined_squid", "curled_octopus",
	"grey_seal", "harbour_seal", "walrus", "eurasian_otter", "cod", "herring", "lobster"]
const ON_LAND := ["grey_seal", "harbour_seal", "walrus", "eurasian_otter"]

var main: Node
var _log: FileAccess
var _n := 0
var _dir := "user://gpu_tour6"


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
	_w("GPU TOUR 6 on %s, %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_driver_name()])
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

	var sea_y := float(Basins.SEA_LEVEL)
	var shore := Vector2.ZERO
	var out := Vector2(1, 0)
	var side := Vector2(0, 1)
	# 8. The 2 block tide (875): a shore before and 40 s after a 6 h skip.
	main._debug_action("to_sea")
	await _loaded()
	main.hud.visible = false
	main.authority.debug_set_weather(main.local_pid, "clear")
	shore = Vector2(main.player.position.x, main.player.position.z)
	out = _seaward(shore)
	side = Vector2(-out.y, out.x)
	for k0 in [[Rafts.ITEM, 5.0], [Canoes.ITEM, 9.0], [HideBoats.ITEM, 13.0]]:
		var kk: Array = k0
		var q := shore + out * 3.0 + side * float(kk[1])
		var bt := {"type": "storage", "item": Quality.make_stack(str(kk[0])), "pos": Vector3(q.x, float(main.world.gen_height(floori(q.x), floori(q.y))) + 1.0, q.y), "yaw": atan2(side.x, side.y)}
		if str(kk[0]) == Rafts.ITEM:
			bt["logs"] = 5
			bt["radius"] = 0.15
			bt["length"] = 3.0
		main.authority.entities.add(bt)
		var bp: Vector3 = bt["pos"]
		await _look(bp + Vector3(-out.x * 4.0, 2.2, -out.y * 4.0), out, -0.4)
		await _shot("close_%s" % str(kk[0]))
	var hq := shore - out * 1.0 + side * 17.0
	var hp := Vector3(hq.x, float(main.world.gen_height(floori(hq.x), floori(hq.y))) + 1.0, hq.y)
	main.authority._spawn_item(Quality.make_stack("harpoon"), hp)
	main.authority._spawn_item(Quality.make_stack("beach_seine"), hp + Vector3(side.x, 0, side.y) * 1.5)
	await _wait(20)
	await _look(hp + Vector3(-side.x * 0.8, 1.2, -side.y * 0.8) + Vector3(-out.x * 1.2, 0, -out.y * 1.2), (side + out).normalized(), -0.7)
	await _shot("close_harpoon_seine")
	var tcam := Vector3(shore.x, sea_y + 4.0, shore.y) - Vector3(out.x, 0, out.y) * 8.0 + Vector3(side.x, 0, side.y) * 6.0
	for round in 2:
		await _look(tcam, (out - side * 0.5).normalized(), -0.3)
		await _shot("tide2_%d_before" % round)
		_w("  tide before: target %.2f m, world %.2f m" % [Sea.tide_m(main.clock.hours), main.world.tide_m])
		main.authority.debug_skip_hours(main.local_pid, 6.0)
		var t6 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t6 < 45000:
			await process_frame
		await _look(tcam, (out - side * 0.5).normalized(), -0.3)
		await _shot("tide2_%d_after_6h" % round)
		_w("  tide after 6 h: target %.2f m, world %.2f m" % [Sea.tide_m(main.clock.hours), main.world.tide_m])

	# 9. A gale out at sea (875 storm waves): 200 m or more out, from the surface and a canoe's eye.
	var gale_at := Vector2.INF
	for r in range(200, 1200, 20):
		var q := shore + out * float(r)
		if float(main.world.gen_height(floori(q.x), floori(q.y))) < sea_y - 12.0:
			gale_at = q
			break
	if gale_at == Vector2.INF:
		_w("no deep water 200 m+ out")
	else:
		main.authority.debug_set_weather(main.local_pid, "gale")
		main._jump_far(Vector3(gale_at.x, sea_y + 3.0, gale_at.y), "Out at sea", true)
		await _loaded()
		main.hud.visible = false
		await _wait(120)
		_w("gale at %s, %.0f m out" % [gale_at, gale_at.distance_to(shore)])
		var wdir := Vector2(1, 0)
		for i in 4:
			var d := wdir.rotated(TAU * i / 4.0)
			await _look(Vector3(gale_at.x, sea_y + 0.9, gale_at.y), d, -0.05)
			await _shot("gale_canoe_eye_%d" % i)
		for h: float in [6.0, 20.0]:
			await _look(Vector3(gale_at.x, sea_y + h, gale_at.y), out, -0.15)
			await _shot("gale_from_%dm" % int(h))
		for sp: String in ["harbour_porpoise", "cod"]:
			var fe := Animals.make(sp, Vector3(gale_at.x + 5.0, sea_y - 0.6, gale_at.y))
			var fid := int(main.authority.entities.add(fe))
			for k in 3:
				await _wait(25)
				await _look(Vector3(gale_at.x + 1.0, sea_y + 0.3, gale_at.y + 0.5), Vector2(1, 0), 0.0)
				await _shot("gale_%s_%d" % [sp, k])
			main.authority.entities.remove(fid)
		var e := {"type": "storage", "item": Quality.make_stack(Canoes.ITEM), "pos": Vector3(gale_at.x + 4.0, sea_y, gale_at.y), "yaw": 0.0}
		var cid := int(main.authority.entities.add(e))
		await _wait(60)
		await _look(Vector3(gale_at.x - 3.0, sea_y + 2.0, gale_at.y), Vector2(1, 0), -0.2)
		await _shot("gale_canoe")
		main.authority.entities.remove(cid)
		await _time("gale at sea")
		main.authority.debug_set_weather(main.local_pid, "clear")
	# 4. Cold water (784) in winter: chest deep in the sea for up to 90 real seconds.
	var ts := Time.get_ticks_msec()
	main.authority.debug_skip_hours(main.local_pid, DebugMenu.hours_to_season(main.clock.hours, 3) + 12.0 - fmod(main.clock.hours, 24.0) + 12.0)
	_w("skip to winter: %d ms" % (Time.get_ticks_msec() - ts))
	main._debug_action("to_sea")
	await _loaded()
	main.hud.visible = false
	var tw := Time.get_ticks_msec()
	while main.authority.survived_until < main.clock.hours - 0.05 and Time.get_ticks_msec() - tw < 60000:
		await process_frame
	_w("survival caught up after %d ms (%.2f of %.2f)" % [Time.get_ticks_msec() - tw, main.authority.survived_until, main.clock.hours])
	shore = Vector2(main.player.position.x, main.player.position.z)
	out = _seaward(shore)
	var wat := Vector3.INF
	for k in range(2, 80):
		var q := shore + out * float(k)
		var g := float(main.world.gen_height(floori(q.x), floori(q.y)))
		if g <= sea_y + main.world.tide_m - 1.3:
			wat = Vector3(q.x, g + 1.0, q.y)
			break
	if wat == Vector3.INF:
		_w("no chest-deep water within 80 m")
	else:
		main.authority.debug_set_god(main.local_pid, false)
		main.player.flying = false
		var v0: Dictionary = main.authority.players[main.local_pid]["vitals"].duplicate()
		var h0: float = main.clock.hours
		var t0c := Time.get_ticks_msec()
		var why := "time"
		while Time.get_ticks_msec() - t0c < 90000:
			if main.get_tree().paused:
				why = "paused"
				break
			var vv: Dictionary = main.authority.players[main.local_pid]["vitals"]
			if Survival.health(vv) < 50.0 or float(vv["core"]) < 34.5:
				why = "getting dangerous"
				break
			main.player.position = wat
			main.player.velocity = Vector3.ZERO
			main.authority.update_player_position(main.local_pid, wat)
			await process_frame
		var v1: Dictionary = main.authority.players[main.local_pid]["vitals"].duplicate()
		main.authority.debug_set_god(main.local_pid, true)
		_w("cold water, %s, %.0f game min in water depth %.1f m (stopped: %s): core %.2f -> %.2f, health %.1f -> %.1f, wet %.2f -> %.2f" % [Calendar.season_name(main.clock.hours),
			(main.clock.hours - h0) * 60.0, sea_y + main.world.tide_m - (wat.y - 1.0), why, float(v0.get("core", 0)), float(v1.get("core", 0)),
			float(v0.get("health", 0)), float(v1.get("health", 0)), float(v0.get("wet", 0)), float(v1.get("wet", 0))])
		_w("  vitals keys after: %s" % str(v1.keys()))
		await _look(wat + Vector3(0, 1.0, 0) - Vector3(out.x, 0, out.y) * 3.0, out, -0.1)
		await _shot("winter_sea")
		if main.get_tree().paused:
			main.get_tree().paused = false

	# 5. Mushrooms (630) by daylight, in autumn.
	main.authority.debug_skip_hours(main.local_pid, DebugMenu.hours_to_season(main.clock.hours, 2) + 20.0 * 24.0)
	main.authority.debug_skip_hours(main.local_pid, fposmod(12.0 - fmod(main.clock.hours, 24.0), 24.0))
	_w("mushrooms at hour %.1f of the day" % fmod(main.clock.hours, 24.0))
	main._jump_far(spawn_at + Vector3(0, 3, 0), "Spawn", true)
	await _loaded()
	main.hud.visible = false
	var seen := {}
	for e0 in main.entities.within_xz(spawn_at, 300.0, ["plant"]):
		var e: Dictionary = e0 if e0 is Dictionary else main.entities.entities[e0]
		var sp := str(e.get("species", ""))
		if seen.has(sp) or not bool(GameData.plant(sp).get("fungus", false)):
			continue
		seen[sp] = true
		var p: Vector3 = e["pos"]
		_w("  %s stage %s" % [sp, PlantGrowth.stage(e, main.clock.hours)])
		main._jump_far(p + Vector3(0, 3, 0), sp, true)
		await _loaded()
		main.hud.visible = false
		await _wait(60)
		await _look(p + Vector3(0.9, 0.7, 0), Vector2(-1, 0), -0.55)
		await _shot("mushroom_%s" % sp)
		if seen.size() >= 8:
			break

	_w("TOUR DONE, %d shots" % _n)
	quit(0)
