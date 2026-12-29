class_name GeeseView
extends Node3D
## The geese flying south in late autumn (WinterSigns): a V high overhead,
## honking. A sign to see and hear only; no animal is there to hunt. Two draws
## (bodies and wings), moved only while a skein is passing.

const CHECK_S := 1.0
const SPAN_M := 560.0      # how far the skein flies from coming into sight to gone
const SIZE := 1.4          # drawn larger than a standing goose, to read from below
const GAP_M := 2.6         # between one bird and the next out along the V

var authority: GameAuthority
var focus_node: Node3D
var sounds: AnimalSounds
var _bodies: MultiMeshInstance3D
var _wings: MultiMeshInstance3D
var _key := -1             # the passing shown (-1: none)
var _anchor := Vector3.ZERO
var _birds := 0
var _timer := 0.0
var _honk := 0.0
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func setup(a: GameAuthority, focus: Node3D, animal_sounds: AnimalSounds) -> void:
	authority = a
	focus_node = focus
	sounds = animal_sounds
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.18, 0.16)
	mat.roughness = 1.0
	_bodies = _swarm(_body_mesh(), mat)
	_wings = _swarm(_wing_mesh(), mat)
	visible = false


func _swarm(mesh: Mesh, mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


## Body, neck and head, flying toward +z (south).
static func _body_mesh() -> Mesh:
	var st := SurfaceTool.new()
	for part: Array in [[Vector3(0.28, 0.24, 0.72), Vector3.ZERO], [Vector3(0.1, 0.1, 0.34), Vector3(0, 0.04, 0.5)],
			[Vector3(0.14, 0.14, 0.18), Vector3(0, 0.06, 0.72)], [Vector3(0.22, 0.05, 0.18), Vector3(0, 0, -0.42)]]:
		var box := BoxMesh.new()
		box.size = part[0]
		st.append_from(box, 0, Transform3D(Basis.IDENTITY, part[1]))
	return st.commit()


## One wing, out from the shoulder along +x; the other is it turned round.
static func _wing_mesh() -> Mesh:
	var st := SurfaceTool.new()
	for part: Array in [[Vector3(0.42, 0.05, 0.34), Vector3(0.33, 0, 0.02)], [Vector3(0.38, 0.04, 0.22), Vector3(0.72, 0, -0.06)]]:
		var box := BoxMesh.new()
		box.size = part[0]
		st.append_from(box, 0, Transform3D(Basis.IDENTITY, part[1]))
	return st.commit()


## Where bird `i` flies in the V, from its leader (at the origin).
static func in_skein(i: int) -> Vector3:
	var rank := (i + 1) >> 1
	var side := 1.0 if i % 2 == 1 else -1.0
	var j := WorldGenerator.hash3(i, 3, 0, 7303) - 0.5
	return Vector3(side * rank * GAP_M * 0.8 + j * 0.8, j * 0.6, -rank * GAP_M + j)


func _process(delta: float) -> void:
	if authority == null or focus_node == null:
		return
	_timer -= delta
	if _timer <= 0.0 or _key >= 0:
		_timer = CHECK_S
		show_at(authority.clock.hours, WorldOrigin.world_of(focus_node), delta)


## Place the skein passing at `hours` for someone at `at` (world), or hide it.
func show_at(hours: float, at: Vector3, delta: float) -> void:
	var g := WinterSigns.geese(hours)
	if g.is_empty():
		_key = -1
		visible = false
		return
	var t0 := Time.get_ticks_usec()
	if int(g["key"]) != _key:
		_key = int(g["key"])
		_birds = int(g["birds"])
		# The way it flies is set where its watcher stands as it comes, to one side.
		_anchor = at + Vector3((WorldGenerator.hash3(_key, 2, 0, 7304) - 0.5) * 120.0,
			float((WinterSigns.cfg("geese") as Dictionary)["height_m"]), 0.0)
		_bodies.multimesh.instance_count = _birds
		_wings.multimesh.instance_count = _birds * 2
		_honk = 0.0
		visible = true
	_t += delta
	var lead := Vector3(0, 0, lerpf(-SPAN_M * 0.5, SPAN_M * 0.5, float(g["t"])))
	WorldOrigin.place(self, _anchor + lead)
	var turn := Basis.from_euler(Vector3(0, PI, 0))
	for i in _birds:
		var p := in_skein(i)
		_bodies.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * SIZE), p))
		var beat := sin(_t * 9.0 + i * 1.7) * 0.6
		var up := Basis(Vector3(0, 0, 1), beat)
		_wings.multimesh.set_instance_transform(i * 2, Transform3D(up.scaled(Vector3.ONE * SIZE), p))
		_wings.multimesh.set_instance_transform(i * 2 + 1, Transform3D((Basis(Vector3(0, 0, 1), -beat) * turn).scaled(Vector3.ONE * SIZE), p))
	_honk -= delta
	if _honk <= 0.0 and sounds != null and _birds > 0:
		_honk = _rng.randf_range(1.2, 3.0)
		sounds.play_at("goose_honk", _anchor + lead + in_skein(_rng.randi() % _birds))
	FrameTimes.add("geese flying south (GeeseView)", t0)
