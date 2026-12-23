class_name CharacterCreator
extends Control
## The character creator (character customization, asked for by Block,
## 2026-12-23): the body in its starting clothes, turned by dragging, beside
## the look pickers (LookPicker: body, height, build, skin, hair, beard,
## eyes). It opens the first time a player is in a world (a new world, a first
## co-op join, or a save from before looks: PlayerLook.needs_choice), and
## Start chooses the look through GameAuthority.request_set_look, after which
## it is locked for that world (Block, question 3201 b).
##
## While it is open the player can't move and, in a game on your own, the
## world waits (a co-op world goes on: the host can't be paused by a joiner).
## It starts from the last look chosen (PlayerLook.profile_*), and Start keeps
## the new one there for the next world.

const NODE := "CharacterCreator"

var authority: GameAuthority
var pid := 1
var persist := true   ## tests: false, so the settings file is never written
var _picker: LookPicker
var _turntable: Node3D
var _model: Node3D
var _drag := false
var _done: Callable


## Open the creator over main's HUD when its local player has no look yet.
## Returns it, or null when nothing is needed.
static func open_if_needed(m: Node) -> CharacterCreator:
	var a: GameAuthority = m.authority
	var p_id: int = m.local_pid
	if not PlayerLook.needs_choice(a, p_id) or OneLife.is_over(a) or (a.players[p_id] as Dictionary).has("out"):
		return null
	var c := CharacterCreator.new()
	c.process_mode = Node.PROCESS_MODE_ALWAYS
	m.hud.add_child(c)
	var online: bool = m.net != null and m.net.online()
	c.setup(a, p_id, true, func() -> void:
		m.player.input_enabled = true
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		m._apply_pause())   # gdlint:ignore = private-method-call
	m.player.input_enabled = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if not online:
		m.get_tree().paused = true
	return c


## Whether main's creator is open (main ignores the game's keys meanwhile).
static func is_open(m: Node) -> bool:
	return m.hud != null and m.hud.has_node(NODE)


## done: called once Start has chosen the look and the creator has closed.
func setup(a: GameAuthority, p_id: int, save_profile := true, done: Callable = Callable()) -> CharacterCreator:
	authority = a
	pid = p_id
	persist = save_profile
	_done = done
	name = NODE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	# Laid out like the inventory: the leather panel, a heading, the body on
	# the left and the choices on the right, the buttons along the bottom.
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", HUD.panel_style(Color(0.07, 0.07, 0.06, 0.92)))
	centre.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	var title := Label.new()
	title.text = "Your character"
	title.add_theme_font_override("font", UiStyle.heading_font())
	title.add_theme_font_size_override("font_size", 20)
	col.add_child(title)
	var note := Label.new()
	note.text = "Choose your class and how you look in this world. Click a choice to see it on the left. Once you press Start, both stay for the rest of this world."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(560, 0)
	note.add_theme_font_size_override("font_size", 13)
	note.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	col.add_child(note)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	col.add_child(row)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 2)
	row.add_child(left)
	left.add_child(_preview())
	var turn := Label.new()
	turn.text = "Drag to turn"
	turn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	turn.add_theme_font_size_override("font_size", 12)
	turn.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	left.add_child(turn)
	_picker = LookPicker.new().setup(func(_b: String) -> void: _redraw(), func(_l: Dictionary) -> void: _redraw())
	row.add_child(_picker)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	col.add_child(buttons)
	var rnd := Button.new()
	rnd.name = "Random"
	rnd.text = "Random look"
	rnd.custom_minimum_size = Vector2(130, 38)
	rnd.focus_mode = Control.FOCUS_NONE
	rnd.pressed.connect(func() -> void: randomize_look(randi()))
	buttons.add_child(rnd)
	var start := Button.new()
	start.name = "Start"
	start.text = "Start"
	start.custom_minimum_size = Vector2(130, 38)
	start.focus_mode = Control.FOCUS_NONE
	start.pressed.connect(choose)
	buttons.add_child(start)
	var have := {"body": PlayerLook.profile_body(), "look": PlayerLook.profile_look()}
	if (a.players.get(p_id, {}) as Dictionary).has("body"):
		have["body"] = a.players[p_id]["body"]   # a body chosen before looks were added
	_picker.show_look(PlayerLook.of(have))
	_redraw()
	return self


func _preview() -> Control:
	var view := SubViewportContainer.new()
	view.stretch = true
	view.custom_minimum_size = Vector2(220, 340)
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.tooltip_text = "Drag to turn"
	view.gui_input.connect(_on_view_input)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	view.add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.8, 0.8)
	e.ambient_light_energy = 0.6
	env.environment = e
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, -25, 0)
	sun.light_energy = 0.8
	vp.add_child(sun)
	_turntable = Node3D.new()
	_turntable.rotation.y = 0.35
	vp.add_child(_turntable)
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.0, 3.9), Vector3(0, 0.92, 0))
	return view


## Random look: every choice picked at random from seed.
func randomize_look(seed_n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var body: String = PlayerModel.BODIES[rng.randi() % PlayerModel.BODIES.size()]
	var lk := {"body": body, "skin": rng.randi() % PlayerLook.SKIN_TONES.size(), "hair": rng.randi() % PlayerLook.HAIR_COLOURS.size(),
		"eyes": rng.randi() % PlayerLook.EYE_COLOURS.size(), "height": rng.randi() % PlayerLook.HEIGHTS.size(),
		"build": PlayerLook.BUILDS[rng.randi() % PlayerLook.BUILDS.size()], "style": PlayerLook.STYLES[rng.randi() % PlayerLook.STYLES.size()],
		"beard": "none" if body == "female" or rng.randf() < 0.4 else PlayerLook.BEARDS[1 + rng.randi() % (PlayerLook.BEARDS.size() - 1)],
		"brow": PlayerLook.BROWS[rng.randi() % PlayerLook.BROWS.size()], "nose": PlayerLook.NOSES[rng.randi() % PlayerLook.NOSES.size()],
		"jaw": PlayerLook.JAWS[rng.randi() % PlayerLook.JAWS.size()],
		"class": _picker.look()["class"]}   # the trade is a choice of play, not of looks: kept
	_picker.show_look(lk)
	_redraw()


## Start: choose the picked look for this world and close.
func choose() -> void:
	var look := _picker.look()
	look["body"] = _picker.body()
	authority.request_set_look(pid, look)
	PlayerLook.set_profile(_picker.body(), _picker.look(), persist)
	if is_inside_tree() and get_tree().paused:
		get_tree().paused = false
	queue_free()
	if _done.is_valid():
		_done.call()


func _redraw() -> void:
	if _model != null:
		_model.queue_free()
	var worn := Inventory.worn_ids(Inventory.create())
	worn["shirt"] = str(Classes.spec(str(_picker.look()["class"])).get("shirt", worn.get("shirt", "")))   # the class's own tunic
	_model = PlayerModel.build(worn, Callable(), _picker.body(), _picker.look())
	_turntable.add_child(_model)


func picker() -> LookPicker:
	return _picker


func model() -> Node3D:
	return _model


## While it is open the mouse stays free for its buttons, whatever else asks
## for it captured (start-up's last line did, before the creator was shown).
func _process(_delta: float) -> void:
	if Input.get_mouse_mode() != Input.MOUSE_MODE_VISIBLE:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _on_view_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		_drag = ev.pressed
	elif ev is InputEventMouseMotion and _drag:
		_turntable.rotation.y += ev.relative.x * 0.012
