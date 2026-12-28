extends RefCounted
## Smoke check for the gamepad's hotbar wheel and inventory picking
## (controller support stage 3; Block, 2026-12-28): a tap of LB still steps the
## hotbar, holding it opens the wheel, the D-pad walks every slot of the
## inventory, A picks a stack up and puts it down, X splits, LB or RB sends it
## across, B puts it back, and F1 lists the pad's buttons.


static func run(t) -> void:
	print("-- gamepad hotbar wheel and inventory picking")
	var a: GameAuthority = t.authority
	var player := Player.new()
	player.authority = a
	player.player_id = 1
	var inv := a.inventory(1)
	var was := inv.duplicate(true)
	_wheel(t, a, player)
	_inventory(t, a, player)
	_list(t)
	a.players[1]["inv"] = was
	player.free()


static func _st(buttons := {}, axes := {}) -> Dictionary:
	return {"buttons": buttons, "axes": axes}


static func _sent(got: Array) -> Array:
	var out: Array = []
	for e in got:
		if e is InputEventKey:
			out.append(("+" if e.pressed else "-") + OS.get_keycode_string(e.keycode))
		elif e is InputEventMouseButton:
			out.append(("+" if e.pressed else "-") + "mouse%d" % int(e.button_index))
	return out


static func _wheel(t, a: GameAuthority, player: Player) -> void:
	var wheel := HotbarWheel.new()
	var gate := [true]
	wheel.setup(a, player, func() -> bool: return gate[0])
	wheel.size = Vector2(1600, 900)
	t.root.add_child(wheel)
	var p := PadInput.new()
	var got: Array = []
	p.sink = func(e: InputEvent) -> void: got.append(e)
	p.test_wheel = wheel
	var dt := 0.1
	a.request_select(1, 2)
	# A tap still steps the hotbar, as it comes up.
	p.step(_st({"rb": true}), dt, true)
	t.check(got.is_empty(), "RB held a moment sends nothing yet")
	p.step(_st({"rb": false}), dt, true)
	t.check(_sent(got) == ["+mouse5", "-mouse5"] and not wheel.is_open(), "a tap of RB is one wheel notch down, and no wheel %s" % str(_sent(got)))
	got.clear()
	# Held, the wheel opens on the held slot; the right stick points, the view stays.
	for i in 5:
		p.step(_st({"lb": true}), dt, true)
	t.check(wheel.is_open() and wheel.pointed() == 2, "LB held opens the hotbar wheel on the held slot")
	p.step(_st({"lb": true}, {"rx": 1.0}), dt, true)   # to the right: slot 3 of 8 (index 2), a quarter round
	t.check(wheel.pointed() == 2, "the right stick to the right points at the slot a quarter round (%d)" % wheel.pointed())
	p.step(_st({"lb": true}, {"ry": 1.0}), dt, true)
	t.check(wheel.pointed() == 4, "and straight down at the one opposite the first (%d)" % wheel.pointed())
	p.step(_st({"lb": true}), dt, true)
	t.check(wheel.pointed() == 4 and got.is_empty(), "letting the stick go keeps the slot, and nothing was sent: the view did not turn %s" % str(got))
	p.step(_st({"lb": false}), dt, true)
	t.check(not wheel.is_open() and Inventory.selected(a.inventory(1)) == 4 and got.is_empty(),
		"letting go of LB holds the slot pointed at (%d), with no extra step" % Inventory.selected(a.inventory(1)))
	# B keeps what was held and drops nothing.
	for i in 5:
		p.step(_st({"rb": true}), dt, true)
	p.step(_st({"rb": true}, {"ry": -1.0}), dt, true)
	p.step(_st({"rb": true, "b": true}), dt, true)
	p.step(_st({"rb": true, "b": false}), dt, true)
	p.step(_st({"rb": false}), dt, true)
	t.check(not wheel.is_open() and Inventory.selected(a.inventory(1)) == 4 and got.is_empty(),
		"B closes the wheel and keeps the held slot, sending no Q and no step %s" % str(_sent(got)))
	# A menu opening, or a wheel that may not open.
	for i in 5:
		p.step(_st({"lb": true}), dt, true)
	p.step(_st({"lb": true}), dt, false)
	t.check(not wheel.is_open() and Inventory.selected(a.inventory(1)) == 4, "a menu opening closes the wheel and changes nothing")
	p.step(_st({"lb": false}), dt, false)
	got.clear()
	gate[0] = false
	for i in 5:
		p.step(_st({"lb": true}), dt, true)
	p.step(_st({"lb": false}), dt, true)
	t.check(not wheel.is_open() and _sent(got) == ["+mouse4", "-mouse4"], "where the wheel may not open, a long press is still a step %s" % str(_sent(got)))
	got.clear()
	# Unplugged while open.
	gate[0] = true
	for i in 5:
		p.step(_st({"lb": true}), dt, true)
	p.release_all()
	t.check(not wheel.is_open() and got.is_empty(), "unplugging closes the wheel and sends nothing %s" % str(_sent(got)))
	p.free()
	wheel.free()


## Containers sort only between frames, which a smoke step doesn't wait for
## (as _lay_out in smoke_guide).
static func _lay_out(n: Node) -> void:
	if n is Container:
		n.notification(Container.NOTIFICATION_SORT_CHILDREN)
	for c in n.get_children():
		_lay_out(c)


static func _inventory(t, a: GameAuthority, player: Player) -> void:
	var inv := a.inventory(1)
	for i in Inventory.hotbar_size(inv):
		inv["hotbar"][i] = null
	inv["offhand"] = [null]
	inv["back"] = [null]
	inv["hotbar"][0] = {"item": "stick", "count": 4, "q": 60.0}
	inv["hotbar"][1] = null
	a.request_select(1, 0)
	# A window a player would have, so nothing on the screen is scrolled away
	# (a slot scrolled into view only moves at the next layout).
	var window: Vector2i = t.root.size
	t.root.size = Vector2i(1920, 1080)
	var panel := InventoryPanel.new()
	panel.persist_goals = false
	t.root.add_child(panel)
	panel.setup(a, player)
	panel.open()
	_lay_out(panel)
	_lay_out(panel)
	var pad := panel.get_node("InventoryPad") as InventoryPad
	t.check(pad != null and pad.takes_pad(), "an open inventory takes the pad")
	var slots: Dictionary = panel._slots
	var held: ItemSlot = slots["hotbar:0"]
	var centre := func(c: Control) -> Vector2: return c.get_global_rect().get_center()
	t.check(pad.pad_move(Vector2.RIGHT, Vector2(-500, -500)) == centre.call(held), "with the cursor on nothing the D-pad goes to the held slot")
	t.check(pad.pad_move(Vector2.RIGHT, centre.call(held)) == centre.call(slots["hotbar:1"]), "right from hotbar slot 1 is slot 2")
	t.check(pad.pad_move(Vector2.LEFT, centre.call(slots["hotbar:1"])) == centre.call(held), "and left is back")
	# Every slot, the drop zone and the buttons can be walked to.
	var reached := {held: true}
	var todo: Array = [held]
	while not todo.is_empty():
		var from: Control = todo.pop_back()
		for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var to := pad.target_at(pad.pad_move(dir, centre.call(from)))
			if to != null and not reached.has(to):
				reached[to] = true
				todo.append(to)
	var missed: Array[String] = []
	for c in pad.targets():
		if not reached.has(c):
			missed.append((c as ItemSlot).addr if c is ItemSlot else str(c.get_class()))
	t.check(missed.is_empty() and pad.targets().size() > 15, "the D-pad reaches all %d targets %s" % [pad.targets().size(), str(missed)])
	# A picks up and puts down.
	var two: ItemSlot = slots["hotbar:1"]
	pad.act(held)
	t.check(pad.carry == "hotbar:0" and a.inventory(1)["hotbar"][0] != null, "A on a stack picks it up; nothing moves yet")
	pad.act(two)
	t.check(pad.carry == "" and a.inventory(1)["hotbar"][0] == null and int(a.inventory(1)["hotbar"][1]["count"]) == 4, "A on an empty slot puts it there")
	# X while carrying puts one down.
	pad.act(two)
	pad.put_one(held)
	t.check(pad.carry == "hotbar:1" and int(a.inventory(1)["hotbar"][0]["count"]) == 1 and int(a.inventory(1)["hotbar"][1]["count"]) == 3,
		"X while carrying puts one down and keeps the rest in hand")
	pad.cancel()
	t.check(pad.carry == "" and int(a.inventory(1)["hotbar"][1]["count"]) == 3, "B puts the stack back where it was")
	# LB or RB sends across: with no basket there is nowhere to go, with one it goes in.
	a.inventory(1)["back"] = [{"item": "bark_basket", "count": 1, "q": 60.0, "contents": [null, null, null, null, null, null]}]
	panel.refresh()
	_lay_out(panel)
	pad.send_across(slots["hotbar:1"])
	var pack := Inventory.pack(a.inventory(1))
	t.check(a.inventory(1)["hotbar"][1] == null and pack.size() > 0 and pack[0] != null, "RB sends a stack from the hotbar into the basket")
	# A real pad click through the panel's input: press and release on a slot.
	_lay_out(panel)
	var at: Vector2 = centre.call(held)
	for down in [true, false]:
		var m := InputEventMouseButton.new()
		m.device = PadInput.SYNTH_DEVICE
		m.button_index = MOUSE_BUTTON_LEFT
		m.pressed = down
		m.position = at
		pad._input(m)
	t.check(pad.carry == "hotbar:0", "the pad's click on a slot picks it up")
	var mouse := InputEventMouseButton.new()
	mouse.device = InputEvent.DEVICE_ID_MOUSE
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = false
	mouse.position = centre.call(slots["hotbar:2"])
	pad._input(mouse)
	t.check(pad.carry == "hotbar:0" and a.inventory(1)["hotbar"][2] == null, "a mouse click is left to the panel's own dragging")
	panel.close()
	t.check(pad.carry == "" and not pad.takes_pad(), "closing the inventory drops nothing and lets the pad go")
	# The D-pad and A in PadInput go to an open panel, not to arrows and Enter.
	panel.open()
	_lay_out(panel)
	_lay_out(panel)
	panel.position = Vector2(8, 8)   # the headless window is smaller than the panel
	var p := PadInput.new()
	var got: Array = []
	p.sink = func(e: InputEvent) -> void: got.append(e)
	p.test_panel = pad
	p.test_cursor = Vector2(-10, -10)
	p.test_screen = Vector2(4000, 3000)
	p.step(_st({"dpad_down": true}), 0.1, false)
	p.step(_st({"dpad_down": false}), 0.1, false)
	t.check(got.is_empty() and p.test_cursor == centre.call(held).round(), "the D-pad jumps the cursor to a slot and sends no arrow (%s)" % str(p.test_cursor))
	p.step(_st({"a": true}), 0.1, false)
	p.step(_st({"a": false}), 0.1, false)
	t.check(_sent(got) == ["+mouse1", "-mouse1"], "and A after it clicks there, not Enter %s" % str(_sent(got)))
	p.free()
	panel.close()
	panel.free()
	t.root.size = window

static func _list(t) -> void:
	var pages := HUD.help_pages()
	var first := HUD.help_pages(true)
	t.check(str(pages[-2][0]) == "Controller" and str(first[0][0]) == "Controller" and first.size() == pages.size(),
		"F1 has controller pages: last with the keyboard, first with a pad in use")
	var text := str(pages[-2][1]) + "\n" + str(pages[-1][1])
	t.check(text.contains("left stick walks") and text.contains("previous hotbar slot") and text.contains("opens as a wheel") and text.contains("picks a stack up"),
		"they list the pad's buttons, the hotbar wheel and the inventory")
	var cfg := PadInput.load_config()
	var bare: Array[String] = []
	for table in ["play", "play_layer"]:
		for b in cfg[table]:
			if not PadHelp.DOES.has(cfg[table][b]):
				bare.append(str(cfg[table][b]))
	t.check(bare.is_empty(), "every binding in data/controls.json is said in words on that page %s" % str(bare))
	var widest := 0
	var tallest := 0
	for i in [-2, -1]:
		var lines := str(pages[i][1]).split("\n")
		tallest = maxi(tallest, lines.size())
		for line in lines:
			widest = maxi(widest, line.length())
	t.check(widest <= 80 and tallest <= 18, "each page fits the panel (%d lines, %d characters at most)" % [tallest, widest])
