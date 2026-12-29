class_name CraftStance
extends Node3D
## How the hands work a piece in first person (Block's animation notes,
## 2026-12-28): both hands come in to it while it is worked, and each stroke
## flicks toward the place worked and moves as the step does (a cut tilts and
## draws back, a tie loops, a fit presses and twists, a mix smears). It sits
## between HandCarry's raise and the tool root; the move is the hand move's
## "move" (HandMoves). Numbers: data/motions.json "fp_craft". Looks only.

var _carry: HandCarry
var _tool_root: Node3D
var _cfg := {}
var _keep := 0.0      # seconds the hands stay at the work
var _at_work := 0.0   # 0 at rest, 1 at the piece
var _move := ""
var _t := 1.0         # through the stroke, 1 = done
var _len := 0.35
var _aim := Vector3.ZERO
var _last := Vector3.ZERO   # where the last stroke was, to flick from
var _since := 99.0          # seconds since it
## id -> the node a placed piece is drawn as now, or null (set by main).
var find_piece := Callable()
var _jolt := Callable()     # () -> the node to jolt
var _jolt_t := 1.0
var _jolted: Node3D
var _offset := Vector3.ZERO
## The skin or mitts of the hands (set with the tool), for the left one.
var hands_look: Array = PlayerModel.SKIN
var _off_root: Node3D        # what the off hand holds hangs here; empty = free
var _left: Node3D            # the free left hand, steadying the piece
var _left_look: Array = []
var _shavings: CPUParticles3D


func _init(carry: HandCarry = null, tool_root: Node3D = null) -> void:
	name = "CraftStance"
	_carry = carry
	_tool_root = tool_root
	_cfg = GameData.motions().get("fp_craft", {})


## Where the off hand's things hang (empty: the left hand is free to steady).
func set_off(off_root: Node3D) -> void:
	_off_root = off_root


## The hand move a workpiece's current step is worked by, or "".
static func move_of(e: Dictionary) -> String:
	return str(HandMoves.stage_look(e).get("move", "")) if HandMoves.applies(e) else ""


## Is there a stroke of its own for this move? Others (a hammer's "strike")
## keep the tool's swing.
func has_move(move: String) -> bool:
	return (_cfg.get("moves", {}) as Dictionary).has(move)


## Keep the hands at the work for at least `seconds` more (the piece is being worked).
func keep(seconds: float) -> void:
	_keep = maxf(_keep, seconds)


## One stroke of `move`, over at most `seconds`, at the place `at`; `view`
## turns that space into the eye's (x right, y up). The hands flick the way the
## place moved since the last stroke, and reach in unless `reach_in` is false (a
## piece held up).
func stroke(move: String, seconds: float, at := Vector3.ZERO, view := Basis.IDENTITY, reach_in := true) -> void:
	if not has_move(move):
		return
	if reach_in:
		keep(seconds + _n("keep_s", 0.35))
	_move = move
	_len = clampf(seconds, 0.15, _n("stroke_s", 0.45))
	_t = 0.0
	var local := view.inverse() * (at - _last)
	var toward := Vector2(local.x, local.y)
	if _since > 1.5 or toward.length() < 0.01:
		toward = Vector2.ZERO
	var d := toward.normalized() * _n("aim_m", 0.04)
	_aim = Vector3(d.x, d.y, 0.0)
	_last = at
	_since = 0.0


## A few millimetres down and back for the piece just struck: `node` gives it
## each frame, as a placed piece is redrawn after every stroke.
func jolt(node: Callable) -> void:
	_let_go()
	_jolt = node
	_jolt_t = 0.0


## The same for the placed piece `id`.
func jolt_piece(id: int) -> void:
	if find_piece.is_valid():
		jolt(find_piece.bind(id))


## The move being made now, or "".
func moving() -> String:
	return _move if _t < 1.0 else ""


## How far in to the piece the hands are, 0 to 1.
func reached() -> float:
	return _at_work


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	_since += delta
	_step_jolt(delta)
	_keep = maxf(0.0, _keep - delta)
	_at_work = move_toward(_at_work, 1.0 if _keep > 0.0 else 0.0, delta * _n("ease", 7.0))
	# The working hand reaches in from the side; both come up and forward.
	var k := smoothstep(0.0, 1.0, _at_work)
	var reach := _v(_cfg, "reach_m") * k
	if _carry != null:
		_carry.work = Vector3(0.0, reach.y, reach.z)
	_pose_left(k)
	if _t >= 1.0:
		transform = Transform3D(Basis.IDENTITY, Vector3(reach.x, 0.0, 0.0))
		return
	_t = minf(1.0, _t + delta / _len)
	var m: Dictionary = (_cfg.get("moves", {}) as Dictionary).get(_move, {})
	var out := sin(_t * PI)       # there and back
	var round := sin(_t * TAU)    # one way, then the other
	var shift := (_aim + _v(m, "pull_m")) * out + Vector3(reach.x, 0.0, 0.0)
	var loop := float(m.get("loop_m", 0.0))
	shift += Vector3((cos(_t * TAU) - 1.0) * loop, sin(_t * TAU) * loop, 0.0)
	shift.x += round * float(m.get("smear_m", 0.0))
	var turn := _v(m, "tilt_deg") * out
	turn.z += float(m.get("twist_deg", 0.0)) * round
	var basis := Basis.from_euler(turn * PI / 180.0)
	# Turn about the hand, not about the eye.
	var at := Vector3.ZERO if _tool_root == null else _tool_root.position
	transform = Transform3D(basis, at - basis * at + shift)


## The left hand, free, comes up beside the piece while it is worked.
func _pose_left(k: float) -> void:
	if _off_root == null:
		return
	var free := k > 0.0 and _off_root.get_child_count() == 0
	if not free:
		if _left != null:
			_left.visible = false
		return
	if _left == null or _left_look != hands_look:
		if _left != null:
			_left.queue_free()
		_left = Node3D.new()
		_left.name = "Steady"
		_left_look = hands_look
		FpHands.build_off(_left, hands_look, PlayerModel.body_material)
		_carry.add_child(_left)
	_left.visible = true
	var at := _v(_cfg, "left_m")
	_left.position = (at - Vector3(0.0, _n("left_from_m", 0.2), 0.0)).lerp(at, k) - _carry.work


## A few thin slivers dropping from a cut at `at` (a place in the world).
func shave(at: Vector3, color: Color) -> void:
	if _shavings == null:
		var sliver := BoxMesh.new()
		sliver.size = Vector3(0.028, 0.003, 0.007)
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		sliver.material = mat
		_shavings = CPUParticles3D.new()
		_shavings.mesh = sliver
		_shavings.top_level = true
		_shavings.emitting = false
		_shavings.one_shot = true
		_shavings.amount = 5
		_shavings.lifetime = 0.5
		_shavings.explosiveness = 0.8
		_shavings.direction = Vector3.UP
		_shavings.spread = 70.0
		_shavings.initial_velocity_min = 0.25
		_shavings.initial_velocity_max = 0.7
		_shavings.gravity = Vector3(0, -4.0, 0)
		_shavings.particle_flag_rotate_y = true
		_shavings.angle_min = -180.0
		_shavings.angle_max = 180.0
		add_child(_shavings)
	if not is_inside_tree():
		return
	WorldOrigin.place(_shavings, at)
	_shavings.color = color
	_shavings.restart()
	_shavings.emitting = true


func _step_jolt(delta: float) -> void:
	if _jolt_t >= 1.0:
		return
	_jolt_t = minf(1.0, _jolt_t + delta / maxf(_n("jolt_s", 0.12), 0.01))
	var n: Variant = _jolt.call()
	if n == null or not is_instance_valid(n):
		return
	if n != _jolted:
		_jolted = n
		_offset = Vector3.ZERO
	var want := Vector3(0.0, -sin(_jolt_t * PI) * _n("jolt_m", 0.005), 0.0)
	_jolted.position += want - _offset
	_offset = want


## Puts a node still out of place back.
func _let_go() -> void:
	if _jolted != null and is_instance_valid(_jolted):
		_jolted.position -= _offset
	_jolted = null
	_offset = Vector3.ZERO


static func _v(d: Dictionary, key: String) -> Vector3:
	var a: Array = d.get(key, [])
	return Vector3.ZERO if a.size() != 3 else Vector3(float(a[0]), float(a[1]), float(a[2]))


func _n(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))
