class_name FallMist
extends Node3D
## Spray and mist at a waterfall's foot (decided by Kyle, question 644, with
## the plunge pool the generator digs there; first draft): a slow cloud of
## mist rising off the pool and white spray thrown up where the sheet lands.
##
## Client side only, like WeatherView: it reads `VoxelWorld.fall_feet` (one
## entry per generated waterfall: its foot on the pool's surface, the way
## the water runs, the channel's half width and the drop) and changes
## nothing. Only the nearest MAX_SHOWN falls within SHOW_M of the camera
## have emitters (a small fixed pool, moved from fall to fall), and the list
## is looked through every CHECK_S, not every frame. The rules are static
## (`nearest`, `mist_amount`, `spray_amount`, `mist_height`) so the smoke
## test can check them.

const SHOW_M := 140.0        # falls within this of the camera get mist
const MAX_SHOWN := 3
const CHECK_S := 0.5
const MIST_PER_M := 5.0      # mist puffs per metre of the fall's width, for a 3 m drop
const MIST_MAX := 64
const SPRAY_PER_M := 14.0    # spray drops per metre of width
const SPRAY_MAX := 160
const MIST_ALPHA := 0.42     # a puff's alpha at its thickest (first tried at 0.16: could not be seen)
const SPRAY_ALPHA := 0.85
const NIGHT_TINT := Color(0.45, 0.6, 1.0)
const MIST_RISE := 0.6       # how high the mist rises, as a share of the drop (plus 1.5 m)

var world: VoxelWorld
var light := 1.0             # 0-1: how bright the day is (set_light), so mist doesn't glow at night

var _check := 0.0
var _shown: Array[int] = []          # index into world.fall_feet for each emitter pair (-1: idle)
var _mists: Array[CPUParticles3D] = []
var _sprays: Array[CPUParticles3D] = []
var _mist_mat: StandardMaterial3D
var _spray_mat: StandardMaterial3D


func _init(w: VoxelWorld = null) -> void:
	name = "FallMist"
	world = w
	_mist_mat = FallMist._mat(_puff_texture())
	_spray_mat = FallMist._mat(_puff_texture())
	for i in MAX_SHOWN:
		var m := FallMist._make_mist(_mist_mat)
		var s := FallMist._make_spray(_spray_mat)
		add_child(m)
		add_child(s)
		_mists.append(m)
		_sprays.append(s)
		_shown.append(-1)
	set_light({})


## Each frame from main, with the camera's place.
func update(cam: Vector3, delta: float) -> void:
	_check -= delta
	if _check > 0.0 or world == null:
		return
	_check = CHECK_S
	place(cam)


## Give the emitters to the falls nearest `cam` (an emitter already at a
## fall that is still shown stays there, so its mist isn't cut off).
func place(cam: Vector3) -> void:
	var want := FallMist.nearest(world.fall_feet, cam, SHOW_M, MAX_SHOWN)
	for i in MAX_SHOWN:
		if _shown[i] >= 0 and not want.has(_shown[i]):
			_shown[i] = -1
			_mists[i].emitting = false
			_sprays[i].emitting = false
	for fi in want:
		if _shown.has(fi):
			continue
		var slot := _shown.find(-1)
		if slot < 0:
			break
		_shown[slot] = fi
		_set_at(slot, world.fall_feet[fi])


## How many emitters are on a fall now (for the smoke test).
func shown() -> Array[int]:
	var out: Array[int] = []
	for fi in _shown:
		if fi >= 0:
			out.append(fi)
	return out


func _set_at(slot: int, f: Dictionary) -> void:
	var pos: Vector3 = f["pos"]
	var dir: Vector2 = f["dir"]
	var hw := float(f["hw"])
	var drop := float(f["drop"])
	var yaw := atan2(dir.x, dir.y)   # local +z runs downstream
	var m := _mists[slot]
	m.global_transform = Transform3D(Basis(Vector3.UP, yaw), WorldOrigin.drawn(pos) + Vector3(dir.x, 0.0, dir.y) * 1.5 + Vector3(0, 0.3, 0))
	m.emission_box_extents = Vector3(hw * 0.8, 0.3, 1.6)
	m.amount = FallMist.mist_amount(hw, drop)
	var rise := FallMist.mist_height(drop)
	m.initial_velocity_min = rise / m.lifetime * 0.5
	m.initial_velocity_max = rise / m.lifetime
	m.restart()
	m.emitting = true
	var s := _sprays[slot]
	s.global_transform = Transform3D(Basis(Vector3.UP, yaw), WorldOrigin.drawn(pos) + Vector3(dir.x, 0.0, dir.y) * 0.9 + Vector3(0, 0.1, 0))
	s.emission_box_extents = Vector3(hw * 0.85, 0.05, 0.5)
	s.amount = FallMist.spray_amount(hw)
	s.initial_velocity_min = 1.2 + 0.25 * drop
	s.initial_velocity_max = 2.2 + 0.5 * drop
	s.restart()
	s.emitting = true


## From main with the lighting's latest state (WorldLighting.last), like
## WeatherView.set_light: the mist and spray are unshaded, so they are
## dimmed with the day here and don't glow at night.
func set_light(s: Dictionary) -> void:
	if not s.is_empty():
		light = daylight(s)
	var shine := 0.12 + 0.88 * light
	# In the dark it takes the night's blue, or it reads as tan against the moonlit water.
	var tint := NIGHT_TINT.lerp(Color(0.94, 0.97, 1.0), light) * shine
	_mist_mat.albedo_color = Color(tint.r, tint.g, tint.b, MIST_ALPHA)
	_spray_mat.albedo_color = Color(tint.r, tint.g, tint.b, SPRAY_ALPHA)


# --- rules (static, checked by the smoke test) -------------------------------

## How bright the sky is (0.06 to 1) in a WorldLighting state, for unshaded
## mist and smoke (BandSmoke too).
static func daylight(s: Dictionary) -> float:
	var day := 1.0 if not bool(s.get("light_is_moon", false)) else 0.0
	var energy := clampf(float(s.get("light_energy", 1.0)), 0.0, 1.0) * day
	var amb := clampf(float(s.get("ambient_energy", 0.5)), 0.0, 1.0)
	return clampf(maxf(energy, amb * 0.6), 0.06, 1.0)


## Indices of the `count` falls in `feet` nearest `cam` within `max_m`
## (level distance), nearest first.
static func nearest(feet: Array, cam: Vector3, max_m: float, count: int) -> Array[int]:
	var found := []
	for i in feet.size():
		var p: Vector3 = feet[i]["pos"]
		var d := Vector2(p.x - cam.x, p.z - cam.z).length()
		if d <= max_m:
			found.append([d, i])
	found.sort_custom(func(x, y): return float(x[0]) < float(y[0]))
	var out: Array[int] = []
	for k in mini(count, found.size()):
		out.append(int(found[k][1]))
	return out


## Mist puffs for a fall `hw` half wide dropping `drop` m: more for a wider
## and a higher fall.
static func mist_amount(hw: float, drop: float) -> int:
	return clampi(roundi(hw * 2.0 * MIST_PER_M * drop / 3.0), 8, MIST_MAX)


static func spray_amount(hw: float) -> int:
	return clampi(roundi(hw * 2.0 * SPRAY_PER_M), 12, SPRAY_MAX)


## How high (m) the mist rises above the pool.
static func mist_height(drop: float) -> float:
	return 1.5 + MIST_RISE * drop


# --- the emitters ------------------------------------------------------------

static func _mat(tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex
	m.proximity_fade_enabled = true     # no hard line where a puff meets the water or the rock
	m.proximity_fade_distance = 0.6
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA   # and none in the player's face
	m.distance_fade_min_distance = 0.4
	m.distance_fade_max_distance = 2.5
	return m


## A soft round puff: white, fading to nothing at its edge.
static func _puff_texture() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.45, Color(1, 1, 1, 0.75))   # a full middle, a soft edge
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 64
	t.height = 64
	return t


## Fades a particle in over its first part and out over the rest.
static func _fade() -> Gradient:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.15, Color(1, 1, 1, 1))
	g.add_point(0.55, Color(1, 1, 1, 0.8))
	return g


## The mist: big soft puffs rising slowly off the pool and drifting a
## little downstream, growing as they thin out.
static func _make_mist(mat: Material) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "mist"
	p.emitting = false
	p.amount = 24
	p.lifetime = 5.0
	p.randomness = 1.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.direction = Vector3(0, 1, 0.25)
	p.spread = 28.0
	p.gravity = Vector3(0, -0.03, 0)   # (damping would stop a puff in its first second: it is in m/s2)
	p.scale_amount_min = 1.6
	p.scale_amount_max = 3.2
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.45))
	grow.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = grow
	p.color_ramp = _fade()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	q.material = mat
	p.mesh = q
	return p


## The spray: small white drops thrown up where the sheet lands, falling
## back into the pool.
static func _make_spray(mat: Material) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "spray"
	p.emitting = false
	p.amount = 40
	p.lifetime = 1.1
	p.randomness = 1.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.direction = Vector3(0, 1, 0.45)
	p.spread = 32.0
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.18
	p.scale_amount_max = 0.45
	p.color_ramp = _fade()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	q.material = mat
	p.mesh = q
	return p
