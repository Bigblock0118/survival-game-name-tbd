class_name SteamViews
extends Node3D
## Steam over a hot spring's pool and its vents, seen from far off (Block,
## 2026-12-27; HotSprings): a broad, slow cloud over the pool and a thin plume
## from each vent, for every source within show_m of the player (the nearest
## max_shown), bent by the wind. Steam condenses in cold air, so the clouds
## are thick on a winter's day and thin in the summer heat: the springs are
## easiest to find in the cold, when they are most wanted.
##
## Reads only the world's hot spring groups (made by world generation on every
## machine, HotSprings.sources_near), so it works the same on co-op clients.
## Visual only. A few nodes at most; one mesh and material for each kind.

const CHECK_EVERY_S := 1.0
const LIFE_S := 14.0
const POOL_PUFFS := 26
const VENT_PUFFS := 14

var authority: GameAuthority
var focus_node: Node3D
var _cols := {}      # source key -> CPUParticles3D
var _mouths := {}    # vent key -> the vent's mouth (a crater drawn on the ground)
var _mesh := {}      # "pool" / "vent" -> QuadMesh
var _timer := 0.0


func setup(a: GameAuthority, focus: Node3D) -> void:
	authority = a
	focus_node = focus


static func cfg() -> Dictionary:
	return Survival.cfg("water")["hot"]["steam"]


## The steam sources shown from `at`: [{"key", "pos", "kind", "r", "d"}],
## nearest first, at most max_shown, each within show_m.
static func sources_for(world: VoxelWorld, at: Vector3) -> Array:
	var c := cfg()
	var found: Array = HotSprings.sources_near(world, at, float(c["show_m"]))
	for s in found:
		var p: Vector3 = s["pos"]
		s["d"] = Vector2(p.x - at.x, p.z - at.z).length()
		s["key"] = "%s:%d:%d" % [s["kind"], roundi(p.x), roundi(p.z)]
	found.sort_custom(func(x, y): return float(x["d"]) < float(y["d"]))
	return found.slice(0, int(c["max_shown"]))


## How thick the steam is in air of `air_c` degrees (0 to 1): thin from
## thin_from_c up, thickest from thick_below_c down.
static func density(air_c: float) -> float:
	var c := cfg()
	var lo := float(c["thick_below_c"])
	var hi := float(c["thin_from_c"])
	return lerpf(float(c["min_density"]), 1.0, clampf((hi - air_c) / maxf(0.01, hi - lo), 0.0, 1.0))


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0 or authority == null or authority.world == null or focus_node == null:
		return
	_timer = CHECK_EVERY_S
	var at := WorldOrigin.world_of(focus_node)
	var want := {}
	for s in sources_for(authority.world, at):
		want[str(s["key"])] = s
	for key in _cols.keys():
		if not want.has(key):
			(_cols[key] as Node).queue_free()
			_cols.erase(key)
			if _mouths.has(key):
				(_mouths[key] as Node).queue_free()
				_mouths.erase(key)
	var hours := authority.clock.hours if authority.clock != null else 0.0
	var air := Survival.air_c(hours, Climate.latitude_at(authority.world, at), Climate.cool_at(authority.world, at))
	var dens := density(air)
	var tint := night_tint(authority.clock.daylight() if authority.clock != null else 1.0)
	var g := _drift(hours)
	for key in want:
		var s: Dictionary = want[key]
		var kind := str(s["kind"])
		if not _cols.has(key):
			if not _mesh.has(kind):
				_mesh[kind] = puff_mesh(kind)
			var p := column(kind, float(s["r"]), hash(key), _mesh[kind])
			add_child(p)
			WorldOrigin.place(p, (s["pos"] as Vector3) + Vector3(0, 0.3, 0))
			_cols[key] = p
		tune(_cols[key], dens, g, tint)
		if kind == "vent" and not _mouths.has(key):
			_add_mouth(key, s["pos"])


## The vent's mouth: a dark hole in a ring of orange-yellow crust drawn on the
## ground where the steam comes out, so the spot is marked (Block, 2026-12-28).
## Made once the ground there has loaded, since it sits on the real surface.
func _add_mouth(key: String, pos: Vector3) -> void:
	# Reading the height of a column that isn't filled yet would fill it here on the
	# main thread (a 2 s frame in the walk test): wait until it is made.
	if not authority.world.filled.has(Vector2i(floori(pos.x * 2.0) >> 5, floori(pos.z * 2.0) >> 5)):
		return
	var h := authority.world.ground_height_at(pos.x, pos.z, pos.y + 6.0)
	if h < pos.y - 3.0 or h > pos.y + 6.0:
		return   # the ground there isn't made yet: try again next check
	var m := mouth(hash(key))
	add_child(m)
	WorldOrigin.place(m, Vector3(pos.x, h + 0.03, pos.z))
	_mouths[key] = m


## One vent mouth: a seven-sided ring and a darker hole, turned by `seed_v`.
## The meshes and materials are shared by every mouth.
static func mouth(seed_v: int) -> Node3D:
	var root := Node3D.new()
	root.rotation.y = float(seed_v % 628) / 100.0
	var ring := MeshInstance3D.new()
	ring.mesh = _mouth_mesh("ring")
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
	var hole := MeshInstance3D.new()
	hole.mesh = _mouth_mesh("hole")
	hole.position.y = 0.025
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(hole)
	return root


static func _mouth_mesh(part: String) -> Mesh:
	var key := "steam_mouth_" + part
	if Engine.has_meta(key):
		return Engine.get_meta(key)
	var c := CylinderMesh.new()
	c.radial_segments = 7
	c.rings = 1
	c.height = 0.05
	var mat := StandardMaterial3D.new()
	mat.roughness = 1.0
	if part == "ring":
		c.top_radius = 0.95
		c.bottom_radius = 1.05
		mat.albedo_color = Color(0.56, 0.42, 0.14)
	else:
		c.top_radius = 0.5
		c.bottom_radius = 0.55
		mat.albedo_color = Color(0.06, 0.045, 0.03)
		mat.emission_enabled = true
		mat.emission = Color(0.9, 0.35, 0.05)
		mat.emission_energy_multiplier = 0.15
	c.material = mat
	Engine.set_meta(key, c)
	return c


## One column's look for the air: its thickness and the wind's lean.
static func tune(n: CPUParticles3D, dens: float, drift: Vector3, tint := Color.WHITE) -> void:
	n.gravity = drift
	n.color = Color(tint.r, tint.g, tint.b, dens * tint.a)


## The steam's colour for the light of the day (0 at night, 1 at noon): the
## puffs are drawn unlit, so at night they would stay a flat bright white
## against the dark ground (Block, 2026-12-28); dim and cool them with the day.
static func night_tint(daylight: float) -> Color:
	var k := clampf(daylight * 1.6, 0.0, 1.0)
	return Color(lerpf(0.52, 1.0, k), lerpf(0.56, 1.0, k), lerpf(0.66, 1.0, k), lerpf(0.85, 1.0, k))


## The wind's pull on the steam: it leans downwind, more in a strong wind.
func _drift(hours: float) -> Vector3:
	var w := Wind.at(hours)
	var dir: Vector2 = w["dir"]
	var push := minf(float(w["mean_ms"]) * 0.01, 0.1)
	return Vector3(dir.x * push, 0.0, dir.y * push)


## One source's steam: a pool's broad low cloud (wide at the foot) or a vent's
## thin tall plume.
static func column(kind: String, radius: float, seed_v: int, mesh: Mesh) -> CPUParticles3D:
	var c := cfg()
	var pool := kind == "pool"
	var h := float(c["pool_height_m"] if pool else c["vent_height_m"])
	var p := CPUParticles3D.new()
	p.amount = POOL_PUFFS if pool else VENT_PUFFS
	p.lifetime = LIFE_S
	p.preprocess = LIFE_S
	p.randomness = 0.4
	p.seed = seed_v
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius * (0.7 if pool else 0.5)
	p.direction = Vector3.UP
	p.spread = 12.0 if pool else 5.0
	var v := h / LIFE_S
	p.initial_velocity_min = v * 0.8
	p.initial_velocity_max = v * 1.2
	p.gravity = Vector3.ZERO
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.angular_velocity_min = -6.0
	p.angular_velocity_max = 6.0
	p.anim_offset_max = 1.0
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.4))
	sc.add_point(Vector2(1.0, 1.4 if pool else 1.0))
	p.scale_amount_curve = sc
	p.scale_amount_min = 0.85
	p.scale_amount_max = 1.15
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.95, 0.95, 0.96, 0.0))
	ramp.set_color(1, Color(0.9, 0.9, 0.92, 0.0))
	ramp.add_point(0.1, Color(0.96, 0.96, 0.97, 0.75))
	ramp.add_point(0.6, Color(0.92, 0.92, 0.94, 0.5))
	p.color_ramp = ramp
	p.mesh = mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-h, -2.0, -h), Vector3(h * 2.0, h * 1.6 + 6.0, h * 2.0))
	return p


## The puff quad with its material, shared by every source of a kind (the
## fire smoke's puff sheet, drawn white).
static func puff_mesh(kind: String) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(8.0, 8.0) if kind == "pool" else Vector2(2.6, 2.6)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.particles_anim_h_frames = 2
	m.particles_anim_v_frames = 2
	m.particles_anim_loop = false
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = FireModels._tex("smoke_puffs_2x2")
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_receive_shadows = true
	m.proximity_fade_enabled = true     # no hard line where a puff meets the ground (Block, 2026-12-28)
	m.proximity_fade_distance = 0.9
	m.render_priority = 1
	q.material = m
	return q
