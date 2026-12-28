class_name BlizzardSnow
extends Node3D
## The driven snow of a blizzard round the camera (Kyle, 2026-12-28: "less
## white wash and more snow blowing to block your view"; first draft). It is
## the snow, not the fog, that hides the land: thousands of flakes streaking
## flat along the wind, and wide ragged sheets of blown snow (billows) behind
## them. Owned and moved by WeatherView; numbers in data/climate.json
## "blizzard". Look only, and nothing is drawn or simulated outside a blizzard.

const LIFE_S := 2.0
const FALL_MS := 1.6
const FLAKE_BOX := Vector3(11.0, 4.0, 11.0)    # half sizes the flakes start in
const BILLOW_BOX := Vector3(20.0, 4.0, 20.0)
const RISE_M := 2.0       # middle of both boxes over the eye: any lower and most start in the ground
const LOW_SHARE := 0.45   # share of both on the Low preset

var flakes: GPUParticles3D
var billows: GPUParticles3D
var flake_mat: ShaderMaterial
var billow_mat: ShaderMaterial
var strength := 0.0
var _share := 1.0


func _ready() -> void:
	name = "BlizzardSnow"
	var c := Blizzards.cfg()
	flake_mat = ShaderMaterial.new()
	flake_mat.shader = load("res://scripts/world/rain_streak.gdshader")
	flake_mat.set_shader_parameter("tint", Color(0.97, 0.98, 1.0, 0.95))
	flake_mat.set_shader_parameter("width_m", 0.045)
	flake_mat.set_shader_parameter("length_m", 0.3)
	flake_mat.set_shader_parameter("near_m", 0.7)
	billow_mat = ShaderMaterial.new()
	billow_mat.shader = load("res://scripts/world/snow_billow.gdshader")
	billow_mat.set_shader_parameter("thick", float(c["billow_alpha"]))
	billow_mat.render_priority = -1   # behind the flakes
	billows = _make(int(c["billows"]), billow_mat, BILLOW_BOX, false)
	flakes = _make(int(c["flakes"]), flake_mat, FLAKE_BOX, true)
	visible = false


func _make(count: int, mat: Material, box: Vector3, align: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = count
	p.lifetime = LIFE_S
	p.preprocess = LIFE_S
	p.local_coords = false
	p.emitting = false
	p.visibility_aabb = AABB(-Vector3(60, 25, 60), Vector3(120, 50, 120))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.layers = WeatherView.DROP_LAYER
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = box
	m.spread = 5.0
	m.gravity = Vector3.ZERO
	m.particle_flag_align_y = align
	m.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT   # none under a roof
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2.ONE   # the shaders size it
	q.material = mat
	p.draw_pass_1 = q
	add_child(p)
	return p


## Each frame: `s` how strong the blizzard is (0-1), `flow` the wind (m/s).
func update(s: float, flow: Vector2, cam: Vector3) -> void:
	if s > 0.0 and strength <= 0.0:
		_share = LOW_SHARE if int(GameSettings.get_value("graphics", "preset")) == 0 else 1.0
		visible = true
	elif s <= 0.0 and strength <= 0.0:
		if visible and not flakes.emitting:
			visible = false
		return
	strength = s
	for p: GPUParticles3D in [flakes, billows]:
		p.emitting = s > 0.0
		p.amount_ratio = _share * s
		# They start upwind, so the cloud of them is thickest at the eye.
		var back := flow * LIFE_S * 0.5
		WorldOrigin.place(p, cam + Vector3(-back.x, RISE_M + FALL_MS * LIFE_S * 0.5, -back.y))
		WeatherView.aim(p, Vector3(flow.x, -FALL_MS, flow.y))


func set_light(shine: float) -> void:
	flake_mat.set_shader_parameter("light", shine)
	billow_mat.set_shader_parameter("light", shine * 0.92)
