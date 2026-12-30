class_name EquipmentView
extends HBoxContainer
## The "You" column of the inventory screen: the player's body (PlayerModel)
## in its own small 3D view, turned by dragging, with the wear slots
## (Inventory.WORN_SLOTS) beside it. The slots are the inventory panel's own
## ItemSlots ("worn:N"), so dragging, shift-click and hover work as anywhere
## else; this only lays them out and redraws the body when what is worn
## changes.

const SHORT := {"neck": "Neck", "hat": "Hat", "face": "Face", "shirt": "Shirt", "jacket": "Cloak", "belt": "Belt",
	"pants": "Pants", "gloves": "Gloves", "shoes": "Shoes"}
const LEFT := ["hat", "face", "neck", "shirt", "jacket"]
const RIGHT := ["belt", "pants", "gloves", "shoes"]

var _viewport: SubViewport
var _totals: Label
var _body := "male"
var _belt_row: HBoxContainer
var _belt_slots: Array = []
var _turntable: Node3D
var _model: Node3D
var _worn_key := "-"
var _drag := false


## new_slot: the inventory panel's slot factory (addr, hint) -> ItemSlot.
## The body and its look are chosen once per world on the character creator
## (PlayerLook, CharacterCreator; question 3201), so there is no picker here.
func build(new_slot: Callable) -> void:
	add_theme_constant_override("separation", 8)
	add_child(_slot_column(LEFT, new_slot))
	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 4)
	add_child(mid)
	var view := SubViewportContainer.new()
	view.stretch = true
	view.custom_minimum_size = Vector2(190, 300)
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.tooltip_text = "Drag to turn"
	view.gui_input.connect(_on_view_input)
	mid.add_child(view)
	# The worn belt's hang points (Belt): one tool each; X draws them.
	_belt_row = HBoxContainer.new()
	_belt_row.add_theme_constant_override("separation", 4)
	_belt_row.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_child(_belt_row)
	var bl := Label.new()
	bl.text = "Belt"
	bl.add_theme_font_size_override("font_size", 12)
	_belt_row.add_child(bl)
	for i in 3:
		var bs: ItemSlot = new_slot.call("belt:%d" % i, "Loop")
		KeyBinds.tooltip(bs, "A belt loop: hang a tool here; X draws it into your hand")
		_belt_row.add_child(bs)
		_belt_slots.append(bs)
	_totals = Label.new()
	_totals.add_theme_font_size_override("font_size", 12)
	_totals.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_totals.custom_minimum_size = Vector2(190, 0)
	_totals.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mid.add_child(_totals)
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


## Redraw the body when what is worn, the body or the look changes (inv: the
## player's inventory); totals: the clothing totals line under it; look:
## PlayerLook.of (the old look when empty).
func refresh(inv: Dictionary, body := "male", totals := "", look: Dictionary = {}) -> void:
	_totals.text = totals
	var n := Belt.hangs(inv).size()
	_belt_row.visible = n > 0
	for i in _belt_slots.size():
		(_belt_slots[i] as Control).visible = i < n
	var pl := PlayerLook.of({"body": body, "look": look})
	var worn := Inventory.worn_ids(inv)
	worn["hangs"] = Belt.hung_ids(inv)
	worn["mats"] = Clothing.worn_materials(inv)
	worn["tints"] = PlayerModel.worn_tints(inv)
	worn["map"] = PlayerModel.hip_map_id(inv)
	var key := str(worn) + PlayerLook.key(pl)
	if key == _worn_key:
		return
	_worn_key = key
	_body = body
	if _model != null:
		_model.queue_free()
	_model = PlayerModel.build(worn, Callable(), body, pl)
	_turntable.add_child(_model)


## The model in the Tab view looks as wet as you are (WetLook), 0-1.
func set_wet(wet: float) -> void:
	if _model != null:
		WetLook.apply(_model, wet)


## The clothing totals line: warmth from clothing, the comfort temperature
## it leaves you needing, and mobility. worn: Inventory.worn_stacks.
static func totals_text(v: Dictionary, worn: Array) -> String:
	var wet := float(v.get("wet", 0.0))
	var t := "Clothes: warmth %s, you need %s" % [Units.temp_diff(-Clothing.comfort_shift(worn, wet), 1, true),
		Units.temp(Survival.comfort_c(v, worn), 0)]
	var mob := Clothing.mobility(worn)
	t += "\nMobility %d%%" % roundi(mob * 100.0)
	return t


func belt_slots_shown() -> int:
	var n := 0
	if _belt_row.visible:
		for bs in _belt_slots:
			if (bs as Control).visible:
				n += 1
	return n


func totals() -> String:
	return _totals.text


func model() -> Node3D:
	return _model


func _on_view_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		_drag = ev.pressed
	elif ev is InputEventMouseMotion and _drag:
		_turntable.rotation.y += ev.relative.x * 0.012
