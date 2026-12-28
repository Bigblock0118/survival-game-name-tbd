class_name SnowTrailViews
extends Node3D
## Draws the paths pressed into the raised snow layer (`SnowTrails`; Kyle,
## 2026-12-28). A trodden column near the player is taken out of SnowView's
## layer and drawn here instead, as 4 by 4 cells of snow with the trodden ones
## lower: one MultiMesh, one instance a column, one draw call. Which columns
## are out goes to the layer's shader as a small picture (`trod`) in the same
## moment, so there is never a hole or a double. Reads only the trails state's
## "snow", so it works the same on co-op clients. Visual only.
##
## Looked through a little each frame as FootprintViews does (its share of
## FrameBudget), the new set replacing the old one when a look round is done.

const REACH := 34            # columns each way: just past the layer's own reach
const EVERY_S := 0.12        # short, so the path opens under the feet
const SCAN_BUDGET_US := 400
const MAX_DRAWN := 1500
const FLOATS := 20           # one instance: a 3 by 4 transform, its colour, its custom data

var authority: GameAuthority
var focus_node: Node3D
var snow: SnowView
var _mm := MultiMesh.new()
var _timer := 0.0
var _origin := Vector2i.ZERO   # the north-west column of the look round now running
var _next := -1                # its next column, -1 when idle
var _buf := PackedFloat32Array()
var _out := PackedByteArray()  # 255 for a column drawn here, by row
var _tex: ImageTexture
var _mi: MultiMeshInstance3D


func setup(a: GameAuthority, focus: Node3D, view: SnowView) -> void:
	authority = a
	focus_node = focus
	snow = view
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = SnowView.layer_mesh(SnowTrails.CELLS, SnowTrails.CELL_M)
	var side := REACH * 2 + 1
	_tex = ImageTexture.create_from_image(Image.create(side, side, false, Image.FORMAT_R8))
	snow.layer_mat.set_shader_parameter("trod", _tex)
	_mi = MultiMeshInstance3D.new()
	_mi.multimesh = _mm
	_mi.material_override = snow.trail_mat
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mi.custom_aabb = AABB(Vector3(0.0, -100.0, 0.0), Vector3(side, 1000.0, side))
	add_child(_mi)


func _process(delta: float) -> void:
	if authority == null or focus_node == null:
		return
	if _next < 0:
		_timer -= delta
		if _timer > 0.0 or (SnowTrails.all(authority).is_empty() and _mm.instance_count == 0):
			return
		_begin(WorldOrigin.world_of(focus_node))
	var t0 := Time.get_ticks_usec()
	_scan_some(FrameBudget.take(SCAN_BUDGET_US))
	FrameBudget.spend(t0)
	FrameTimes.add("snow trails", t0)


## Look round `p` all at once (tests, pictures).
func scan(p: Vector3) -> void:
	_begin(p)
	_scan_some(-1)


## How many trodden columns are drawn (smoke test).
func drawn() -> int:
	return _mm.instance_count


func _begin(p: Vector3) -> void:
	_timer = EVERY_S
	_origin = Vector2i(floori(p.x) - REACH, floori(p.z) - REACH)
	_next = 0
	_buf = PackedFloat32Array()
	var side := REACH * 2 + 1
	_out = PackedByteArray()
	_out.resize(side * side)


## Go on with the look round for `budget_us` (all of it below 0).
func _scan_some(budget_us: int) -> void:
	var t0 := Time.get_ticks_usec()
	var trod := SnowTrails.all(authority)
	var side := REACH * 2 + 1
	var n := side * side
	if trod.is_empty() or not snow.layer.visible:
		_next = n
	while _next < n and _buf.size() < MAX_DRAWN * FLOATS:
		if budget_us >= 0 and (_next & 31) == 0 and Time.get_ticks_usec() - t0 >= budget_us and _next > 0:
			return
		var dx := _next % side
		var dz := floori(float(_next) / side)
		var k := _origin + Vector2i(dx, dz)
		var p = trod.get(k)
		if p != null and _add(k, dx, dz, p):
			_out[_next] = 255
		_next += 1
	_show()
	_next = -1


func _add(k: Vector2i, dx: int, dz: int, p: Array) -> bool:
	if not snow.has_layer(k.x, k.y, float(p[SnowTrails.Y])):
		return false   # dug, built over, or snow that isn't drawn raised
	var g := SnowTrails.groove(authority, k, p)
	if g <= 0.0:
		return false
	var m := int(p[SnowTrails.MASK])
	_buf.append_array([1.0, 0.0, 0.0, float(dx), 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, float(dz),
		float(dx), float(dz), g, 1.0,
		float(m & 15), float((m >> 4) & 15), float((m >> 8) & 15), float((m >> 12) & 15)])
	return true


func _show() -> void:
	var count := floori(float(_buf.size()) / FLOATS)
	var side := REACH * 2 + 1
	WorldOrigin.place(self, Vector3(_origin.x, 0.0, _origin.y))
	_tex.update(Image.create_from_data(side, side, false, Image.FORMAT_R8, _out))
	snow.layer_mat.set_shader_parameter("trod_origin", Vector2(_origin))
	snow.trail_mat.set_shader_parameter("trod_origin", Vector2(_origin))
	if _mm.instance_count != count:
		_mm.instance_count = count
	if count > 0:
		_mm.buffer = _buf
