class_name CharacterPage
extends HBoxContainer
## The start screen's Character page (character customization, asked for by
## Block, 2026-12-23): the body in the starting clothes, turned by dragging,
## beside the look pickers (LookPicker). What is picked is kept in the
## settings file (PlayerLook.set_profile) and given to your character the
## first time you play a world, yours or a host's (PlayerLook.apply_profile);
## in a world the inventory's You column changes it.

var persist := true   ## tests: false, so the settings file is never written
var _picker: LookPicker
var _turntable: Node3D
var _model: Node3D
var _drag := false


func setup(save_profile := true) -> CharacterPage:
	persist = save_profile
	name = "CharacterPage"
	add_theme_constant_override("separation", 16)
	var view := SubViewportContainer.new()
	view.stretch = true
	view.custom_minimum_size = Vector2(220, 320)
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.tooltip_text = "Drag to turn"
	view.gui_input.connect(_on_view_input)
	add_child(view)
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
	cam.look_at_from_position(Vector3(0, 1.0, 3.7), Vector3(0, 0.88, 0))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(col)
	var note := Label.new()
	note.text = "How you look when you start a new world or first join someone's. In a world, Tab → Change look changes it."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(240, 0)
	note.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	col.add_child(note)
	_picker = LookPicker.new().setup(func(_b: String) -> void: _changed(), func(_l: Dictionary) -> void: _changed())
	col.add_child(_picker)
	var pl := PlayerLook.of({"body": PlayerLook.profile_body(), "look": PlayerLook.profile_look()})
	_picker.show_look(pl)
	_redraw()
	return self


func _changed() -> void:
	PlayerLook.set_profile(_picker.body(), _picker.look(), persist)
	_redraw()


func _redraw() -> void:
	if _model != null:
		_model.queue_free()
	var worn := Inventory.worn_ids(Inventory.create())
	_model = PlayerModel.build(worn, Callable(), _picker.body(), _picker.look())
	_turntable.add_child(_model)


func picker() -> LookPicker:
	return _picker


func model() -> Node3D:
	return _model


func _on_view_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		_drag = ev.pressed
	elif ev is InputEventMouseMotion and _drag:
		_turntable.rotation.y += ev.relative.x * 0.012
