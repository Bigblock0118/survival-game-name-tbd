extends SceneTree
## Look build stills (a throwaway look-build branch only, never merged). Boots the game, makes a new world and
## takes one picture per check-list line that a still can settle.
##   OUT=/dir/ godot --path . -s /tmp/shots/look_shots.gd
## ONLY=name,name limits the shots.
var main: Node
var outp := ""
var only: PackedStringArray = []
var log_lines: PackedStringArray = []


func _initialize() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_run.call_deferred()


func _note(s: String) -> void:
	print("LOOK: ", s)
	log_lines.append(s)


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _hide() -> void:
	main.hud.visible = false
	main.player.feedback.visible = false
	main.player.feedback.show_hands = false
	var hl: Variant = main.player.get("_highlight")
	if hl is Node3D:
		(hl as Node3D).visible = false
	for c in main.player.camera.get_children():
		if c is Node3D:
			(c as Node3D).visible = false


func _want(name: String) -> bool:
	return only.is_empty() or only.has(name)


func _aim_at(eye: Vector3, at: Vector3) -> void:
	var pl: Player = main.player
	var off: Vector3 = pl.eye_position() - pl.position
	pl.position = eye - off
	pl.velocity = Vector3.ZERO
	main.authority.update_player_position(main.local_pid, pl.position)
	var d := (at - eye).normalized()
	pl.yaw = atan2(-d.x, -d.z)
	pl.pitch = asin(clampf(d.y, -1.0, 1.0))
	pl._apply_look()


func _shot(name: String, eye: Vector3, at: Vector3, settle := 240) -> void:
	_aim_at(eye, at)
	await _wait(settle)
	_aim_at(eye, at)
	_hide()
	RenderingServer.render_loop_enabled = true
	await _wait(6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(outp + name + ".png")
	RenderingServer.render_loop_enabled = false
	_note("shot %s eye %s at %s hour %.1f" % [name, eye, at, main.clock.hours])


func _ground(x: float, z: float) -> float:
	return main.world.ground_height_at(x, z, 400.0)


func _noon() -> void:
	main.debug_menu._skip_to(12.5)
	await _wait(30)


func _weather(k: String) -> void:
	main.debug_menu.set_weather(k)
	await _wait(10)


func _go(what: String) -> void:
	main._debug_action(what)
	await _wait(60)
	while LoadProgress.active() or (is_instance_valid(main.loading) and not main.loading.is_queued_for_deletion()):
		await process_frame
	await _wait(120)


## A flat pad of width w and depth d at the player's feet, plants and loose
## things cleared, returns its corner (ground top y).
func _pad(c: Vector3, w: int, d: int) -> Vector3i:
	var bx := floori(c.x) - w / 2
	var bz := floori(c.z) - d / 2
	var by := int(floor(_ground(c.x, c.z))) - 1
	var dirt := BlockRegistry.state_of("grass", {})
	for x in range(-2, w + 2):
		for z in range(-2, d + 2):
			for y in range(-2, 6):
				main.world.set_block(bx + x, by + y, bz + z, dirt if y <= 0 else VoxelDefs.AIR)
	var mid := Vector3(bx + w * 0.5, by, bz + d * 0.5)
	for e2 in main.entities.within_xz(mid, maxf(w, d) + 6.0, ["plant", "tree", "item", "stick", "log", "stump", "rock"]):
		main.entities.remove(int(e2["id"]))
	return Vector3i(bx, by + 1, bz)


func _run() -> void:
	outp = OS.get_environment("OUT")
	var o := OS.get_environment("ONLY")
	if o != "":
		only = o.split(",")
	while not main._ready_done:
		await process_frame
	var cc: CharacterCreator = main.hud.get_node_or_null(CharacterCreator.NODE)
	if cc != null:
		cc.persist = false
		cc.choose()
	var guard := 0
	while (LoadProgress.active() or (is_instance_valid(main.loading) and not main.loading.is_queued_for_deletion())) and guard < 20000:
		await process_frame
		guard += 1
	RenderingServer.render_loop_enabled = false
	main.set("_autosave_timer", -1.0e12)
	main.authority.survival_frozen = true
	main.authority.wildlife = false
	main.player.flying = true
	main.player.input_enabled = false
	await _wait(30)
	var a: GameAuthority = main.authority
	var start: Vector3 = main.player.position
	_note("start %s hour %.1f" % [start, main.clock.hours])
	await _noon()

	# 2. Terrain swatches: one column of each redrawn block, two deep.
	if _want("terrain"):
		var c := _pad(start + Vector3(0, 0, -12), 14, 6)
		var names := ["grass", "dirt", "loose_dirt", "gravel", "clay", "sand", "granite", "limestone", "chert"]
		for i in names.size():
			var st := BlockRegistry.state_of(names[i], {})
			for z in 3:
				main.world.set_block(c.x + 1 + i, c.y, c.z + 1 + z, st)
				main.world.set_block(c.x + 1 + i, c.y - 1, c.z + 1 + z, st)
				main.world.set_block(c.x + 1 + i, c.y - 2, c.z + 1 + z, st)
		# A step down in front shows the side faces.
		for i in names.size() + 2:
			for z in range(4, 7):
				main.world.set_block(c.x + i, c.y - 1, c.z + z, VoxelDefs.AIR)
				main.world.set_block(c.x + i, c.y - 2, c.z + z, VoxelDefs.AIR)
		_note("terrain left to right: " + ", ".join(names))
		var mid := Vector3(c.x + 1 + names.size() * 0.5, c.y, c.z + 2)
		await _shot("02_terrain", mid + Vector3(0, 3.2, 6.5), mid + Vector3(0, -0.6, 0))
		await _shot("02_terrain_far", mid + Vector3(0, 14, 26), mid)

	# 3. Legacy ground models, set down in rows.
	if _want("items"):
		var c := _pad(start + Vector3(16, 0, -12), 12, 8)
		var ids := ["raised_cache", "wooden_post", "withy_pack_basket", "drive_fence", "stake", "pen_hurdle", "wattle_panel",
			"bark_panel", "hurdle_door", "plank_door", "plank_shutter", "pack_frame", "rough_fibre_tunic", "rough_fibre_leggings",
			"bark_basket", "woven_mat", "wedge", "grass_basket"]
		var placed := PackedStringArray()
		var k := 0
		for id in ids:
			if GameData.item(id).is_empty():
				continue
			var at := Vector3(c.x + 1.5 + (k % 6) * 1.8, c.y, c.z + 1.5 + (k / 6) * 2.2)
			a._spawn_item(Quality.make_stack(id), at)
			placed.append(id)
			k += 1
		_note("items in rows of 6, back to front: " + ", ".join(placed))
		var mid := Vector3(c.x + 6, c.y, c.z + 3.0)
		await _shot("03_items", mid + Vector3(0, 3.4, 4.6), mid + Vector3(0, 0, -0.6))
		await _shot("03_items_left", Vector3(c.x + 3.3, c.y + 1.8, c.z + 6.4), Vector3(c.x + 3.3, c.y, c.z + 2.6))
		await _shot("03_items_right", Vector3(c.x + 8.7, c.y + 1.8, c.z + 6.4), Vector3(c.x + 8.7, c.y, c.z + 2.6))

	# 5. Log ends: lying logs of each species, cut ends towards the camera.
	if _want("logs"):
		var c := _pad(start + Vector3(-16, 0, -12), 14, 8)
		var sp := ["alder","ash","beech","birch","crab_apple","elm","hornbeam","larch","linden","maple","oak","pine","spruce","wild_cherry","yew"]
		var put := PackedStringArray()
		var k := 0
		for s in sp:
			var at := Vector3(c.x + 1.0 + (k % 7) * 1.8, c.y + 0.3, c.z + 1.0 + (k / 7) * 3.5)
			a.entities.add({"type": "log", "species": s, "condition": "green", "pos": at, "dir": Vector3(0, 0, -1),
				"length": 2.5, "radius": 0.28})
			put.append(s)
			k += 1
		_note("logs in rows of 7: " + ", ".join(put))
		var mid := Vector3(c.x + 6.5, c.y, c.z + 3)
		await _shot("05_log_ends", mid + Vector3(0, 2.2, 7.0), mid + Vector3(0, 0, -1))

	# 12. The nearest waterfall with the biggest drop, from in front.
	if _want("falls"):
		var best_k := Vector2i.ZERO
		var best_s := -INF
		var sp: Vector3 = main.player.position
		for k in main.world.falls:
			var f: Vector3 = main.world.falls[k]
			var dist := Vector2(k.x - sp.x, k.y - sp.z).length()
			var score := f.y * 10.0 - dist * 0.02
			if score > best_s:
				best_s = score
				best_k = k
		if best_s > -INF:
			var f: Vector3 = main.world.falls[best_k]
			_note("waterfall at %s: %s" % [best_k, f])
			if Vector2(best_k.x - sp.x, best_k.y - sp.z).length() > 150.0:
				main._jump_far(Vector3(best_k.x + 0.5, 0.0, best_k.y + 0.5), "To the waterfall", true)
				await _wait(240)
			var top := _ground(best_k.x + 0.5, best_k.y + 0.5)
			var dir := Vector2(f.x, f.z)
			if dir.length() < 0.1:
				dir = Vector2(1, 0)
			dir = dir.normalized()
			var at := Vector3(best_k.x + 0.5, top - f.y * 0.5, best_k.y + 0.5)
			for back in [12.0, 7.0]:
				var e := Vector3(at.x + dir.x * back, 0, at.z + dir.y * back)
				e.y = maxf(_ground(e.x, e.z), at.y - f.y * 0.5) + 1.7
				await _shot("12_waterfall_%d" % int(back), e, at, 300)
		else:
			_note("no waterfall in the land made so far")

	# 4. Mushrooms in autumn.
	if _want("mushrooms"):
		main.debug_menu._skip_to_season(2)
		await _wait(60)
		await _noon()
		var c := _pad(start + Vector3(0, 0, 14), 10, 4)
		var kinds := ["cep", "death_cap", "chanterelle", "false_chanterelle", "morel", "false_morel", "field_mushroom", "fly_agaric"]
		for i in kinds.size():
			a.entities.add(Gathering.make_plant(kinds[i], Vector3(c.x + 2.0 + i * 0.8, c.y, c.z + 2.0)))
		_note("mushrooms left to right: " + ", ".join(kinds))
		var mid := Vector3(c.x + 2.0 + 3.5 * 0.8, c.y, c.z + 2.0)
		await _shot("04_mushrooms", mid + Vector3(0, 1.1, 3.4), mid)
		await _shot("04_mushrooms_close", mid + Vector3(-1.6, 0.6, 1.2), mid + Vector3(-1.6, 0, 0))

	# 1. Sand on the nearest sea shore, then in rain.
	if _want("sand") or _want("island") or _want("snow") or _want("sea"):
		await _go("to_sea")
		await _noon()
	var shore: Vector3 = main.player.position
	var to_sea := Vector3.ZERO
	# The way out to sea: the lowest ground of eight directions 40 m out.
	var best := INF
	for i in 8:
		var d := Vector3(cos(i * PI / 4.0), 0, sin(i * PI / 4.0))
		var g := _ground(shore.x + d.x * 40.0, shore.z + d.z * 40.0)
		if g < best:
			best = g
			to_sea = d
	_note("shore %s, sea lies %s" % [shore, to_sea])
	var side := Vector3(-to_sea.z, 0, to_sea.x)
	if _want("sand"):
		var gy := _ground(shore.x, shore.z)
		var p := Vector3(shore.x, gy, shore.z)
		await _shot("01_sand_close", p - to_sea * 1.0 - side * 5.0 + Vector3(0, 1.8, 0), p + to_sea * 2.0 + side * 2.0)
		await _shot("01_sand_far", p - to_sea * 14.0 + side * 6.0 + Vector3(0, 9, 0), p + to_sea * 6.0)
		await _weather("rain")
		await _shot("01_sand_rain", p - to_sea * 1.0 - side * 5.0 + Vector3(0, 1.8, 0), p + to_sea * 2.0 + side * 2.0, 120)
		await _weather("")

	# 6. Islands from above.
	if _want("island"):
		await _go("to_island")
		await _noon()
		var ip: Vector3 = main.player.position
		var gy := _ground(ip.x, ip.z)
		await _shot("06_island_high", Vector3(ip.x, gy + 90.0, ip.z) - to_sea * 60.0, Vector3(ip.x, gy, ip.z) + to_sea * 80.0, 400)
		await _shot("06_island_round", Vector3(ip.x, gy + 140.0, ip.z), Vector3(ip.x, gy, ip.z) + side * 300.0, 400)
		await _go("to_sea")

	# 7, 8. Snow near the player, and on the bared flats at low tide.
	if _want("snow"):
		main.debug_menu._skip_to_season(3)
		await _wait(60)
		await _weather("snow")
		main.debug_menu.skip_hours(20.0)
		await _wait(60)
		await _noon()
		var gy := _ground(shore.x, shore.z)
		var land := Vector3(shore.x, gy, shore.z) - to_sea * 18.0
		land.y = _ground(land.x, land.z)
		await _shot("07_snow_near", land - to_sea * 5.0 + Vector3(0, 2.4, 0), land + to_sea * 3.0, 300)
		await _shot("07_snow_wide", land - to_sea * 16.0 + side * 6.0 + Vector3(0, 10, 0), land + to_sea * 10.0, 300)
		# The lowest tide between 10:00 and 15:00 in the next three days.
		var h0: float = main.clock.hours
		var low := h0
		var lv := INF
		var t := 0.0
		while t < 72.0:
			var hh := fposmod(h0 + t, 24.0)
			var m := Sea.tide_m(h0 + t)
			if hh >= 10.0 and hh <= 15.0 and m < lv:
				lv = m
				low = h0 + t
			t += 0.25
		main.debug_menu.skip_hours(low - h0)
		await _wait(120)
		_note("low tide %.2f m at hour %.1f" % [lv, main.clock.hours])
		var flat := Vector3(shore.x, 0, shore.z) + to_sea * 12.0
		flat.y = _ground(flat.x, flat.z)
		var eye8 := flat - to_sea * 14.0
		eye8.y = maxf(flat.y + 5.0, _ground(eye8.x, eye8.z) + 3.0)   # above the bank, not inside it
		await _shot("08_snow_tide_flats", eye8, flat + to_sea * 6.0, 300)
		await _shot("08_snow_tide_flats_high", flat - to_sea * 10.0 + Vector3(0, maxf(12.0, _ground(flat.x - to_sea.x * 10.0, flat.z - to_sea.z * 10.0) - flat.y + 8.0), 0), flat + to_sea * 8.0, 120)

	# 9, 10, 11. Gale: the surge's edge, the far sea, white caps.
	if _want("sea"):
		await _weather("gale")
		main.debug_menu.skip_hours(5.0)
		await _wait(60)
		await _noon()
		var gy := _ground(shore.x, shore.z)
		var p := Vector3(shore.x, gy, shore.z)
		await _shot("09_surge_edge", p - to_sea * 10.0 + Vector3(0, 18, 0), p + to_sea * 40.0, 400)
		await _shot("09_surge_along", p + side * -30.0 + Vector3(0, 12, 0), p + side * 30.0 + to_sea * 15.0, 300)
		var out := p + to_sea * 120.0
		await _shot("10_far_sea", Vector3(out.x, 40.0 + Basins.SEA_LEVEL, out.z), Vector3(out.x, Basins.SEA_LEVEL, out.z) + to_sea * 600.0, 400)
		await _shot("11_gale_caps", Vector3(out.x, 9.0 + Basins.SEA_LEVEL, out.z), Vector3(out.x, Basins.SEA_LEVEL, out.z) + to_sea * 40.0 + side * 10.0, 200)
		await _weather("")

	# 13, 14. The climate bands (winter now if the snow shots ran).
	if _want("bands"):
		for what in ["to_north_mid", "to_north_far", "to_south_mid", "to_south_far"]:
			await _go(what)
			await _noon()
			var bp: Vector3 = main.player.position
			var gy := _ground(bp.x, bp.z)
			await _shot("13_" + what, Vector3(bp.x, gy + 28.0, bp.z + 20.0), Vector3(bp.x, gy, bp.z - 60.0), 400)
			await _shot("13_" + what + "_near", Vector3(bp.x, gy + 3.0, bp.z + 4.0), Vector3(bp.x, gy, bp.z - 12.0), 200)
	FileAccess.open(outp + "shots.txt", FileAccess.WRITE).store_string("\n".join(log_lines) + "\n")
	_note("LOOK SHOTS DONE")
	quit()
