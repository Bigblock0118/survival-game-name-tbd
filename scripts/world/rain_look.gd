class_name RainLook
extends Node3D
## The rain beyond the falling drops (Block, 2026-12-29: "rain needs to look
## better"): faint sheets falling on rings round the camera, so it is seen to
## rain over the land and not only within the drops' 22 m, and drips off the
## edges of roofs. Owned and moved by WeatherView. Client side only, look only.

const RINGS: Array[float] = [14.0, 24.0, 42.0]   # m from the camera
const LOW_RINGS: Array[float] = [24.0]
const LOW_SHARE := 0.45        # share of the falling drops on the Low preset
const RING_HEIGHT := 40.0
const RING_UP := 8.0           # the rings' middle over the eye
const DRIP_R := 10             # columns each way searched for roof edges
const DRIP_DROP_M := 1.5       # a roof edge stands at least this far over what is beside it
const DRIPS_PER_EDGE := 2
const MAX_DRIPS := 600
const RESCAN_S := 1.5          # an edit or a move looks again sooner
const SCAN_BUDGET_US := 300
const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var rings: Array[MeshInstance3D] = []
var drips: MultiMeshInstance3D
var drip_mat: ShaderMaterial
var open_sky := 1.0            # the eye's daylight share underground (WorldLighting.cave_sky)

var _ring_mats: Array[ShaderMaterial] = []
var _cols := {}                # Vector2i -> Vector3 (SnowView.cover_at), of the scan under way
var _next := -1                # column of the scan under way, -1 none
var _centre := Vector2i(1 << 29, 0)
var _edit := -1
var _since := 0.0


func _init() -> void:
	name = "RainLook"
	var sheet: Shader = load("res://scripts/world/rain_curtain.gdshader")
	for r in RINGS:
		var c := CylinderMesh.new()
		c.top_radius = r
		c.bottom_radius = r
		c.height = RING_HEIGHT
		c.radial_segments = 48
		c.rings = 1
		c.cap_top = false
		c.cap_bottom = false
		var m := ShaderMaterial.new()
		m.shader = sheet
		m.set_shader_parameter("radius", r)
		m.render_priority = -50   # behind the drops and the water, over the clouds
		var mi := _drawn(MeshInstance3D.new(), m)
		mi.mesh = c
		rings.append(mi as MeshInstance3D)
		_ring_mats.append(m)
	drip_mat = ShaderMaterial.new()
	drip_mat.shader = load("res://scripts/world/roof_drip.gdshader")
	drips = _drawn(MultiMeshInstance3D.new(), drip_mat) as MultiMeshInstance3D
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE   # the shader sizes it
	mm.mesh = q
	drips.multimesh = mm


func _drawn(n: GeometryInstance3D, mat: Material) -> GeometryInstance3D:
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers = WeatherView.DROP_LAYER   # not a roof for the drops
	n.extra_cull_margin = 64.0
	n.visible = false
	add_child(n)
	return n


static func low() -> bool:
	return int(GameSettings.get_value("graphics", "preset")) == 0


## Each frame: how hard it rains (0 when it doesn't), the drops' speed over
## the ground (m/s) and the camera's place.
func update(precip: float, slant: Vector2, cam: Vector3, world: VoxelWorld, delta: float) -> void:
	var on := precip > 0.0
	var few := low()
	var shown := on and open_sky > 0.5   # none far down a cave
	for i in rings.size():
		rings[i].visible = shown and (not few or LOW_RINGS.has(RINGS[i]))
		if not rings[i].visible:
			continue
		WorldOrigin.place(rings[i], cam + Vector3(0, RING_UP, 0))
		_ring_mats[i].set_shader_parameter("amount", precip)
		_ring_mats[i].set_shader_parameter("slant", slant)
		_ring_mats[i].set_shader_parameter("open", smoothstep(0.5, 0.9, open_sky))
	drip_mat.set_shader_parameter("amount", precip)
	if not on or world == null:
		drips.visible = false
		_centre = Vector2i(1 << 29, 0)   # look again when it next rains
		_next = -1
		return
	_scan(world, cam, delta)


## The colour of the air, which the far rain is seen in (day, night and
## weather alike).
func set_air(air: Color) -> void:
	var c := Color(minf(air.r * 1.15, 1.0), minf(air.g * 1.15, 1.0), minf(air.b * 1.15, 1.0))
	for m in _ring_mats:
		m.set_shader_parameter("tint", c)
	drip_mat.set_shader_parameter("tint", Color(minf(air.r * 1.5, 1.0), minf(air.g * 1.5, 1.0), minf(air.b * 1.5, 1.0)))


## Look for roof edges round the camera a few columns a frame.
func _scan(world: VoxelWorld, cam: Vector3, delta: float) -> void:
	_since += delta
	var here := Vector2i(floori(cam.x), floori(cam.z))
	if _next < 0:
		var moved := (here - _centre).length_squared() > 4
		if not moved and (world.edit_count == _edit or _since < 0.25) and _since < RESCAN_S:
			return
		_centre = here
		_edit = world.edit_count
		_since = 0.0
		_cols.clear()
		_next = 0
	var t0 := Time.get_ticks_usec()
	var budget := FrameBudget.take(SCAN_BUDGET_US)
	var wide := DRIP_R * 2 + 3   # one more each side, for the edges' neighbours
	while _next < wide * wide and Time.get_ticks_usec() - t0 < budget:
		var c := _centre + Vector2i(_next % wide, _next / wide) - Vector2i(DRIP_R + 1, DRIP_R + 1)
		if world.filled.has(Vector2i(c.x >> 4, c.y >> 4)):
			_cols[c] = SnowView.cover_at(world, c.x, c.y)
		_next += 1
	FrameBudget.spend(t0)
	if _next >= wide * wide:
		_next = -1
		_show_drips(edges(world, _cols, _centre))


## The drip points of the roofs round `centre`: {"at": where the drop starts,
## "fall": how far it drops (m)}. A roof is a cover with air under it, and its
## edge is a side where what is beside it lies well below.
static func edges(world: VoxelWorld, cols: Dictionary, centre: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for dz in range(-DRIP_R, DRIP_R + 1):
		for dx in range(-DRIP_R, DRIP_R + 1):
			var c := centre + Vector2i(dx, dz)
			if not cols.has(c):
				continue
			var cv: Vector3 = cols[c]
			if cv.z == 1.0 or cv.x > 1e5 or cv.x != floorf(cv.x):
				continue   # water, unknown, or a half block of ground
			var under := int(cv.x) if cv.z == 2.0 else int(cv.x) - 1   # the roof's underside
			if under < 1 or world.get_block(c.x, under - 1, c.y) != VoxelDefs.AIR:
				continue
			for side in SIDES:
				if not cols.has(c + side):
					continue
				var beside: float = (cols[c + side] as Vector3).x
				if under - beside < DRIP_DROP_M:
					continue
				for i in DRIPS_PER_EDGE:
					if out.size() >= MAX_DRIPS:
						return out
					var h := hash(Vector4i(c.x, c.y, side.x * 3 + side.y, i))
					var along := (i + 0.2 + 0.6 * float(h % 997) / 997.0) / DRIPS_PER_EDGE - 0.5
					var p := Vector2(c.x + 0.5, c.y + 0.5) + Vector2(side) * 0.52 + Vector2(side.y, side.x) * along
					out.append({"at": Vector3(p.x, under, p.y), "fall": under - beside})
	return out


func _show_drips(list: Array[Dictionary]) -> void:
	drips.visible = not list.is_empty()
	if list.is_empty():
		return
	var origin := Vector3(_centre.x, (list[0]["at"] as Vector3).y, _centre.y)
	var mm := drips.multimesh
	mm.instance_count = list.size()
	for i in list.size():
		var at: Vector3 = list[i]["at"]
		mm.set_instance_transform(i, Transform3D(Basis(), at - origin))
		var h := hash(at)
		mm.set_instance_custom_data(i, Color(list[i]["fall"], float(h % 1009) / 1009.0, 0.5 + float((h >> 10) % 1013) / 1013.0, float((h >> 20) % 101) / 101.0))
	drips.custom_aabb = AABB(Vector3(-DRIP_R - 2, -40, -DRIP_R - 2), Vector3(DRIP_R * 2 + 4, 80, DRIP_R * 2 + 4))
	WorldOrigin.place(drips, origin)
