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
## Visual only. A few nodes at most; one material shared by the band columns.
##
## The autumn gathering's fire (AutumnGathering) sends up one more: dark, much
## taller, seen from about 2 km and through the haze, from two days before it
## opens until it ends. Numbers in data/trade.json "autumn_gathering" "smoke".
##
## A stone village's fires (a site with "show_m") send up the same tall dark
## column, seen from as far as the site says.
##
## And the great cavern's breath (GreatCavern): low white mist at its mouth on
## cold mornings, numbers in data/caves.json "great_cavern" "mist".

const CHECK_EVERY_S := 1.0
## How many puffs make one column and how long each lives (seconds): they
## rise height_m over LIFE_S.
const PUFFS := 22
const LIFE_S := 36.0
const TALL_PUFF_M := 14.0   # one puff of the gathering's column, metres across

var authority: GameAuthority
var focus_node: Node3D
var lighting: WorldLighting   # its latest state dims the smoke at night (set by WorldStart)
var _cols := {}      # band site id -> CPUParticles3D
var _mesh: QuadMesh  # one puff mesh and material for every column
var _tall: CPUParticles3D   # the gathering's
var _tall_mesh: QuadMesh
var _mist: CPUParticles3D   # the great cavern's
var _mist_mesh: QuadMesh
var _timer := 0.0


func setup(a: GameAuthority, focus: Node3D) -> void:
	authority = a
	focus_node = focus


static func cfg() -> Dictionary:
	return Settlements.cfg("smoke")


## The band camps that show a column from `at`: [{"id", "pos", "near"}],
## nearest first, at most max_shown, each within show_m; "near" is true
## within hide_near_m (the column stops puffing there).
static func columns_for(world: VoxelWorld, at: Vector3, villages: Array = []) -> Array:
	var c := cfg()
	var show := float(c.get("show_m", 640.0))
	var hide := float(c.get("hide_near_m", 70.0))
	var found: Array = []
	for s in SettlementSites.sites_of(world) + villages:
		var p: Vector3 = s["pos"]
		var d := Vector2(p.x - at.x, p.z - at.z).length()
		if d <= maxf(show, float(s.get("show_m", 0.0))):
			found.append({"id": str(s["id"]), "pos": p, "d": d, "near": d < hide, "tall": s.has("show_m")})
	found.sort_custom(func(x, y): return float(x["d"]) < float(y["d"]))
	return found.slice(0, int(c.get("max_shown", 4)))


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0 or authority == null or authority.world == null or focus_node == null:
		return
	_timer = CHECK_EVERY_S
	var want := {}
	for col in columns_for(authority.world, WorldOrigin.world_of(focus_node), Villages.smoke_sites(authority.world, authority.settlements)):
		want[str(col["id"])] = col
	for id in _cols.keys():
		if not want.has(id):
			(_cols[id] as Node).queue_free()
			_cols.erase(id)
	var g := _drift()
	_gathering_column(g)
	_cavern_mist(g)
	var bands_d: Dictionary = authority.settlements.get("bands", {})
	for id in want:
		var col: Dictionary = want[id]
		var rec: Dictionary = bands_d.get(id, {})
		if SettlementGrowth.is_abandoned(rec):
			if _cols.has(id):
				(_cols[id] as CPUParticles3D).emitting = false
			continue
		if not _cols.has(id):
			var p := _tall_smoke() if bool(col["tall"]) else _smoke(id)
			add_child(p)
			WorldOrigin.place(p, (col["pos"] as Vector3) + Vector3(0, 1.2, 0))
			_cols[id] = p
		var n: CPUParticles3D = _cols[id]
		n.emitting = not bool(col["near"])
		n.gravity = g
	if lighting != null and not lighting.last.is_empty():
		var shade := tint(FallMist.daylight(lighting.last))
		for mesh: QuadMesh in [_mesh, _tall_mesh, _mist_mesh]:
			if mesh != null:
				(mesh.material as StandardMaterial3D).albedo_color = shade


func _smoke(id: String) -> CPUParticles3D:
	if _mesh == null:
		_mesh = puff_mesh()
	return column(hash(id), _mesh)


## The tall dark kind: the gathering's fire and a stone village's.
func _tall_smoke() -> CPUParticles3D:
	if _tall_mesh == null:
		_tall_mesh = puff_mesh(TALL_PUFF_M)
		(_tall_mesh.material as StandardMaterial3D).disable_fog = true
	return tall_column(_tall_mesh)


## Where the gathering's column shows from `at` at `hours`: {"pos", "near"}, or
## {} when its fire isn't lit or it is too far off.
static func gathering_column(world: VoxelWorld, at: Vector3, hours: float) -> Dictionary:
	if AutumnGathering.phase(hours) == "":
		return {}
	var site := GatheringSite.of(world)
	if site.is_empty():
		return {}
	var c: Dictionary = AutumnGathering.cfg().get("smoke", {})
	var p: Vector3 = site["pos"]
	var d := Vector2(p.x - at.x, p.z - at.z).length()
	if d > float(c.get("show_m", 2000.0)):
		return {}
	return {"pos": p, "near": d < float(c.get("hide_near_m", 90.0))}


func _gathering_column(drift: Vector3) -> void:
	var hours := authority.clock.hours if authority.clock != null else 0.0
	var col := gathering_column(authority.world, WorldOrigin.world_of(focus_node), hours)
	if col.is_empty():
		if _tall != null:
			_tall.queue_free()
			_tall = null
		return
	if _tall == null:
		_tall = _tall_smoke()
		add_child(_tall)
		WorldOrigin.place(_tall, (col["pos"] as Vector3) + Vector3(0, 2.0, 0))
	_tall.emitting = not bool(col["near"])
	_tall.gravity = drift * 0.6


func _cavern_mist(drift: Vector3) -> void:
	var hours := authority.clock.hours if authority.clock != null else 0.0
	var at: Variant = GreatCavern.mist_at(authority.world, WorldOrigin.world_of(focus_node), hours)
	if at == null:
		if _mist != null:
			_mist.emitting = false
		return
	if _mist == null:
		_mist_mesh = puff_mesh(6.0)
		_mist = mist_column(_mist_mesh)
		add_child(_mist)
		WorldOrigin.place(_mist, (at as Vector3) + Vector3(0, 0.5, 0))
	_mist.emitting = true
	_mist.gravity = drift * 0.5


## The cavern's breath: a camp's column, lower, wider and white.
static func mist_column(mesh: Mesh) -> CPUParticles3D:
	var p := column(GreatCavern.SALT, mesh, 16.0)
	p.amount = PUFFS * 2
	p.emission_sphere_radius = 2.0
	p.spread = 14.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.92, 0.93, 0.95, 0.0))
	ramp.set_color(1, Color(0.95, 0.96, 0.97, 0.0))
	ramp.add_point(0.1, Color(0.9, 0.92, 0.94, 0.5))
	ramp.add_point(0.6, Color(0.93, 0.94, 0.96, 0.28))
	p.color_ramp = ramp
	return p


## The gathering's column: a band camp's, taller, fuller and dark.
static func tall_column(mesh: Mesh) -> CPUParticles3D:
	var c: Dictionary = AutumnGathering.cfg().get("smoke", {})
	var h := float(c.get("height_m", 90.0))
	var p := column(AutumnGathering.SALT, mesh, h)
	p.amount = PUFFS * 6   # packed close, so it reads as one dark column from far off
	p.lifetime = LIFE_S * 2.0
	p.preprocess = p.lifetime
	p.initial_velocity_min = h / p.lifetime * 0.85
	p.initial_velocity_max = h / p.lifetime * 1.15
	p.spread = 3.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.1, 0.09, 0.085, 0.0))
	ramp.set_color(1, Color(0.34, 0.33, 0.32, 0.0))
	ramp.add_point(0.05, Color(0.11, 0.1, 0.095, 0.9))
	ramp.add_point(0.6, Color(0.21, 0.2, 0.19, 0.65))
	p.color_ramp = ramp
	return p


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


## One column of smoke: big, slow, pale puffs rising about `height` metres
## (a band camp's height_m when not given).
static func column(seed_v: int, mesh: Mesh, height := 0.0) -> CPUParticles3D:
	var h := height if height > 0.0 else float(cfg().get("height_m", 32.0))
	var p := CPUParticles3D.new()
	p.amount = PUFFS
	p.lifetime = LIFE_S
	p.preprocess = LIFE_S
	p.randomness = 0.4
	p.seed = seed_v
	p.local_coords = true   # puffs move with the column when the drawn world is shifted back to the camera (WorldOrigin)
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
static func puff_mesh(size := 5.0) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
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
