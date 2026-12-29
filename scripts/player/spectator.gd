class_name Spectator
extends Node
## Watching after one life is over (Block, questions 1700 and 1391).
## In a one-life co-op world the player who dies is out for good (OneLife);
## from the death screen they can watch the players still in it, then leave
## when they like. An ended one-life world opened from the start screen is
## looked around the same way, flying freely.
##
## While it runs the local Player takes no input and draws no hands: this
## node moves it (and so its camera, which the renderer, sky, weather and
## sound all follow) to the view each frame. Watching, the view circles the
## watched player at their head; the mouse turns it, left click watches the
## next player, right click the one before, F flies freely. With nobody left
## to watch it only flies.
## The out player's position in the authority follows the view without
## wearing trails (GameAuthority.update_player_position for an out player),
## so land is made and kept round what they watch; nothing else sees it.
## Visual only: it never changes the world.

signal changed(text: String)

const ORBIT_M := 3.2      # how far behind the watched player's head the view sits
const HEAD_M := 1.6
const EASE := 10.0
const FLY := 12.0         # free flying speed (m/s), x2.5 with Shift
const SENS := 0.0022
## Keys that would open panels or act while watching: swallowed.
const BLOCKED := [KEY_F6, "inventory", "map", "use", "drop", "inspect", "sleep", "offhand", "belt", "pitch", "work", "fly", "emotes"]   # KeyBinds actions, and F6

var authority: GameAuthority
var player: Player
var local_pid: int:
	get:
		return player.player_id if player != null else 0
var active := false
var flying := false       # flying freely instead of watching someone
var watching := -1        # the watched player's id, or -1
var yaw := 0.0
var pitch := -0.25
var _focus := Vector3.ZERO   # eased head position of the watched player
var _view := Vector3.ZERO    # the free view's eye
var _hidden: Array[Node] = []


func setup(a: GameAuthority, p: Player) -> void:
	authority = a
	player = p
	name = "Spectator"


## Start watching (`free_fly` false) or looking around (true). Watching with
## nobody left to watch flies freely.
func start(free_fly := false, from := Vector3.INF) -> void:
	if not active:
		player.set_process(false)   # no aim box, no hands, no held light
		_hide_hands(true)
		yaw = player.yaw
		pitch = clampf(player.pitch, -1.2, 0.6)
		_view = WorldOrigin.world_of(player.camera)
	active = true
	player.input_enabled = false
	player.velocity = Vector3.ZERO
	if from != Vector3.INF:
		_view = from
	flying = free_fly
	watching = -1
	if not flying:
		_watch(_next_living(1))
	_say()


func stop() -> void:
	if not active:
		return
	active = false
	player.set_process(true)
	_hide_hands(false)


## The same with a gamepad in use: its buttons for what the keys do here.
func _pad_text() -> String:
	var n := func(key: String) -> String: return PadPrompts.parts_words(PadPrompts.parts(key))
	var menu := "Press %s for the menu." % n.call("Esc")
	if not flying:
		return "Watching %s.  %s and %s for the next player, %s to fly freely.  %s" % [_name_of(watching), n.call("LMB"), n.call("RMB"), n.call("F"), menu]
	if OneLife.living(authority).is_empty() or _only_me():
		return "Looking around.  Left stick to fly, %s up, %s down, %s faster.  %s" % [n.call("Space"), n.call("Ctrl"), n.call("Shift"), menu]
	return "Flying freely.  %s to watch the others again.  %s" % [n.call("LMB"), menu]


## What to show under the crosshair while watching.
func status_text() -> String:
	if not active:
		return ""
	if PadPrompts.active():
		return _pad_text()
	if flying:
		if OneLife.living(authority).is_empty() or _only_me():
			return KeyBinds.words("Looking around.  WASD to fly, Space up, Ctrl down, Shift faster.  Esc for the menu.")
		return "Flying freely.  Left click to watch the others again.  Esc for the menu."
	return "Watching %s.  Left/right click for the next player, %s to fly freely.  Esc for the menu." % [_name_of(watching), KeyBinds.shown("offhand")]


func _only_me() -> bool:
	var l := OneLife.living(authority)
	return l.size() == 1 and l[0] == local_pid


func _name_of(pid: int) -> String:
	var p: Dictionary = authority.players.get(pid, {})
	var n := str(p.get("name", ""))
	return n if n != "" else "player %d" % pid


## The next (step 1) or previous (-1) living player after the watched one,
## never ourselves; -1 when there is nobody.
func _next_living(step: int) -> int:
	var l := OneLife.living(authority)
	l.erase(local_pid)
	if l.is_empty():
		return -1
	var i := l.find(watching)
	if i < 0:
		return l[0] if step > 0 else l[l.size() - 1]
	return l[posmod(i + step, l.size())]


func _watch(pid: int) -> void:
	if pid < 0:
		flying = true
		watching = -1
		return
	flying = false
	var first := watching != pid
	watching = pid
	if first:
		_focus = _head(pid)
		yaw = float(authority.players[pid].get("yaw", yaw))


func _head(pid: int) -> Vector3:
	return (authority.players[pid]["pos"] as Vector3) + Vector3(0, HEAD_M, 0)


func _say() -> void:
	changed.emit(status_text())


func _hide_hands(hide: bool) -> void:
	if hide:
		_hidden.clear()
		for c in player.camera.get_children():
			if c is Node3D and (c as Node3D).visible:
				(c as Node3D).visible = false
				_hidden.append(c)
		for c in player.get_children():
			if c is MeshInstance3D and (c as Node3D).visible:   # the aim outline
				(c as Node3D).visible = false
				_hidden.append(c)
	else:
		for c in _hidden:
			if is_instance_valid(c):
				(c as Node3D).visible = true
		_hidden.clear()


func _process(delta: float) -> void:
	if not active:
		return
	player.input_enabled = false   # the Esc menu turns it back on when it closes
	if not flying and (watching < 0 or not OneLife.living(authority).has(watching)):
		_watch(_next_living(1))
		_say()
	var eye: Vector3
	if flying:
		eye = _fly(delta)
	else:
		_focus = _focus.lerp(_head(watching), clampf(delta * EASE, 0.0, 1.0))
		if _focus.distance_to(_head(watching)) > 8.0:
			_focus = _head(watching)   # a teleport (respawn, load)
		eye = _focus - _forward() * ORBIT_M
		_view = eye
	place_view(eye)


## Put the player's camera at `eye`, facing yaw and pitch, and tell the
## authority where the out player's view is.
func place_view(eye: Vector3) -> void:
	player.position = eye - Vector3(0, player.camera.position.y, 0)
	player.yaw = yaw
	player.pitch = pitch
	player._apply_look()
	if authority.players.has(local_pid):
		authority.update_player_position(local_pid, player.position)


func _forward() -> Vector3:
	return Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))


func _fly(delta: float) -> Vector3:
	if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED and not (get_viewport().gui_get_focus_owner() is LineEdit):
		var input := Vector3(
			float(KeyBinds.held("right")) - float(KeyBinds.held("left")),
			float(KeyBinds.held("jump")) - float(KeyBinds.held("sneak")),
			float(KeyBinds.held("back")) - float(KeyBinds.held("forward")))
		var stick := PadInput.move_vector()   # a gamepad's left stick (PadInput)
		if input.x == 0.0 and input.z == 0.0:
			input.x = stick.x
			input.z = stick.y
		var b := Basis(Vector3.UP, yaw)
		var v := b * Vector3(input.x, 0, input.z) + Vector3(0, input.y, 0)
		if v.length() > 1.0:
			v = v.normalized()
		_view += v * FLY * (2.5 if KeyBinds.held("sprint") else 1.0) * delta
	return _view


func _input(event: InputEvent) -> void:
	if not active or KeyBinds.event_code(event) == KeyBinds.NONE or not event.is_pressed():
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return   # typing in the chat line (ChatBox)
	if KeyBinds.action_or_key(event) in BLOCKED:
		if KeyBinds.hit(event, "offhand") and not event.is_echo():
			if flying:
				_watch(_next_living(1))
			else:
				flying = true
			_say()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		var sens := SENS * GameSettings.mouse_scale()
		var dy: float = -event.relative.y if GameSettings.invert_y() else event.relative.y
		yaw -= event.relative.x * sens
		pitch = clampf(pitch - dy * sens, -1.5, 1.5)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_watch(_next_living(1))
			_say()
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_watch(_next_living(-1))
			_say()
			get_viewport().set_input_as_handled()
