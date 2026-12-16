class_name EquipmentView
extends HBoxContainer
## The "You" column of the inventory screen: the player's body (PlayerModel)
## in its own small 3D view, turned by dragging, with the wear slots
## (Inventory.WORN_SLOTS) beside it. The slots are the inventory panel's own
## ItemSlots ("worn:N"), so dragging, shift-click and hover work as anywhere
## else; this only lays them out and redraws the body when what is worn
## changes.

const SHORT := {"hat": "Hat", "face": "Face", "shirt": "Shirt", "jacket": "Cloak", "belt": "Belt",
	"pants": "Pants", "gloves": "Gloves", "shoes": "Shoes"}
const LEFT := ["hat", "face", "shirt", "jacket"]
const RIGHT := ["belt", "pants", "gloves", "shoes"]

var _viewport: SubViewport
var _turntable: Node3D
var _model: Node3D
var _worn_key := "-"
var _drag := false


## new_slot: the inventory panel's slot factory (addr, hint) -> ItemSlot.
func build(new_slot: Callable) -> void:
	add_theme_constant_override("separation", 8)
	add_child(_slot_column(LEFT, new_slot))
	var view := SubViewportContainer.new()
	view.stretch = true
	view.custom_minimum_size = Vector2(190, 300)
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.tooltip_text = "Drag to turn"
	view.gui_input.connect(_on_view_input)
	add_child(view)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	view.add_child(_viewport)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.8, 0.8)
	e.ambient_light_energy = 0.6
	env.environment = e
	_viewport.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, -25, 0)
	sun.light_energy = 0.8
	_viewport.add_child(sun)
	_turntable = Node3D.new()
	_turntable.rotation.y = 0.35
	_viewport.add_child(_turntable)
	var cam := Camera3D.new()
	cam.fov = 30.0
	_viewport.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.0, 3.7), Vector3(0, 0.88, 0))
	add_child(_slot_column(RIGHT, new_slot))


func _slot_column(slots: Array, new_slot: Callable) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	for slot in slots:
		var i := Inventory.WORN_SLOTS.find(slot)
		var s: ItemSlot = new_slot.call("worn:%d" % i, SHORT[slot])
		s.tooltip_text = Inventory.WORN_NAMES[slot]
		col.add_child(s)
	return col


## Redraw the body when what is worn changes (inv: the player's inventory).
func refresh(inv: Dictionary) -> void:
	var worn := Inventory.worn_ids(inv)
	var key := str(worn)
	if key == _worn_key:
		return
	_worn_key = key
	if _model != null:
		_model.queue_free()
	_model = PlayerModel.build(worn)
	_turntable.add_child(_model)


func model() -> Node3D:
	return _model


func _on_view_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		_drag = ev.pressed
	elif ev is InputEventMouseMotion and _drag:
		_turntable.rotation.y += ev.relative.x * 0.012
