class_name FootprintViews
extends Node3D
## Draws the footprints and animal tracks round the player (`Footprints`):
## flat blocky prints just above the ground, a left and a right one a column,
## turned the way the walker went, paler as they fade. Reads only the trails
## state's "prints", so it works the same on co-op clients. Visual only.
##
## One MultiMesh and one material for all of them, so one draw call. The
## columns round the player are looked through a little each frame (its share
## of FrameBudget), and the new set replaces the old one once a look round is
## done; the next one starts `EVERY_S` later.

const ATLAS := "res://assets/textures/fx/footprints_4x4.png"   # tools/fx/footprint_art.py
const PRINTS := ["foot", "hoof", "boar", "paw", "bear", "badger", "hare", "bird", "web", "beaver", "ox", "moccasin", "fur_wrap", "fibre_wrap"]   # atlas cells, row by row
const TINT := {"snow": Color(0.50, 0.58, 0.70), "mud": Color(0.17, 0.12, 0.08), "sand": Color(0.52, 0.41, 0.26), "soil": Color(0.15, 0.1, 0.07)}
const EVERY_S := 0.4
const SCAN_BUDGET_US := 400
const MAX_DRAWN := 3000
const LIFT_M := 0.015   # above the ground, under a blood drop (BloodViews)
const FLOATS := 20      # one instance: a 3 by 4 transform, its colour, its custom data

var authority: GameAuthority
var focus_node: Node3D
var viewer_pid: int = 0   # whose eyes: follows the player node, since a co-op client's id comes after the world is built
var _mm := MultiMesh.new()
var _timer := 0.0
var _origin := Vector3.ZERO   # where the look round now running began
var _next := -1               # its next column, -1 when idle
var _buf := PackedFloat32Array()
var _depths := {}
var _snow_lift := 0.0         # how high the raised snow layer stands this look round (SnowView.layer_m)


func setup(a: GameAuthority, focus: Node3D, pid: int = 0) -> void:
	authority = a
	focus_node = focus
	viewer_pid = pid
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/entities/footprints.gdshader")
	mat.set_shader_parameter("atlas", load(ATLAS))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var r := maxf(float(Footprints.cfg()["view_m"]), float(Footprints.cfg().get("hunter_view_m", 0.0))) + 2.0
	mi.custom_aabb = AABB(Vector3(-r, -400.0, -r), Vector3(r * 2.0, 800.0, r * 2.0))
	add_child(mi)


func _process(delta: float) -> void:
	if authority == null or focus_node == null:
		return
	if _next < 0:
		_timer -= delta
		if _timer > 0.0:
			return
		var id: Variant = focus_node.get("player_id")
		if id is int:
			viewer_pid = id
		_begin(WorldOrigin.world_of(focus_node))
	var t0 := Time.get_ticks_usec()
	_scan_some(FrameBudget.take(SCAN_BUDGET_US))
	FrameBudget.spend(t0)
	FrameTimes.add("footprints", t0)


## Look round `p` all at once (tests, pictures).
func scan(p: Vector3) -> void:
	_begin(p)
	_scan_some(-1)


## How many prints are drawn (smoke test).
func drawn() -> int:
	return _mm.instance_count


func _begin(p: Vector3) -> void:
	_timer = EVERY_S
	_origin = p.floor()
	_next = 0
	_buf = PackedFloat32Array()
	_depths = {}
	# Prints in snow lie on the raised snow layer (SnowView), not under it.
	_snow_lift = 0.0
	if authority.world != null and authority.clock != null:
		_snow_lift = SnowView.layer_m(Snow.depth_cm(authority.clock.hours, Climate.latitude_at(authority.world, p), Climate.cool_at(authority.world, p)))


## Go on with the look round for `budget_us` (all of it below 0).
func _scan_some(budget_us: int) -> void:
	var t0 := Time.get_ticks_usec()
	var prints := Footprints.all(authority)
	var r := Footprints.view_range(authority, viewer_pid)
	var side := r * 2 + 1
	var ox := int(_origin.x) - r
	var oz := int(_origin.z) - r
	var n := side * side
	if prints.is_empty():
		_next = n
	while _next < n and _buf.size() < MAX_DRAWN * FLOATS:
		if budget_us >= 0 and (_next & 31) == 0 and Time.get_ticks_usec() - t0 >= budget_us and _next > 0:
			return
		var p = prints.get(Vector2i(ox + _next % side, oz + _next / side))
		_next += 1
		if p != null:
			_add(p)
	_show()
	_next = -1


func _add(p: Array) -> void:
	var clear := Footprints.clearness(authority, p, _depths, Footprints.life_mult(authority, viewer_pid))
	var k := Footprints.kind(p[Footprints.WALKER])
	if clear <= 0.0 or k.is_empty():
		return
	var s := float(k["size_m"])
	var yaw := float(p[Footprints.YAW])
	var c := cos(yaw) * s
	var sn := sin(yaw) * s
	var tint: Color = (TINT[p[Footprints.GROUND]] as Color).srgb_to_linear()   # the shader takes instance colours as they are
	# The transform's rows: turned about Y by yaw, sized, moved to the print.
	_buf.append_array([c, 0.0, sn, float(p[Footprints.X]) - _origin.x,
		0.0, 1.0, 0.0, float(p[Footprints.Y]) - _origin.y + LIFT_M + (_snow_at(p) if str(p[Footprints.GROUND]) == "snow" else 0.0),
		-sn, 0.0, c, float(p[Footprints.Z]) - _origin.z,
		tint.r, tint.g, tint.b, sqrt(clear),
		float(PRINTS.find(k["print"])), 0.0, 0.0, 0.0])


## How high the snow stands under a print: the raised layer, less the path
## pressed into it there.
func _snow_at(p: Array) -> float:
	if _snow_lift <= 0.0:
		return 0.0
	var at := Vector3(p[Footprints.X], p[Footprints.Y], p[Footprints.Z])
	return maxf(_snow_lift - SnowTrails.groove_at(authority, at) * 0.01, minf(_snow_lift, 0.01))


func _show() -> void:
	var count := _buf.size() / FLOATS
	WorldOrigin.place(self, _origin)
	if _mm.instance_count != count:
		_mm.instance_count = count
	if count > 0:
		_mm.buffer = _buf
