class_name FireModels
extends RefCounted
## The look of a fire from Block's fireplace pack: the stone ring, ash bed
## and wood of each stage are its campfire models (hand-built voxel scenes
## since question 702, "voxel:fire.<file>", same part names) with only the
## parts that fit the fire's state left in, and the flames,
## smoke and sparks are camera-facing sprites from its flipbooks
## (assets/textures/fx). FireMeshes._fire_mesh calls it; looks only, game
## state never reads any of it. Main thread only.

const FX := "res://assets/textures/fx/"
## Every campfire model starts with these: scorched soil, stone ring, ash bed.
const BASE: Array[String] = ["Scorched ground", "Rough stone ring", "Uneven ash bed"]
## The pack's flame and smoke cards are only placeholders (its README): never shown.
const PLACEHOLDERS: Array[String] = ["Flame_preview", "Smoke_preview"]
## The campfire models, one per look (parts() picks among them).
const STAGE_FILES: Array[String] = ["campfire_unlit", "campfire_burning", "campfire_embers", "campfire_spent"]


## Which model and which of its parts a fire shows, and whether EntityViews
## still draws the lay stick by stick (`sticks`): {"file", "show", "sticks"}.
## A laid fire with both kindling and fuel shows the pack's lay; a fire on its
## fuel or down to embers shows the pack's charred logs; anything smaller keeps
## the stick-by-stick lay so what you see is what you laid.
static func parts(e: Dictionary) -> Dictionary:
	var stage := str(e.get("stage", "out"))
	var lay: Array = e.get("lay", [])
	var ash := float(e.get("ash", 0.0)) > 0.0
	var show: Array[String] = BASE.duplicate()
	var file := "campfire_unlit"
	var sticks := true
	match stage:
		"embers":
			file = "campfire_embers"
			if not Fires.banked(e):   # banked: the coals are under the ash (question 2301)
				show.append_array(["Ember bed", "Charred logs"])
			sticks = false
		"fuel":
			file = "campfire_burning"
			show.append("Ember bed")
			if Fires.fuel_band(e) != 0:   # nearly burned out: the logs are gone (question 2302)
				show.append("Charred logs")
			sticks = false
		"kindling":
			file = "campfire_burning"
			show.append("Ember bed")
		"tinder":
			pass
		_:   # laid or out: unlit
			var kinds := {}
			for st in lay:
				kinds[Fires.piece_kind(str((st as Dictionary).get("item", "")))] = true
			if kinds.has("fuel") and kinds.has("kindling"):
				show.append_array(["Split firewood", "Kindling"])
				sticks = false
			elif lay.is_empty() and ash and (e.get("tinder", {}) as Dictionary).is_empty():
				file = "campfire_spent"   # a burned-out pit: cold ash and spent charcoal
				show.append_array(["Ash and charcoal", "Spent charcoal"])
			elif ash:
				show.append("Ash and charcoal")
	return {"file": file, "show": show, "sticks": sticks}


## The fire's model with only the parts in `p` (from parts()), or null when
## its voxel scene is missing.
static func build(p: Dictionary) -> Node3D:
	# The pack's campfires rebuilt as voxel scenes (question 702), same parts.
	var n := ModelMeshes.instance(path(str(p["file"])))
	if n == null:
		return null
	var show: Array = p["show"]
	for c in n.get_children():
		if c is MeshInstance3D:
			if not show.has(str(c.name)) or PLACEHOLDERS.has(str(c.name)):
				c.queue_free()
			else:
				(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return n


## The model path of campfire stage `file`: its voxel scene (question 702).
static func path(file: String) -> String:
	return VoxelItems.PATH + "fire." + file


static func _tex(name: String) -> Texture2D:
	var key := "fire_fx_" + name
	if not Engine.has_meta(key):
		Engine.set_meta(key, load(FX + name + ".png") if ResourceLoader.exists(FX + name + ".png") else null)
	return Engine.get_meta(key)


## Every stage's campfire model and the flame, smoke and spark pictures,
## made behind the loading screen (EntityViews.prewarm_models): the first
## fire laid and the first one lit each held a frame for 25 to 60 ms making
## them, and a band camp's fire is lit as a player walks up to it.
static func prewarm() -> void:
	for file in STAGE_FILES:
		var n := ModelMeshes.instance(path(file))
		if n != null:
			n.free()
	has_fx()


## Is every stage's campfire model made already (its meshes kept by VoxelItems)?
static func prewarmed() -> bool:
	if not Engine.has_meta(VoxelItems.META) or not Engine.has_meta("fire_fx_spark"):
		return false
	var meshes: Dictionary = (Engine.get_meta(VoxelItems.META) as Dictionary).get("meshes", {})
	var made := {}
	for mk in meshes:
		made[str(mk).get_slice("#", 0)] = true
	for file in STAGE_FILES:
		if not made.has(path(file).trim_prefix(VoxelItems.PATH)):
			return false
	return true


static func has_fx() -> bool:
	return _tex("flame_flipbook_4x4") != null and _tex("smoke_puffs_2x2") != null and _tex("spark") != null


static func flame_texture() -> Texture2D:
	return _tex("flame_flipbook_4x4")


## Smoke particles that the wind blows (WeatherView sets their gravity).
const SMOKE_GROUP := "wind_smoke"


## Smoke rising from a fire: puffs (one of the pack's four at random) that
## rise, spread, drift and fade. `thick` 0..1: thin over a full fire, thicker
## from tinder, kindling and embers.
static func smoke(thick: float, seed: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 6 + roundi(8.0 * thick)
	p.lifetime = 4.0
	p.preprocess = 4.0
	p.randomness = 0.5
	p.seed = int(seed)
	p.use_fixed_seed = false
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.08
	p.direction = Vector3.UP
	p.spread = 12.0
	p.initial_velocity_min = 0.25
	p.initial_velocity_max = 0.45
	p.gravity = Vector3(0.05, 0.12, 0.02)   # warm air lifts it; a faint drift
	p.add_to_group(SMOKE_GROUP)   # WeatherView bends it downwind
	p.damping_min = 0.05
	p.damping_max = 0.1
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.angular_velocity_min = -12.0
	p.angular_velocity_max = 12.0
	p.anim_offset_max = 1.0   # each puff picks one of the four sheet cells
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.35))
	sc.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = sc
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.2
	var ramp := Gradient.new()
	var a := 0.32 + 0.3 * thick
	ramp.set_color(0, Color(0.62, 0.6, 0.58, 0.0))
	ramp.set_color(1, Color(0.7, 0.69, 0.68, 0.0))
	ramp.add_point(0.15, Color(0.6, 0.58, 0.56, a))
	ramp.add_point(0.6, Color(0.66, 0.65, 0.64, a * 0.6))
	p.color_ramp = ramp
	var q := QuadMesh.new()
	q.size = Vector2(0.55, 0.55)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.particles_anim_h_frames = 2
	m.particles_anim_v_frames = 2
	m.particles_anim_loop = false
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _tex("smoke_puffs_2x2")
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_receive_shadows = true
	m.render_priority = 1
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Sparks spat up by a fire burning on its fuel: tiny glowing motes.
static func sparks(seed: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 6
	p.lifetime = 1.4
	p.preprocess = 1.0
	p.explosiveness = 0.1
	p.randomness = 0.8
	p.seed = int(seed)
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.1
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.4
	p.gravity = Vector3(0.0, -0.4, 0.0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.5, 1.0))
	ramp.set_color(1, Color(1.0, 0.35, 0.08, 0.0))
	p.color_ramp = ramp
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.035)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _tex("spark")
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.render_priority = 2
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
