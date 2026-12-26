extends SceneTree
## TEST BUILD ONLY (never merge): an unattended look at the sea drafts on a
## real graphics card. Run windowed (not headless), for example:
##   Godot_console.exe --rendering-driver d3d12 --path game -s res://tests/gpu_tour7.gd
## Writes JPEG shots and tour.log into user://gpu_tour/ (the game's own user
## folder), with frame times for each spot, then quits.

const SPECIES := ["harbour_porpoise", "white_beaked_dolphin", "basking_shark", "minke_whale", "orca",
	"lions_mane_jellyfish", "moon_jellyfish", "common_stingray", "conger_eel", "veined_squid", "curled_octopus",
	"grey_seal", "harbour_seal", "walrus", "eurasian_otter", "cod", "herring", "lobster"]
const ON_LAND := ["grey_seal", "harbour_seal", "walrus", "eurasian_otter"]

var main: Node
var _log: FileAccess
var _n := 0
var _dir := "user://gpu_tour7"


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


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_log = FileAccess.open(_dir + "/tour.log", FileAccess.WRITE)
	_w("GPU TOUR 7 on %s, %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_driver_name()])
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
	main.authority.debug_set_weather(main.local_pid, "clear")
	main.authority.wildlife = false
	var pid: int = main.local_pid
	var spawn_at: Vector3 = main.player.position
	var sea_y := float(Basins.SEA_LEVEL)

	# A. 916 crafting goal tiles: a stick laid on the ground, E.
	main.player.flying = false
	var inv: Dictionary = main.authority.inventory(pid)
	main.authority.give(pid, "stick", 1)
	for i in Inventory.hotbar_size(inv):
		var st = inv["hotbar"][i]
		if st != null and str(st["item"]) == "stick":
			inv["sel"] = i
	await _wait(10)
	var wid := -1
	for look in [-1.2, -1.3, -1.4, -1.1, -1.5, -1.0]:
		main.player.pitch = look
		main.player._apply_look()
		await _wait(4)
		var tg: Dictionary = main.player.target.duplicate()
		if tg.get("kind", "") == "voxel" and tg.get("normal", Vector3i.ZERO) == Vector3i(0, 1, 0):
			tg["lay"] = true
			wid = int(main.authority.request_place(pid, "", tg).get("id", -1))
			break
	_w("A. stick laid as workpiece %d" % wid)
	if wid >= 0:
		main.hud.visible = true
		await _wait(20)
		main._open_workpiece(wid)
		await _wait(30)
		var pk: CraftPicker = main.craft_picker
		_w("  picker open %s, on tiles %s, %d tiles: %s" % [pk.visible, pk._on_tiles, pk._tiles.size(), str(pk._tiles.map(func(t): return "%s %s" % [t.get("goal", "?"), t.get("ready", "")]))])
		await _shot("goal_tiles")
		var ev := InputEventKey.new()
		ev.keycode = KEY_E
		ev.physical_keycode = KEY_E
		ev.pressed = true
		root.push_input(ev)
		await _wait(3)
		var ev2 := ev.duplicate()
		ev2.pressed = false
		root.push_input(ev2)
		await _wait(20)
		_w("  after E: on tiles %s, goal %s, %d rows" % [pk._on_tiles, pk._goal, pk._rows.size()])
		await _shot("goal_list")
		pk.close()
		main.player.input_enabled = true
		await _wait(10)
	# B. 917 tech tree page in the field guide.
	main.hud.visible = true
	main._open_guide(GuidePanel.TECH)
	await _wait(40)
	await _shot("tech_tree")
	main.guide_panel.fit_screen()
	await _wait(10)
	_w("B. guide page %s" % main.guide_panel._page)
	main._close_guide()
	await _wait(10)
	main.hud.visible = false

	# C. 714 waterfall seam and mist on each preset.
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
		var fh := _ground(fall.x, fall.y)
		var keep_q: int = int(GameSettings.get_value("graphics", "preset"))
		for q in [0, 1, 2, 3]:
			main.apply_quality(q, false)
			await _wait(40)
			for i in [0, 3, 6]:
				var d := Vector2(cos(TAU * i / 16.0), sin(TAU * i / 16.0))
				var at := Vector2(fall.x + 0.5, fall.y + 0.5) - d * 12.0
				await _look(Vector3(at.x, maxf(_ground(at.x, at.y) + 1.7, fh - 3.0), at.y), d, 0.0)
				await _shot("C_waterfall_preset%d_%02d" % [q, i])
		main.apply_quality(keep_q if keep_q >= 0 else 2, false)
		await _wait(30)
	else:
		_w("C. no waterfall in the built regions")

	# D. Shore at low tide: shallows, fast fly-by, nests, the whale and gulls.
	main._debug_action("to_sea")
	await _loaded()
	main.hud.visible = false
	main.authority.debug_set_weather(main.local_pid, "clear")
	var tw := Time.get_ticks_msec()
	while main.authority.survived_until < main.clock.hours - 0.05 and Time.get_ticks_msec() - tw < 60000:
		await process_frame
	var shore := Vector2(main.player.position.x, main.player.position.z)
	var out := _seaward(shore)
	var side := Vector2(-out.y, out.x)
	_w("D. shore %s out %s at hour %.1f" % [shore, out, fmod(main.clock.hours, 24.0)])
	# Daylight first.
	main.authority.debug_skip_hours(main.local_pid, fposmod(11.0 - fmod(main.clock.hours, 24.0), 24.0))
	await _to_low_tide()
	_w("  hour %.1f" % fmod(main.clock.hours, 24.0))
	for h: float in [3.0, 8.0, 15.0]:
		var cam := Vector3(shore.x, sea_y + h, shore.y) - Vector3(out.x, 0, out.y) * 6.0
		await _look(cam, out, -0.35 if h < 10.0 else -0.5)
		await _shot("D_shallows_low_tide_%dm" % int(h))
	# Fast fly along the shore, 30 m/s for 6 s, a shot each second.
	var fly0 := Vector3(shore.x, sea_y + 3.0, shore.y) + Vector3(out.x, 0, out.y) * 10.0
	var t_f := 0.0
	var k_f := 0
	while t_f < 6.0:
		var p := fly0 + Vector3(side.x, 0, side.y) * (t_f * 30.0)
		main.player.flying = true
		main.player.position = p - Vector3(0, Player.EYE, 0)
		main.authority.update_player_position(main.local_pid, main.player.position)
		main.player.yaw = atan2(-side.x, -side.y)
		main.player.pitch = -0.15
		main.player._apply_look()
		var tq := Time.get_ticks_usec()
		await process_frame
		t_f += float(Time.get_ticks_usec() - tq) / 1000000.0
		if t_f >= float(k_f):
			await _shot("D_flyby_%d" % k_f)
			k_f += 1
	# Nests: before and after taking the eggs.
	var nest := {}
	for e0 in main.entities.within_xz(Vector3(shore.x, 0, shore.y), 400.0, ["plant"]):
		var e: Dictionary = e0 if e0 is Dictionary else main.entities.entities[e0]
		if str(e.get("species", "")).ends_with("_nest") and PlantGrowth.stage(e, main.clock.hours) != "empty":
			nest = e
			break
	if nest.is_empty():
		for e0 in main.entities.within_xz(spawn_at, 600.0, ["plant"]):
			var e: Dictionary = e0 if e0 is Dictionary else main.entities.entities[e0]
			if str(e.get("species", "")).ends_with("_nest") and PlantGrowth.stage(e, main.clock.hours) != "empty":
				nest = e
				break
	if nest.is_empty():
		_w("  no nest with eggs found")
	else:
		var np: Vector3 = nest["pos"]
		main._jump_far(np + Vector3(0, 3, 0), "Nest", true)
		await _loaded()
		main.hud.visible = false
		await _wait(60)
		await _look(np + Vector3(0.9, 0.9, 0.3), Vector2(-0.9, -0.3).normalized(), -0.75)
		await _shot("D_nest_%s_before" % nest["species"])
		var r: Dictionary = main.authority.request_interact(pid, {"kind": "entity", "id": nest["id"]})
		await _wait(60)
		var e2: Dictionary = main.entities.get_entity(int(nest["id"]))
		_w("  nest %s: took eggs %s, stage now %s" % [nest["species"], str(r.get("ok", r)), PlantGrowth.stage(e2, main.clock.hours) if not e2.is_empty() else "gone"])
		await _look(np + Vector3(0.9, 0.9, 0.3), Vector2(-0.9, -0.3).normalized(), -0.75)
		await _shot("D_nest_%s_after" % nest["species"])
		main._jump_far(Vector3(shore.x, 0, shore.y), "Shore", true)
		await _loaded()
		main.hud.visible = false
	# Whale stranded on the nearest beach; gulls come (wildlife on, god on).
	main.authority.wildlife = true
	var wh := Strandings.debug_strand(main.authority, pid)
	_w("  stranded whale %d" % wh)
	if wh >= 0:
		var we: Dictionary = main.entities.get_entity(wh)
		var wp: Vector3 = we["pos"]
		await _look(wp + Vector3(-out.x * 14.0, 6.0, -out.y * 14.0), out, -0.3)
		await _shot("D_whale_fresh")
		var tg := Time.get_ticks_msec()
		while Time.get_ticks_msec() - tg < 40000:
			await process_frame
		var gulls := 0
		for a0 in main.entities.within_xz(wp, 60.0, ["animal"]):
			var a: Dictionary = a0 if a0 is Dictionary else main.entities.entities[a0]
			if str(a.get("species", "")) == CarcassGulls.SPECIES:
				gulls += 1
		_w("  gulls within 60 m of the whale after 40 s: %d (whale type now %s)" % [gulls, str(main.entities.get_entity(wh).get("type", "gone"))])
		await _look(wp + Vector3(-out.x * 14.0, 6.0, -out.y * 14.0), out, -0.3)
		await _shot("D_whale_gulls_a")
		await _look(wp + Vector3(side.x * 12.0, 3.0, side.y * 12.0), -side, -0.15)
		await _shot("D_whale_gulls_b")
	main.authority.wildlife = false

	# E. Out at sea: far edge, black dots toward the sun, the shark, gale and canoe.
	var deep := Vector2.INF
	for r in range(150, 1400, 20):
		var q := shore + out * float(r)
		if _ground(q.x, q.y) < sea_y - 12.0:
			deep = q
			break
	if deep == Vector2.INF:
		_w("E. no deep water out to 1.4 km")
	else:
		main.authority.debug_skip_hours(main.local_pid, fposmod(17.5 - fmod(main.clock.hours, 24.0), 24.0))
		main._jump_far(Vector3(deep.x, sea_y + 3.0, deep.y), "Out at sea", true)
		await _loaded()
		main.hud.visible = false
		await _wait(120)
		_w("E. deep water at %s, %.0f m out, hour %.1f" % [deep, deep.distance_to(shore), fmod(main.clock.hours, 24.0)])
		var sun: Vector3 = -main.sun.global_transform.basis.z
		var sund := Vector2(sun.x, sun.z).normalized()
		for h: float in [2.0, 15.0, 40.0]:
			await _look(Vector3(deep.x, sea_y + h, deep.y), sund, -0.04)
			await _shot("E_toward_sun_%dm" % int(h))
		for i in 4:
			var d := sund.rotated(TAU * (i + 1) / 5.0)
			await _look(Vector3(deep.x, sea_y + 15.0, deep.y), d, -0.04)
			await _shot("E_far_edge_15m_%d" % i)
		await _time("out at sea, 15 m")
		# Basking shark, wildlife on.
		main.authority.wildlife = true
		var se := Animals.make("basking_shark", Vector3(deep.x + 8.0, sea_y - 0.75, deep.y))
		var sid := int(main.authority.entities.add(se))
		for k in 4:
			await _wait(90)
			var s2: Dictionary = main.entities.get_entity(sid)
			if s2.is_empty():
				_w("  shark gone")
				break
			var spp: Vector3 = s2["pos"]
			_w("  shark at %s, %.2f m under the surface, state %s" % [spp, sea_y + main.world.tide_m - spp.y, str(s2.get("state", ""))])
			await _look(spp + Vector3(-6.0, 2.5, -2.0), Vector2(6.0, 2.0).normalized(), -0.3)
			await _shot("E_shark_%d" % k)
		main.authority.entities.remove(sid)
		main.authority.wildlife = false
		# Gale: an empty canoe on the waves.
		main.authority.debug_set_weather(main.local_pid, "gale")
		await _wait(240)
		var ce := {"type": "storage", "item": Quality.make_stack(Canoes.ITEM), "pos": Vector3(deep.x + 4.0, sea_y, deep.y), "yaw": 0.0}
		var cid := int(main.authority.entities.add(ce))
		for k in 4:
			await _wait(45)
			await _look(Vector3(deep.x - 3.0, sea_y + 2.0, deep.y), Vector2(1, 0), -0.2)
			var c2: Dictionary = main.entities.get_entity(cid)
			_w("  canoe y %.2f, wave lift %.2f" % [float(c2["pos"].y), Canoes.sea_lift(main.world, c2)])
			await _shot("E_gale_canoe_%d" % k)
		main.authority.entities.remove(cid)
		await _look(Vector3(deep.x, sea_y + 15.0, deep.y), sund, -0.08)
		await _shot("E_gale_from_15m")
		# Gale on the beach: spikes?
		main._jump_far(Vector3(shore.x, 0, shore.y), "Shore", true)
		await _loaded()
		main.hud.visible = false
		await _wait(240)
		for i in 3:
			var d := (out + side * float(i - 1)).normalized()
			await _look(Vector3(shore.x, sea_y + 4.0, shore.y) - Vector3(out.x, 0, out.y) * 4.0, d, -0.3)
			await _shot("E_gale_beach_%d" % i)
		main.authority.debug_set_weather(main.local_pid, "clear")

	# F. Winter: cold water chest deep (god on; the meters read), far bare trees.
	main.authority.debug_skip_hours(main.local_pid, DebugMenu.hours_to_season(main.clock.hours, 3) + fposmod(12.0 - fmod(main.clock.hours, 24.0), 24.0))
	tw = Time.get_ticks_msec()
	while main.authority.survived_until < main.clock.hours - 0.05 and Time.get_ticks_msec() - tw < 60000:
		await process_frame
	_w("F. %s, hour %.1f" % [Calendar.season_name(main.clock.hours), fmod(main.clock.hours, 24.0)])
	var wat := Vector3.INF
	for k in range(2, 80):
		var q := shore + out * float(k)
		var g := _ground(q.x, q.y)
		var dep: float = sea_y + main.world.tide_m - g
		if dep >= 1.2 and dep <= 1.5:
			wat = Vector3(q.x, g + 1.0, q.y)
			break
	if wat == Vector3.INF:
		_w("  no chest-deep water within 80 m")
	else:
		main.player.flying = false
		var v0: Dictionary = main.authority.players[pid]["vitals"].duplicate()
		var h0: float = main.clock.hours
		var tc := Time.get_ticks_msec()
		var lines := 0
		while Time.get_ticks_msec() - tc < 60000:
			main.player.position = wat
			main.player.velocity = Vector3.ZERO
			main.authority.update_player_position(pid, wat)
			await process_frame
			if Time.get_ticks_msec() - tc > lines * 15000:
				var vv: Dictionary = main.authority.players[pid]["vitals"]
				_w("  in the sea %.0f game min: core %.2f, health %.1f, wet %.2f, breath %s, cold_in_h %s, cold_arms %s, heat_c %s" % [(main.clock.hours - h0) * 60.0, float(vv.get("core", 0)), float(vv.get("health", 0)), float(vv.get("wet", 0)), str(vv.get("breath", "?")), str(vv.get("cold_in_h", "?")), str(vv.get("cold_arms", "?")), str(vv.get("heat_c", "?"))])
				lines += 1
		var v1: Dictionary = main.authority.players[pid]["vitals"]
		_w("  cold water: core %.2f -> %.2f, health %.1f -> %.1f (god on), vitals keys %s" % [float(v0.get("core", 0)), float(v1.get("core", 0)), float(v0.get("health", 0)), float(v1.get("health", 0)), str(v1.keys())])
		main.hud.visible = true
		await _look(wat + Vector3(0, 1.4, 0) - Vector3(out.x, 0, out.y) * 2.0, out, -0.1)
		await _shot("F_cold_water_hud")
		main.hud.visible = false
	main._jump_far(spawn_at + Vector3(0, 3, 0), "Spawn", true)
	await _loaded()
	main.hud.visible = false
	await _wait(120)
	for i in 4:
		var d := Vector2(cos(TAU * i / 4.0), sin(TAU * i / 4.0))
		await _look(spawn_at + Vector3(0, 45.0, 0), d, -0.08)
		await _shot("F_winter_far_trees_%d" % i)

	_w("TOUR DONE, %d shots" % _n)
	quit(0)
