class_name PadInput
extends Node
## Gamepad support, stage 1 (asked for by Block, 2026-12-24;
## docs/design/controller.md, docs/roadmap/controller-support.md).
##
## The game reads keys and mouse buttons directly in about 130 places, and
## many of them care how long a key is held (hold E, hold the left button,
## hold R, hold B) or whether Shift or Ctrl is down. Rather than change every
## one, this node turns the pad into those same keys and mouse buttons: a pad
## button sends the key's press when it goes down and its release when it comes
## up, through Input.parse_input_event, so Input.is_key_pressed and every
## event handler see it as if typed. The layout is in data/controls.json.
##
## While playing (mouse captured) the left stick walks (read by the player as
## an analog vector, `move_vector`) and the right stick looks (sent as mouse
## motion, so the emote wheel and craft list follow it too). In menus (cursor
## shown) the left stick moves the cursor, the right stick scrolls and the
## D-pad sends the arrow keys. Raw pad events are kept from the GUI, so the
## D-pad doesn't move focus twice.
##
## Stage 3 (Block, 2026-12-28): a tap of LB or RB steps the hotbar as before
## and holding it opens the hotbar wheel (HotbarWheel), pointed with the right
## stick; in an open inventory the D-pad jumps the cursor from slot to slot
## (InventoryPad), so A, X and the hover details work where it lands.
##
## Steam Input shows any controller to the game as an Xbox-style pad, so this
## also works through Steam with no Steam code.

const PATH := "res://data/controls.json"
const META_DEVICE := "pad_device"   # Engine meta: the pad last used, for move_vector()
const META_DEAD_ZONE := "pad_dead_zone"
## The device id on mouse events made here, so they aren't taken for the
## mouse. Keys keep the keyboard's id (InputEvent.DEVICE_ID_KEYBOARD): Godot's
## ui_accept, ui_up and the rest match only that, so with any other id Enter
## and the arrows never pressed or moved between a menu's buttons (Block's pad
## test, 2026-12-25). Keys made here are known by `_own` instead.
const SYNTH_DEVICE := 7101
const META_SENT := "from_pad"   # on the keys made here, so the player can tell (HoldToggle)
## How many keys sent recently are remembered as made here.
const OWN_KEEP := 64

const BUTTONS := {
	"a": JOY_BUTTON_A, "b": JOY_BUTTON_B, "x": JOY_BUTTON_X, "y": JOY_BUTTON_Y,
	"lb": JOY_BUTTON_LEFT_SHOULDER, "rb": JOY_BUTTON_RIGHT_SHOULDER,
	"l3": JOY_BUTTON_LEFT_STICK, "r3": JOY_BUTTON_RIGHT_STICK,
	"back": JOY_BUTTON_BACK, "start": JOY_BUTTON_START,
	"dpad_up": JOY_BUTTON_DPAD_UP, "dpad_down": JOY_BUTTON_DPAD_DOWN,
	"dpad_left": JOY_BUTTON_DPAD_LEFT, "dpad_right": JOY_BUTTON_DPAD_RIGHT,
}
const TRIGGERS := {"lt": JOY_AXIS_TRIGGER_LEFT, "rt": JOY_AXIS_TRIGGER_RIGHT}
const MOUSE := {"mouse_left": MOUSE_BUTTON_LEFT, "mouse_right": MOUSE_BUTTON_RIGHT, "mouse_middle": MOUSE_BUTTON_MIDDLE}
const WHEEL := {"wheel_up": MOUSE_BUTTON_WHEEL_UP, "wheel_down": MOUSE_BUTTON_WHEEL_DOWN}
const CLICK_OR_ENTER := "click_or_enter"
## "toggle:KEY": a click holds the key down, the next click lets it go.
## "toggle_sprint:KEY": the same, and it also lets go once the left stick is
## back in the middle after a walk (sprint until you stop; Block, question
## 83402). Clicked while standing still it stays down until the next click or
## the end of a walk, so Shift with another button works standing too.
const TOGGLE := "toggle:"
const TOGGLE_SPRINT := "toggle_sprint:"
const TABLES := ["play", "play_layer", "menu"]
const DPAD := {"dpad_up": Vector2.UP, "dpad_down": Vector2.DOWN, "dpad_left": Vector2.LEFT, "dpad_right": Vector2.RIGHT}

var cfg: Dictionary = {}
## Where made events go: Input.parse_input_event, or a test's list.
var sink: Callable
var device := -1
## The screen size and cursor used when not in a tree (tests).
var test_screen := Vector2(1600, 900)
var test_cursor := Vector2(800, 450)
## The view-to-window transform used when not in a tree (tests): the HUD size.
var test_window := Transform2D.IDENTITY
## The hotbar wheel and the open panel that takes the D-pad are found by their
## groups; a test with no tree hands them in here.
var test_wheel: HotbarWheel
var test_panel: InventoryPad

var _down := {}        # pad button name -> was it down last step
var _held := {}        # pad button name -> the binding its press sent
var _trig := {"lt": false, "rt": false}
var _layer_down := false
var _layer_used := false
var _dpad_last := false   # the D-pad was used since the stick last moved the cursor
var _cursor := Vector2(-1, -1)
var _cursor_set := Vector2(-INF, -INF)
var _scroll := 0.0
var _toggled := {}     # key name held down by a toggle -> true for toggle_sprint
var _walked := {}      # a toggle_sprint key held down -> has the left stick been moved since
var _chord: Array = [] # the modifiers of the chord being sent ("Ctrl" of Ctrl+Q)
var _pad_last := false # the pad, not the keyboard or mouse, was used last (PadPrompts)
var _sent := {}        # key name of the layout -> the key code its press sent (KeyBinds)
var _own: Array = []   # key events sent here and not yet seen by _input
var _hold := ""        # a hotbar_wheel button held down, its tap not sent yet
var _hold_t := 0.0
var _wheel_open: HotbarWheel   # the wheel that button has open


## Adds the one PadInput under the root (kept across scene changes), unless
## it is there already. Called by the start screen and main.
static func ensure(tree: SceneTree) -> void:
	if tree == null or tree.root.has_node("PadInput"):
		return
	var p := PadInput.new()
	p.name = "PadInput"
	tree.root.add_child.call_deferred(p)


static func load_config() -> Dictionary:
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		push_error("PadInput: can't read %s" % PATH)
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


## What is wrong with a layout: unknown buttons or bindings (empty when fine).
static func check(c: Dictionary) -> Array[String]:
	var errs: Array[String] = []
	for key in ["dead_zone", "trigger_press", "trigger_release", "look_rad_s", "look_curve", "cursor_px_s", "cursor_curve", "scroll_per_s", "hotbar_hold_s"]:
		if not (c.get(key) is float or c.get(key) is int):
			errs.append("%s is missing or not a number" % key)
	if not (BUTTONS.has(str(c.get("layer_button", ""))) or TRIGGERS.has(str(c.get("layer_button", "")))):
		errs.append("layer_button %s is not a pad button" % str(c.get("layer_button", "")))
	var wheel = c.get("hotbar_wheel")
	if not wheel is Array:
		errs.append("hotbar_wheel is missing")
	else:
		for b in wheel:
			if not BUTTONS.has(str(b)):
				errs.append("hotbar_wheel: %s is not a pad button" % str(b))
	for t in TABLES:
		if not (c.get(t) is Dictionary):
			errs.append("%s table is missing" % t)
			continue
		var table: Dictionary = c[t]
		for b in table:
			if not (BUTTONS.has(b) or TRIGGERS.has(b)):
				errs.append("%s: %s is not a pad button" % [t, b])
			if not binding_ok(str(table[b])):
				errs.append("%s.%s: %s is not a key or mouse button" % [t, b, str(table[b])])
	return errs


static func binding_ok(b: String) -> bool:
	if b.begins_with(TOGGLE_SPRINT):
		b = b.substr(TOGGLE_SPRINT.length())
	elif b.begins_with(TOGGLE):
		b = b.substr(TOGGLE.length())
	if b.contains("+") and b != "+":
		# A chord: every part but the last is a key held with it, and each part has to be real.
		var bits := b.split("+")
		for i in bits.size() - 1:
			if bits[i] == "" or OS.find_keycode_from_string(bits[i]) == KEY_NONE:
				return false
		var last := bits[bits.size() - 1]
		return MOUSE.has(last) or WHEEL.has(last) or (last != "" and OS.find_keycode_from_string(last) != KEY_NONE)
	return b == "" or b == CLICK_OR_ENTER or MOUSE.has(b) or WHEEL.has(b) or OS.find_keycode_from_string(b) != KEY_NONE


## A stick past its dead zone, rescaled so it starts from zero at the edge
## of the dead zone and shaped by `curve` (1 straight, 2 finer near the middle).
static func shape(v: Vector2, dead_zone: float, curve: float) -> Vector2:
	var l := v.length()
	if l <= dead_zone or l <= 0.0:
		return Vector2.ZERO
	var m := clampf((l - dead_zone) / maxf(0.001, 1.0 - dead_zone), 0.0, 1.0)
	return v / l * pow(m, curve)


## The left stick as the player's walking input (x right, y back), length up
## to 1, or zero with no pad. Analog: a small push walks slowly.
static func move_vector() -> Vector2:
	var dev := -1
	if Engine.has_meta(META_DEVICE):
		dev = int(Engine.get_meta(META_DEVICE))
	if dev < 0:
		return Vector2.ZERO
	var dz := 0.2
	if Engine.has_meta(META_DEAD_ZONE):
		dz = float(Engine.get_meta(META_DEAD_ZONE))
	return shape(Vector2(Input.get_joy_axis(dev, JOY_AXIS_LEFT_X), Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y)), dz, 1.0)


## The keys' walking input, or the left stick's when no walking key is down.
static func with_stick(keys: Vector2) -> Vector2:
	return keys if keys != Vector2.ZERO else move_vector()


func _init() -> void:
	cfg = load_config()
	var errs := check(cfg)
	if not errs.is_empty():
		push_error("PadInput: data/controls.json: %s" % ", ".join(errs))
	sink = Input.parse_input_event
	process_mode = Node.PROCESS_MODE_ALWAYS
	Engine.set_meta(META_DEAD_ZONE, float(cfg.get("dead_zone", 0.2)))


func _ready() -> void:
	Input.joy_connection_changed.connect(_on_joy_connection)
	var pads := Input.get_connected_joypads()
	_set_device(pads[0] if not pads.is_empty() else -1)


func _exit_tree() -> void:
	release_all()
	PadPrompts.publish(false, "xbox", {})
	if Engine.has_meta(META_DEVICE):
		Engine.remove_meta(META_DEVICE)


func _on_joy_connection(dev: int, connected: bool) -> void:
	if connected and device < 0:
		_set_device(dev)
	elif not connected and dev == device:
		release_all()
		var pads := Input.get_connected_joypads()
		_set_device(pads[0] if not pads.is_empty() else -1)


func _set_device(dev: int) -> void:
	if dev != device:
		release_all()
	device = dev
	Engine.set_meta(META_DEVICE, dev)


## Raw pad events never reach the GUI or the game: the pad speaks only
## through the keys and mouse it sends. The pad used last is the one read.
func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		var used := event is InputEventJoypadButton or absf((event as InputEventJoypadMotion).axis_value) > 0.5
		if event.device != device and used:
			_set_device(event.device)
		if used:
			_set_pad_last(true)
		get_viewport().set_input_as_handled()
	elif not _is_own(event) and _pad_last and _by_hand(event):
		_set_pad_last(false)


## An event this node made: a mouse event with SYNTH_DEVICE, or one of the
## keys it sent (the same object comes back through Input).
func _is_own(event: InputEvent) -> bool:
	if event.device == SYNTH_DEVICE:
		return true
	if event is InputEventKey:
		var i := _own.find(event)
		if i >= 0:
			_own.remove_at(i)
			return true
	return false


## A key or mouse event made by a hand on the keyboard or mouse, not by this
## node: a key, a click, or the mouse moved a few pixels away from where the
## pad's cursor put it (warping the cursor makes a motion event of its own).
func _by_hand(event: InputEvent) -> bool:
	if event is InputEventKey or event is InputEventMouseButton:
		return true
	if event is InputEventMouseMotion:
		var m := event as InputEventMouseMotion
		return m.relative.length() > 3.0 and m.position.distance_to(_cursor_set) > 3.0
	return false


## The pad or the keyboard was used last: the prompts follow (PadPrompts).
func _set_pad_last(on: bool) -> void:
	if on == _pad_last and Engine.has_meta(PadPrompts.META_ACTIVE):
		return
	_pad_last = on
	PadPrompts.publish(on, PadPrompts.style_of(Input.get_joy_name(device)) if device >= 0 else "xbox", cfg)


func _process(delta: float) -> void:
	if device < 0:
		return
	step(read_state(device), delta, Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED)


## The pad's buttons and axes now: {"buttons": {name: bool}, "axes": {lx, ly, rx, ry, lt, rt}}.
static func read_state(dev: int) -> Dictionary:
	var b := {}
	for n in BUTTONS:
		b[n] = Input.is_joy_button_pressed(dev, BUTTONS[n])
	return {"buttons": b, "axes": {
		"lx": Input.get_joy_axis(dev, JOY_AXIS_LEFT_X), "ly": Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y),
		"rx": Input.get_joy_axis(dev, JOY_AXIS_RIGHT_X), "ry": Input.get_joy_axis(dev, JOY_AXIS_RIGHT_Y),
		"lt": Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT), "rt": Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT)}}


## One frame of the pad: send the presses and releases of buttons that changed,
## then the sticks. `captured`: playing (true) or in a menu (false).
func step(state: Dictionary, delta: float, captured: bool) -> void:
	var buttons: Dictionary = (state.get("buttons", {}) as Dictionary).duplicate()
	var axes: Dictionary = state.get("axes", {})
	for t in TRIGGERS:
		var v := float(axes.get(t, 0.0))
		_trig[t] = v > float(cfg.get("trigger_release", 0.35)) if _trig[t] else v >= float(cfg.get("trigger_press", 0.5))
		buttons[t] = _trig[t]
	for n in buttons:
		var now := bool(buttons[n])
		if now == bool(_down.get(n, false)):
			continue
		_down[n] = now
		if now:
			_press(n, captured)
		else:
			_release(n)
	var dz := float(cfg.get("dead_zone", 0.2))
	var left := Vector2(float(axes.get("lx", 0.0)), float(axes.get("ly", 0.0)))
	for k in _toggled.keys():
		# Toggles end in menus (Shift or Ctrl held there changes clicks), and a
		# sprint toggle ends when the left stick comes back to the middle.
		var still := shape(left, dz, 1.0) == Vector2.ZERO
		if not captured or (bool(_toggled[k]) and still and _walked.has(k)):
			_toggled.erase(k)
			_walked.erase(k)
			_send(k, false)
		elif bool(_toggled[k]) and not still:
			_walked[k] = true
	var right := Vector2(float(axes.get("rx", 0.0)), float(axes.get("ry", 0.0)))
	_step_hold(delta, captured, shape(right, dz, 1.0))
	if captured:
		if _wheel_open == null:   # the wheel open: the right stick points, the view stays
			_look(shape(right, dz, float(cfg.get("look_curve", 2.0))), delta)
	else:
		_move_cursor(shape(left, dz, float(cfg.get("cursor_curve", 2.0))), delta)
		_scroll_by(shape(right, dz, 1.0).y, delta)


## A hotbar_wheel button still down: open the wheel after hotbar_hold_s, then
## let the right stick point. A menu opening, or the wheel closing itself,
## ends it with what was held kept.
func _step_hold(delta: float, captured: bool, stick: Vector2) -> void:
	if _hold == "":
		return
	if not captured or (_wheel_open != null and (not is_instance_valid(_wheel_open) or not _wheel_open.is_open())):
		_drop_hold()
		return
	if _wheel_open == null:
		_hold_t += delta
		var wheel := _wheel()
		if _hold_t < float(cfg.get("hotbar_hold_s", 0.3)) or wheel == null or not wheel.can_open():
			return
		wheel.open(_hold)
		_wheel_open = wheel
	_wheel_open.aim(stick)


## Forget the held wheel button: no tap, no change of hotbar slot.
func _drop_hold() -> void:
	if _wheel_open != null and is_instance_valid(_wheel_open):
		_wheel_open.close(false)
	_wheel_open = null
	_hold = ""


func _wheel() -> HotbarWheel:
	if test_wheel != null:
		return test_wheel
	return get_tree().get_first_node_in_group(HotbarWheel.GROUP) as HotbarWheel if is_inside_tree() else null


func _panel() -> InventoryPad:
	var p := test_panel
	if p == null and is_inside_tree():
		p = get_tree().get_first_node_in_group(InventoryPad.GROUP) as InventoryPad
	return p if p != null and p.takes_pad() else null


## Let go of everything the pad holds down (a pad unplugged, the node leaving).
func release_all() -> void:
	_layer_down = false   # no tap of the layer button's own binding on the way out
	_drop_hold()
	for n in _held.keys():
		_release(n)
	for k in _toggled.keys():
		_send(k, false)
	_toggled.clear()
	_walked.clear()
	_down.clear()
	_trig = {"lt": false, "rt": false}


func _press(n: String, captured: bool) -> void:
	var layer := str(cfg.get("layer_button", "back"))
	if captured and n == layer:
		# The layer button sends nothing while held; a tap alone sends its own binding.
		_layer_down = true
		_layer_used = false
		_held[n] = ""
		return
	var table: Dictionary = cfg.get("play" if captured else "menu", {})
	var b := str(table.get(n, ""))
	var layered: Dictionary = cfg.get("play_layer", {})
	if captured and _layer_down and layered.has(n):
		b = str(layered[n])
		_layer_used = true
	elif captured and _wheel_open != null and n == "b":
		_drop_hold()   # B closes the wheel and keeps what was held: no drop
		_held[n] = ""
		return
	elif captured and _hold == "" and (cfg.get("hotbar_wheel", []) as Array).has(n) and _wheel() != null:
		# A tap sends this button's own binding when it comes up; a hold opens the wheel.
		_hold = n
		_hold_t = 0.0
		_held[n] = ""
		return
	var panel: InventoryPad = null if captured else _panel()
	if panel != null:
		if DPAD.has(n):
			warp(panel.pad_move(DPAD[n], _mouse_pos()))
			_dpad_last = false
			_held[n] = ""
			return
		if b == CLICK_OR_ENTER:
			b = "mouse_left"
	if not captured and n.begins_with("dpad_"):
		_dpad_last = true
		if _focus_first():
			_held[n] = ""   # the first press shows where focus is; the next one moves it
			return
	if b == CLICK_OR_ENTER:
		b = "Enter" if _dpad_last else "mouse_left"
	if b.begins_with(TOGGLE) or b.begins_with(TOGGLE_SPRINT):
		var sprint := b.begins_with(TOGGLE_SPRINT)
		var k := b.substr((TOGGLE_SPRINT if sprint else TOGGLE).length())
		_held[n] = ""   # the button's release does nothing; the next click does
		if _toggled.has(k):
			_toggled.erase(k)
			_walked.erase(k)
			_send(k, false)
		else:
			_toggled[k] = sprint
			_send(k, true)
		return
	_held[n] = b
	_send(b, true)


func _release(n: String) -> void:
	if not _held.has(n):
		return
	var b := str(_held[n])
	_held.erase(n)
	if n == str(cfg.get("layer_button", "back")) and _layer_down:
		_layer_down = false
		if not _layer_used:
			var tap := str((cfg.get("play", {}) as Dictionary).get(n, ""))
			_send(tap, true)
			_send(tap, false)
		return
	if n == _hold:
		var wheel := _wheel_open
		_hold = ""
		_wheel_open = null
		if wheel != null:
			if is_instance_valid(wheel):
				wheel.close(true)
		else:
			var tap := str((cfg.get("play", {}) as Dictionary).get(n, ""))
			_send(tap, true)
			_send(tap, false)
		return
	_send(b, false)


## A key the layout names is sent as the key the player has moved it to
## (KeyBinds), so a pad button goes on doing the same thing. `as_named`: a
## chord's Shift or Ctrl, which stays the real one.
func _send(b: String, pressed: bool, as_named := false) -> void:
	if b == "" or sink.is_null():
		return
	if b.contains("+") and b != "+":
		# A chord ("Shift+mouse_right", Block 2026-12-26): the modifiers go down
		# first and come up last, as a keyboard does it.
		var parts := b.split("+")
		var last := parts[parts.size() - 1]
		var mods := parts.slice(0, parts.size() - 1)
		_chord = Array(mods)
		if pressed:
			for m in mods:
				_send(m, true, true)
			_send(last, true)
		else:
			_send(last, false)
			for i in range(mods.size() - 1, -1, -1):
				if not _toggled.has(mods[i]):   # still held by a click of L3 or R3
					_send(mods[i], false, true)
		_chord = []
		return
	if WHEEL.has(b):
		if pressed:   # a wheel notch is a press and a release at once
			sink.call(_mouse_event(int(WHEEL[b]), true))
			sink.call(_mouse_event(int(WHEEL[b]), false))
		return
	if MOUSE.has(b):
		sink.call(_mouse_event(int(MOUSE[b]), pressed))
		return
	var code: int = OS.find_keycode_from_string(b)
	if not as_named:
		code = KeyBinds.moved_code(code) if pressed or not _sent.has(b) else int(_sent[b])   # let go of what was pressed
		if pressed:
			_sent[b] = code
		else:
			_sent.erase(b)
	if code == KeyBinds.NONE:
		return
	if code < 0:
		sink.call(_mouse_event(-code, pressed))   # moved to an extra mouse button
		return
	var k := InputEventKey.new()
	k.device = InputEvent.DEVICE_ID_KEYBOARD
	k.set_meta(META_SENT, true)
	k.keycode = code as Key
	k.physical_keycode = k.keycode
	k.pressed = pressed
	# Modifiers as a keyboard sets them: a Shift press says Shift, its release doesn't.
	# A chord's are its own, since the keys sent just before may not have reached Input yet.
	# Sneaking by R3 isn't Ctrl held with another button: B sets down one, not the stack.
	var ctrl := _chord.has("Ctrl") or (Input.is_key_pressed(KEY_CTRL) and not _toggled.has("Ctrl"))
	k.shift_pressed = (pressed and k.keycode == KEY_SHIFT) or (k.keycode != KEY_SHIFT and (_chord.has("Shift") or Input.is_key_pressed(KEY_SHIFT)))
	k.ctrl_pressed = (pressed and k.keycode == KEY_CTRL) or (k.keycode != KEY_CTRL and ctrl)
	k.alt_pressed = Input.is_key_pressed(KEY_ALT)
	_own.append(k)
	if _own.size() > OWN_KEEP:
		_own.pop_front()
	sink.call(k)


func _mouse_event(button: int, pressed: bool) -> InputEventMouseButton:
	var m := InputEventMouseButton.new()
	m.device = SYNTH_DEVICE
	m.button_index = button as MouseButton
	m.pressed = pressed
	m.position = _window_pos(_mouse_pos())
	m.global_position = m.position
	var mask := Input.get_mouse_button_mask()
	var bit := 1 << (button - 1)
	m.button_mask = (mask | bit) if pressed else (mask & ~bit)
	m.shift_pressed = _chord.has("Shift") or Input.is_key_pressed(KEY_SHIFT)
	m.ctrl_pressed = _chord.has("Ctrl") or Input.is_key_pressed(KEY_CTRL)
	return m


## The right stick turns the view as the mouse does, at look_rad_s at full
## tilt whatever the mouse sensitivity is (the player multiplies it back).
func _look(r: Vector2, delta: float) -> void:
	if r == Vector2.ZERO or sink.is_null():
		return
	var px_per_rad := 1.0 / (Player.MOUSE_SENS * maxf(0.05, GameSettings.mouse_scale()))
	var m := InputEventMouseMotion.new()
	m.device = SYNTH_DEVICE
	m.relative = r * float(cfg.get("look_rad_s", 3.2)) * delta * px_per_rad
	m.screen_relative = m.relative
	m.position = _window_pos(_mouse_pos())
	m.global_position = m.position
	m.button_mask = Input.get_mouse_button_mask()
	sink.call(m)


func _move_cursor(v: Vector2, delta: float) -> void:
	if v == Vector2.ZERO:
		return
	_dpad_last = false
	var at := _mouse_pos()
	if _cursor.x < 0.0 or at.distance_to(_cursor_set) > 1.5:
		_cursor = at   # the mouse moved it, or it is the first move
	_cursor = (_cursor + v * float(cfg.get("cursor_px_s", 1100.0)) * delta).clamp(Vector2.ZERO, _screen() - Vector2.ONE)
	_warp_to_cursor()


## Put the cursor at `at` for the pad (a D-pad jump, a panel opening), known
## as the pad's own move so the prompts stay on the pad.
func warp(at: Vector2) -> void:
	_cursor = at.clamp(Vector2.ZERO, _screen() - Vector2.ONE)
	_warp_to_cursor()


func _warp_to_cursor() -> void:
	_cursor_set = _cursor.round()
	if is_inside_tree():
		get_viewport().warp_mouse(_cursor_set)
	else:
		test_cursor = _cursor_set


func _scroll_by(y: float, delta: float) -> void:
	if y == 0.0:
		_scroll = 0.0
		return
	_scroll += -y * float(cfg.get("scroll_per_s", 10.0)) * delta
	while absf(_scroll) >= 1.0:
		_send("wheel_up" if _scroll > 0.0 else "wheel_down", true)
		_scroll -= signf(_scroll)


func _mouse_pos() -> Vector2:
	return get_viewport().get_mouse_position() if is_inside_tree() else test_cursor


## A point in the game's 2D view as the window sees it: events sent through
## Input are in window pixels, and the view is scaled by the HUD size
## (UiScale's content scale, 1.33 on a 1440p screen), so a click sent at the
## view's own cursor position landed up and left of the cursor and missed the
## button under it (Block's pad test, 2026-12-25).
func _window_pos(p: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * p if is_inside_tree() else test_window.basis_xform(p) + test_window.origin


## With nothing focused, the D-pad first focuses the button nearest the
## cursor (one under it first), so arrows and Enter have something to work
## on; Godot's own keys do nothing until a control has focus. True when it did.
func _focus_first() -> bool:
	if not is_inside_tree():
		return false
	var vp := get_viewport()
	if vp.gui_get_focus_owner() != null:
		return false
	var best := focus_target(vp, _mouse_pos())
	if best == null:
		return false
	best.grab_focus()
	return true


## The visible control that takes focus nearest `at` (containing it first).
## Walks only 2D branches of the tree, never the 3D world.
static func focus_target(root: Node, at: Vector2) -> Control:
	var best: Control = null
	var best_d := INF
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Node3D:
			continue
		if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
			continue
		if n is Control:
			var c := n as Control
			if c.focus_mode == Control.FOCUS_ALL and not (c is BaseButton and (c as BaseButton).disabled):
				var r := c.get_global_rect()
				var d := 0.0 if r.has_point(at) else r.get_center().distance_to(at)
				if d < best_d:
					best_d = d
					best = c
		for ch in n.get_children():
			stack.append(ch)
	return best


func _screen() -> Vector2:
	return get_viewport().get_visible_rect().size if is_inside_tree() else test_screen
