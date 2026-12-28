class_name BandSmoke
extends Node3D
## Smoke rising from the Stone Age bands' fires, seen from far off (Block,
## question 3420: "smoke + old bark map"): a tall, slow column of grey puffs
## over each band camp within show_m of the player (the nearest max_shown),
## bent by the wind. Up close the camp's own fire draws its smoke (its people
## come out and keep it burning, question 3423), so the column stops puffing
## within hide_near_m and the puffs still in the air rise away. A band lives
## there the whole time, so the column shows whether or not its people are
## drawn near a player.
##
## Reads only the world's band sites (made by world generation on every
## machine, SettlementSites.sites_of), so it works the same on co-op clients.
## Visual only. A few nodes at most; one material shared by all of them.

const CHECK_EVERY_S := 1.0
## How many puffs make one column and how long each lives (seconds): they
## rise height_m over LIFE_S.
const PUFFS := 22
const LIFE_S := 36.0

var authority: GameAuthority
var focus_node: Node3D
var lighting: WorldLighting   # its latest state dims the smoke at night (set by WorldStart)
var _cols := {}      # band site id -> CPUParticles3D
var _mesh: QuadMesh  # one puff mesh and material for every column
var _timer := 0.0


func setup(a: GameAuthority, focus: Node3D) -> void:
	authority = a
	focus_node = focus


static func cfg() -> Dictionary:
	return Settlements.cfg("smoke")


## The band camps that show a column from `at`: [{"id", "pos", "near"}],
## nearest first, at most max_shown, each within show_m; "near" is true
## within hide_near_m (the column stops puffing there).
static func columns_for(world: VoxelWorld, at: Vector3) -> Array:
	var c := cfg()
	var show := float(c.get("show_m", 640.0))
	var hide := float(c.get("hide_near_m", 70.0))
	var found: Array = []
	for s in SettlementSites.sites_of(world):
		var p: Vector3 = s["pos"]
		var d := Vector2(p.x - at.x, p.z - at.z).length()
		if d <= show:
			found.append({"id": str(s["id"]), "pos": p, "d": d, "near": d < hide})
	found.sort_custom(func(x, y): return float(x["d"]) < float(y["d"]))
	return found.slice(0, int(c.get("max_shown", 4)))


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0 or authority == null or authority.world == null or focus_node == null:
		return
	_timer = CHECK_EVERY_S
	var want := {}
	for col in columns_for(authority.world, WorldOrigin.world_of(focus_node)):
		want[str(col["id"])] = col
	for id in _cols.keys():
		if not want.has(id):
			(_cols[id] as Node).queue_free()
			_cols.erase(id)
	var g := _drift()
	var bands_d: Dictionary = authority.settlements.get("bands", {})
	for id in want:
		var col: Dictionary = want[id]
		var rec: Dictionary = bands_d.get(id, {})
		if SettlementGrowth.is_abandoned(rec):
			if _cols.has(id):
				(_cols[id] as CPUParticles3D).emitting = false
			continue
		if not _cols.has(id):
			if _mesh == null:
				_mesh = puff_mesh()
			var p := column(hash(id), _mesh)
			add_child(p)
			WorldOrigin.place(p, (col["pos"] as Vector3) + Vector3(0, 1.2, 0))
			_cols[id] = p
		var n: CPUParticles3D = _cols[id]
		n.emitting = not bool(col["near"])
		n.gravity = g
	if _mesh != null and lighting != null and not lighting.last.is_empty():
		(_mesh.material as StandardMaterial3D).albedo_color = tint(FallMist.daylight(lighting.last))


## The wind's pull on the column: it leans downwind, more in a strong wind.
func _drift() -> Vector3:
	var hours := authority.clock.hours if authority.clock != null else 0.0
	var w := Wind.at(hours)
	var dir: Vector2 = w["dir"]
	var push := minf(float(w["mean_ms"]) * 0.008, 0.07)
	return Vector3(dir.x * push, 0.0, dir.y * push)


## The smoke's colour by how bright the sky is (0-1): it is unshaded, so at
## night it is dimmed here, like the waterfalls' mist, or it glows in the dark.
static func tint(light: float) -> Color:
	var c := FallMist.NIGHT_TINT.lerp(Color.WHITE, light) * (0.12 + 0.88 * light)
	c.a = 1.0
	return c


## One column of smoke: big, slow, pale puffs rising about height_m.
static func column(seed_v: int, mesh: Mesh) -> CPUParticles3D:
	var c := cfg()
	var h := float(c.get("height_m", 32.0))
	var p := CPUParticles3D.new()
	p.amount = PUFFS
	p.lifetime = LIFE_S
	p.preprocess = LIFE_S
	p.randomness = 0.4
	p.seed = seed_v
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.4
	p.direction = Vector3.UP
	p.spread = 6.0
	var v := h / LIFE_S
	p.initial_velocity_min = v * 0.85
	p.initial_velocity_max = v * 1.15
	p.gravity = Vector3.ZERO
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.angular_velocity_min = -4.0
	p.angular_velocity_max = 4.0
	p.anim_offset_max = 1.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.6, 0.6, 0.6, 0.0))
	ramp.set_color(1, Color(0.72, 0.72, 0.72, 0.0))
	ramp.add_point(0.08, Color(0.58, 0.57, 0.56, 0.42))
	ramp.add_point(0.55, Color(0.66, 0.66, 0.66, 0.28))
	p.color_ramp = ramp
	p.mesh = mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The column's box, so it isn't culled while its foot is off screen.
	p.visibility_aabb = AABB(Vector3(-h * 0.8, -2.0, -h * 0.8), Vector3(h * 1.6, h + 10.0, h * 1.6))
	return p


## The puff quad with its material, shared by every column (the fire smoke's
## puff sheet, drawn larger).
static func puff_mesh() -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(5.0, 5.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	# The engine hides a dead puff by scaling it to nothing, which this billboard
	# mode ignores unless told to keep the scale: once a column stopped, its dead
	# puffs hung over the camp's fire as one big ball (Kyle, 2026-12-28).
	m.billboard_keep_scale = true
	m.particles_anim_h_frames = 2
	m.particles_anim_v_frames = 2
	m.particles_anim_loop = false
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = FireModels._tex("smoke_puffs_2x2")
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_receive_shadows = true
	m.render_priority = 1
	q.material = m
	return q
