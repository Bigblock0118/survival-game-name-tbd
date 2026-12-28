class_name UnderwaterView
extends Node3D
## The world seen from under water (asked for by Kyle, 2026-12-28: "under
## water needs to look like you are under water"). Only a view: it watches
## where the local camera is and never changes the game, so it works the same
## on a co-op client. While the eye is under the drawn surface:
## - murky water hides what is far off, green-brown in rivers and ponds and
##   blue-green at sea, darker the deeper you are and at night
##   (`WorldLighting.under`, which does the fog and dims the light);
## - the surface overhead is drawn from below (`eye_under` in
##   water.gdshader): the sky in a bright round window straight up, the dark
##   water mirrored outside it;
## - rippling light plays over the bed near the surface (underwater_light.gdshader);
## - the picture wavers and darkens to the edges, with faint shafts of sun
##   (underwater_view.gdshader), specks drift past and bubbles rise as you
##   go under;
## - rain, snow and the clouds, which are above the water, aren't drawn.
## With the eye in the air nothing here is drawn, and each frame only looks up
## the block at the eye. Numbers: data/lighting.json "under_water".

const LIGHT_SHADER := preload("res://scripts/world/underwater_light.gdshader")
const VIEW_SHADER := preload("res://scripts/world/underwater_view.gdshader")
const SPECKS := 260
const SPECK_BOX := Vector3(5.0, 3.5, 5.0)
const BUBBLES := 28

var world: VoxelWorld
var player: Player
var lighting: WorldLighting
var weather: WeatherView
var water_material: ShaderMaterial
var amount := 0.0   # 0..1, how far the look has come in (eased)
var depth := 0.0    # metres of water over the eye, as last seen under it
var salt := false   # sea water, as last seen under it
var _light: MeshInstance3D
var _light_mat: ShaderMaterial
var _layer: CanvasLayer
var _view_mat: ShaderMaterial
var _specks: GPUParticles3D
var _speck_mat: StandardMaterial3D
var _bubbles: GPUParticles3D
var _shown := false


func _init() -> void:
	name = "UnderwaterView"
	# Light on the bed: a sheet over the whole screen that reads how far off
	# each pixel is. Drawn before the water's surface (render_priority), so
	# only solid things take it.
	_light_mat = ShaderMaterial.new()
	_light_mat.shader = LIGHT_SHADER
	_light_mat.render_priority = -10
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_light = MeshInstance3D.new()
	_light.mesh = quad
	_light.material_override = _light_mat
	_light.extra_cull_margin = 16384.0
	_light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_light)
	_layer = CanvasLayer.new()
	_layer.layer = 0   # over the world, under the dizzy view (1) and the HUD (10)
	add_child(_layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view_mat = ShaderMaterial.new()
	_view_mat.shader = VIEW_SHADER
	rect.material = _view_mat
	_layer.add_child(rect)
	_speck_mat = _square_material()
	_specks = _make_specks()
	add_child(_specks)
	_bubbles = _make_bubbles()
	add_child(_bubbles)
	_show(false)


func setup(w: VoxelWorld, p: Player, l: WorldLighting, wv: WeatherView, water: ShaderMaterial) -> void:
	world = w
	player = p
	lighting = l
	weather = wv
	water_material = water


static func cfg() -> Dictionary:
	return SkyLight.cfg()["under_water"]


## Metres of water over an eye at `eye`, measured to the surface as it is
## drawn (WATER_DROP under its cells' top, with the tide and the waves); 0 in
## the air.
static func depth_at(w: VoxelWorld, eye: Vector3) -> float:
	var surface := Swimming.surface_at(w, eye)
	return 0.0 if surface == -INF else maxf(0.0, surface - ChunkMesher.WATER_DROP - eye.y)


## How the water looks from inside at `depth_m` under the surface, with
## `daylight` 0 to 1 over it: {"colour" (what far things fade to, with the
## light left in it), "density" (of the fog), "left" (share of the light that
## gets this deep), "tint" (what the water does to white light)}.
static func look(depth_m: float, is_salt: bool, daylight: float) -> Dictionary:
	var c := cfg()
	var kind: Dictionary = c["sea" if is_salt else "fresh"]
	var rgb: Array = kind["colour"]
	var colour := Color(rgb[0], rgb[1], rgb[2])
	var left := exp(-maxf(0.0, depth_m) * float(kind["dim_per_m"]))
	var lit := maxf(float(c["min_light"]), clampf(daylight, 0.0, 1.0) * left)
	var top := maxf(0.01, maxf(colour.r, maxf(colour.g, colour.b)))
	return {
		"colour": Color(colour.r * lit, colour.g * lit, colour.b * lit),
		"density": 3.0 / maxf(1.0, float(kind["sight_m"])),   # exp(-3): 5% of a thing's own colour left at sight_m
		"left": left,
		"tint": Color(colour.r / top, colour.g / top, colour.b / top),
	}


## How bright it is over the water, 0 to 1, from the lighting's last state.
static func daylight_of(s: Dictionary) -> float:
	return clampf(float(s.get("ambient_energy", 0.0)) * 0.8 + float(s.get("light_energy", 0.0)) * 0.3, 0.0, 1.0)


func _process(delta: float) -> void:
	if world == null or player == null or player.camera == null:
		return
	var eye := WorldOrigin.world_of(player.camera)
	var d := depth_at(world, eye)
	if d <= 0.0 and amount <= 0.0:
		return
	if d > 0.0:
		if amount <= 0.0:
			_splash(eye)
		depth = d
		salt = Sea.at(world, floori(eye.x), floori(eye.z))
	amount = move_toward(amount, 1.0 if d > 0.0 else 0.0, delta / maxf(0.01, float(cfg()["ease_s"])))
	_step(eye, d > 0.0)


func _step(eye: Vector3, under: bool) -> void:
	lighting.under = amount
	lighting.under_depth = depth
	lighting.under_salt = salt
	water_material.set_shader_parameter("eye_under", 1.0 if under else 0.0)
	if _shown != (amount > 0.0):
		_show(amount > 0.0)
	# What falls and drifts over the water isn't seen from inside it.
	weather.rain.visible = not under
	weather.snow.visible = not under
	weather.splash.visible = not under
	if not _shown:
		return
	if under:
		weather.clouds.visible = false   # (WeatherView.update shows them again each frame)
	var s := lighting.last
	var day := daylight_of(s) * lighting.cave_sky
	var lk := look(depth, salt, day)
	var c := cfg()
	var sky: Color = (s["sky_horizon"] as Color).lerp(s["sky_top"], 0.35)
	var tint: Color = lk["tint"]
	var to_light: Vector3 = s["light_dir"]
	var sun: float = clampf(float(s["light_energy"]), 0.0, 1.0) * lighting.cave_sky * (1.0 - lighting.overcast)
	water_material.set_shader_parameter("under_sky", sky.lerp(sky * tint, 0.5) * clampf(0.15 + day, 0.0, 1.0))
	water_material.set_shader_parameter("under_deep", lk["colour"])
	water_material.set_shader_parameter("under_sun_dir", to_light)
	water_material.set_shader_parameter("under_sun", sun)
	var left: float = lk["left"]
	_light_mat.set_shader_parameter("strength", float(c["bed_light"]) * sun * amount)
	_light_mat.set_shader_parameter("surface_y", eye.y + depth)
	_light_mat.set_shader_parameter("fog_density", float(lk["density"]))
	_light_mat.set_shader_parameter("fade_m", float(c["bed_light_to_m"]))
	_light_mat.set_shader_parameter("sun_dir", to_light)
	var cam := player.camera
	var size := get_viewport().get_visible_rect().size
	var half := tan(deg_to_rad(cam.fov) * 0.5)
	_view_mat.set_shader_parameter("amount", amount)
	_view_mat.set_shader_parameter("cam_basis", cam.global_basis)
	_view_mat.set_shader_parameter("half_tan", Vector2(half * size.x / maxf(1.0, size.y), half))
	_view_mat.set_shader_parameter("sun_dir", to_light)
	_view_mat.set_shader_parameter("shafts", float(c["shafts"]) * sun * left)
	_view_mat.set_shader_parameter("shaft_colour", tint)
	WorldOrigin.place(_specks, eye)
	var bright := clampf(day * left, 0.03, 1.0)
	_speck_mat.albedo_color = Color(0.75 * bright, 0.8 * bright, 0.7 * bright, 0.45 * amount)


func _show(on: bool) -> void:
	_shown = on
	_light.visible = on
	_layer.visible = on
	_specks.visible = on
	_specks.emitting = on
	if on and is_inside_tree():
		_specks.restart()   # preprocessed, so the water is full of specks at once


## Bubbles carried down as the head goes under.
func _splash(eye: Vector3) -> void:
	WorldOrigin.place(_bubbles, eye - player.camera.global_basis.z * 0.7 - Vector3(0, 0.35, 0))
	_bubbles.restart()


static func _square_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	return m


func _make_specks() -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = SPECK_BOX
	pm.direction = Vector3(0.3, -1.0, 0.2)
	pm.spread = 70.0
	pm.initial_velocity_min = 0.02
	pm.initial_velocity_max = 0.09
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.4
	pm.scale_max = 1.4
	pm.alpha_curve = _fade_curve()
	return _particles(pm, SPECKS, 9.0, 0.012, _speck_mat, SPECK_BOX * 2.0)


func _make_bubbles() -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.45, 0.2, 0.45)
	pm.direction = Vector3.UP
	pm.spread = 14.0
	pm.initial_velocity_min = 0.35
	pm.initial_velocity_max = 0.9
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.35
	pm.scale_max = 1.3
	pm.alpha_curve = _fade_curve()
	var mat := _square_material()
	mat.albedo_color = Color(0.8, 0.9, 0.92, 0.5)
	var p := _particles(pm, BUBBLES, 1.5, 0.022, mat, Vector3(2, 3, 2))
	p.preprocess = 0.0
	p.one_shot = true
	p.explosiveness = 0.75
	return p


static func _particles(pm: ParticleProcessMaterial, count: int, life: float, size: float, mat: Material, reach: Vector3) -> GPUParticles3D:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = mat
	var p := GPUParticles3D.new()
	p.amount = count
	p.lifetime = life
	p.preprocess = life
	p.local_coords = false
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(-reach, reach * 2.0)
	p.process_material = pm
	p.draw_pass_1 = q
	return p


## In at the start of a speck's life and out at its end, never popping.
static func _fade_curve() -> CurveTexture:
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.0))
	c.add_point(Vector2(0.15, 1.0))
	c.add_point(Vector2(0.8, 1.0))
	c.add_point(Vector2(1.0, 0.0))
	var t := CurveTexture.new()
	t.curve = c
	return t
