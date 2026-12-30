class_name UnderwaterView
extends Node3D
## The world seen from under water (asked for by Kyle, 2026-12-28: "under
## water needs to look like you are under water"). Only a view: it watches
## where the local camera is and never changes the game, so it works the same
## on a co-op client. While the eye is under the drawn surface:
## - the water hides what is far off, darker the deeper you are and at night:
##   murky brown-green in lakes and ponds, blue at sea, greener and clearer in
##   rivers (Kyle, 2026-12-28)
##   (`WorldLighting.under`, which does the fog and dims the light);
## - the surface overhead is drawn from below (`eye_under` in
##   water.gdshader): the sky in a bright round window straight up, the dark
##   water mirrored outside it;
## - rippling light plays over the bed near the surface (underwater_light.gdshader);
## - the picture wavers and darkens to the edges, with faint shafts of sun
##   (underwater_view.gdshader), specks drift past and bubbles rise as you
##   go under;
## - in a river the current shows: specks, streaks of fine bubbles, wisps of
##   silt and the light on the bed all stream past at its own speed, each
##   streak lying along the flow whichever way you look (Kyle, 2026-12-28);
## - rain, snow and the clouds, which are above the water, aren't drawn.
## With the eye in the air nothing here is drawn, and each frame only looks up
## the block at the eye. Numbers: data/lighting.json "under_water".

const LIGHT_SHADER := preload("res://scripts/world/underwater_light.gdshader")
const VIEW_SHADER := preload("res://scripts/world/underwater_view.gdshader")
const STREAK_SHADER := preload("res://scripts/world/underwater_streak.gdshader")
const SPECKS := 260
const SPECK_BOX := Vector3(5.0, 3.5, 5.0)
const BUBBLES := 28
const STREAKS := 300
const STREAK_BOX := Vector3(3.2, 1.8, 3.2)
const STREAK_S := 2.2     # seconds a streak lasts
const SPECK_S := 9.0
const TILE_M := 3.2       # the net of light repeats this often (underwater_light.gdshader)

var world: VoxelWorld
var player: Player
var lighting: WorldLighting
var weather: WeatherView
var water_material: ShaderMaterial
var amount := 0.0   # 0..1, how far the look has come in (eased)
var depth := 0.0    # metres of water over the eye, as last seen under it
var salt := false   # sea water, as last seen under it
var flowing := 0.0  # 0 still water .. 1 a river, eased
var current := Vector2.ZERO   # the current round the eye (m/s, x and z), eased
var _carried := Vector2.ZERO  # how far the water has run past since the look came in (m)
var _light: MeshInstance3D
var _light_mat: ShaderMaterial
var _layer: CanvasLayer
var _view_mat: ShaderMaterial
var _specks: GPUParticles3D
var _speck_mat: StandardMaterial3D
var _bubbles: GPUParticles3D
var _streaks: GPUParticles3D
var _streak_mat: ShaderMaterial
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
	_streak_mat = ShaderMaterial.new()
	_streak_mat.shader = STREAK_SHADER
	_streaks = _make_streaks()
	add_child(_streaks)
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
## `daylight` 0 to 1 over it and `river` 0 (a lake or pond) to 1 (running water): {"colour" (what far things fade to, with the
## light left in it), "density" (of the fog), "left" (share of the light that
## gets this deep), "tint" (what the water does to white light)}.
static func look(depth_m: float, is_salt: bool, daylight: float, river := 0.0) -> Dictionary:
	var c := cfg()
	var kind: Dictionary = c["sea" if is_salt else "still"]
	var colour := _rgb(kind["colour"])
	var sight := float(kind["sight_m"])
	var dim := float(kind["dim_per_m"])
	if not is_salt and river > 0.0:
		var run: Dictionary = c["river"]
		colour = colour.lerp(_rgb(run["colour"]), river)
		sight = lerpf(sight, float(run["sight_m"]), river)
		dim = lerpf(dim, float(run["dim_per_m"]), river)
	var left := exp(-maxf(0.0, depth_m) * dim)
	var lit := maxf(float(c["min_light"]), clampf(daylight, 0.0, 1.0) * left)
	var top := maxf(0.01, maxf(colour.r, maxf(colour.g, colour.b)))
	return {
		"colour": Color(colour.r * lit, colour.g * lit, colour.b * lit),
		"density": 3.0 / maxf(1.0, sight),   # exp(-3): 5% of a thing's own colour left at sight_m
		"left": left,
		"tint": Color(colour.r / top, colour.g / top, colour.b / top),
	}


static func _rgb(a: Array) -> Color:
	return Color(a[0], a[1], a[2])


## How much of a river water with this current (m/s) is: 0 still, 1 running.
static func river_share(mps: float) -> float:
	var r: Dictionary = cfg()["river"]
	return smoothstep(float(r["still_mps"]), float(r["full_mps"]), mps)


## How long a streak is drawn out by a current (m/s): slack water leaves
## little more than a speck.
static func streak_m(mps: float) -> float:
	return clampf(mps * 0.4, 0.03, 0.26)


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
		# Eased, so the look doesn't jump from one column's current to the next's;
		# at once on going under.
		var ease := 1.0 if amount <= 0.0 else clampf(delta * 1.5, 0.0, 1.0)
		var now := Vector2.ZERO if salt else Swimming.current_at(world, eye)
		current = current.lerp(now, ease)
		flowing = lerpf(flowing, river_share(now.length()), ease)
		_carried += current * delta
	amount = move_toward(amount, 1.0 if d > 0.0 else 0.0, delta / maxf(0.01, float(cfg()["ease_s"])))
	_step(eye, d > 0.0)


func _step(eye: Vector3, under: bool) -> void:
	lighting.under = amount
	lighting.under_depth = depth
	lighting.under_salt = salt
	lighting.under_river = flowing
	water_material.set_shader_parameter("eye_under", 1.0 if under else 0.0)
	if _shown != (amount > 0.0):
		_show(amount > 0.0)
	# What falls and drifts over the water isn't seen from inside it.
	weather.rain.visible = not under
	weather.snow.visible = not under
	weather.splash.visible = not under
	weather.far_rain.visible = not under
	if not _shown:
		return
	if under:
		weather.clouds.visible = false   # (WeatherView.update shows them again each frame)
	var s := lighting.last
	var day := daylight_of(s) * lighting.cave_sky
	var lk := look(depth, salt, day, flowing)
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
	_light_mat.set_shader_parameter("carried", Vector2(fposmod(_carried.x, TILE_M), fposmod(_carried.y, TILE_M)))
	var cam := player.camera
	var size := get_viewport().get_visible_rect().size
	var half := tan(deg_to_rad(cam.fov) * 0.5)
	_view_mat.set_shader_parameter("amount", amount)
	_view_mat.set_shader_parameter("cam_basis", cam.global_basis)
	_view_mat.set_shader_parameter("half_tan", Vector2(half * size.x / maxf(1.0, size.y), half))
	_view_mat.set_shader_parameter("sun_dir", to_light)
	_view_mat.set_shader_parameter("shafts", float(c["shafts"]) * sun * left)
	_view_mat.set_shader_parameter("shaft_colour", tint)
	# Wisps of silt hang in the water of the world, and run with the current.
	_view_mat.set_shader_parameter("silt", 0.0 if salt else float(c["silt"]) * lerpf(0.6, 1.0, flowing))
	_view_mat.set_shader_parameter("silt_at", Vector3(fposmod(eye.x - _carried.x, 256.0), eye.y, fposmod(eye.z - _carried.y, 256.0)))
	_view_mat.set_shader_parameter("flow_dir", current.normalized() * flowing)
	_run_with(_specks, eye, SPECK_S)
	_run_with(_streaks, eye, STREAK_S)
	_streaks.emitting = flowing > 0.05
	var bright := clampf(day * left, 0.03, 1.0)
	_speck_mat.albedo_color = Color(0.75 * bright, 0.8 * bright, 0.7 * bright, 0.45 * amount)
	_streak_mat.set_shader_parameter("tint", Color(0.8 * bright, 0.9 * bright, 0.85 * bright, 0.5 * amount * flowing))
	_streak_mat.set_shader_parameter("length_m", streak_m(current.length()))


func _show(on: bool) -> void:
	_shown = on
	_light.visible = on
	_layer.visible = on
	_specks.visible = on
	_specks.emitting = on
	_streaks.visible = on
	_streaks.emitting = on
	if on and is_inside_tree():
		_specks.restart()   # preprocessed, so the water is full of specks at once


## Let new particles of `p` run with the current. They start upstream by half
## of what they will travel, so they pass the eye at the middle of their life.
func _run_with(p: GPUParticles3D, eye: Vector3, life: float) -> void:
	var m: ParticleProcessMaterial = p.process_material
	var v := Vector3(current.x, 0.0, current.y)
	var mps := v.length()
	WorldOrigin.place(p, eye - v * minf(life * 0.5, 3.0))
	if mps < 0.05:
		if m.spread != 70.0:
			m.direction = Vector3(0.3, -1.0, 0.2)
			m.spread = 70.0
			m.initial_velocity_min = 0.02
			m.initial_velocity_max = 0.09
		return
	if m.spread != 70.0 and m.direction.distance_to(v / mps) < 0.02 and absf(m.initial_velocity_max - mps * 1.15) < 0.03:
		return
	m.direction = v / mps
	m.spread = 5.0
	m.initial_velocity_min = mps * 0.8
	m.initial_velocity_max = mps * 1.15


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
	return _particles(pm, SPECKS, SPECK_S, 0.012, _speck_mat, SPECK_BOX * 2.0)


## Fine bubbles and silt drawn out along the current.
func _make_streaks() -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = STREAK_BOX
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.5
	pm.scale_max = 1.3
	pm.alpha_curve = _fade_curve()
	# Along its velocity in the world. (The particle node's own billboard
	# alignments lay it flat to the camera, so it turned with the view.)
	pm.particle_flag_align_y = true
	var p := _particles(pm, STREAKS, STREAK_S, 1.0, _streak_mat, SPECK_BOX * 2.0)   # the shader sizes it
	return p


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
	var p := _particles(pm, BUBBLES, 1.5, 0.015, mat, Vector3(2, 3, 2))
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
