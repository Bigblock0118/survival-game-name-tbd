extends SceneTree
## TEST BUILD ONLY (never merge): an unattended look at the sea drafts on a
## real graphics card. Run windowed (not headless), for example:
##   Godot_console.exe --rendering-driver d3d12 --path game -s res://tests/gpu_tour5.gd
## Writes JPEG shots and tour.log into user://gpu_tour/ (the game's own user
## folder), with frame times for each spot, then quits.

const SPECIES := ["harbour_porpoise", "white_beaked_dolphin", "basking_shark", "minke_whale", "orca",
	"lions_mane_jellyfish", "moon_jellyfish", "common_stingray", "conger_eel", "veined_squid", "curled_octopus",
	"grey_seal", "harbour_seal", "walrus", "eurasian_otter", "cod", "herring", "lobster"]
const ON_LAND := ["grey_seal", "harbour_seal", "walrus", "eurasian_otter"]

var main: Node
var _log: FileAccess
var _n := 0
var _dir := "user://gpu_tour5"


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
	_w("GPU TOUR 5 on %s, %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_driver_name()])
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

	# 1. Loading (725): jump 2 km, save, and time the save and the load.
	var t1 := Time.get_ticks_msec()
	main._jump_far(spawn_at + Vector3(0, 0, 2000), "2 km out", true)
	await _loaded()
	_w("jump 2 km and load: %d ms" % (Time.get_ticks_msec() - t1))
	t1 = Time.get_ticks_msec()
	main._quicksave()
	_w("save 2 km out: %d ms" % (Time.get_ticks_msec() - t1))
	await _wait(30)
	t1 = Time.get_ticks_msec()
	var ok: bool = main._quickload()
	await _loaded()
	_w("load that save: %s, %d ms (until the land around is drawn)" % [ok, Time.get_ticks_msec() - t1])
	main.hud.visible = false
	main.authority.debug_set_god(main.local_pid, true)
	main.authority.wildlife = false
	await _shot("after_load")

	# 2. Item icons (705 and every item): sheets of icons.
	var ids: Array = GameData.items().keys()
	ids.sort()
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color(0.3, 0.3, 0.32)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var per := 20 * 11
	var missing: Array = []
	for page in range(0, ids.size(), per):
		var grid := GridContainer.new()
		grid.columns = 20
		grid.position = Vector2(8, 8)
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		layer.add_child(grid)
		for i in range(page, mini(page + per, ids.size())):
			var tex: Texture2D = BlockTextures.icon(str(ids[i]))
			if tex == null:
				missing.append(ids[i])
			var tr := TextureRect.new()
			tr.texture = tex
			tr.custom_minimum_size = Vector2(56, 56)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			grid.add_child(tr)
		await _wait(10)
		await _shot("icons_%d_to_%d" % [page, mini(page + per, ids.size()) - 1])
		_w("  icons page %d: %s .. %s" % [page, ids[page], ids[mini(page + per, ids.size()) - 1]])
		grid.queue_free()
	layer.queue_free()
	_w("items with no icon: %s" % str(missing))

	# 3. The beach: boats, fish frame, salt pan, seine, harpoon, a gale's wash, a stranded whale.
	main._debug_action("to_sea")
	await _loaded()
	main.hud.visible = false
	var shore := Vector2(main.player.position.x, main.player.position.z)
	var out := _seaward(shore)
	var side := Vector2(-out.y, out.x)
	var sea_y := float(Basins.SEA_LEVEL)
	var placed: Array = []
	var kit := [["storage", Rafts.ITEM, 6.0, 0.0], ["storage", HideBoats.ITEM, 6.0, 4.0], ["storage", Canoes.ITEM, 6.0, -4.0],
		["storage", "fish_frame", -3.0, 3.0], ["item", "salt_pan", -2.0, -1.0], ["item", "beach_seine", -2.0, 1.0],
		["item", "harpoon", -2.5, -2.5], ["item", "stockfish", -3.0, 0.0]]
	for k0 in kit:
		var k: Array = k0
		var q := shore + out * float(k[2]) + side * float(k[3])
		var gy := float(main.world.gen_height(floori(q.x), floori(q.y))) + 1.0
		var at := Vector3(q.x, maxf(gy, sea_y) if float(k[2]) > 0 else gy, q.y)
		if str(k[0]) == "storage":
			var e := {"type": "storage", "item": Quality.make_stack(str(k[1])), "pos": at, "yaw": atan2(out.x, out.y)}
			if str(k[1]) == Rafts.ITEM:
				e["logs"] = 5
				e["radius"] = 0.15
				e["length"] = 3.0
			placed.append(int(main.authority.entities.add(e)))
		else:
			placed.append(int(main.authority._spawn_item(Quality.make_stack(str(k[1])), at)))
	var wash: Array = Flotsam.wash_once(main.authority, Vector3(shore.x, sea_y + 1.0, shore.y), Vector2i(floori(shore.x / 32.0), floori(shore.y / 32.0)), main.clock.hours)
	_w("gale wash laid %d things" % wash.size())
	var whale := Strandings.debug_strand(main.authority, main.local_pid)
	_w("stranded whale id %d" % whale)
	await _wait(60)
	for i in 4:
		var d := (out.rotated(TAU * i / 4.0 + 0.6)).normalized()
		var cam := Vector3(shore.x, sea_y + 3.5, shore.y) - Vector3(d.x, 0, d.y) * 9.0
		await _look(cam, d, -0.3)
		await _shot("beach_kit_%d" % i)
	for e0 in main.entities.within_xz(Vector3(shore.x, 0, shore.y), 40.0, ["item", "log"]):
		var e: Dictionary = e0 if e0 is Dictionary else main.entities.entities[e0]
		if str(e.get("item", "")) in ["driftwood", "bladderwrack"] or e["type"] == "log":
			var p: Vector3 = e["pos"]
			await _look(p + Vector3(-side.x * 2.5, 1.4, -side.y * 2.5), side, -0.45)
			await _shot("wash_%s" % str(e.get("item", e["type"])))
			break
	if whale >= 0:
		var wp: Vector3 = main.entities.entities[whale]["pos"]
		for i in 2:
			var d := (out.rotated(PI * i + 0.4)).normalized()
			await _look(wp - Vector3(d.x, 0, d.y) * 14.0 + Vector3(0, 4.0, 0), d, -0.25)
			await _shot("stranded_whale_%d" % i)

	# 7. The waterfall seam (714), from between face on and side on.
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
		for i in 16:
			var d := Vector2(cos(TAU * i / 16.0), sin(TAU * i / 16.0))
			var at := Vector2(fall.x + 0.5, fall.y + 0.5) - d * 14.0
			var gy := float(main.world.gen_height(floori(at.x), floori(at.y)))
			await _look(Vector3(at.x, maxf(gy + 1.7, fh - 4.0), at.y), d, 0.05)
			await _shot("waterfall_angle_%02d" % i)
	# 6. Wildwood far trees (719): south of the first map, seen from a hill far off.
	var ww := Vector2.INF
	for k in range(0, 80):
		var z := spawn_at.z + 1500.0 + float(k) * 100.0
		if Wind.biome_at(main.world, spawn_at.x, z) == "wildwood":
			ww = Vector2(spawn_at.x, z)
			break
	if ww == Vector2.INF:
		_w("no wildwood within 9 km south")
	else:
		_w("wildwood at %s" % ww)
		var view := ww - Vector2(0, 600)
		main._jump_far(Vector3(view.x, 0, view.y), "Toward the wildwood", true)
		await _loaded()
		main.hud.visible = false
		var gy := float(main.world.gen_height(floori(view.x), floori(view.y)))
		for h: float in [3.0, 40.0]:
			await _look(Vector3(view.x, gy + h, view.y), Vector2(0, 1), -0.05)
			await _wait(120)
			await _shot("wildwood_far_h%d" % int(h))
		await _time("wildwood far")

	# 5. Mushrooms (630), autumn, nearest stands to the spawn.
	var tsk := Time.get_ticks_msec()
	main.authority.debug_skip_hours(main.local_pid, DebugMenu.hours_to_season(main.clock.hours, 2) + 20.0 * 24.0 + 12.0)
	_w("skip to autumn: %d ms" % (Time.get_ticks_msec() - tsk))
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
		main._jump_far(p + Vector3(0, 3, 0), sp, true)
		await _loaded()
		main.hud.visible = false
		await _wait(60)
		await _look(p + Vector3(1.2, 1.0, 0), Vector2(-1, 0), -0.6)
		await _shot("mushroom_%s" % sp)
		if seen.size() >= 8:
			break
	_w("mushroom kinds found: %s" % str(seen.keys()))

	# 4. Cold water (784): stand in the sea for 20 game minutes, in winter and in summer.
	main._debug_action("to_sea")
	await _loaded()
	main.hud.visible = false
	shore = Vector2(main.player.position.x, main.player.position.z)
	out = _seaward(shore)
	for season in [0, 3]:
		if season > 0:
			var ts := Time.get_ticks_msec()
			main.authority.debug_skip_hours(main.local_pid, DebugMenu.hours_to_season(main.clock.hours, season) + 12.0)
			_w("skip to season %d: %d ms" % [season, Time.get_ticks_msec() - ts])
			main._debug_action("to_sea")
			await _loaded()
			main.hud.visible = false
		var wat := Vector3(shore.x, sea_y - 1.2, shore.y) + Vector3(out.x, 0, out.y) * 20.0
		main.authority.debug_set_god(main.local_pid, false)
		main.player.flying = false
		main.player.position = wat
		main.authority.update_player_position(main.local_pid, wat)
		var v0: Dictionary = main.authority.players[main.local_pid]["vitals"].duplicate()
		var h0: float = main.clock.hours
		main.clock.time_scale = 20.0
		while main.clock.hours - h0 < 0.33:
			main.player.position = wat
			main.authority.update_player_position(main.local_pid, wat)
			await process_frame
		main.clock.time_scale = 1.0
		var v1: Dictionary = main.authority.players[main.local_pid]["vitals"]
		_w("cold water, %s: core %.2f -> %.2f, health %.1f -> %.1f, flags %s" % [Calendar.season_name(main.clock.hours),
			float(v0.get("core", 0)), float(v1.get("core", 0)), float(v0.get("health", 0)), float(v1.get("health", 0)),
			str(main.authority.players[main.local_pid].get("cold_water", {}))])
		await _look(wat + Vector3(0, 1.62, 0), out, 0.0)
		await _shot("in_the_sea_season%d" % season)
		main.authority.debug_set_god(main.local_pid, true)

	# 8. The 2 block tide (875): a shore before and 40 s after a 6 h skip.
	main._debug_action("to_sea")
	await _loaded()
	main.hud.visible = false
	main.authority.debug_set_weather(main.local_pid, "clear")
	shore = Vector2(main.player.position.x, main.player.position.z)
	out = _seaward(shore)
	side = Vector2(-out.y, out.x)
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
		var e := {"type": "storage", "item": Quality.make_stack(Canoes.ITEM), "pos": Vector3(gale_at.x + 4.0, sea_y, gale_at.y), "yaw": 0.0}
		var cid := int(main.authority.entities.add(e))
		await _wait(60)
		await _look(Vector3(gale_at.x - 3.0, sea_y + 2.0, gale_at.y), Vector2(1, 0), -0.2)
		await _shot("gale_canoe")
		main.authority.entities.remove(cid)
		await _time("gale at sea")
		main.authority.debug_set_weather(main.local_pid, "clear")
	_w("TOUR DONE, %d shots" % _n)
	quit(0)
