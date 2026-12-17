class_name WeatherView
extends Node3D
## Falling rain and snow around the camera (seasons and weather; first
## draft). Client side only: reads Weather for the clock's time and draws
## particles; never changes the game. Drops stop on whatever is overhead
## (a height-field collider that follows the camera), so rain doesn't fall
## inside a roofed hut. No texture files: rain is thin pale streaks, snow
## small soft flakes (shown to Block as a preview before merging).
##
## The sky's cloud cover is the lighting's job: main passes Weather's
## "cloud" to the sky (see ROADMAP, seasons and weather).

const AREA_M := 22.0          # half-width of the box drops fall in
const HEIGHT_M := 14.0
const RAIN_MAX := 6000
const SNOW_MAX := 3000

var rain: GPUParticles3D
var snow: GPUParticles3D
var collider: GPUParticlesCollisionHeightField3D
var precip := 0.0
var kind := "none"


func _ready() -> void:
	name = "WeatherView"
	rain = _make(RAIN_MAX, _rain_mesh(), Vector3(0, -11.0, 0), 1.4, 0.05)
	snow = _make(SNOW_MAX, _snow_mesh(), Vector3(0, -1.1, 0), 12.0, 0.6)
	collider = GPUParticlesCollisionHeightField3D.new()
	collider.size = Vector3(AREA_M * 2.0, HEIGHT_M * 2.0, AREA_M * 2.0)
	collider.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_256
	collider.follow_camera_enabled = true
	collider.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_ALWAYS
	add_child(collider)


func _make(count: int, mesh: Mesh, vel: Vector3, life: float, spread: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = count
	p.lifetime = life
	p.preprocess = life
	p.local_coords = false
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-AREA_M, -HEIGHT_M * 1.5, -AREA_M), Vector3(AREA_M * 2.0, HEIGHT_M * 3.0, AREA_M * 2.0))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	# Drops start anywhere in a tall box, so the air fills at once (no wait
	# for the first ones to fall from the top).
	m.emission_box_extents = Vector3(AREA_M, HEIGHT_M * 0.5, AREA_M)
	m.direction = vel.normalized()
	m.spread = spread * 30.0
	m.initial_velocity_min = vel.length() * 0.9
	m.initial_velocity_max = vel.length() * 1.1
	m.gravity = Vector3.ZERO
	if spread > 0.3:   # snow drifts
		m.turbulence_enabled = true
		m.turbulence_noise_strength = 0.6
		m.turbulence_noise_scale = 6.0
	m.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	p.process_material = m
	p.draw_pass_1 = mesh
	add_child(p)
	return p


static func _mat(color: Color, billboard: int) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.billboard_mode = billboard
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = false
	return mat


static func _rain_mesh() -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(0.012, 0.55)
	# Streaks turn to face the camera around their own (falling) axis.
	q.material = _mat(Color(0.78, 0.82, 0.88, 0.28), BaseMaterial3D.BILLBOARD_FIXED_Y)
	return q


static func _snow_mesh() -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.07)
	q.material = _mat(Color(0.96, 0.97, 1.0, 0.85), BaseMaterial3D.BILLBOARD_ENABLED)
	return q


## Each frame from main: the weather at the clock's time, around `cam`.
func update(hours: float, cam: Vector3) -> void:
	var w := Weather.report(hours)
	precip = float(w["precip"])
	kind = str(w["kind"])
	var top := cam + Vector3(0, HEIGHT_M * 0.35, 0)
	rain.global_position = top
	snow.global_position = top
	collider.global_position = cam
	rain.amount_ratio = precip if kind == "rain" else 0.0
	snow.amount_ratio = precip if kind == "snow" else 0.0
	rain.emitting = kind == "rain" and precip > 0.0
	snow.emitting = kind == "snow" and precip > 0.0
