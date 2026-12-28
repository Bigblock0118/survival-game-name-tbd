extends RefCounted
## Smoke check for changeable keys (KeyBinds, KeysTab; Block, 2026-12-28):
## the defaults, changing and swapping, what is refused, the settings file,
## the words on hints and badges, the gamepad following a moved key, the
## Options tab, and that no script in play reads a key past KeyBinds.
## Run from smoke_test.gd with `t` = the smoke test. Never touches the
## player's settings file (persist = false) and puts the keys back at the end.

## Scripts that read fixed keys: menus' Esc, Enter and arrows, the guide's own
## search keys, the map's page keys, and the numbers on the emote wheel.
const FIXED_READS := {
	"res://scripts/main.gd": ["KEY_ESCAPE", "KEY_F1", "KEY_F2", "KEY_F3", "KEY_F5", "KEY_F6", "KEY_F8", "KEY_F9", "KEY_F10"],
	"res://scripts/player/spectator.gd": ["KEY_F6"],
	"res://scripts/ui/emote_wheel.gd": ["KEY_1", "KEY_9", "KEY_ESCAPE"],
}
const PLAY := ["res://scripts/main.gd", "res://scripts/player/player.gd", "res://scripts/player/spectator.gd", "res://scripts/ui/emote_wheel.gd",
	"res://scripts/ui/trade_panel.gd", "res://scripts/ui/woodpile_panel.gd"]


static func run(t) -> void:
	print("-- changeable keys (KeyBinds)")
	var before: Dictionary = KeyBinds._binds().duplicate()
	KeyBinds.reset(false)
	_defaults(t)
	_change(t)
	_file(t)
	_text(t)
	_pad(t)
	_tab(t)
	_reads(t)
	Engine.set_meta(KeyBinds.META, before)
	KeyBinds._changed(false)


static func _key(c: Key, down := true) -> InputEventKey:
	var k := InputEventKey.new()
	k.keycode = c
	k.pressed = down
	return k


static func _button(b: MouseButton) -> InputEventMouseButton:
	var m := InputEventMouseButton.new()
	m.button_index = b
	m.pressed = true
	return m


static func _defaults(t) -> void:
	var seen := {}
	for a in KeyBinds.ACTIONS:
		seen[int(a[3])] = a[0]
	t.check(seen.size() == KeyBinds.ACTIONS.size(), "every action starts on a key of its own")
	t.check(not KeyBinds.any_moved() and KeyBinds.action(_key(KEY_E)) == "use" and KeyBinds.hotbar_slot(_key(KEY_3)) == 2
		and KeyBinds.action(_key(KEY_J)) == "" and KeyBinds.hotbar_slot(_key(KEY_E)) == -1, "the default keys do what they always did")
	t.check(KeyBinds.action_or_key(_key(KEY_ESCAPE)) == KEY_ESCAPE and KeyBinds.action_or_key(_key(KEY_G)) == "guide", "a fixed key stays a key, an action's key is its action")
	var echo := _key(KEY_E)
	echo.echo = true
	t.check(KeyBinds.is_press(_key(KEY_E)) and not KeyBinds.is_press(echo) and not KeyBinds.is_press(_key(KEY_E, false))
		and KeyBinds.is_press(_button(MOUSE_BUTTON_XBUTTON1)) and not KeyBinds.is_press(_button(MOUSE_BUTTON_LEFT)) and not KeyBinds.is_press(_button(MOUSE_BUTTON_WHEEL_UP)),
		"a press is a key or an extra mouse button going down, not a repeat, a release, a click or the wheel turning")


static func _change(t) -> void:
	var r := KeyBinds.bind("use", KEY_J, false)
	t.check(r["ok"] and r["swapped"] == "" and KeyBinds.action(_key(KEY_J)) == "use" and KeyBinds.action(_key(KEY_E)) == "", "a free key takes the action, and the old key does nothing")
	r = KeyBinds.bind("use", KEY_F, false)
	t.check(r["ok"] and r["swapped"] == "offhand" and KeyBinds.code("offhand") == KEY_J and KeyBinds.action(_key(KEY_F)) == "use", "a key in use swaps with the one it takes the place of")
	r = KeyBinds.bind("map", -MOUSE_BUTTON_XBUTTON1, false)
	t.check(r["ok"] and KeyBinds.action(_button(MOUSE_BUTTON_XBUTTON1)) == "map" and KeyBinds.shown("map") == "Mouse 4", "a side button of the mouse can be a key")
	t.check(KeyBinds.refusal("use", KEY_ESCAPE) != "" and KeyBinds.refusal("use", KEY_F5) != "" and KeyBinds.refusal("use", KEY_ENTER) != ""
		and KeyBinds.refusal("use", -MOUSE_BUTTON_LEFT) != "", "Esc, Enter, the F keys and a click can't be taken")
	t.check(KeyBinds.refusal("drop", KEY_CTRL) != "" and KeyBinds.refusal("jump", KEY_CTRL) == "", "Ctrl and Shift are for moving only: on Q's action Ctrl would drop everything")
	t.check(KeyBinds.refusal("sprint", KEY_Q) != "" and KeyBinds.code("drop") == KEY_Q, "and a swap can't leave them there either")
	KeyBinds.reset(false)
	t.check(not KeyBinds.any_moved(), "reset puts every key back")


static func _file(t) -> void:
	KeyBinds.bind("use", KEY_F, false)
	KeyBinds.bind("map", -MOUSE_BUTTON_XBUTTON2, false)
	var want: Dictionary = KeyBinds._binds().duplicate()
	var cf := ConfigFile.new()
	cf.set_value("sound", "master", 40)
	cf.set_value(KeyBinds.SECTION, "guide", "J")   # an older change since undone
	KeyBinds.write(cf)
	t.check(cf.get_section_keys(KeyBinds.SECTION).size() == 3 and cf.get_value("sound", "master") == 40, "only changed keys are written, and the other settings are left alone")
	t.check(KeyBinds.read(cf) == want, "and they read back the same")
	cf.set_value(KeyBinds.SECTION, "drop", "Escape")
	cf.set_value(KeyBinds.SECTION, "work", "NoSuchKey")
	cf.set_value(KeyBinds.SECTION, "sleep", "I")   # inspect's default
	var got := KeyBinds.read(cf)
	t.check(got["drop"] == KEY_Q and got["work"] == KEY_R, "a line that makes no sense leaves the default")
	t.check(got["sleep"] == KEY_I and got["inspect"] == KeyBinds.NONE, "a key named twice stays with the player's choice")
	KeyBinds.reset(false)


static func _text(t) -> void:
	var s := "Lay it down, press E on it (E does too). Tab opens, Shift+R mirrors, WASD walk."
	t.check(KeyBinds.words(s) == s and KeyBinds.badge("Hold E") == "Hold E", "with no key changed every text stays as written")
	KeyBinds.bind("use", KEY_F, false)       # E and F swap
	KeyBinds.bind("inventory", KEY_U, false)
	KeyBinds.bind("work", KEY_P, false)
	KeyBinds.bind("forward", KEY_UP, false)
	t.check(KeyBinds.words(s) == "Lay it down, press F on it (F does too). U opens, Shift+P mirrors, Up/A/S/D walk.", "moved keys read as the player's: %s" % KeyBinds.words(s))
	t.check(KeyBinds.words("Swap it to the off-hand (F), then press E.") == "Swap it to the off-hand (E), then press F.", "swapped keys don't swap back")
	t.check(KeyBinds.badge("E") == "F" and KeyBinds.badge("Hold E") == "Hold F" and KeyBinds.badge("Shift+E") == "Shift+F" and KeyBinds.badge("W / S") == "Up / S" and KeyBinds.badge("LMB") == "LMB",
		"and so do the key badges")
	KeyBinds.bind("inspect", KEY_K, false)
	KeyBinds.bind("left", KEY_J, false)
	KeyBinds.bind("pitch", KEY_N, false)
	KeyBinds.bind("fly", KEY_Y, false)
	for keep in ["I am cold. A fire would help.", "Two poles in a V, and it is 20 C out (-3°C).", "Ctrl+F searches, Ctrl+V pastes.", "Shift+right-click lays it down (Shift: the whole stack)."]:
		t.check(KeyBinds.words(keep) == keep, "not a key: %s" % KeyBinds.words(keep))
	t.check(KeyBinds.words("Press I at a tree. (C: back to normal)") == "Press K at a tree. (N: back to normal)", "the same letters where they are keys")
	KeyBinds.bind("sprint", KEY_ALT, false)
	t.check(KeyBinds.words("Shift sprint, Shift+E a stack") == "Alt sprint, Shift+F a stack", "Shift for sprinting moves, Shift with another key stays")
	var l := Label.new()
	KeyBinds.label(l, "G field guide")
	KeyBinds.bind("guide", KEY_L, false)
	t.root.add_child(l)
	KeyBinds.refresh(t)
	t.check(l.text == "L field guide" and l.is_in_group(KeyBinds.GROUP), "a label already on the screen follows a change")
	l.free()
	t.check(PadPrompts.active() or PadPrompts.words("Press E") == "Press F", "messages, hints and tips go through the same words")
	var card := StepCard.new()
	var step := {"title": "Knap it", "keys": [["RMB", "lay it down"], ["E", "choose what to make"], ["Hold LMB", "knap it"]]}
	card.show_step("2. Press E on it.", step, 2, 6, "")
	KeyBinds.bind("hint", KEY_O, false)   # while the card is up
	card.show_step("2. Press E on it.", step, 2, 6, "")
	t.check(PadPrompts.active() or card.all_text() == "Knap it\n2/6  O skips\nRight-click\nlay it down\nF\nchoose what to make\nHold left click\nknap it\nPress F on it.",
		"the start step card shows the player's keys: %s" % card.all_text().replace("\n", " | "))
	card.free()
	var ip := InventoryPanel.new()
	ip.persist_goals = false
	ip.goals = ProgressGoals.new()
	t.root.add_child(ip)
	ip.setup(t.authority, null)
	var said := []
	for lab in ip.find_children("*", "Label", true, false):
		said.append((lab as Label).text)
	said = said.filter(func(x: String) -> bool: return x.contains("closes") or x.begins_with("Off-hand"))
	t.check(said.size() == 2 and str(said).contains("U / Esc closes") and str(said).contains("Off-hand (E)")
		and ip._board.tooltip_text.contains("Up and S paddle, J and D turn"), "the inventory's help lines name the player's keys: %s" % str(said))
	KeyBinds.bind("inventory", KEY_M, false)   # changed after the panel was built
	KeyBinds.refresh(t)
	ip.visible = true
	(ip.get_node("InventoryPad") as InventoryPad)._process(0.0)
	t.check(PadPrompts.active() or ip._hint.text.ends_with("M / Esc closes"), "and follow a key changed later: %s" % ip._hint.text.right(20))
	ip.free()
	KeyBinds.reset(false)


static func _pad(t) -> void:
	var p := PadInput.new()
	var got: Array = []
	p.sink = func(e: InputEvent) -> void: got.append(e)
	KeyBinds.bind("use", KEY_F, false)
	KeyBinds.bind("sprint", KEY_ALT, false)
	KeyBinds.bind("map", -MOUSE_BUTTON_XBUTTON1, false)
	p._send("E", true)
	KeyBinds.bind("use", KEY_J, false)   # changed while the button is down
	p._send("E", false)
	t.check(got.size() == 2 and got[0].keycode == KEY_F and got[0].pressed and got[1].keycode == KEY_F and not got[1].pressed,
		"the pad's E button sends the key E's action is on, and lets go of the same one")
	got.clear()
	p._send("Shift", true)
	p._send("Shift", false)
	p._send("Shift+mouse_right", true)
	t.check(got.size() == 4 and got[0].keycode == KEY_ALT and got[2].keycode == KEY_SHIFT and got[3] is InputEventMouseButton, "sprint follows its key, Shift with a click stays Shift")
	got.clear()
	p._send("M", true)
	p._send("Up", true)
	t.check(got.size() == 2 and KeyBinds.action(got[0]) == "map" and got[1].keycode == KEY_UP, "an action moved to a mouse button is reached too, and the arrows are left alone")
	p.free()
	KeyBinds.reset(false)


static func _tab(t) -> void:
	var o := OptionsPanel.new()
	o.persist = false
	t.root.add_child(o)
	o.visible = true
	var k := o.keys
	var said: Array = []
	o.changed.connect(func(section: String, _key: String) -> void: said.append(section))
	t.check(k != null and not k.persist and k.button("use").text == "E" and k.button("hotbar_9").text == "9", "Options has a Keys tab with every action's key")
	k.button("use").pressed.emit()
	t.check(k.waiting == "use" and k.button("use").text == KeysTab.WAITING, "a click on a key waits for the new one")
	t.check(k.take(_key(KEY_ESCAPE)) and k.waiting == "" and KeyBinds.code("use") == KEY_E, "Esc leaves it as it was")
	k.wait_for("use")
	t.check(k.take(_key(KEY_F5)) and k.waiting == "use" and k.note().contains("F5"), "a key that can't be used says why and goes on waiting")
	t.check(k.take(_key(KEY_Q)) and k.waiting == "" and k.button("use").text == "Q" and k.button("drop").text == "E" and said == ["keys"], "the new key goes on, and the swap shows")
	t.check(k.note().contains("Set down"), "with a line saying what swapped: %s" % k.note())
	k.wait_for("use")
	t.check(not k.take(_button(MOUSE_BUTTON_LEFT)) and k.waiting == "", "a click ends the wait and goes on to what it hit")
	k.reset_keys()
	t.check(k.button("use").text == "E" and not KeyBinds.any_moved(), "Reset keys puts them back")
	o.free()


## A key read straight from the keyboard would ignore what the player chose.
static func _reads(t) -> void:
	var re := RegEx.create_from_string("\\bKEY_[A-Z0-9]+\\b")
	for path in PLAY:
		var stray := PackedStringArray()
		for line in FileAccess.get_file_as_string(path).split("\n"):
			for m in re.search_all(line.get_slice("#", 0)):
				var k := m.get_string(0)
				if not k in FIXED_READS.get(path, []) and not (k in ["KEY_SHIFT", "KEY_CTRL"] and line.contains("is_key_pressed")):
					stray.append(line.strip_edges())
		t.check(stray.is_empty(), "%s asks KeyBinds for its keys %s" % [path.get_file(), str(stray)])
