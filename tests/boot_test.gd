extends SceneTree
## Boots the real main scene headless and drives it for a few hundred frames:
## presets, swings through the player, quicksave/quickload, benchmark.
## Keys and clicks that open panels go through the viewport (push_input), the
## same path as real input, so input-order bugs show up here.
## Run: godot --headless --path . -s res://tests/boot_test.gd
## Exits 1 if any "CHECK FAILED" line was printed.

var failures := 0
## Script errors, and engine errors raised by game code (smoke_test's logger),
## fail the boot test too: they stop or quietly break the code they happen in.
var script_errors = preload("res://tests/smoke_test.gd").ScriptErrors.new()

func _initialize() -> void:
	_run.call_deferred()


func _expect(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
	print("  CHECK %s: %s" % ["ok" if cond else "FAILED", msg])


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	OS.add_logger(script_errors)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var guard := 0
	while not main._ready_done and guard < 600:
		await process_frame
		guard += 1
	print("booted: ", main._ready_done, " after ", guard, " frames")
	await _frames(30)
	var player: Player = main.player
	# A new world opens the character creator first (question 3201): the world
	# waits and the keys do nothing until Start.
	var cc: CharacterCreator = main.hud.get_node_or_null(CharacterCreator.NODE)
	_expect(cc != null and not player.input_enabled and main.get_tree().paused, "a new world opens the character creator, the world waiting")
	# Headless Godot always reports the mouse as visible, so check the mode
	# start-up asks for instead (Kyle, 2026-12-23: the mouse was captured
	# under the creator and its buttons couldn't be clicked).
	_expect(cc == null or main.mouse_for_play() == Input.MOUSE_MODE_VISIBLE, "the mouse is free while the character creator is open")
	_expect(FireModels.prewarmed(), "the campfire's models and flame pictures are made behind the loading screen")
	if cc != null:
		var before_h: float = main.clock.hours
		var before_v: Dictionary = main.authority.vitals(main.local_pid).duplicate(true)
		await _frames(3)
		_expect(main.clock.hours == before_h and main.authority.vitals(main.local_pid) == before_v,
			"choosing a look leaves the clock and survival meters alone")
		_expect(main.world.gen.job_region() != null or main.world._region_queue.is_empty() or not main.world._carve_todo.is_empty(),
			"the land builder is working or has drained the queue behind the creator")
		root.push_input(_key(KEY_TAB))
		await _frames(2)
		_expect(not main.inv_panel.visible, "Tab does nothing while the character creator is open")
		cc.persist = false
		var start := _button(cc, "Start")
		_expect(start != null, "the character creator has a Start button")
		if start != null:
			start.pressed.emit()
		await _frames(2)
	_expect(not CharacterCreator.is_open(main) and player.input_enabled and not main.get_tree().paused
		and PlayerLook.locked(main.authority.players[1]), "Start chooses the look, closes the creator and play begins")
	_expect(main.mouse_for_play() == Input.MOUSE_MODE_CAPTURED, "after Start the mouse is captured for play")
	print("spawn: ", player.position, " on_floor=", player.on_floor)
	# Closing the window while a load runs waits for the load (the old code
	# re-deferred itself and hung the game for good: the frames below never came).
	LoadProgress.begin([["test", 1.0]], func(_id: String, _f: float) -> void: pass)
	main._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await _frames(3)
	_expect(main.close_waiting and not main._close_asked, "closing during a load waits for it, without hanging or saving half a world")
	main.close_waiting = false   # this test goes on playing instead of quitting
	LoadProgress.end()
	for q in [0, 1, 2, 1]:
		main.apply_quality(q, false)
		await _frames(5)
	var start_inv: Dictionary = main.authority.inventory(1)
	print("new game carries: ", Inventory.stacks(start_inv).size(), " stacks (M2: starts with nothing)")
	# The test kit through the debug menu (F6), opened by a real key press.
	root.push_input(_key(KEY_F6))
	await _frames(2)
	_expect(main.debug_menu.visible, "F6 opens the debug menu")
	var kit := _button(main.debug_menu, "Give test kit")
	_expect(kit != null, "the debug menu has a test kit button")
	if kit != null:
		kit.pressed.emit()
	root.push_input(_key(KEY_F6))
	await _frames(2)
	_expect(not main.debug_menu.visible and player.input_enabled, "F6 closes it again and gives back control")
	print("after test kit: ", Inventory.stacks(start_inv).size(), " stacks, back: ", Inventory.label(start_inv["back"][0]))
	_expect(start_inv["back"][0] != null, "the test kit includes the basket")
	# Look down and dig with the refined stick through the player's own path.
	player.pitch = -1.4
	player._apply_look()
	print("held: ", Inventory.label(Inventory.held(main.authority.inventory(1))))
	await _frames(3)
	print("target: ", player.target)
	var digs := 0
	for i in 20:
		main.authority.players[1]["last_swing"] = -100000
		var t: Dictionary = player.target
		var res: Dictionary
		if player._is_loose_target():
			print("  target text (loose): ", main._target_text())
			res = main.authority.request_scoop(1, t)
		else:
			res = main.authority.request_swing(1, t)
		player.feedback.on_swing(res, t, 0.5)
		if res.get("ok", false):
			digs += 1
		await _frames(2)
	for tool in GameData.items():
		if ToolDefs.is_tool_item(tool):
			player.feedback.set_tool(tool)
			await _frames(1)
	for i in 6:
		player._unhandled_input(_key(KEY_1 + i))
		await _frames(2)
		print("  slot ", i + 1, ": ", Inventory.label(Inventory.held(main.authority.inventory(1))), " -> ", main._target_text())
	# Put the collected dirt on the hotbar (shift-click from the basket) and place one.
	var inv: Dictionary = main.authority.inventory(1)
	main.authority.request_move(1, "hotbar:5", "pack:5")
	var dirt_addr := ""
	for a in Inventory.addresses(inv):
		var st = Inventory.get_slot(inv, a)
		if st != null and st["item"] == "dirt":
			dirt_addr = a
	print("dirt at ", dirt_addr, " quick move: ", main.authority.request_quick_move(1, dirt_addr))
	player.select_slot(5)
	print("holding: ", Inventory.label(Inventory.held(inv)))
	player._place()
	await _frames(5)
	main._update_hud()
	print("successful swings: ", digs, "  carrying ", main.authority.carry_kg(1), " kg")
	print("hud held: ", main.hud._held.text, " | ", main.hud._load_label.text, " | ", main.hud._basket_label.text)
	print("hud target: ", main.hud._target.text, " / ", main.hud._target_sub.text)
	# Panels: open/refresh/close through the real key path.
	root.push_input(_key(KEY_TAB))
	await _frames(3)
	_expect(main.inv_panel.visible and not player.input_enabled, "Tab opens the inventory")
	var set_down := _button(main.inv_panel, "Set it down")
	_expect(set_down != null and set_down.is_visible_in_tree(), "a worn basket has a visible Set it down action")
	var tab_basket = inv["back"][0]
	if set_down != null and tab_basket != null:
		var keep_target: Dictionary = player.target
		player.target = {"kind": "nothing"}
		set_down.pressed.emit()
		_expect(inv["back"][0] == tab_basket and main.inv_panel._back_placement.text.contains("ground"),
			"Back-slot button refuses an invalid aim without losing the basket and tells the player why")
		player.target = keep_target
	main.inv_panel._on_hover("back:0")
	print("details: ", main.inv_panel._details.text.split("\n")[0])
	_expect(not main.inv_panel._details.text.contains("Made from:"), "the basket has no tool materials summary")
	var hover_tool := ""
	for addr in Inventory.addresses(inv):
		var st = Inventory.get_slot(inv, addr)
		if st != null and not Quality.made_from(st).is_empty():
			hover_tool = addr
			break
	_expect(not hover_tool.is_empty(), "the test kit still has a material-bearing tool")
	if not hover_tool.is_empty():
		main.inv_panel._on_hover(hover_tool)
		_expect(main.inv_panel._details.text.contains(Quality.made_from(Inventory.get_slot(inv, hover_tool))), "hovering a tool displays the made-from summary")

	root.push_input(_key(KEY_TAB))
	await _frames(2)
	_expect(not main.inv_panel.visible and player.input_enabled, "Tab closes the inventory")
	root.push_input(_key(KEY_I))
	await _frames(2)
	_expect(not main.inv_panel.visible, "I no longer opens the inventory")
	root.push_input(_key(KEY_TAB))
	await _frames(2)
	main._unhandled_input(_key(KEY_ESCAPE))
	await _frames(2)
	_expect(not main.inv_panel.visible and not paused and player.input_enabled, "Esc closes the inventory without pausing")
	# Debug menu time skips: forward only, through the authority.
	root.push_input(_key(KEY_F6))
	await _frames(2)
	var h0: float = main.clock.hours
	var b6 := _button(main.debug_menu, "+6 hours")
	if b6 != null:
		b6.pressed.emit()
	_expect(is_equal_approx(main.clock.hours, h0 + 6.0), "debug menu: +6 hours moves the clock 6 hours")
	var dawn := _button(main.debug_menu, "Next dawn")
	if dawn != null:
		dawn.pressed.emit()
	_expect(absf(main.clock.hour_of_day() - 6.0) < 0.01 and main.clock.hours > h0 + 6.0, "debug menu: next dawn lands on 06:00, later")
	print("debug status: ", main.debug_menu._status.text)
	main._unhandled_input(_key(KEY_ESCAPE))
	await _frames(2)
	_expect(not main.debug_menu.visible and not paused, "Esc closes the debug menu")
	main.authority.debug_refill(1)   # the skips above ran the survival meters; start the rest fresh
	# A cold night in the skips can kill the player (seasons and weather), and
	# a respawn gives them a new inventory: read it again.
	print("deaths during the skips: ", main.authority.players[1].get("deaths", 0))
	inv = main.authority.inventory(1)
	print("hud target text: ", main._target_text())
	# M2: lay a stick down in front of the player and open the pick list.
	main.authority.give_stack(1, Gathering.stack_of("stick", "oak", "deadwood", 2))
	var stick_addr := ""
	for a2 in Inventory.addresses(inv):
		var st2 = Inventory.get_slot(inv, a2)
		if st2 != null and st2["item"] == "stick":
			stick_addr = a2
	print("stick to hotbar:4: ", main.authority.request_move(1, stick_addr, "hotbar:4").get("ok", false))
	player.select_slot(4)
	# The aim reaches through water to a plant in it (Kyle, 2026-12-23), but
	# not past the bed, and not with a water container in hand.
	var plants: Array = main.entities.typed("plant")
	if not plants.is_empty():
		var pid_e: int = plants[0]["id"]
		var bed := {"hit": true, "distance": 3.0}
		_expect(player._reach_under_water({"id": pid_e, "distance": 2.0}, bed),
			"a plant in the water, nearer than the bed, is aimed at through the surface")
		_expect(not player._reach_under_water({"id": pid_e, "distance": 4.0}, bed),
			"a plant beyond the water's bed is not aimed at through it")
		var keep_hb = inv["hotbar"][4]
		inv["hotbar"][4] = {"item": "bark_container", "count": 1}
		_expect(not player._reach_under_water({"id": pid_e, "distance": 2.0}, bed),
			"holding a water container still aims at the water")
		inv["hotbar"][4] = keep_hb
	# Aim at the top of a block: the digging above (and the half-metre steps
	# of quarter-block terrain) can leave a pit wall where a fixed pitch lands.
	for look in [-1.2, -1.3, -1.4, -1.1, -1.5, -1.0]:
		player.pitch = look
		player._apply_look()
		await _frames(3)
		if player.target.get("kind", "") == "voxel" and player.target.get("normal", Vector3i.ZERO) == Vector3i(0, 1, 0):
			break
	print("holding for workpiece: ", Inventory.label(Inventory.held(inv)), "  aimed at: ", player.target.get("micro", ""), " ", player.target.get("normal", ""))
	var wp_before: int = main.entities.of_type("workpiece").size()
	var rmb := InputEventMouseButton.new()
	rmb.button_index = MOUSE_BUTTON_RIGHT
	rmb.pressed = true
	root.push_input(rmb)
	await _frames(3)
	_expect(main.entities.of_type("workpiece").size() == wp_before + 1, "right-click lays the stick down as a workpiece")
	print("target over workpiece: ", main._target_text())
	_expect(player.target.get("kind", "") == "entity", "the crosshair is on the new workpiece")
	root.push_input(_key(KEY_E))
	await _frames(3)
	# Knapping and carving happen in the world (Block, question 780): E opens
	# the short list by the crosshair, not the crafting window.
	var pk: CraftPicker = main.craft_picker
	_expect(pk.visible and not player.input_enabled and not ("craft_panel" in main),
		"E on the workpiece opens the pick list by the crosshair (there is no crafting window)")
	if pk.visible:
		var win_was: Vector2i = main.get_window().size
		main.get_window().size = Vector2i(1280, 720)
		await _frames(1)
		pk._apply_selection()
		var vp: Vector2 = pk.get_viewport_rect().size
		print("pick list at %s size %s of %s" % [pk.position, pk.size, vp])
		_expect(pk.position.y >= 0.0 and pk.position.y + pk.size.y <= vp.y + 0.5 and pk.position.x > vp.x * 0.5,
			"the pick list fits the window, right of the crosshair (a stick's 20 recipes scroll)")
		main.get_window().size = win_was
		await _frames(1)
		# A stick's long list opens on goal tiles (Block, 2026-12-26): scroll to
		# Tools and press E to open that short list.
		_expect(pk._on_tiles and pk._grid.visible and pk._grid.get_child_count() >= 3, "a stick's list opens on goal tiles")
		var tools_tile := -1
		for i in pk._tiles.size():
			if str(pk._tiles[i]["goal"]) == "Tools":
				tools_tile = i
		for i in absi(tools_tile - pk._tsel):
			var tw := InputEventMouseButton.new()
			tw.button_index = MOUSE_BUTTON_WHEEL_DOWN if tools_tile > pk._tsel else MOUSE_BUTTON_WHEEL_UP
			tw.pressed = true
			root.push_input(tw)
		await _frames(2)
		root.push_input(_key(KEY_E))
		await _frames(2)
		_expect(pk.visible and not pk._on_tiles and pk._goal == "Tools", "E on the Tools tile opens the Tools list")
		var want := -1
		for i in pk._rows.size():
			if str(pk._rows[i]["id"]) == "basic_digging_stick":
				want = i
		for i in absi(want - pk._sel):
			var wheel := InputEventMouseButton.new()
			wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN if want > pk._sel else MOUSE_BUTTON_WHEEL_UP
			wheel.pressed = true
			root.push_input(wheel)
		await _frames(2)
		_expect(pk.selected_id() == "basic_digging_stick" and not player.outline_preview.is_empty(),
			"scrolling picks a carving and its outline is previewed on the stick")
		var sel_before: int = Inventory.selected(inv)
		# The tiles are clickable (Block, 2026-12-26): a click on a tile takes it
		# when the button comes up (the cursor itself can't be checked headless).
		var lp := InputEventMouseButton.new()
		lp.button_index = MOUSE_BUTTON_LEFT
		lp.pressed = true
		pk._tile_input(lp, pk._sel)
		await _frames(2)
		_expect(pk.visible, "the list stays open while the button is down")
		var lr := InputEventMouseButton.new()
		lr.button_index = MOUSE_BUTTON_LEFT
		lr.pressed = false
		pk._tile_input(lr, pk._sel)
		await _frames(3)

		var wpe: Dictionary = main.entities.of_type("workpiece")[-1]
		_expect(not pk.visible and player.input_enabled and str(wpe["recipe"]) == "basic_digging_stick" and not Crafting.started(wpe)
			and Inventory.selected(inv) == sel_before and player.outline_preview.is_empty(),
			"letting go takes the digging stick, closes the list and strikes nothing")
		main.authority.request_select(1, 0)   # refined digging stick: can't carve
		await _frames(2)
		print("in-world target: ", main._target_text())
		_expect(main._target_text().contains("If finished now") and main._target_text().contains("[R] Turn") and main._target_text().contains("[RMB] Move outline"),
			"the crosshair box shows the quality if finished now and how to place the outline")
		var sr := _key(KEY_R)
		sr.shift_pressed = true
		root.push_input(sr)
		await _frames(2)
		_expect(bool(main.entities.get_entity(int(wpe["id"])).get("fx", false)), "Shift+R at the stick mirrors its outline")
	await _test_guide_and_prompts(main, player)
	await _test_firewood_prompts(main, player)
	await _test_store_by_right_click(main, player)
	await _test_weave_in_world(main, player)
	# M3: survival meters through the real HUD and keys.
	await _frames(2)
	print("hud air: ", main.hud._clock_panel.temp_text(), " ", main.hud._clock_panel.sky_text(), " ", main.hud.structure_text())
	for k in main.hud._vitals_panel.rows:
		print("  hud ", k, ": ", (main.hud._vitals_panel.rows[k][2] as Label).text)
	main.authority.debug_give_stack(1, Quality.make_stack("fish_cooked", 2))
	for a3 in Inventory.addresses(inv):
		var st3 = Inventory.get_slot(inv, a3)
		if st3 != null and st3["item"] == "fish_cooked":
			main.authority.request_move(1, a3, "hotbar:3")
	player.select_slot(3)
	var kcal_before: float = main.authority.vitals(1)["kcal"]
	await _frames(1)
	# The right-click line now comes from RmbHints (target hints split, PR 347);
	# _target_info binds the crosshair context it reads.
	main._target_info()
	var eat_row: Array = RmbHints.action(main._hint_ctx, player.target)
	print("eat prompt: ", eat_row, "  held line: ", main.hud._held_use.text)
	_expect(eat_row.size() == 3 and str(eat_row[1]).begins_with("Eat") and main.hud._held_use.text.contains("eat"),
		"with food held, the HUD offers eating by holding right click")
	player._place()
	var had_input: bool = player.input_enabled
	player.input_enabled = true
	for i in 8:
		player.eat_hold.advance(player, true, 0.08)   # right click held for 0.64 s: one bite (EatHold)
	player.input_enabled = had_input
	_expect(float(main.authority.vitals(1)["kcal"]) > kcal_before, "holding right click eats the food in hand, aimed at a mat being woven")
	player.eat_hold.advance(player, false, 0.02)
	print("ate with right-click held: ", float(main.authority.vitals(1)["kcal"]) > kcal_before, " hud: ", (main.hud._vitals_panel.rows["Food"][2] as Label).text)
	main.authority.vitals(1)["awake"] = 10.0
	main.authority.debug_warmth_c = 15.0
	player._unhandled_input(_key(KEY_Z))
	await _frames(3)
	print("Z: asleep=", main.authority.vitals(1)["asleep"], " time x", main.clock.time_scale, " shade=", main.hud._sleep_shade.visible)
	player._unhandled_input(_key(KEY_Z))
	await _frames(2)
	print("Z again: asleep=", main.authority.vitals(1)["asleep"], " time x", main.clock.time_scale, " shade=", main.hud._sleep_shade.visible)
	main.authority.debug_warmth_c = 0.0
	var before_death: Vector3 = player.position
	player.position += Vector3(4, 0, 0)
	await _frames(2)
	main.authority.vitals(1)["core"] = 28.01
	main.clock.hours = floorf(main.clock.hours / 24.0) * 24.0 + 26.0
	await _frames(5)
	print("died and respawned: deaths=", main.authority.players[1].get("deaths", 0), " at spawn=",
		player.position.distance_to(main.authority.players[1]["spawn"]) < 0.5, " core=", main.authority.vitals(1)["core"])
	# The death screen (Kyle, 2026-12-20): up on death, the world waits
	# behind it, Get up puts you back in play.
	main.authority._die(1, "hypothermia")
	await _frames(3)
	_expect(main.hud.death.visible and main.get_tree().paused and not player.input_enabled
		and main.hud.death._cause.text == "Of the cold (hypothermia).", "dying opens the death screen and the world waits behind it")
	main.hud.death.wake_pressed.emit()
	await _frames(2)
	_expect(not main.hud.death.visible and not main.get_tree().paused and player.input_enabled, "Get up closes the death screen and play goes on")
	player.position = before_death
	main.authority.give_test_kit(1, player.position)
	main.authority.debug_refill(1)
	main._quicksave()
	await _frames(5)
	main._quickload()
	await _frames(30)
	print("after load carrying: ", main.authority.carry_kg(1), " kg,", " chunks drawn: ", main.renderer.chunk_mesh_count())
	main.clock.hours = 23.0
	await _frames(5)
	print("night light energy: ", main.sun.light_energy)
	main.clock.hours = 12.0
	await _frames(5)
	print("noon light energy: ", main.sun.light_energy)
	# The land kept around the player follows the view distance from the
	# start, and the regions the view draws, which are all the first region
	# check makes at once (those within ENSURE_NOW_M), were made behind the
	# loading screen (Block's F10 runs, 2026-12-20: a 2 to 3 s freeze). The
	# rest of the kept land is made in the background (the loading pass,
	# Kyle, 2026-12-24).
	var view_m := float(GameSettings.get_value("graphics", "view_m"))
	var pp: Vector3 = main.authority.players[main.local_pid]["pos"]
	_expect(is_equal_approx(main.world.keep_m, main.keep_m_for(view_m)) and WorldStart.start_reach() >= maxf(view_m, GameAuthority.ENSURE_NOW_M)
		and main.world.ensure_regions_near([pp], WorldStart.start_reach()) == 0,
		"the regions the view draws were made behind the loading screen (%.0f m; keep %.0f m)" % [WorldStart.start_reach(), main.world.keep_m])
	# The meters and status badges follow on a slower beat than the rest of
	# the HUD (the stutter pass, 2026-12-19); a direct call refreshes them.
	var beats := 0
	for i in 30:
		var was: float = main._hud_slow_t
		await process_frame
		if main._hud_slow_t > was:
			beats += 1
	_expect(beats >= 1 and beats <= 10 and main._hud_slow_t <= main.HUD_SLOW_S, "the HUD's meters refresh every few frames, not each one (%d of 30)" % beats)
	main._hud_slow_t = 0.05
	main._update_hud(false)
	_expect(is_equal_approx(main._hud_slow_t, 0.05), "a quick HUD update leaves the meters for their beat")
	main._update_hud()
	_expect(is_equal_approx(main._hud_slow_t, main.HUD_SLOW_S), "a full HUD update refreshes the meters at once")
	main.hud.set_hint("marker")
	main._update_hud(false, false)
	_expect(main.hud._hint.text == "marker", "a frame off the hints' beat leaves the hint line as it is")
	main._update_hud(false, true)
	_expect(main.hud._hint.text != "marker", "the hints' beat writes the hint line again")
	_expect(Benchmark.SWEEP_SECONDS > 0.0, "the benchmark's camera sweep has a length")
	var bench := {}
	var bench_set := {"shadows": GameSettings.get_value("graphics", "shadows"), "view_m": GameSettings.get_value("graphics", "view_m"),
		"preset": GameSettings.get_value("graphics", "preset")}
	main.benchmark.finished.connect(func(path, summary):
		bench["path"] = path
		print("benchmark: ", summary, " -> ", path))
	main.benchmark.run(main)
	var bench_moved := false
	while main.benchmark.running:
		bench_moved = bench_moved or main.player.input_enabled
		await process_frame
	await _frames(5)
	_expect(not bench_moved and main.player.input_enabled, "the benchmark keeps the controls off for its whole run, then gives them back")
	_expect(main.authority.region_ahead_m == GameAuthority.REGION_AHEAD_M, "and gives the game back its own lead on the land ahead")
	# The F10 report says where each frame's time went (Block's clean run
	# left about 17 ms a frame unnamed, 2026-12-19).
	var report := FileAccess.get_file_as_string(String(bench.get("path", "")))
	print(report.substr(report.find("Where each frame")))
	_expect(report.contains("Where each frame's time goes") and report.contains("game tick (GameAuthority.tick)")
		and report.contains("animals") and report.contains("chunk meshes (ChunkRenderer)") and report.contains("Settings: view_m")
		and report.contains("One setting changed at a time") and report.contains("shadows off"),
		"the benchmark report breaks each frame's time down by part")
	# Block's 2026-12-22 answers (questions 1850, 1911, 1920, 1921): F10 waits
	# for loading, names its build, the game hour and the sun, the shadow
	# pass's cost, the animals line's parts and its five slowest frames whole.
	var head := report.substr(0, report.find("World generation"))
	print(head)
	_expect(head.contains("Build: ") and head.contains("GPU kind: ") and (head.contains("Waited ") and head.contains("for loading")),
		"the benchmark report names its build and how long it waited for loading")
	_expect(report.contains("game time at the start: Day") and report.contains("degrees above the horizon")
		and report.contains("sun shadow pass alone:") and report.contains("Shadow cost") and report.contains("shCalls"),
		"the benchmark report gives the game hour, the sun's height and the shadow pass's cost")
	_expect(report.contains("The 5 slowest frames of the sweep") and report.contains("players' speed and sneaking"),
		"the benchmark report lists its slowest frames whole and the animals line in parts")
	print(report.substr(report.find("The 5 slowest"), 1500))
	_expect(not FrameTimes.recording(), "the frame time marks stop recording after the benchmark")
	_expect(GameSettings.get_value("graphics", "shadows") == bench_set["shadows"] and GameSettings.get_value("graphics", "view_m") == bench_set["view_m"]
		and GameSettings.get_value("graphics", "preset") == bench_set["preset"], "the benchmark puts every graphics option back after trying each")
	var errs: Array = script_errors.take()
	_expect(errs.is_empty(), "no script errors while playing (%d: %s)" % [errs.size(), errs.slice(0, 5)])
	# A co-op client's answer from the host to a place: most ways of placing
	# answer without a "position", which was a script error on the client
	# (the bug hunt, 2026-12-24).
	main._on_net_result("request_place", ["", {"position": player.position}], {"ok": true})
	main._on_net_result("request_place", ["", {}], {"ok": true})
	main._on_net_result("request_place", ["", {}], {"ok": true, "position": player.position})
	_expect(script_errors.take().is_empty(), "a host's answer to a place without a position is no script error on the client")
	print("BOOT CHECKS: %d failed" % failures)
	print("BOOT TEST DONE")
	# Let go of cached meshes and materials while the renderer is still there
	# (tests/exit_cleanup.gd), so the log doesn't end in thousands of errors.
	load("res://tests/exit_cleanup.gd").free_cached_resources()
	quit(1 if failures > 0 else 0)


## HUD action rows, the held-item line, and the field guide (G, links, Back,
## and G at the piece being worked).
func _test_guide_and_prompts(main: Node, player: Node) -> void:
	await _frames(2)
	print("target prompts: ", main._target_text())
	_expect(not main.hud.craft_keys().is_empty() and main._target_text().contains("[E]"), "the HUD lists what you can do with the workpiece")
	print("held item line: ", main.hud._held_use.text)
	_expect(main.hud._held_use.text != "", "the HUD says what the held item is for")
	var keep_target: Dictionary = player.target
	player.target = {"kind": "water", "micro": Vector3i.ZERO, "normal": Vector3i(0, 1, 0), "distance": 1.0, "position": Vector3.ZERO}
	print("water prompts: ", main._target_text())
	_expect(main._target_text().contains("[Hold E] Drink"), "looking at water, the HUD says hold E to drink")
	player.target = keep_target
	var rows: Array = main.guide_panel._tree.get_root().get_children().map(func(it: TreeItem) -> String: return it.get_text(0))
	_expect(rows.has("Your journal") and rows.has("Your tech tree"), "the guide lists the journal and tech tree without changing tabs first")
	root.push_input(_key(KEY_G))
	await _frames(2)
	print("G at the workpiece: ", main.guide_panel.current_page())
	_expect(main.guide_panel.visible and not player.input_enabled and main.guide_panel.current_page() == "recipe:basic_digging_stick",
		"G at a piece being carved opens its recipe in the field guide")
	main.guide_panel._text.meta_clicked.emit("item:hammerstone")
	await _frames(1)
	_expect(main.guide_panel.current_page() == "item:hammerstone", "clicking a link opens that page")
	main.guide_panel.go_back()
	_expect(main.guide_panel.current_page() == "recipe:basic_digging_stick", "Back returns to the page before")
	root.push_input(_key(KEY_G))
	await _frames(2)
	_expect(not main.guide_panel.visible and player.input_enabled, "G closes the guide and gives back control")
	root.push_input(_key(KEY_E))
	await _frames(3)
	var pk: CraftPicker = main.craft_picker
	_expect(pk.visible and pk.selected_id() == "basic_digging_stick", "E reopens the pick list on the recipe chosen")
	if not pk.visible:
		return
	var wp: int = pk.wp_id
	root.push_input(_key(KEY_G))
	await _frames(2)
	_expect(main.guide_panel.visible and main.guide_panel.current_page() == "recipe:basic_digging_stick" and not pk.visible,
		"G in the pick list opens the highlighted recipe")
	root.push_input(_key(KEY_ESCAPE))
	await _frames(2)
	_expect(not main.guide_panel.visible and pk.visible and pk.wp_id == wp and not paused,
		"Esc closes the guide and goes back to the pick list")
	root.push_input(_key(KEY_ESCAPE))
	await _frames(2)
	_expect(not pk.visible and player.input_enabled and not main._menu_open, "Esc closes the pick list without opening the menu")


## M4 firewood: the crosshair box offers splitting, kindling and the
## woodpile, and the guide has the woodpile page.
func _test_firewood_prompts(main: Node, player: Node) -> void:
	var a: GameAuthority = main.authority
	var inv: Dictionary = a.inventory(1)
	var keep_target: Dictionary = player.target
	var keep_slot = inv["hotbar"][0]
	var keep_sel: int = inv["sel"]
	await _frames(1)
	var at: Vector3 = a.players[1]["pos"] + Vector3(0.8, 0.0, 0.0)
	var bil := Gathering.stack_of("billet", "oak", "green", 1)
	bil["type"] = "item"
	bil["pos"] = at
	var bid: int = main.entities.add(bil, true)
	var axe := Quality.make_stack("hafted_stone_axe")
	Durability.init(axe)
	inv["hotbar"][0] = axe
	inv["sel"] = 0
	player.target = {"kind": "entity", "id": bid, "distance": 1.0, "position": at, "normal": Vector3i(1, 0, 0)}
	print("raw timber prompts: ", main._target_text())
	_expect(main._target_text().contains("Split it into"), "with an axe, the HUD offers to split raw timber into firewood")
	var pile := Woodpiles.make_pile(at + Vector3(0.0, 0.0, 1.0))
	Woodpiles._put(pile, Gathering.stack_of("firewood", "birch", "green", 3))
	var pid_: int = main.entities.add(pile, true)
	inv["hotbar"][0] = Gathering.stack_of("firewood", "oak", "green", 1)
	player.target = {"kind": "entity", "id": pid_, "distance": 1.0, "position": pile["pos"], "normal": Vector3i(1, 0, 0)}
	print("woodpile prompts: ", main._target_text())
	_expect(main._target_text().contains("Take the driest") and main._target_text().contains("Stack the firewood"),
		"looking at a woodpile, the HUD offers to stack wood and take the driest piece")
	_expect(main._target_text().contains("Hold E"), "the HUD offers hold E to take the whole woodpile")
	Woodpiles._put(pile, Gathering.stack_of("billet", "oak", "green", 2))
	_expect(main._target_text().contains("Choose which wood"), "with two kinds of wood on it, E offers the woodpile list")
	main._open_woodpile(pid_)
	_expect(main.woodpile_panel.visible and main.woodpile_panel._rows.get_child_count() == 2 and not player.input_enabled,
		"the woodpile list opens with a row per kind of wood")
	main._close_panels()
	_expect(not main.woodpile_panel.visible and player.input_enabled, "the woodpile list closes")
	# Player: E let go early on a placed thing is a tap; held, it takes it up.
	player.target = {"kind": "entity", "id": pid_, "distance": 1.0, "position": pile["pos"], "normal": Vector3i(1, 0, 0)}
	inv["hotbar"][0] = null
	var before_n := Woodpiles.piece_count(pile)
	player._e_hold_id = pid_
	player._e_hold_t = 0.0
	player._step_e_hold(0.05)
	_expect(player._e_hold_id == -1 and main.woodpile_panel.visible, "a quick tap of E on a mixed pile opens the list")
	main._close_panels()
	var ev := InputEventKey.new()
	ev.keycode = KEY_E
	ev.physical_keycode = KEY_E
	ev.pressed = true
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	if Input.is_key_pressed(KEY_E):
		player._e_hold_id = pid_
		player._e_hold_t = 0.0
		player._step_e_hold(TakeUp.HOLD_S * 0.5)
		_expect(player.take_up_progress() > 0.4 and player.take_up_progress() < 0.6 and Woodpiles.piece_count(pile) == before_n,
			"holding E fills the bar and takes nothing yet")
		player._step_e_hold(TakeUp.HOLD_S * 0.6)
		_expect(main.entities.get_entity(pid_).is_empty() and player.take_up_progress() == 0.0, "held long enough, E takes the whole pile")
	else:
		print("  (E can't be held in this headless run: hold path not checked here)")
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	main.entities.remove(bid)
	main.entities.remove(pid_)
	inv["hotbar"][0] = keep_slot
	inv["sel"] = keep_sel
	player.target = keep_target
	await _frames(1)


## Right-click an item into a basket through the player's own path. Storing
## gives a result with no position; the place sound used to read one and
## stopped _place with a script error (Block's playtest, 2026-12-19).
## Weaving where it lies (Block, questions 781 and 782; there is no
## crafting window): a left click on the aimed crossing passes the weft
## over it and a right click under it, through the player's own click path,
## and the crosshair box offers both.
func _test_weave_in_world(main: Node, player: Node) -> void:
	var a: GameAuthority = main.authority
	var inv: Dictionary = a.inventory(1)
	await _frames(1)
	script_errors.take()
	a.debug_give_stack(1, Quality.make_stack("reeds", 15))
	var wp := Crafting.make_workpiece(Quality.make_stack("reeds", 1), a.players[1]["pos"] + Vector3(0.0, 0.0, 0.8), "ground")
	Crafting.choose(wp, "woven_mat")
	var wid: int = main.entities.add(wp, true)
	var r := GameData.recipe("woven_mat")
	var aim := func(cell: int) -> void:
		var e: Dictionary = main.entities.get_entity(wid)
		player.target = {"kind": "entity", "id": wid, "cell": cell, "distance": 1.0,
			"position": HandWorkModels.cell_center(e, cell, Vector3.FORWARD), "normal": Vector3i(0, 1, 0)}
		player._cooldown = 0.0
	aim.call(0)
	var box: String = main._target_text()
	print("weave target: ", box.replace("\n", " | "))
	_expect(box.contains("Weft over") and box.contains("Weft under"), "the crosshair box at a weave offers weft over and under")
	player._work_cell(Weaving.target(r, wp, 0) == "X")   # a left click on the crossing
	await create_timer(0.5).timeout   # the crossing takes a moment
	var under := (r["weave"][0] as String).find("O")
	aim.call(under)
	player._place()   # a right click on a crossing the pattern takes under
	var e2: Dictionary = main.entities.get_entity(wid)
	var errs: Array = script_errors.take()
	print("woven: '%s' mistakes %d errors %s" % [str(e2.get("woven", "")).substr(0, 8), int(e2.get("mistakes", -1)), errs])
	_expect(Weaving.woven_count(e2) == 2 and int(e2["mistakes"]) == 0 and errs.is_empty(),
		"left click weaves the aimed crossing over and right click under, where the mat lies")
	a.request_craft_take_back(1, wid)
	Inventory.take_item(inv, "reeds", 16)
	a.inventory_changed.emit(1)
	await _frames(1)


func _test_store_by_right_click(main: Node, player: Node) -> void:
	var a: GameAuthority = main.authority
	var inv: Dictionary = a.inventory(1)
	var keep_target: Dictionary = player.target
	var keep_slot = inv["hotbar"][0]
	var keep_sel: int = inv["sel"]
	await _frames(1)
	script_errors.take()
	var at: Vector3 = a.players[1]["pos"] + Vector3(0.8, 0.0, 0.0)
	var basket := Quality.make_stack("grass_basket")
	basket["contents"] = [null, null, null, null, null, null]
	var sid: int = main.entities.add({"type": "storage", "pos": at, "item": basket, "by": 1}, true)
	inv["hotbar"][0] = Quality.make_stack("fish_cooked", 1)
	inv["sel"] = 0
	player.target = {"kind": "entity", "id": sid, "distance": 1.0, "position": at, "normal": Vector3i(1, 0, 0)}
	var placed := []
	var on_acted := func(what: String, res: Dictionary, _t: Dictionary) -> void:
		if what == "request_place":
			placed.append(res)
	player.acted.connect(on_acted)
	player._place()
	var had_input: bool = player.input_enabled
	player.input_enabled = true
	player.eat_hold.advance(player, false, 0.05)   # let go at once: a tap (EatHold)
	player.input_enabled = had_input
	player.acted.disconnect(on_acted)
	var stored: Array = (main.entities.get_entity(sid)["item"] as Dictionary)["contents"]
	var errs: Array = script_errors.take()
	print("stored by right-click: ", placed, " errors: ", errs)
	_expect(placed.size() == 1 and not (placed[0] as Dictionary).has("position") and stored.any(func(x): return x != null),
		"right-clicking food into a basket stores it (a result with no position)")
	_expect(errs.is_empty(), "storing by right-click raises no script error (%s)" % [errs])
	main.entities.remove(sid)
	inv["hotbar"][0] = keep_slot
	inv["sel"] = keep_sel
	player.target = keep_target
	await _frames(1)


## The first button under `node` whose text starts with `prefix`, or null.
func _button(node: Node, prefix: String) -> Button:
	for c in node.find_children("*", "Button", true, false):
		if (c as Button).text.begins_with(prefix):
			return c as Button
	return null


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	return e
