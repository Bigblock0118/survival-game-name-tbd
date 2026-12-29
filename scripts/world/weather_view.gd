class_name WeatherView
extends Node3D
## How the weather looks around the camera (seasons and weather; better
## weather effects and wind, asked for by Block 2026-12-18; first draft).
## Client side only: reads Weather and Wind for the clock's time and draws;
## never changes the game.
##
## - Rain: thin streaks along their own velocity (rain_streak.gdshader), so
##   wind slants them, with a splash where each drop lands (a sub-emitter at
##   collision). RainLook adds the rain further off and drips off roof edges. Drops stop on whatever is overhead (a height-field collider
##   that follows the camera), so rain doesn't fall inside a roofed hut.
## - Snow: soft flakes, blown sideways by the wind and swirling.
## - Clouds: a deck drifting with the wind (clouds.gdshader), as thick as
##   Weather's cloud; the sky's own colours stay the lighting's job.
## - Lightning in thunderstorms (Weather.lightning): a flash on the clouds
##   and the land (`flash`, read by main for WorldLighting) and the signal
##   `lightning_struck` (Ambience plays the thunder after the light).
##   Ground strikes near the camera (Lightning, Block 2026-12-18) flash too
##   and draw a bolt down to what they hit (`Lightning.target`), the same
##   strikes the authority sets alight, worked out from the clock and seed.
## - The shader globals in project.godot [shader_globals], for everything
##   else that moves in the wind or looks wet: wind_dir, wind_strength and
##   wind_gust (plants, leaves, tall grass, water waves), rain_wet (ground
##   darkening after rain, Weather.ground_wet) and rain_rate (rings on water).
## - Fire smoke (FireModels.SMOKE_GROUP) leans downwind.
## No texture files.

signal lightning_struck(strike: Dictionary)

const AREA_M := 22.0          # half-width of the box drops fall in
const HEIGHT_M := 14.0
const RAIN_MAX := 16000
const SNOW_MAX := 4000
const SPLASH_MAX := 8000
const SPLASH_PER_DROP := 3   # droplets thrown up by each drop (1 on the Low preset)
const RAIN_FALL_MS := 9.0     # drops fall at about this speed
const SNOW_FALL_MS := 1.1
const SNOW_BLOW_MAX := 5.0    # flakes blow sideways at most this fast (m/s)
const STRENGTH_FULL_MS := 14.0  # wind_strength is 1 at this mean speed
const CLOUD_SPEED := 0.0012   # deck drift, km per second per m/s of wind
const CLOUD_LAYER := 1 << 19  # render layer the cloud deck is on, kept out of the drop collider
const DROP_LAYER := 1 << 18   # rain, snow and splashes: drawn, but not a roof for each other

var world: VoxelWorld   # for the local weather (Weather.place; set by main)
var entities: EntityManager   # what ground strikes hit (Lightning.target; set by main)
const BOLT_REACH_M := 768.0   # ground strikes seen and heard this far from the camera (Block, question 550: seen more often)
const BOLT_S := 0.6           # a bolt shows this long (real seconds), flickering with its return strokes
## Brightness of a bolt over its life (0 = struck, 1 = gone): the first
## stroke, a dim gap, two return strokes down the same channel, then fading.
const BOLT_STROKES := [[0.0, 1.0], [0.12, 0.25], [0.22, 1.0], [0.3, 0.3], [0.38, 0.9], [0.5, 0.6], [1.0, 0.0]]
var _ground_min := -1         # minute _ground was worked out for
var _ground := []             # its ground strikes near the camera
var _ground_done := {}        # "minute:cell" -> true, flashed
var _bolt: MeshInstance3D
var _bolt_mat: StandardMaterial3D
var _bolt_t := 0.0
var rain: GPUParticles3D
var far_rain: RainLook
var haze := 0.0             # how hard it rains, for the haze (WorldLighting.rain_haze)
var snow: GPUParticles3D
var splash: GPUParticles3D
var blizzard: BlizzardSnow    # the driven snow of a blizzard
var collider: GPUParticlesCollisionHeightField3D
var clouds: MeshInstance3D
var cloud_mat: ShaderMaterial
var rain_mat: ShaderMaterial
var snow_mat: StandardMaterial3D
var precip := 0.0
var kind := "none"
var cloud := 0.0
var wind := {}
var wet := 0.0
var strength := 0.0           # 0-1 wind_strength last passed to the shaders
var flash := 0.0              # 0-1 lightning light now, decaying
var light := 1.0              # how bright the sky's light is, 0-1 (set_light)
var _flash_t := -1.0
var _flicker := 0.0
var _cloud_off := Vector2.ZERO
var _slow := 0.0
var _gust := 0.0
var _drops_s := 0.0           # seconds the last drops or flakes may still be falling


func _ready() -> void:
	name = "WeatherView"
	rain_mat = ShaderMaterial.new()
	rain_mat.shader = load("res://scripts/world/rain_streak.gdshader")
	rain_mat.set_shader_parameter("width_m", 0.012)
	rain_mat.set_shader_parameter("near_m", 0.9)   # no thick bars by the eye
	rain = _make(RAIN_MAX, _rain_mesh(), Vector3(0, -RAIN_FALL_MS, 0), 1.4, 0.03, true)
	snow = _make(SNOW_MAX, _snow_mesh(), Vector3(0, -SNOW_FALL_MS, 0), 12.0, 0.6, false)
	splash = _make_splash()
	far_rain = RainLook.new()
	add_child(far_rain)
	blizzard = BlizzardSnow.new()
	add_child(blizzard)
	var rm: ParticleProcessMaterial = rain.process_material
	rm.sub_emitter_mode = ParticleProcessMaterial.SUB_EMITTER_AT_COLLISION
	rm.sub_emitter_amount_at_collision = SPLASH_PER_DROP
	rain.sub_emitter = rain.get_path_to(splash)
	collider = GPUParticlesCollisionHeightField3D.new()
	collider.size = Vector3(AREA_M * 2.0, HEIGHT_M * 2.0, AREA_M * 2.0)
	collider.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_256
	collider.follow_camera_enabled = true
	collider.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_ALWAYS
	# The cloud dome around the camera would read as a roof over everything,
	# and drops drawn into the height field would stop the drops behind them.
	collider.heightfield_mask = 0xFFFFF & ~CLOUD_LAYER & ~DROP_LAYER
	add_child(collider)
	clouds = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	# A hemisphere's height is its top above the base, not the full sphere's:
	# 2.0 put the top past the far plane, which cut a round hole overhead.
	sphere.height = 1.0
	sphere.radial_segments = 32
	sphere.rings = 16
	sphere.is_hemisphere = true
	clouds.mesh = sphere
	cloud_mat = ShaderMaterial.new()
	cloud_mat.shader = load("res://scripts/world/clouds.gdshader")
	cloud_mat.render_priority = -100   # behind rain and water
	clouds.material_override = cloud_mat
	clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clouds.layers = CLOUD_LAYER
	clouds.extra_cull_margin = 16384.0
	clouds.visible = false
	add_child(clouds)


func _make(count: int, mesh: Mesh, vel: Vector3, life: float, spread: float, align: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = count
	p.lifetime = life
	p.preprocess = life
	p.local_coords = false
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-AREA_M * 2.0, -HEIGHT_M * 1.5, -AREA_M * 2.0), Vector3(AREA_M * 4.0, HEIGHT_M * 3.0, AREA_M * 4.0))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.layers = DROP_LAYER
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
	m.particle_flag_align_y = align
	if not align:   # snow swirls
		m.turbulence_enabled = true
		m.turbulence_noise_strength = 0.6
		m.turbulence_noise_scale = 6.0
	m.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	p.process_material = m
	p.draw_pass_1 = mesh
	add_child(p)
	return p


## Tiny droplets thrown up where a drop lands (rain's sub-emitter).
func _make_splash() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = SPLASH_MAX
	p.lifetime = 0.3
	p.local_coords = false
	p.emitting = false
	p.visibility_aabb = rain.visibility_aabb
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.layers = DROP_LAYER
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3.UP
	m.spread = 55.0
	m.initial_velocity_min = 0.7
	m.initial_velocity_max = 1.7
	m.gravity = Vector3(0, -9.8, 0)
	m.scale_min = 0.6
	m.scale_max = 1.2
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.065)
	q.material = _mat(Color(0.76, 0.79, 0.83, 0.65), BaseMaterial3D.BILLBOARD_PARTICLES)
	p.draw_pass_1 = q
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


func _rain_mesh() -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)   # the shader sizes it (width_m, length_m)
	q.material = rain_mat
	return q


func _snow_mesh() -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.07)
	snow_mat = _mat(Color(0.96, 0.97, 1.0, 0.85), BaseMaterial3D.BILLBOARD_ENABLED)
	q.material = snow_mat
	return q


## From main with the lighting's latest state (WorldLighting.last): tints
## the clouds and dims rain and snow at night.
func set_light(s: Dictionary) -> void:
	if s.is_empty():
		return
	var day := 1.0 if not bool(s.get("light_is_moon", false)) else 0.0
	var energy := clampf(float(s.get("light_energy", 1.0)), 0.0, 1.0) * day
	var amb := clampf(float(s.get("ambient_energy", 0.5)), 0.0, 1.0)
	light = clampf(maxf(energy, amb * 0.6), 0.06, 1.0)
	var hor: Color = s.get("sky_horizon", Color(0.7, 0.78, 0.86))
	var sun: Color = s.get("light_color", Color.WHITE)
	var lit := hor.lerp(sun, 0.35).lerp(Color(1, 1, 1), 0.35 * light) * (0.35 + 0.75 * light)
	cloud_mat.set_shader_parameter("lit_col", Color(minf(lit.r, 1.0), minf(lit.g, 1.0), minf(lit.b, 1.0)))
	cloud_mat.set_shader_parameter("dark_col", lit * 0.5)
	# Drops and flakes catch the light from the whole sky, so they stay
	# visible under heavy cloud; at night they fade with it.
	var shine := 0.5 + 0.5 * light
	rain_mat.set_shader_parameter("light", shine)
	snow_mat.albedo_color = Color(0.96 * shine, 0.97 * shine, 1.0 * shine, 0.85)
	blizzard.set_light(shine)


## From main: how far the cloud deck is lost in a blizzard (WorldLighting.blizzard),
## and the colour of the air it is lost in, so the land doesn't fade under a dark, clear sky.
func set_veil(share: float, air: Color) -> void:
	cloud_mat.set_shader_parameter("veil", clampf(share, 0.0, 1.0))
	var lin := air.srgb_to_linear()
	cloud_mat.set_shader_parameter("veil_col", Vector3(lin.r, lin.g, lin.b))
	far_rain.set_air(air)


## Each frame from main: the weather at the clock's time, around `cam`.
## `far_m` is the camera's far plane (the cloud deck sits just inside it).
func update(hours: float, cam: Vector3, delta := 0.016, far_m := 180.0) -> void:
	var where := Weather.place(world, cam)   # local weather (question 203)
	var w := Weather.report(hours, float(where["lat"]), where)
	precip = float(w["precip"])
	kind = str(w["kind"])
	cloud = float(w["cloud"])
	wind = Wind.at(hours, where)
	var mean := float(wind["mean_ms"])
	var dir: Vector2 = wind["dir"]
	_gust = lerpf(_gust, float(wind["gust"]), clampf(delta * 3.0, 0.0, 1.0))
	strength = clampf(mean / STRENGTH_FULL_MS, 0.0, 1.0)
	RenderingServer.global_shader_parameter_set("wind_dir", dir)
	RenderingServer.global_shader_parameter_set("wind_strength", strength)
	RenderingServer.global_shader_parameter_set("wind_gust", _gust * strength)
	RenderingServer.global_shader_parameter_set("rain_rate", precip if kind == "rain" else 0.0)
	_slow -= delta
	if _slow <= 0.0:
		_slow = 1.0
		wet = Weather.ground_wet(hours, where)
		RenderingServer.global_shader_parameter_set("rain_wet", wet)
		SeasonLook.apply(hours, float(where["lat"]), Climate.cool_at(world, cam))   # leaf colour and fall, dry grass (question 202), frost
		_blow_smoke(dir, mean)
	_step_lightning(hours, delta, where)
	_step_ground_strikes(hours, cam, delta)
	# Drops and flakes fly with the wind; the box they start in moves upwind
	# so they still land around the camera.
	var speed := float(wind["speed_ms"])
	var rain_h := Vector2(dir.x, dir.y) * speed * 0.9
	var snow_h := Vector2(dir.x, dir.y) * minf(speed * 0.6, SNOW_BLOW_MAX)
	var storm := Blizzards.strength(w)
	blizzard.update(storm, dir * float(Blizzards.cfg()["flake_mps"]) * lerpf(0.7, 1.0, storm), cam)
	var top := cam + Vector3(0, HEIGHT_M * 0.35, 0)
	var rain_back := rain_h * (HEIGHT_M * 0.6 / RAIN_FALL_MS)
	var snow_back := (snow_h * (HEIGHT_M * 0.6 / SNOW_FALL_MS)).limit_length(AREA_M * 0.8)
	WorldOrigin.place(rain, top - Vector3(rain_back.x, 0, rain_back.y))
	WorldOrigin.place(snow, top - Vector3(snow_back.x, 0, snow_back.y))
	aim(rain, Vector3(rain_h.x, -RAIN_FALL_MS, rain_h.y))
	aim(snow, Vector3(snow_h.x, -SNOW_FALL_MS, snow_h.y))
	haze = precip if kind == "rain" else 0.0
	var few := RainLook.low()
	rain.amount_ratio = haze * (RainLook.LOW_SHARE if few else 1.0)
	var per := 1 if few else SPLASH_PER_DROP
	var rm: ParticleProcessMaterial = rain.process_material
	if rm.sub_emitter_amount_at_collision != per:
		rm.sub_emitter_amount_at_collision = per
	snow.amount_ratio = precip * (1.0 - storm) if kind == "snow" else 0.0   # the storm brings its own flakes
	rain.emitting = kind == "rain" and precip > 0.0
	snow.emitting = kind == "snow" and precip > 0.0
	_drops_s = snow.lifetime + 1.0 if rain.emitting or snow.emitting else maxf(0.0, _drops_s - delta)
	_collide(_drops_s > 0.0, cam)
	far_rain.update(haze, rain_h, cam, world, delta)
	# Heavier rain is drawn a little longer.
	rain_mat.set_shader_parameter("length_m", 0.35 + 0.3 * precip)
	# Clouds.
	_cloud_off += dir * mean * CLOUD_SPEED * delta
	clouds.visible = cloud > 0.02 and not Climate.is_fixed()
	if clouds.visible:
		WorldOrigin.place(clouds, cam)
		clouds.scale = Vector3.ONE * far_m * 0.85
		cloud_mat.set_shader_parameter("cover", cloud)
		cloud_mat.set_shader_parameter("offset", _cloud_off)
		cloud_mat.set_shader_parameter("flash", flash)


## The ground map the drops stop on is the scene drawn again from above,
## every frame while it follows the camera (about 5 % of the graphics card's
## time on lavapipe, whatever the weather). It is drawn only while drops or
## flakes are falling, and left still (not drawn) in dry weather.
func _collide(on: bool, cam: Vector3) -> void:
	if on:
		WorldOrigin.place(collider, cam)
	if on == collider.visible:
		return
	collider.visible = on
	collider.follow_camera_enabled = on
	collider.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_ALWAYS if on else GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED


static func aim(p: GPUParticles3D, vel: Vector3) -> void:
	var m: ParticleProcessMaterial = p.process_material
	var d := vel.normalized()
	if m.direction.distance_to(d) < 0.01:
		return
	m.direction = d
	m.initial_velocity_min = vel.length() * 0.9
	m.initial_velocity_max = vel.length() * 1.1


## Fire smoke leans downwind (stronger wind, flatter smoke).
func _blow_smoke(dir: Vector2, mean_ms: float) -> void:
	if not is_inside_tree():
		return
	var push := minf(mean_ms * 0.07, 1.2)
	var g := Vector3(dir.x * push + 0.02, 0.12, dir.y * push + 0.01)
	for n in get_tree().get_nodes_in_group(FireModels.SMOKE_GROUP):
		(n as CPUParticles3D).gravity = g


## A strike in the current game minute flashes once when its time comes;
## near strikes flicker. Thunder is Ambience's (lightning_struck).
func _step_lightning(hours: float, delta: float, where: Dictionary = {}) -> void:
	flash = maxf(0.0, flash - delta * 5.0)
	if _flicker > 0.0:
		_flicker -= delta
		if _flicker <= 0.0:
			flash = maxf(flash, 0.6)
	var s := Weather.lightning(hours, where)
	if s.is_empty() or hours < float(s["t"]) or is_equal_approx(float(s["t"]), _flash_t):
		return
	_flash_t = float(s["t"])
	_flash_from(s)


func _flash_from(s: Dictionary) -> void:
	var near := float(Weather.cfg("storms")["near_m"])
	var dist := float(s["dist_m"])
	flash = clampf(float(s["power"]) * near * 4.0 / maxf(dist, near * 4.0), 0.15, 1.0)
	if dist < near * 6.0:
		_flicker = 0.12
	lightning_struck.emit(s)


## Ground strikes (Lightning) near the camera: a flash, thunder and a bolt
## down to what each one hits.
func _step_ground_strikes(hours: float, cam: Vector3, delta: float) -> void:
	if _bolt != null and _bolt.visible:
		_bolt_t -= delta
		_bolt_mat.albedo_color.a = bolt_alpha(1.0 - _bolt_t / BOLT_S)
		if _bolt_t <= 0.0:
			_bolt.visible = false
	if world == null or Climate.is_fixed():
		return
	var minute := floori(hours * 60.0)
	if minute != _ground_min:
		_ground_min = minute
		_ground = Lightning.strikes_near(world, cam, BOLT_REACH_M, minute)
		for k in _ground_done.keys():
			if int(str(k).get_slice(":", 0)) < minute - 1:
				_ground_done.erase(k)
	for g in _ground:
		var key := "%d:%s" % [minute, str(g["cell"])]
		if hours < float(g["t"]) or _ground_done.has(key):
			continue
		_ground_done[key] = true
		var hit := Lightning.target(world, entities, float(g["x"]), float(g["z"]))
		var end := Vector3(float(g["x"]), Lightning.ground_y(world, floori(float(g["x"])), floori(float(g["z"]))), float(g["z"]))
		if not hit.is_empty():
			end = hit["pos"]
		var v := Vector2(end.x - cam.x, end.z - cam.z)
		_flash_from({"t": g["t"], "dist_m": maxf(Vector3(end - cam).length(), 5.0),
			"bearing_deg": rad_to_deg(atan2(v.x, -v.y)), "power": g["power"]})
		var cell: Vector2i = g["cell"]
		_show_bolt(end, (cell.x * 73856093) ^ (cell.y * 19349663) ^ minute, Vector3(end - cam).length())


## A bolt the Block prank calls down at `at` (BlockPrank): flash, thunder and bolt like a ground strike.
# PRANK: remove before release (Kyle, 2026-12-24)
func show_prank_strike(at: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	var from := WorldOrigin.world_of(cam) if cam != null else at
	var v := Vector2(at.x - from.x, at.z - from.z)
	_flash_from({"t": 0.0, "dist_m": maxf(Vector3(at - from).length(), 5.0),
		"bearing_deg": rad_to_deg(atan2(v.x, -v.y)), "power": 1.0})
	_show_bolt(at, hash(at), Vector3(at - from).length())


## How bright a bolt is at `f` of its life (0-1), between the BOLT_STROKES keys.
static func bolt_alpha(f: float) -> float:
	var prev: Array = BOLT_STROKES[0]
	for k in BOLT_STROKES:
		if f < float(k[0]):
			var t := (f - float(prev[0])) / maxf(0.001, float(k[0]) - float(prev[0]))
			return clampf(lerpf(float(prev[1]), float(k[1]), t), 0.0, 1.0)
		prev = k
	return 0.0


## A jagged bolt from the cloud base down to `end`: crossed ribbons, so it
## shows from every side, wider the further off it is so a far one still
## reads as a bolt. Look only.
func _show_bolt(end: Vector3, seed_n: int, dist := 0.0) -> void:
	if _bolt == null:
		_bolt = MeshInstance3D.new()
		_bolt_mat = StandardMaterial3D.new()
		_bolt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_bolt_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_bolt_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_bolt_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_bolt_mat.albedo_color = Color(0.85, 0.9, 1.0, 1.0)
		_bolt.material_override = _bolt_mat
		_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bolt.layers = DROP_LAYER
		_bolt.extra_cull_margin = 4096.0
		add_child(_bolt)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var pts := PackedVector3Array()
	var top := end + Vector3(rng.randf_range(-15.0, 15.0), 140.0, rng.randf_range(-15.0, 15.0))
	var n := 14
	for i in n + 1:
		var f := float(i) / float(n)
		var p := top.lerp(end, f)
		if i > 0 and i < n:
			p += Vector3(rng.randf_range(-4.0, 4.0), 0.0, rng.randf_range(-4.0, 4.0)) * (1.0 - f * 0.6)
		pts.append(p)
	var verts := PackedVector3Array()
	for i in n:
		var a := pts[i]
		var b := pts[i + 1]
		var w := (0.35 + 0.25 * (1.0 - float(i) / float(n))) * clampf(dist / 150.0, 1.0, 4.0)
		for side: Vector3 in [Vector3(w, 0, 0), Vector3(0, 0, w)]:
			verts.append_array([a - side, a + side, b + side, a - side, b + side, b - side])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_bolt.mesh = m
	_bolt_t = BOLT_S
	_bolt_mat.albedo_color.a = bolt_alpha(0.0)
	_bolt.visible = true
