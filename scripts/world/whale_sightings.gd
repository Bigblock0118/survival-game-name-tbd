class_name WhaleSightings
extends Node3D
## Whales seen out at sea (asked for by Kyle, 2026-12-24: "whales: seen far
## out"). Now and then, when the player is near open sea, a whale swims by
## out from the shore: it comes up a few times, a dark back rolling over in
## an arc with a small fin near its tail, a blow of spray rising as it
## breaks the surface, then it dives and is gone. A minke most of the time,
## sometimes a far bigger fin whale with a tall blow. Out there no Stone Age
## hunter can reach it; the whales that matter on the shore are the ones the
## sea washes up (Strandings).
##
## A view only: no entity, nothing saved, nothing sent in co-op (each
## machine draws its own). It reads only the sea's place from the seed
## (Sea.shore_dist) and the tide, never blocks. One whale at a time: three
## meshes and one blow, sharing two materials.
## Numbers in data/animals.json "whale_sightings".

const CHECK_S := 1.0

var authority: GameAuthority
var focus_node: Node3D
var _whale: Node3D
var _back: MeshInstance3D
var _fin: MeshInstance3D
var _blow: CPUParticles3D
var _state := {}       # the whale swimming by now: pos, dir, kind, rises left, clock
var _wait := 20.0      # seconds until the next whale is looked for
var _timer := 0.0
var _rng := RandomNumberGenerator.new()


func setup(a: GameAuthority, focus: Node3D) -> void:
	authority = a
	focus_node = focus
	_rng.seed = 90417


static func cfg() -> Dictionary:
	return Animals.cfg("whale_sightings")


## The sea's surface height (metres) at the tide now.
func _surface_y() -> float:
	var t := authority.world.tide_m if authority.world != null else 0.0
	return float(Basins.SEA_LEVEL + 1) + t


## Somewhere a whale could come up between dist_m from `at`, over sea at
## least open_m from the shore, or Vector2.INF.
static func pick_spot(world: VoxelWorld, at: Vector3, rng: RandomNumberGenerator) -> Vector2:
	var c := cfg()
	var dm: Array = c.get("dist_m", [90.0, 220.0])
	var open := float(c.get("open_m", 50.0))
	for t in 12:
		var ang := rng.randf() * TAU
		var d := rng.randf_range(float(dm[0]), float(dm[1]))
		var p := Vector2(at.x + cos(ang) * d, at.z + sin(ang) * d)
		if Sea.shore_dist(world, p.x, p.y) < -open:
			return p
	return Vector2.INF


func _process(delta: float) -> void:
	if authority == null or authority.world == null or focus_node == null:
		return
	if _state.is_empty():
		_timer -= delta
		if _timer > 0.0:
			return
		_timer = CHECK_S
		_wait -= CHECK_S
		if _wait > 0.0:
			return
		_start()
		return
	_swim(delta)


## Begin a whale's pass if there is open sea in reach; otherwise look again
## a little later.
func _start() -> void:
	var c := cfg()
	var at := WorldOrigin.world_of(focus_node)
	var p := pick_spot(authority.world, at, _rng)
	if p == Vector2.INF:
		_wait = 15.0
		return
	var kinds: Dictionary = c.get("kinds", {})
	var kind := "minke"
	var r := _rng.randf()
	for k in kinds:
		r -= float((kinds[k] as Dictionary).get("share", 0.0))
		if r <= 0.0:
			kind = str(k)
			break
	var kd: Dictionary = kinds.get(kind, {"length": 7.5, "blow_m": 1.5})
	var ang := _rng.randf() * TAU
	var rises: Array = c.get("rises", [3, 6])
	var ss: Array = c.get("surface_s", [9.0, 14.0])
	_state = {"pos": p, "dir": Vector2(cos(ang), sin(ang)), "body_m": float(kd.get("length", 7.5)),
		"blow": float(kd.get("blow_m", 1.5)), "left": _rng.randi_range(int(rises[0]), int(rises[1])),
		"t": 0.0, "every": _rng.randf_range(float(ss[0]), float(ss[1]))}
	_build(float(_state["body_m"]), float(_state["blow"]))


## Move the whale on and roll it through the surface while it is up.
func _swim(delta: float) -> void:
	var c := cfg()
	var up_s := float(c.get("up_s", 3.2))
	_state["t"] = float(_state["t"]) + delta
	var p: Vector2 = _state["pos"] + (_state["dir"] as Vector2) * float(c.get("speed", 2.2)) * delta
	_state["pos"] = p
	var t := float(_state["t"])
	var body_m := float(_state["body_m"])
	if t >= float(_state["every"]):
		_state["t"] = 0.0
		_state["left"] = int(_state["left"]) - 1
		if int(_state["left"]) <= 0 or Sea.shore_dist(authority.world, p.x, p.y) > -float(c.get("open_m", 50.0)) * 0.5:
			_end()
			return
		t = 0.0
	var dir: Vector2 = _state["dir"]
	var yaw := atan2(dir.x, dir.y)
	if t < up_s:
		# Rolling over: the back rises out of the water and sinks forward
		# again, the head down first and the fin showing last.
		var u := t / up_s
		_whale.visible = true
		var h := sin(u * PI) * body_m * 0.06
		WorldOrigin.place(_whale, Vector3(p.x, _surface_y() - body_m * 0.04 + h, p.y))
		_whale.rotation = Vector3(lerpf(-0.18, 0.22, u), yaw, 0.0)
		_fin.visible = u > 0.35
		WorldOrigin.place(_blow, Vector3(p.x + dir.x * body_m * 0.3, _surface_y(), p.y + dir.y * body_m * 0.3))
		if u < 0.15 and not _blow.emitting:
			_blow.restart()
	else:
		_whale.visible = false


func _end() -> void:
	_state.clear()
	if _whale != null:
		_whale.queue_free()
	if _blow != null:
		_blow.queue_free()
	_whale = null
	_blow = null
	var gs: Array = cfg().get("gap_s", [50.0, 200.0])
	_wait = _rng.randf_range(float(gs[0]), float(gs[1]))


## The whale's look: a long dark back with a paler flank line (only the top
## of the body ever shows), a small hooked fin two thirds back, and its blow.
func _build(body_m: float, blow_m: float) -> void:
	_whale = Node3D.new()
	_whale.name = "Whale"
	add_child(_whale)
	var dark := _mat(Color(0.12, 0.13, 0.15))
	_back = MeshInstance3D.new()
	var bm := CapsuleMesh.new()
	bm.radius = body_m * 0.09
	bm.height = body_m
	bm.radial_segments = 12
	bm.rings = 4
	_back.mesh = bm
	_back.material_override = dark
	_back.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	_whale.add_child(_back)
	_fin = MeshInstance3D.new()
	var fm := PrismMesh.new()
	fm.size = Vector3(body_m * 0.012, body_m * 0.05, body_m * 0.06)
	fm.left_to_right = 0.1
	_fin.mesh = fm
	_fin.material_override = dark
	_fin.position = Vector3(0.0, body_m * 0.1, -body_m * 0.18)
	_whale.add_child(_fin)
	_whale.visible = false
	_blow = blow(blow_m)
	add_child(_blow)


static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.35
	m.metallic_specular = 0.6
	return m


## The blow: a short, pale column of spray that rises blow_m and drifts off.
static func blow(blow_m: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 18
	p.lifetime = 2.2
	p.one_shot = true
	p.explosiveness = 0.85
	p.emitting = false
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 9.0
	p.initial_velocity_min = blow_m * 1.6
	p.initial_velocity_max = blow_m * 2.2
	p.gravity = Vector3(0.0, -blow_m * 0.9, 0.0)
	p.damping_min = blow_m * 0.4
	p.damping_max = blow_m * 0.6
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.3))
	sc.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = sc
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.92, 0.94, 0.95, 0.75))
	ramp.set_color(1, Color(0.9, 0.92, 0.94, 0.0))
	p.color_ramp = ramp
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 0.5) * maxf(1.0, blow_m * 0.5)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = FireModels._tex("smoke_puffs_2x2")
	m.particles_anim_h_frames = 2
	m.particles_anim_v_frames = 2
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_receive_shadows = true
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
