class_name HudMinimap
extends PanelContainer
## The minimap, top right: the live map in the map slot (Maps) with compass
## points, the way you face and, when switched on, your block coordinates
## (Block, 2026-12-28). With no map carried the coordinates show on their own.

const SIZE := 250.0
const AXIS := Color(0.97, 0.83, 0.3)   # the X, Y and Z letters in yellow, the numbers stay white (Block, 2026-12-28)
## Which way a heading points, going round from east (+X) by south (+Z).
const HEADINGS: Array[String] = ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]

var canvas: MapCanvas
var _map_part: VBoxContainer
var _facing: Label
var _open: Label
var _coords: HBoxContainer
var _numbers: Array[Label] = []   # X, Y, Z
var _has_map := false
var _coords_on := false


func _init() -> void:
	add_theme_stylebox_override("panel", UiStyle.leather(HUD.PANEL_BG))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	_map_part = VBoxContainer.new()
	_map_part.add_theme_constant_override("separation", 5)
	_map_part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_map_part)
	canvas = MapCanvas.new()
	canvas.custom_minimum_size = Vector2(SIZE, SIZE)
	canvas.names = false
	canvas.washes = true
	canvas.guides = true
	canvas.pixel = MapCanvas.look_pixel(true)
	canvas.follow_m = float(Maps.settings().get("minimap_m", 256.0))   # about 256 m round you (Block, question 2801)
	_map_part.add_child(canvas)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_part.add_child(row)
	_facing = HudMeters._label(row, 15)
	_facing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_open = HudMeters._label(row, 13)
	_open.modulate = Color(1, 1, 1, 0.6)
	_coords = HBoxContainer.new()
	_coords.alignment = BoxContainer.ALIGNMENT_CENTER
	_coords.add_theme_constant_override("separation", 14)
	_coords.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_coords)
	for axis in ["X", "Y", "Z"]:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 5)
		pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_coords.add_child(pair)
		var letter := HudMeters._label(pair, 16)
		letter.text = axis
		letter.add_theme_color_override("font_color", AXIS)
		var number := HudMeters._label(pair, 16)
		number.add_theme_color_override("font_color", Color.WHITE)
		_numbers.append(number)
	_show_parts()


## "north", "south-west"... for a player's yaw (0 faces north, -Z).
static func heading(yaw: float) -> String:
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	return HEADINGS[posmod(roundi(fwd.angle() / (TAU / 8.0)), 8)]


func _show_parts() -> void:
	_map_part.visible = _has_map
	_coords.visible = _coords_on
	visible = _has_map or _coords_on


func map_shown() -> bool:
	return _has_map


## Show the map slot's map ({} takes it away).
func set_map(v: Dictionary) -> void:
	_has_map = not v.is_empty()
	_show_parts()
	if v.is_empty():
		return
	if v != canvas.view:   # redraw the map only when what it shows changed
		canvas.show_view(v)
	var yaw := 0.0
	for ar in v.get("arrows", []):
		if bool(ar["now"]):
			yaw = float(ar["yaw"])
	var nm := str(v.get("name", ""))
	_facing.text = ("%s, facing %s" % [nm, heading(yaw)]) if nm != "" else "Facing %s" % heading(yaw)
	_open.text = "%s opens map" % KeyBinds.shown("map")


## The block you are in (X and Z along the ground, Y the height).
func set_coords(pos: Vector3, on: bool) -> void:
	_coords_on = on
	_show_parts()
	if on:
		for i in 3:
			_numbers[i].text = str(floori(pos[i]))


func coords_text() -> String:
	return "X %s    Y %s    Z %s" % [_numbers[0].text, _numbers[1].text, _numbers[2].text] if _coords_on else ""


func facing_text() -> String:
	return _facing.text if _has_map else ""
