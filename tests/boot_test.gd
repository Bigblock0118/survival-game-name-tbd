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
