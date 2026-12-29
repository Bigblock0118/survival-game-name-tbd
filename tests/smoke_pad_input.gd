extends RefCounted
## Smoke check for gamepad support (PadInput; Block, 2026-12-24): pad buttons
## send the keys and mouse buttons the game reads, held as long as the pad
## button is, the layer button's tap and chords, triggers with their two
## thresholds, the sticks' dead zone, look as mouse motion, and the menu cursor.
## Own file so parallel branches don't collide in smoke_test.gd; run from
## there with `t` = the smoke test.


static func run(t) -> void:
	print("-- gamepad (PadInput)")
	var cfg := PadInput.load_config()
	var errs := PadInput.check(cfg)
	t.check(errs.is_empty(), "data/controls.json names only pad buttons, keys and mouse buttons %s" % str(errs))
	var bad := cfg.duplicate(true)
	(bad["play"] as Dictionary)["a"] = "NotAKey"
	(bad["play"] as Dictionary)["zz"] = "E"
	t.check(PadInput.check(bad).size() == 2, "a made-up key and a made-up button are both refused")
	t.check(PadInput.binding_ok("Shift+mouse_right") and PadInput.binding_ok("Ctrl+Q") and not PadInput.binding_ok("Shift+mouse_rihgt")
		and not PadInput.binding_ok("Shfit+Q") and not PadInput.binding_ok("Shift+"), "each part of a chord has to be real")
	_shape(t)
	_play(t)
	_menu(t)
	_real_input(t)
	_prompts(t, cfg)


static func _pad() -> Array:
	var p := PadInput.new()
	var got: Array = []
	p.sink = func(e: InputEvent) -> void: got.append(e)
	return [p, got]


static func _st(buttons := {}, axes := {}) -> Dictionary:
	return {"buttons": buttons, "axes": axes}


static func _keys(got: Array) -> Array:
	var out: Array = []
	for e in got:
		if e is InputEventKey:
			out.append(("+" if e.pressed else "-") + OS.get_keycode_string(e.keycode))
		elif e is InputEventMouseButton:
			out.append(("+" if e.pressed else "-") + "mouse%d" % int(e.button_index))
	return out


static func _shape(t) -> void:
	t.check(PadInput.shape(Vector2(0.15, 0.0), 0.2, 1.0) == Vector2.ZERO, "a stick inside the dead zone gives nothing")
	t.check(is_equal_approx(PadInput.shape(Vector2(0.0, -1.0), 0.2, 2.0).length(), 1.0), "a stick at full tilt gives full length")
	var half := PadInput.shape(Vector2(0.6, 0.0), 0.2, 1.0).x
	t.check(is_equal_approx(half, 0.5), "halfway past the dead zone gives half (%.3f)" % half)
	t.check(PadInput.shape(Vector2(0.6, 0.0), 0.2, 2.0).x < half, "the look curve is finer near the middle")
	t.check(PadInput.with_stick(Vector2(1, 0)) == Vector2(1, 0), "walking keys win over the stick")


static func _play(t) -> void:
	var pg := _pad()
	var p: PadInput = pg[0]
	var got: Array = pg[1]
	var dt := 1.0 / 60.0
	# X is E, held as long as X is: hold E works (pick up, pump bellows, make camp).
	p.step(_st({"x": true}), dt, true)
	p.step(_st({"x": true}), dt, true)
	t.check(_keys(got) == ["+E"], "X down sends E down once, however long it is held %s" % str(_keys(got)))
	got.clear()
	p.step(_st({"x": false}), dt, true)
	t.check(_keys(got) == ["-E"], "X up sends E up %s" % str(_keys(got)))
	got.clear()
	# Right trigger is the left button, pressed past 0.5 and let go below 0.35.
	p.step(_st({}, {"rt": 0.6}), dt, true)
	p.step(_st({}, {"rt": 0.4}), dt, true)
	t.check(_keys(got) == ["+mouse1"], "the right trigger holds the left button down between its thresholds %s" % str(_keys(got)))
	got.clear()
	p.step(_st({}, {"rt": 0.3}), dt, true)
	t.check(_keys(got) == ["-mouse1"], "the right trigger lets go below its lower threshold %s" % str(_keys(got)))
	got.clear()
	# LB is a wheel notch: the previous hotbar slot.
	p.step(_st({"lb": true}), dt, true)
	p.step(_st({"lb": false}), dt, true)
	t.check(_keys(got) == ["+mouse4", "-mouse4"], "LB is one wheel notch up %s" % str(_keys(got)))
	got.clear()
	# Back alone is G (the field guide) on its release; Back + A is Z (sleep), not G.
	p.step(_st({"back": true}), dt, true)
	t.check(got.is_empty(), "the layer button sends nothing while held")
	p.step(_st({"back": false}), dt, true)
	t.check(_keys(got) == ["+G", "-G"], "a tap of the layer button is G %s" % str(_keys(got)))
	got.clear()
	p.step(_st({"back": true}), dt, true)
	p.step(_st({"back": true, "a": true}), dt, true)
	p.step(_st({"back": false, "a": true}), dt, true)
	p.step(_st({"a": false}), dt, true)
	t.check(_keys(got) == ["+Z", "-Z"], "layer + A is Z, released as Z after the layer is let go, and no G %s" % str(_keys(got)))
	got.clear()
	p.step(_st({"a": true}), dt, true)
	p.step(_st({"a": false}), dt, true)
	t.check(_keys(got) == ["+Space", "-Space"], "A alone is Space again %s" % str(_keys(got)))
	got.clear()
	# Layer + LT is Shift+right click (Block, 2026-12-26: right click picks up, Shift+right click places): Shift goes down first and comes up last.
	p.step(_st({"back": true}), dt, true)
	p.step(_st({"back": true}, {"lt": 0.6}), dt, true)
	p.step(_st({"back": true}, {"lt": 0.2}), dt, true)
	p.step(_st({"back": false}), dt, true)
	t.check(_keys(got) == ["+Shift", "+mouse2", "-mouse2", "-Shift"], "layer + LT is Shift+right click, Shift down first and up last %s" % str(_keys(got)))
	got.clear()
	p.step(_st({}, {"lt": 0.6}), dt, true)
	p.step(_st({}, {"lt": 0.2}), dt, true)
	t.check(_keys(got) == ["+mouse2", "-mouse2"], "LT alone is a plain right click (picks up) %s" % str(_keys(got)))
	got.clear()
	# The right stick looks: mouse motion that turns look_rad_s a second at full tilt.
	p.step(_st({}, {"rx": 1.0}), dt, true)
	var m: InputEventMouseMotion = got[0] if got.size() == 1 and got[0] is InputEventMouseMotion else null
	var want := float(p.cfg["look_rad_s"]) * dt / (Player.MOUSE_SENS * GameSettings.mouse_scale())
	t.check(m != null and is_equal_approx(m.relative.x, want) and m.relative.y == 0.0,
		"the right stick at full tilt turns as far as %.1f px of mouse (%s)" % [want, str(m.relative) if m != null else "none"])
	got.clear()
	# R3 toggles sneak (Block, question 83402): a click holds Ctrl, the next lets go.
	p.step(_st({"r3": true}), dt, true)
	p.step(_st({"r3": false}), dt, true)
	p.step(_st({"r3": false}), dt, true)
	t.check(_keys(got) == ["+Ctrl"], "a click of R3 holds Ctrl down after the stick is let go %s" % str(_keys(got)))
	p.step(_st({"r3": true}), dt, true)
	p.step(_st({"r3": false}), dt, true)
	t.check(_keys(got) == ["+Ctrl", "-Ctrl"], "the next click of R3 lets Ctrl go %s" % str(_keys(got)))
	got.clear()
	# L3 toggles sprint until you stop: Shift goes up when the left stick comes back.
	p.step(_st({"l3": true}, {"ly": -1.0}), dt, true)
	p.step(_st({"l3": false}, {"ly": -1.0}), dt, true)
	p.step(_st({}, {"ly": -0.8}), dt, true)
	t.check(_keys(got) == ["+Shift"], "a click of L3 while walking holds Shift as long as you walk %s" % str(_keys(got)))
	p.step(_st({}, {"ly": -0.1}), dt, true)
	t.check(_keys(got) == ["+Shift", "-Shift"], "sprint lets go when the left stick comes back to the middle %s" % str(_keys(got)))
	got.clear()
	# Clicked while standing still it stays down (Shift+E off a pile), until the next click or the end of a walk.
	p.step(_st({"l3": true}), dt, true)
	p.step(_st({"l3": false}), dt, true)
	p.step(_st({}), dt, true)
	t.check(_keys(got) == ["+Shift"], "a click of L3 standing still holds Shift %s" % str(_keys(got)))
	p.step(_st({"l3": true}), dt, true)
	p.step(_st({"l3": false}), dt, true)
	t.check(_keys(got) == ["+Shift", "-Shift"], "and the next click lets it go %s" % str(_keys(got)))
	got.clear()
	# Sneaking by R3, B sets down one thing; View and D-pad down is Ctrl+Q, the whole stack.
	p.step(_st({"r3": true}), dt, true)
	p.step(_st({"r3": false}), dt, true)
	p.step(_st({"b": true}), dt, true)
	p.step(_st({"b": false}), dt, true)
	var q: InputEventKey = got[1] if got.size() == 3 else null
	t.check(q != null and q.keycode == KEY_Q and not q.ctrl_pressed, "B while sneaking is Q alone, not Ctrl+Q %s" % str(_keys(got)))
	got.clear()
	p.step(_st({"back": true}), dt, true)
	p.step(_st({"back": true, "dpad_down": true}), dt, true)
	p.step(_st({"back": true, "dpad_down": false}), dt, true)
	p.step(_st({"back": false}), dt, true)
	q = got[1] if got.size() > 1 else null
	t.check(_keys(got) == ["+Ctrl", "+Q", "-Q"] and q.ctrl_pressed, "View and D-pad down is Ctrl+Q, and the sneaking goes on %s" % str(_keys(got)))
	p.step(_st({"r3": true}), dt, true)
	p.step(_st({"r3": false}), dt, true)
	got.clear()
	# A toggle lets go when a menu opens, so Shift or Ctrl don't change clicks there.
	p.step(_st({"r3": true}), dt, true)
	p.step(_st({"r3": false}), dt, false)
	t.check(_keys(got) == ["+Ctrl", "-Ctrl"], "a held sneak toggle lets go when a menu opens %s" % str(_keys(got)))
	got.clear()
	# Let go of all (a pad unplugged): held keys come up, no stray G.
	p.step(_st({"l3": true, "back": true}, {"ly": -1.0}), dt, true)
	p.release_all()
	t.check(_keys(got) == ["+Shift", "-Shift"], "unplugging lets Shift up and sends no G %s" % str(_keys(got)))
	p.free()


static func _menu(t) -> void:
	var pg := _pad()
	var p: PadInput = pg[0]
	var got: Array = pg[1]
	var dt := 1.0 / 60.0
	p.test_cursor = Vector2(800, 450)
	for i in 30:
		p.step(_st({}, {"lx": 1.0}), dt, false)
	t.check(p.test_cursor.x > 1000.0 and is_equal_approx(p.test_cursor.y, 450.0), "the left stick moves the menu cursor right (%s)" % str(p.test_cursor))
	for i in 200:
		p.step(_st({}, {"lx": 1.0}), dt, false)
	t.check(p.test_cursor.x <= p.test_screen.x - 1.0, "the cursor stops at the screen's edge (%s)" % str(p.test_cursor))
	t.check(got.is_empty(), "moving the cursor sends no clicks")
	p.step(_st({"a": true}), dt, false)
	p.step(_st({"a": false}), dt, false)
	var click: InputEventMouseButton = got[0] if not got.is_empty() and got[0] is InputEventMouseButton else null
	t.check(_keys(got) == ["+mouse1", "-mouse1"] and click != null and click.position == p.test_cursor,
		"A clicks at the cursor %s" % str(_keys(got)))
	got.clear()
	p.step(_st({"dpad_down": true}), dt, false)
	p.step(_st({"dpad_down": false}), dt, false)
	p.step(_st({"a": true}), dt, false)
	p.step(_st({"a": false}), dt, false)
	t.check(_keys(got) == ["+Down", "-Down", "+Enter", "-Enter"], "the D-pad is the arrow keys, and A after it is Enter %s" % str(_keys(got)))
	# Godot's ui_down and ui_accept match only keys from the keyboard's device:
	# with the pad's own id the menus never moved or pressed (Block's pad test).
	var down: InputEvent = got[0] if not got.is_empty() else null
	var enter: InputEvent = got[2] if got.size() > 2 else null
	t.check(down != null and down.is_action_pressed("ui_down") and enter != null and enter.is_action_pressed("ui_accept"),
		"the D-pad's arrow and A's Enter are Godot's ui_down and ui_accept, so menu buttons move and press")
	got.clear()
	p.step(_st({}, {"lx": -1.0}), dt, false)
	p.step(_st({"a": true}), dt, false)
	p.step(_st({"a": false}), dt, false)
	t.check(_keys(got) == ["+mouse1", "-mouse1"], "A clicks again once the stick moves the cursor %s" % str(_keys(got)))
	got.clear()
	p.step(_st({"b": true}), dt, false)
	p.step(_st({"b": false}), dt, false)
	t.check(_keys(got) == ["+Escape", "-Escape"], "B backs out of a menu as Esc %s" % str(_keys(got)))
	got.clear()
	for i in 30:
		p.step(_st({}, {"ry": -1.0}), dt, false)
	var ups := _keys(got).count("+mouse4")
	t.check(ups >= 4 and _keys(got).count("+mouse5") == 0, "the right stick pushed up scrolls up in menus (%d notches in half a second)" % ups)
	# A bigger HUD (UiScale's content scale) scales the view: the click is sent
	# in window pixels, under the cursor, not up and left of it.
	got.clear()
	p.test_window = Transform2D.IDENTITY.scaled(Vector2(4.0 / 3.0, 4.0 / 3.0))
	p.step(_st({}, {"lx": -1.0}), dt, false)
	p.step(_st({"a": true}), dt, false)
	p.step(_st({"a": false}), dt, false)
	click = got[0] if not got.is_empty() and got[0] is InputEventMouseButton else null
	t.check(click != null and click.position.is_equal_approx(p.test_cursor * 4.0 / 3.0),
		"with the HUD at 133%% A clicks at the cursor in window pixels (%s for %s)" % [str(click.position if click != null else null), str(p.test_cursor)])
	p.free()
	_focus(t)


## With nothing focused, the D-pad first focuses the button nearest the cursor.
static func _focus(t) -> void:
	var root := Control.new()
	root.size = Vector2(1600, 900)
	var a := Button.new()
	a.position = Vector2(100, 100)
	a.size = Vector2(200, 40)
	var b := Button.new()
	b.position = Vector2(100, 300)
	b.size = Vector2(200, 40)
	var hidden := Button.new()
	hidden.position = Vector2(700, 700)
	hidden.size = Vector2(200, 40)
	hidden.visible = false
	var off := Button.new()
	off.position = Vector2(1000, 100)
	off.size = Vector2(200, 40)
	off.disabled = true
	var world := Node3D.new()
	for c in [a, b, hidden, off, world]:
		root.add_child(c)
	t.root.add_child(root)   # is_visible_in_tree is false outside a tree
	t.check(PadInput.focus_target(root, Vector2(150, 320)) == b, "the D-pad focuses the button under the cursor")
	t.check(PadInput.focus_target(root, Vector2(150, 150)) == a, "or the nearest one")
	t.check(PadInput.focus_target(root, Vector2(800, 710)) != hidden and PadInput.focus_target(root, Vector2(1100, 120)) != off,
		"never a hidden or greyed-out button")
	root.free()


## Through Godot's own Input: the key really reads as held, then not. F13,
## which the game doesn't use, so the test player does nothing with it.
static func _real_input(t) -> void:
	var p := PadInput.new()
	(p.cfg["play"] as Dictionary)["x"] = "F13"
	var dt := 1.0 / 60.0
	p.step(_st({"x": true}), dt, true)
	Input.flush_buffered_events()
	var held := Input.is_key_pressed(KEY_F13)
	p.step(_st({"x": false}), dt, true)
	Input.flush_buffered_events()
	t.check(held and not Input.is_key_pressed(KEY_F13), "a pad button held reads as its key held in Input.is_key_pressed, and not after")
	p.free()


## Button prompts (PadPrompts; Block, question 83401): keys named and drawn
## as the pad's buttons while the pad is in use, following the pad's style.
static func _prompts(t, cfg: Dictionary) -> void:
	var keys := PadPrompts.key_map(cfg)
	t.check(keys.get("E") == ["", "x"] and keys.get("Z") == ["back", "a"] and keys.get("Shift") == ["", "l3"] and keys.get("mouse_right") == ["", "lt"],
		"the prompts read which pad button sends each key from data/controls.json, chords and toggles too")
	t.check(PadPrompts.parts("Hold LMB", keys) == [{"text": "Hold"}, {"button": "rt"}], "Hold LMB is Hold and the right trigger")
	t.check(PadPrompts.parts("Shift+RMB", keys) == [{"button": "back"}, {"text": "+"}, {"button": "lt"}], "Shift+RMB is View and the left trigger, the chord the layout sends")
	t.check(PadPrompts.parts("Shift+E", keys) == [{"button": "l3"}, {"text": "+"}, {"button": "x"}], "a chord no button sends whole is its parts: Shift+E is the left stick click and X")
	t.check(PadPrompts.parts("Hold RMB", keys) == [{"text": "Hold"}, {"button": "lt"}], "Hold RMB is Hold and the left trigger")
	for pair in [
			["2/9  H skips", "2/9  View + B skips"],
			["Z gets you up. It is 20 C is it not.", "View + A gets you up. It is 20 C is it not."],
			["Walk with WASD.", "Walk with the left stick."],
			["Hold right click to eat.", "Hold LT to eat."],
			["Then hold the left mouse button on it, holding left click longer.", "Then hold RT on it, holding RT longer."],
			["Right click picks it up; Shift+right-click a stick to lay it.", "LT picks it up; press View + LT a stick to lay it."],
			["A right click works too.", "A press of LT works too."]]:
		var out := PadPrompts.words_for(str(pair[0]), keys, "xbox")
		t.check(out == str(pair[1]), "'%s' reads '%s' (%s)" % [pair[0], pair[1], out])
	t.check(PadPrompts.parts("F2", keys).is_empty(), "a key no pad button sends stays a key")
	t.check(keys.get("F1") == ["back", "start"], "View and Menu together open the F1 list")
	var said := PadPrompts.words_for("Aim at water and press E. Right-click a stick down, then Tab opens the basket (Z).", keys, "xbox")
	t.check(said == "Aim at water and press X. Press LT a stick down, then Y opens the basket (View + A).", "hint text names the Xbox buttons: %s" % said)
	said = PadPrompts.words_for("Hold E to take it up. I think so.", keys, "ps")
	t.check(said == "Hold Square to take it up. I think so.", "and the PlayStation ones, leaving other capital letters alone: %s" % said)
	t.check(PadPrompts.style_of("PS5 Controller") == "ps" and PadPrompts.style_of("DualSense Wireless Controller") == "ps"
		and PadPrompts.style_of("Xbox Series Controller") == "xbox" and PadPrompts.style_of("Steam Virtual Gamepad") == "xbox",
		"PlayStation pads get PlayStation pictures, Xbox pads and Steam Input's pad Xbox ones")
	var missing: Array[String] = []
	for st in ["xbox", "ps"]:
		for b in (PadPrompts.NAMES[st] as Dictionary).keys() + ["lstick", "rstick"]:
			if PadPrompts.texture(str(b), st) == null:
				missing.append("%s_%s" % [st, b])
	t.check(missing.is_empty(), "every pad button has its picture in assets/ui/pad/ %s" % str(missing))
	PadPrompts.publish(false, "xbox", cfg)
	t.check(PadPrompts.words("press E") == "press E", "with the keyboard in use the text keeps its keys")
	PadPrompts.publish(true, "xbox", cfg)
	var b := PadPrompts.badge("Hold E", 12, true)
	var pics := 0
	if b != null:
		for c in b.get_children():
			pics += 1 if c is TextureRect else 0
	t.check(b != null and pics == 1 and PadPrompts.words("press E") == "press X", "with the pad in use the target box gets the button picture, and text its name")
	if b != null:
		b.free()
	# A real key press hands the prompts back to the keyboard; the pad's own don't.
	var pg := _pad()
	var p: PadInput = pg[0]
	var got: Array = pg[1]
	p._set_pad_last(true)
	p._send("E", true)
	var sent: InputEvent = got[0] if not got.is_empty() else InputEventKey.new()
	p._input(sent)
	var still := PadPrompts.active()
	var k := InputEventKey.new()
	k.keycode = KEY_E
	k.pressed = true
	p._input(k)
	t.check(still and not PadPrompts.active(), "a key the pad sent keeps the pad's prompts, a key typed brings the keyboard's back")
	p.free()
	PadPrompts.publish(false, "xbox", cfg)
