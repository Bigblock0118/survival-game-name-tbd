extends SceneTree
## Boots the real main scene headless and drives it for a few hundred frames:
## presets, swings through the player, quicksave/quickload, benchmark.
## Run: godot --headless --path . -s res://tests/boot_test.gd

func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var guard := 0
	while not main._ready_done and guard < 600:
		await process_frame
		guard += 1
	print("booted: ", main._ready_done, " after ", guard, " frames")
	await _frames(30)
	var player: Player = main.player
	print("spawn: ", player.position, " on_floor=", player.on_floor)
	for q in [0, 1, 2, 1]:
		main.apply_quality(q)
		await _frames(5)
	var start_inv: Dictionary = main.authority.inventory(1)
	print("new game carries: ", Inventory.stacks(start_inv).size(), " stacks (M2: starts with nothing)")
	# F6 test kit through the spawn panel's button.
	main.spawn_panel.open()
	for c in main.spawn_panel.find_children("*", "Button", true, false):
		if (c as Button).text.begins_with("Give test kit"):
			(c as Button).pressed.emit()
	main.spawn_panel.close()
	print("after test kit: ", Inventory.stacks(start_inv).size(), " stacks, back: ", Inventory.label(start_inv["back"][0]))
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
	main._unhandled_input(_key(KEY_I))
	await _frames(3)
	print("inventory panel open: ", main.inv_panel.visible, " input_enabled=", player.input_enabled)
	main.inv_panel._on_hover("back:0")
	print("details: ", main.inv_panel._details.text.split("\n")[0])
	main._unhandled_input(_key(KEY_ESCAPE))
	await _frames(2)
	print("after Esc: panel ", main.inv_panel.visible, " paused=", paused, " input_enabled=", player.input_enabled)
	main._unhandled_input(_key(KEY_F6))
	await _frames(3)
	print("spawn panel open: ", main.spawn_panel.visible)
	main._unhandled_input(_key(KEY_ESCAPE))
	await _frames(2)
	print("hud target text: ", main._target_text())
	# M2: lay a stick down in front of the player and open the craft panel.
	main.authority.give_stack(1, Gathering.stack_of("stick", "oak", "deadwood", 2))
	var stick_addr := ""
	for a2 in Inventory.addresses(inv):
		var st2 = Inventory.get_slot(inv, a2)
		if st2 != null and st2["item"] == "stick":
			stick_addr = a2
	print("stick to hotbar:4: ", main.authority.request_move(1, stick_addr, "hotbar:4").get("ok", false))
	player.select_slot(4)
	player.pitch = -1.2
	player._apply_look()
	await _frames(3)
	print("holding for workpiece: ", Inventory.label(Inventory.held(inv)))
	var placed: Dictionary = main.authority.request_place(1, "", player.target)
	print("workpiece placed: ", placed.get("ok", false), " ", placed.get("surface", placed.get("reason", "")))
	await _frames(3)
	print("target over workpiece: ", main._target_text())
	if placed.get("action", "") == "workpiece":
		player.workpiece_opened.emit(int(placed["id"]))
		await _frames(3)
		print("craft panel open: ", main.craft_panel.visible, " input_enabled=", player.input_enabled)
		main.craft_panel._on_choose("basic_digging_stick")
		await _frames(2)
		main.authority.request_select(1, 0)   # refined digging stick: can't carve
		await _frames(1)
		print("craft info: ", main.craft_panel._info.text.replace("\n", " | "))
		main.craft_panel._unhandled_input(_key(KEY_E))
		await _frames(2)
		print("after E: craft panel ", main.craft_panel.visible, " input_enabled=", player.input_enabled)
	# M3: survival meters through the real HUD and keys.
	await _frames(2)
	print("hud air: ", main.hud._air.text)
	for k in main.hud._vital_rows:
		print("  hud ", k, ": ", (main.hud._vital_rows[k][2] as Label).text)
	print("  ", main.hud._diet.text)
	main.authority.debug_give_stack(1, Quality.make_stack("fish_cooked", 2))
	for a3 in Inventory.addresses(inv):
		var st3 = Inventory.get_slot(inv, a3)
		if st3 != null and st3["item"] == "fish_cooked":
			main.authority.request_move(1, a3, "hotbar:3")
	player.select_slot(3)
	var kcal_before: float = main.authority.vitals(1)["kcal"]
	player._place()
	print("ate with right-click: ", float(main.authority.vitals(1)["kcal"]) > kcal_before, " hud: ", (main.hud._vital_rows["Food"][2] as Label).text)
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
	Benchmark.SWEEP_SECONDS  # const access check
	main.benchmark.finished.connect(func(path, summary): print("benchmark: ", summary, " -> ", path))
	main.benchmark.run(main)
	while main.benchmark.running:
		await process_frame
	await _frames(5)
	print("BOOT TEST DONE")
	quit(0)


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	return e
