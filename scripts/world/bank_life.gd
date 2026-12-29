class_name BankLife
extends Node3D
## What shows a fishing bank from far off, and what is seen over it (asked for
## by Kyle, 2026-12-28: "huge fish shoals, diving seabirds"). By day gannets
## circle over its knoll, white with black wingtips, and one after another
## folds its wings, drops into the sea in a burst of spray and comes up again
## a little way on: a fisher steers for the birds. Under them a shoal of small
## fish turns in a ring.
##
## A view only: no entity, nothing saved, nothing sent in co-op (each machine
## draws its own). It reads only where the bank lies, from the seed
## (SeaPlaces), and the tide. The fish that can be caught there are the
## animals SeaPlaceLife brings. Two draws for the birds and SHOAL_RINGS for
## the shoal, whose rings turn whole, so no fish is moved on its own.
## Numbers in data/animals.json "sea_places" "gannets" and "shoal".

const CHECK_S := 1.5
const SHOAL_RINGS := 4
const SPLASHES := 3
const CLIMB_S := 7.0
const G := 9.8

var authority: GameAuthority
var focus_node: Node3D
var sounds: AnimalSounds
var _bank := Vector4.ZERO      # the one in sight, or zero
var _timer := 0.0
var _t := 0.0
var _next_dive := 3.0
var _birds: Array[Dictionary] = []
var _gliding: MultiMeshInstance3D
var _diving: MultiMeshInstance3D
var _rings: Array[MultiMeshInstance3D] = []
var _splash: Array[CPUParticles3D] = []
var _splash_i := 0
var _rng := RandomNumberGenerator.new()


func setup(a: GameAuthority, focus: Node3D, animal_sounds: AnimalSounds) -> void:
	authority = a
	focus_node = focus
	sounds = animal_sounds
	_rng.seed = 104501


static func cfg(part: String) -> Dictionary:
	return Animals.cfg("sea_places")[part]


func _process(delta: float) -> void:
	if authority == null or authority.world == null or focus_node == null:
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = CHECK_S
		var b := in_sight(authority.world.world_seed, WorldOrigin.world_of(focus_node))
		if b != _bank:
			_leave()
			_bank = b
			if b.z > 0.0:
				_arrive()
	if _bank.z <= 0.0:
		return
	var t0 := Time.get_ticks_usec()
	_t += delta
	_turn_shoal()
	_fly(delta)
	FrameTimes.add("fishing bank birds and shoal (BankLife)", t0)


## The fishing bank nearest `at` whose gannets can be seen from there, or
## Vector4.ZERO.
static func in_sight(s: int, at: Vector3) -> Vector4:
	var best := Vector4.ZERO
	var best_d := float(cfg("gannets")["see_m"])
	var b0 := Basins.cell_of(at.x, at.z)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for c in SeaPlaces.places_of(b0 + Vector2i(dx, dz), s):
				var d := Vector2(at.x, at.z).distance_to(Vector2(c.x, c.y))
				if c.w == SeaPlaces.BANK_W and d < best_d:
					best_d = d
					best = c
	return best


## The sea's surface height (metres) at the tide now.
func _surface_y() -> float:
	return float(Basins.SEA_LEVEL + 1) + authority.world.tide_m


# --- coming into sight and leaving ----------------------------------------

func _arrive() -> void:
	var gc := cfg("gannets")
	var high: Array = gc["high_m"]
	var ring: Array = gc["ring_m"]
	for i in int(gc["count"]):
		_birds.append({"ang": _rng.randf() * TAU, "ring": _rng.randf_range(float(ring[0]), float(ring[1])),
			"high": _rng.randf_range(float(high[0]), float(high[1])), "turn": 1.0 if i % 3 != 0 else -1.0,
			"wob": _rng.randf() * TAU, "dive": -1.0, "from": Vector3.ZERO})
	_gliding = _multi(bird_mesh(false), _birds.size())
	_diving = _multi(bird_mesh(true), _birds.size())
	for i in SPLASHES:
		var p := WhaleSightings.blow(1.7)
		p.lifetime = 1.1
		p.amount = 14
		add_child(p)
		_splash.append(p)
	var sc := cfg("shoal")
	var each := int(sc["count"]) / SHOAL_RINGS
	var fish := fish_mesh()
	for k in SHOAL_RINGS:
		var mmi := _multi(fish, each)
		var r0 := float(sc["shoal_m"]) * (0.25 + 0.75 * k / float(SHOAL_RINGS))
		for i in each:
			var ang := _rng.randf() * TAU
			var r := r0 + _rng.randf_range(0.0, float(sc["shoal_m"]) * 0.22)
			var y := _rng.randf_range(-1.0, 1.0) * (1.9 - 0.25 * k)
			var at := Vector3(cos(ang) * r, y, sin(ang) * r)
			# Head on along the ring, a little out of line with its neighbours.
			var basis := Basis(Vector3.UP, PI - ang + _rng.randf_range(-0.25, 0.25)).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.25))
			mmi.multimesh.set_instance_transform(i, Transform3D(basis, at))
		mmi.multimesh.visible_instance_count = each
		mmi.visibility_range_end = float(sc["see_m"])
		_rings.append(mmi)


func _leave() -> void:
	for n in get_children():
		n.queue_free()
	_birds.clear()
	_rings.clear()
	_splash.clear()
	_gliding = null
	_diving = null


func _multi(mesh: Mesh, count: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-80, -40, -80), Vector3(160, 90, 160))
	add_child(mmi)
	return mmi


# --- the shoal -------------------------------------------------------------

func _turn_shoal() -> void:
	var sc := cfg("shoal")
	var under: Array = sc["under_m"]
	# It drifts slowly about the knoll, up and down in the water.
	var drift := Vector2(cos(_t * 0.021), sin(_t * 0.034)) * _bank.z * 0.13
	var y := _surface_y() - lerpf(float(under[0]), float(under[1]), 0.5 + 0.5 * sin(_t * 0.05)) - 1.9
	var at := Vector3(_bank.x + drift.x, y, _bank.y + drift.y)
	for k in _rings.size():
		WorldOrigin.place(_rings[k], at)
		var r := float(sc["shoal_m"]) * (0.36 + 0.75 * k / float(SHOAL_RINGS))
		_rings[k].rotation.y = _t * float(sc["speed"]) / r


# --- the gannets --------------------------------------------------------------

func _fly(delta: float) -> void:
	var hr: Array = cfg("gannets")["hours"]
	var up := Animals.in_hours(authority.clock.hour_of_day(), float(hr[0]), float(hr[1]))
	_gliding.visible = up
	_diving.visible = up
	if not up:
		return
	var mid := Vector3(_bank.x, 0.0, _bank.y)
	WorldOrigin.place(_gliding, mid)
	WorldOrigin.place(_diving, mid)
	_next_dive -= delta
	if _next_dive <= 0.0:
		var ds: Array = cfg("gannets")["dive_s"]
		_next_dive = _rng.randf_range(float(ds[0]), float(ds[1]))
		var b: Dictionary = _birds[_rng.randi() % _birds.size()]
		if float(b["dive"]) < 0.0:
			b["dive"] = 0.0
			b["from"] = _circle_at(b)
	var n_glide := 0
	var n_dive := 0
	for b in _birds:
		var pose := _step_bird(b, delta)
		if pose.is_empty():
			continue   # under the water
		if bool(pose["folded"]):
			_diving.multimesh.set_instance_transform(n_dive, pose["at"])
			n_dive += 1
		else:
			_gliding.multimesh.set_instance_transform(n_glide, pose["at"])
			n_glide += 1
	_gliding.multimesh.visible_instance_count = n_glide
	_diving.multimesh.visible_instance_count = n_dive


## Where bird b is on its round, from the bank's middle.
func _circle_at(b: Dictionary) -> Vector3:
	var ang := float(b["ang"])
	var r := float(b["ring"]) * (1.0 + 0.18 * sin(ang * 2.0 + float(b["wob"])))
	return Vector3(cos(ang) * r, _surface_y() + float(b["high"]) + 2.5 * sin(_t * 0.4 + float(b["wob"])), sin(ang) * r)


## One bird's frame: {"at": its transform, "folded"}, or {} while it is under
## the water after a dive.
func _step_bird(b: Dictionary, delta: float) -> Dictionary:
	var gc := cfg("gannets")
	b["ang"] = float(b["ang"]) + float(b["turn"]) * float(gc["speed"]) / float(b["ring"]) * delta
	var on_round := _circle_at(b)
	var ang := float(b["ang"])
	var ahead := Vector3(-sin(ang), 0.0, cos(ang)) * float(b["turn"])
	if float(b["dive"]) < 0.0:
		var bank := Basis(ahead, -0.35 * float(b["turn"]))
		return {"at": Transform3D(bank * Basis.looking_at(-ahead), on_round), "folded": false}
	var t := float(b["dive"]) + delta
	var was := float(b["dive"])
	b["dive"] = t
	var from: Vector3 = b["from"]
	var surf := _surface_y()
	var fall_s := sqrt(2.0 * maxf(1.0, from.y - surf) / G)
	if t < fall_s:
		var p := from + Vector3(0.0, -0.5 * G * t * t, 0.0)
		return {"at": Transform3D(Basis(Vector3.UP, ang) * Basis(Vector3.RIGHT, 1.45), p), "folded": true}
	if was < fall_s:
		_hit(Vector3(from.x + _bank.x, surf, from.z + _bank.y))
	t -= fall_s + float(gc["under_s"])
	if t < 0.0:
		return {}
	var u := t / CLIMB_S
	if u >= 1.0:
		b["dive"] = -1.0
	# Up off the water a little way on, and back to its round.
	var out := Vector3(from.x, surf + 0.2, from.z)
	var p2 := out.lerp(on_round, smoothstep(0.0, 1.0, u))
	var dir := on_round - out
	dir.y *= 0.4
	return {"at": Transform3D(Basis.looking_at(-dir.normalized()) if dir.length() > 0.1 else Basis.IDENTITY, p2), "folded": false}


## A gannet goes in: a burst of spray, and its splash to anyone near.
func _hit(at: Vector3) -> void:
	var p := _splash[_splash_i % _splash.size()]
	_splash_i += 1
	WorldOrigin.place(p, at)
	p.restart()
	if sounds != null and is_instance_valid(sounds):
		sounds.play_at("fish_splash" if _splash_i % 3 != 0 else "gull_call", at)


# --- their looks ------------------------------------------------------------------

const META := "bank_life_meshes"


static func _kept(key: String, make: Callable) -> Mesh:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {})
	var d: Dictionary = Engine.get_meta(META)
	if not d.has(key):
		d[key] = make.call()
	return d[key]


## A gannet facing +Z, 1.8 m across: white, a buff head, a long pale bill,
## the outer third of its wings black. Folded: the wings swept back.
static func bird_mesh(folded: bool) -> Mesh:
	return _kept("bird%d" % int(folded), func() -> Mesh:
		var white := Color(0.94, 0.94, 0.92)
		var black := Color(0.09, 0.09, 0.1)
		var parts := [[Vector3(0, 0, 0), Vector3(0.17, 0.15, 0.6), white], [Vector3(0, 0.02, 0.38), Vector3(0.1, 0.11, 0.2), Color(0.88, 0.76, 0.5)],
			[Vector3(0, 0.0, 0.54), Vector3(0.04, 0.045, 0.14), Color(0.62, 0.68, 0.72)], [Vector3(0, 0.01, -0.4), Vector3(0.1, 0.05, 0.24), white]]
		for s: float in [-1.0, 1.0]:
			if folded:
				parts.append([Vector3(0.12 * s, 0.03, -0.16), Vector3(0.07, 0.08, 0.6), white])
				parts.append([Vector3(0.1 * s, 0.03, -0.6), Vector3(0.05, 0.05, 0.34), black])
			else:
				parts.append([Vector3(0.3 * s, 0.04, 0.05), Vector3(0.46, 0.035, 0.24), white])
				parts.append([Vector3(0.62 * s, 0.07, -0.01), Vector3(0.24, 0.03, 0.18), white])
				parts.append([Vector3(0.82 * s, 0.06, -0.08), Vector3(0.26, 0.025, 0.13), black])
		return boxes_mesh(parts, 1.0))


## One small silver fish of the shoal, facing +Z.
static func fish_mesh() -> Mesh:
	return _kept("fish", func() -> Mesh:
		var silver := Color(0.74, 0.8, 0.84)
		var back := Color(0.22, 0.34, 0.42)
		return boxes_mesh([[Vector3(0, 0, 0), Vector3(0.045, 0.075, 0.22), silver], [Vector3(0, 0.032, 0), Vector3(0.047, 0.022, 0.2), back],
			[Vector3(0, 0, 0.13), Vector3(0.038, 0.055, 0.05), silver], [Vector3(0, 0, -0.14), Vector3(0.012, 0.075, 0.06), back]], 0.5))


## One mesh of coloured boxes ([middle, size, colour]) with one material.
static func boxes_mesh(parts: Array, rough: float) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in parts:
		var c: Vector3 = part[0]
		var h: Vector3 = (part[1] as Vector3) * 0.5
		var col: Color = (part[2] as Color).srgb_to_linear()
		for ax in 3:
			for s: float in [-1.0, 1.0]:
				var n := Vector3.ZERO
				n[ax] = s
				var u := Vector3.ZERO
				u[(ax + 1) % 3] = 1.0
				var v := n.cross(u)
				var q := [c + (n - u - v) * h, c + (n - u + v) * h, c + (n + u + v) * h, c + (n + u - v) * h]
				for i: int in [0, 1, 2, 0, 2, 3]:
					st.set_normal(n)
					st.set_color(col)
					st.add_vertex(q[i])
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	st.set_material(m)
	return st.commit()
