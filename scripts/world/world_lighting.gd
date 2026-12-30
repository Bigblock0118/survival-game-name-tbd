class_name WorldLighting
extends Node
## The world's light (asked for by Block: immersive lighting, moonlight with
## moon phases). Builds the WorldEnvironment, the sky (`sky.gdshader`) and one
## shadowed DirectionalLight3D, then sets them each frame from `SkyLight.state`:
## the sun by day, the moon by night (its light follows the phase), coloured
## twilight, stars, morning mist and fog that blends into the sky. Look only:
## gameplay daylight stays `GameClock.daylight`.
##
## Hooks for weather and seasons (world generation phase 2): set `overcast`
## (0-1) and, later, the declination and latitude SkyLight reads.

const SKY_SHADER := "res://scripts/world/sky.gdshader"

var env: Environment
var sun: DirectionalLight3D   # the sun by day, the moon by night
var sky_mat: ShaderMaterial
## Eye adaptation (Block, question 152): how far the eye has opened up (1 =
## not at all, up to `eyes.max_boost`). See `SkyLight.eye_target`.
var eye := 1.0
var adapt := true
## Weather hook: 0 clear, 1 fully overcast (main sets it from `Weather.at`).
var overcast := 0.0
## How hard it rains, 0-1 (WeatherView.haze, set by main): more haze and a
## little less light (data/lighting.json "rain"; Block, 2026-12-29).
var rain_haze := 0.0
## How dreary the day looks, 0-1 (DrearyDays.strength; main sets it with
## `overcast`). None of it reaches underground or under water.
var dreary := 0.0
var _dreary_set := -1.0
## Seasons hook: the sun's declination in degrees (NAN = the data's fixed
## value; main sets it from `Calendar.light_phase`).
var declination := NAN
## Graphics "Night brightness" as a multiplier (1 = as tuned).
var night_mult := 1.0
var flash := 0.0           # lightning light 0-1 (WeatherView.flash, set by main)
## Daylight share at the eye underground (Caves.eye_sky, set by main; 1 in
## the open): dims the ambient light on everything that isn't a block face
## (those carry their own, question 661), and the sun or moon (whose
## shadows through thick rock can leak), by up to caves.json eye_dim.
var cave_sky := 1.0
## The graphics option "Shadows" (apply_graphics). The light draws its shadows
## only while this is on and it gives some light (`update`).
var shadows_on := true
var last := {}
var _view_m := 160.0
## Sea fog where the eye is, 0-1, eased (SeaFog; Kyle, question 4954).
var sea_fog := 0.0
var fog_wanted := true   # the F6 Fog switch: off hides every kind of fog (Kyle, 2026-12-26)
## Under water (UnderwaterView, which sets these; Kyle, 2026-12-28): how far
## the look has come in (0-1), the water over the eye and whether it is the sea.
var under := 0.0
var under_depth := 0.0
var under_salt := false
var under_river := 0.0   # 0 a lake or pond .. 1 running water
var _under_was := false
var _sea_fog_target := 0.0
var _sea_fog_t := 0.0
## The whiteout where the eye is, 0-1, eased (Blizzards; Kyle, 2026-12-28).
var blizzard := 0.0
var _blizzard_target := 0.0
var _blizzard_t := 0.0
var _mist_y := NAN
var _sky_key := Vector4(INF, INF, INF, INF)
var _star_key := Vector2(INF, INF)
## Where the eye is (update), for the turning sky's latitude.
var _eye_z := 0.0
var _hours := 0.0


func _init() -> void:
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load(SKY_SHADER)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	# The sky changes slowly: spread its reflection map over frames.
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# The light in the shade comes partly from the sky (Block, 2026-12-28), so
	# a top in shadow is cooler than an underside: see _split_ambient.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# AgX (Block, 2026-12-28): bright colours fade toward white instead of
	# clipping, so fire, sunsets and snow keep their shape.
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = float(SkyLight.cfg().get("exposure", 1.0))
	env.tonemap_agx_white = float(SkyLight.cfg()["agx"]["white"])
	env.tonemap_agx_contrast = float(SkyLight.cfg()["agx"]["contrast"])
	env.adjustment_enabled = true
	env.adjustment_saturation = float(SkyLight.cfg()["agx"]["saturation"])
	# Where the Ambient occlusion option is on (main.apply_graphics): short and
	# gentle, so placed things, animals and feet sit on the ground.
	var ao: Dictionary = SkyLight.cfg()["ssao"]
	env.ssao_radius = float(ao["radius_m"])
	env.ssao_intensity = float(ao["intensity"])
	env.ssao_power = float(ao["power"])
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	var fc: Dictionary = SkyLight.cfg()["fog"]
	env.fog_sun_scatter = float(fc["sun_scatter"])
	env.fog_aerial_perspective = float(fc["aerial_perspective"])
	env.fog_sky_affect = float(fc["sky_affect"])
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.2
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_blur = 1.5
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY   # the sky draws its own discs
	add_child(sun)


## Look up the sea fog where the eye is, twice a second (main, each frame).
func follow_sea_fog(world: VoxelWorld, pos: Vector3, hours: float, delta: float) -> void:
	_sea_fog_t -= delta
	if _sea_fog_t > 0.0:
		return
	_sea_fog_t = 0.5
	_sea_fog_target = SeaFog.strength(world, pos, hours)


## Look up the whiteout where the eye is, twice a second (main, each frame).
func follow_blizzard(world: VoxelWorld, eye: Vector3, hours: float, delta: float) -> void:
	_blizzard_t -= delta
	if _blizzard_t > 0.0:
		return
	_blizzard_t = 0.5
	_blizzard_target = Blizzards.whiteout(world, eye, hours)


## Fog density for a view distance: thicker for a shorter view, so it hides
## where the drawn land ends, but never thicker than at `fog.min_view_m`
## (Medium's 160 m), so Low isn't hazy close up (Kyle, 2026-12-25).
static func fog_density_for(view_m: float) -> float:
	var fc: Dictionary = SkyLight.cfg()["fog"]
	return float(fc["density_per_view"]) / maxf(view_m, float(fc["min_view_m"]))


## The sun's shadow map (pixels a side) for a shadow distance: up to Medium's
## 60 m half of High's, about the same detail on the ground at a quarter of the
## work (speed on weaker PCs).
static func shadow_map_size(shadow_m: float) -> int:
	return 2048 if shadow_m <= 60.0 else 4096


## Graphics options that touch the light (main.apply_graphics).
func apply_graphics(view_m: float, shadows: bool, shadow_m: float, bloom: bool, night_pct: float, adapt := true) -> void:
	self.adapt = adapt
	_view_m = view_m
	env.fog_density = fog_density_for(view_m)
	env.glow_enabled = bloom
	shadows_on = shadows
	sun.shadow_enabled = shadows and sun.light_energy > 0.0
	sun.directional_shadow_max_distance = shadow_m
	RenderingServer.directional_shadow_atlas_set_size(shadow_map_size(shadow_m), true)
	var span: Array = SkyLight.cfg()["night"]["brightness_span"]
	night_mult = lerpf(float(span[0]), float(span[1]), clampf(night_pct / 100.0, 0.0, 1.0))


## Set the light for a game time (hours since the start). `eye` is where the
## camera is, for the morning mist that lies over low ground.
func update(total_hours: float, eye_pos: Vector3, delta: float, shelter := "none", local_light := false) -> void:
	var s := SkyLight.state(total_hours, night_mult, overcast, declination, dreary)
	last = s
	var ld: Vector3 = s["light_dir"]
	if ld.y > 0.02:
		sun.basis = Basis.looking_at(-ld, Vector3.UP if absf(ld.y) < 0.99 else Vector3.FORWARD)
	sun.light_energy = float(s["light_energy"]) if ld.y > 0.02 else 0.0
	# Deep in a cave the sun and moon don't reach the eye's surroundings
	# (their shadows through thick rock can leak; question 661).
	var cave_mult := 1.0 - float(GameData.caves_cfg().get("eye_dim", 0.9)) * (1.0 - clampf(cave_sky, 0.0, 1.0))
	sun.light_energy *= cave_mult
	# A light that gives no light (the sun just under the horizon, the moon
	# set or new) shadows nothing you can see, but its shadow pass still drew
	# every caster in reach: about half the frame on the graphics card on a
	# moonless night (snow and low sun GPU pass, 2026-12-23). The picture is
	# the same either way.
	sun.shadow_enabled = shadows_on and sun.light_energy > 0.0
	# A light within a few degrees of the horizon fills the shadow map many
	# layers deep: one split instead of two then (Block, question 3310).
	var low := ld.y < sin(deg_to_rad(float(SkyLight.cfg()["sun"].get("one_split_below_deg", 5.0))))
	var mode := DirectionalLight3D.SHADOW_ORTHOGONAL if low else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	if sun.directional_shadow_mode != mode:
		sun.directional_shadow_mode = mode
	sun.light_color = s["light_color"]
	# Moonlight shadows are softer and fainter.
	sun.shadow_opacity = 0.6 if bool(s["light_is_moon"]) else 1.0
	env.ambient_light_color = s["ambient"]
	env.ambient_light_energy = (float(s["ambient_energy"]) + flash * 1.6) * cave_mult
	env.background_energy_multiplier = 1.0 + flash * 2.5
	env.fog_enabled = fog_wanted
	env.fog_light_color = s["fog"]
	env.fog_light_energy = float(s["fog_energy"]) * cave_mult
	# Sea fog (question 4954): thicker fog toward a few tens of metres of
	# sight, greyed toward the daylight's own white.
	sea_fog = lerpf(sea_fog, _sea_fog_target, clampf(delta * 0.25, 0.0, 1.0)) if delta > 0.0 else _sea_fog_target
	# The haze lies over the sky by day only: at night it would hide the stars
	# you find your way by (Kyle, 2026-12-24).
	var fog_cfg: Dictionary = SkyLight.cfg()["fog"]
	var sky_haze := lerpf(float(fog_cfg["sky_affect"]), float(fog_cfg["sky_affect_night"]), float(s["stars"]))
	env.fog_sky_affect = sky_haze
	var base := fog_density_for(_view_m)   # Low keeps Medium's fog once sea fog clears (the fixes pack, 897)
	if sea_fog > 0.001:
		var sf := SeaFog.cfg()
		env.fog_density = lerpf(base, maxf(base, SeaFog.density(float(sf["view_m"]))), sea_fog)
		var grey := Color(sf["colour"][0], sf["colour"][1], sf["colour"][2]) * clampf(float(s["ambient_energy"]) / 0.6, 0.05, 1.0)
		env.fog_light_color = (s["fog"] as Color).lerp(grey, sea_fog)
		env.fog_sun_scatter = float(SkyLight.cfg()["fog"]["sun_scatter"]) * (1.0 - sea_fog)
		env.fog_sky_affect = lerpf(sky_haze, 1.0, sea_fog)   # the sky and sun lost in it
	elif env.fog_density != base:
		env.fog_density = base
		env.fog_sun_scatter = float(SkyLight.cfg()["fog"]["sun_scatter"])
	_rain()
	# A blizzard's whiteout, over whatever fog there is: it hides the sky, the
	# sun and everything past a few metres.
	blizzard = lerpf(blizzard, _blizzard_target, clampf(delta * 0.6, 0.0, 1.0)) if delta > 0.0 else _blizzard_target
	if blizzard > 0.001:
		var bc := Blizzards.cfg()
		# By sight, not density, so the view closes in evenly as it thickens.
		var see := lerpf(3.0 / env.fog_density, float(bc["view_m"]), sqrt(blizzard))
		env.fog_density = maxf(env.fog_density, SeaFog.density(see))
		var white := Color(bc["colour"][0], bc["colour"][1], bc["colour"][2]) * clampf(float(s["ambient_energy"]) / 0.6, 0.05, 1.0)
		env.fog_light_color = env.fog_light_color.lerp(white, blizzard)
		env.fog_sun_scatter *= 1.0 - blizzard
		env.fog_sky_affect = lerpf(env.fog_sky_affect, 1.0, blizzard)
	# Morning mist: height fog that settles a little below the eye and
	# follows the ground slowly as you move.
	var fc: Dictionary = SkyLight.cfg()["fog"]
	var target_y := eye_pos.y - float(fc["mist_above_m"])
	_mist_y = target_y if is_nan(_mist_y) else lerpf(_mist_y, target_y, clampf(delta * 0.3, 0.0, 1.0))
	env.fog_height = _mist_y
	env.fog_height_density = float(fc["mist_density"]) * float(s["mist"])
	_go_under(s)
	_update_sky(s)
	_split_ambient(s)
	_show_dreary(dreary * clampf(cave_sky, 0.0, 1.0) * (1.0 - under))
	_hours = total_hours
	_eye_z = eye_pos.z
	_update_stars(float(s["stars"]))
	# The eye opens slowly in the dark and closes fast in bright light.
	var target := SkyLight.eye_target(s, shelter, local_light) if adapt else 1.0
	var ey: Dictionary = SkyLight.cfg()["eyes"]
	var secs := float(ey["dark_s"]) if target > eye else float(ey["light_s"])
	eye = lerpf(eye, target, clampf(delta / maxf(0.01, secs) * 3.0, 0.0, 1.0)) if delta > 0.0 else target
	env.tonemap_exposure = float(SkyLight.cfg().get("exposure", 1.0)) * eye


## Rain thickens the air and takes some of its light; none of it underground.
## Over what `update` has just set, so nothing of it is left once dry.
func _rain() -> void:
	var r := rain_haze * clampf(cave_sky, 0.0, 1.0)
	if r <= 0.0:
		return
	var c: Dictionary = SkyLight.cfg()["rain"]
	env.fog_density *= 1.0 + float(c["haze"]) * r
	env.fog_light_energy *= 1.0 - float(c["fog_cut"]) * r
	env.ambient_light_energy *= 1.0 - float(c["ambient_cut"]) * r


## The dreary look on everything drawn (dreary.gdshaderinc) and a little less
## light and more contrast over the picture.
func _show_dreary(amount: float) -> void:
	if absf(amount - _dreary_set) < 0.002 and amount > 0.0 or amount == _dreary_set:
		return
	_dreary_set = amount
	RenderingServer.global_shader_parameter_set("dreary", DrearyDays.look(amount))
	var c := DrearyDays.cfg()
	env.adjustment_brightness = lerpf(1.0, float(c["brightness"]), amount)
	env.adjustment_contrast = lerpf(1.0, float(c["contrast"]), amount)


## The light under water: the murk instead of the air's fog and mist, and the
## sun, moon and sky's light dimmed and coloured by the water over the eye.
## Works on what `update` has just set, so nothing of it is left once out.
func _go_under(s: Dictionary) -> void:
	if under <= 0.0:
		if _under_was:
			_under_was = false
			env.fog_aerial_perspective = float(SkyLight.cfg()["fog"]["aerial_perspective"])
		return
	_under_was = true
	var lk := UnderwaterView.look(under_depth, under_salt, UnderwaterView.daylight_of(s) * clampf(cave_sky, 0.0, 1.0), under_river)
	var left: float = lk["left"]
	var tint: Color = lk["tint"]
	env.fog_density = lerpf(env.fog_density, float(lk["density"]), under)
	env.fog_light_color = env.fog_light_color.lerp(lk["colour"], under)
	env.fog_light_energy = lerpf(env.fog_light_energy, 1.0, under)
	env.fog_sun_scatter = lerpf(env.fog_sun_scatter, 0.0, under)
	env.fog_sky_affect = lerpf(env.fog_sky_affect, 1.0, under)
	env.fog_aerial_perspective = lerpf(float(SkyLight.cfg()["fog"]["aerial_perspective"]), 0.0, under)
	env.fog_height_density *= 1.0 - under
	env.ambient_light_color = env.ambient_light_color.lerp(env.ambient_light_color * tint, 0.6 * under)
	env.ambient_light_energy *= lerpf(1.0, left, under)
	sun.light_color = sun.light_color.lerp(sun.light_color * tint, 0.6 * under)
	sun.light_energy *= lerpf(1.0, left, under)


## Share the light in the shade between the sky's own light, which is cool from
## above and warm from the sunlit ground below, and an even one. `update` has
## set the ambient light as tuned, and the even part is what is left of that
## once the sky's mean light is taken off, so the shade is as bright as before
## and only its colour turns with the face. Godot scales the sky's part by the
## background's energy, not the ambient light's, so the share itself goes down
## in caves, under water and at night, where the sky is brighter than the
## ambient light should be.
func _split_ambient(s: Dictionary) -> void:
	var want := env.ambient_light_color.srgb_to_linear() * env.ambient_light_energy
	var mean := sky_mean(s) * env.background_energy_multiplier
	var share: float = SkyLight.cfg()["sky_share"]
	share *= clampf(cave_sky, 0.0, 1.0) * (1.0 - under)
	for k in 3:
		if mean[k] > 0.0:
			share = minf(share, 0.9 * want[k] / mean[k])
	var rest := Color(want.r - share * mean.r, want.g - share * mean.g, want.b - share * mean.b) * (1.0 / (1.0 - share))
	var top := maxf(maxf(rest.r, rest.g), maxf(rest.b, 0.00001))
	env.ambient_light_sky_contribution = share
	env.ambient_light_color = Color(rest.r / top, rest.g / top, rest.b / top).linear_to_srgb()
	env.ambient_light_energy = top


## The sunlit ground's light on what faces down (linear): the sky shader's
## lower half in the ambient light's map only, never drawn.
static func bounce(s: Dictionary) -> Color:
	var c: Array = SkyLight.cfg()["bounce"]
	var sun_on := (s["light_color"] as Color).srgb_to_linear() * (float(s["light_energy"]) * maxf(0.0, (s["light_dir"] as Vector3).y))
	var amb := (s["ambient"] as Color).srgb_to_linear() * float(s["ambient_energy"])
	return Color((sun_on.r + amb.r) * float(c[0]), (sun_on.g + amb.g) * float(c[1]), (sun_on.b + amb.b) * float(c[2]))


## The mean of the sky's light over every direction, as sky.gdshader draws it
## in the ambient light's map (without the sun's glow). The shader's colours
## are taken to linear twice, here too.
static func sky_mean(s: Dictionary) -> Color:
	var top := (s["sky_top"] as Color).srgb_to_linear().srgb_to_linear()
	var hor := (s["sky_horizon"] as Color).srgb_to_linear().srgb_to_linear()
	var up := hor.lerp(top, 1.0 / 1.55)
	var down := hor.lerp(bounce(s), 0.875)
	return up.lerp(down, 0.5)


## The turning sky (Kyle, 2026-12-24): the field's turn, its latitude and the
## named stars, sent only at night and when they moved enough to see.
func _update_stars(night: float) -> void:
	if night <= 0.0:
		return
	var turn := SkyLight.star_turn(_hours)
	var lat := SkyLight.star_lat_deg(_eye_z)
	var key := Vector2(snappedf(fposmod(turn, TAU), 0.002), snappedf(lat, 0.05))
	if key == _star_key:
		return
	_star_key = key
	var arr := PackedVector4Array()
	for st in SkyLight.named_stars(turn, lat):
		var dv: Vector3 = st[0]
		arr.append(Vector4(dv.x, dv.y, dv.z, float(st[1])))
		if arr.size() >= 16:
			break
	sky_mat.set_shader_parameter("star_turn", fposmod(turn, TAU))
	sky_mat.set_shader_parameter("star_lat", deg_to_rad(lat))
	sky_mat.set_shader_parameter("named_stars", arr)
	sky_mat.set_shader_parameter("named_count", arr.size())


## The sky uniforms, only when they changed enough to see (each change
## redraws the reflection map).
func _update_sky(s: Dictionary) -> void:
	var sd: Vector3 = s["sun_dir"]
	var key := Vector4(snappedf(sd.x, 0.002), snappedf(sd.y, 0.002), snappedf(float(s["phase"]), 0.002), snappedf(overcast + night_mult + dreary * 4.0, 0.01))
	if key == _sky_key:
		return
	_sky_key = key
	sky_mat.set_shader_parameter("sky_top", s["sky_top"])
	sky_mat.set_shader_parameter("sky_horizon", s["sky_horizon"])
	sky_mat.set_shader_parameter("ground", s["ground"])
	var up_light := bounce(s)
	sky_mat.set_shader_parameter("bounce", Vector3(up_light.r, up_light.g, up_light.b))
	sky_mat.set_shader_parameter("sun_color", (s["light_color"] if not bool(s["light_is_moon"]) else SkyLight.look_at_elevation(0.0)["sun"]))
	sky_mat.set_shader_parameter("sun_dir", sd)
	sky_mat.set_shader_parameter("moon_dir", s["moon_dir"])
	sky_mat.set_shader_parameter("stars", float(s["stars"]))
	sky_mat.set_shader_parameter("glow", 1.0 - overcast)
	sky_mat.set_shader_parameter("sun_size", float(SkyLight.cfg()["sun"].get("disc_size", 1.0)))
	sky_mat.set_shader_parameter("moon_size", float(SkyLight.cfg()["moon"].get("disc_size", 1.0)))
