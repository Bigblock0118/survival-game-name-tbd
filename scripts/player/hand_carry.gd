class_name HandCarry
extends Node3D
## How the hands are carried between swings in first person (Block's animation
## notes, 2026-12-28): they breathe at rest, bob in a figure of eight with
## each pair of steps, drop lower at a sprint, lag a little behind a turn of
## the head (more for a heavy thing) and come up from below on a new item.
## The camera holds this node; the held tool's root hangs from `raise` and the
## off-hand's from this node. Numbers: data/motions.json "fp_carry".

const WALK_SPEED := 4.3   # Player.WALK: the speed of a full bob

## The tool side only: the equip raise and the sprint tilt.
var raise := Node3D.new()
## A piece is held up and worked place by place (ActionFeedback.show_joint):
## the hands must stay where the piece is.
var steady := false
## How much of the walking bob and the lag behind a turn is shown, 0 to 1.
var motion_scale := 1.0
## Both hands brought to a piece being worked (CraftStance).
var work := Vector3.ZERO

var _cfg := {}
var _pivot := Vector3.ZERO   # where the tool root rests, for tilts about the hand
var _item := "-"
var _weight := 0.0           # kg of the held item
var _yaw := 0.0
var _pitch := 0.0
var _speed := 0.0            # horizontal, on the ground
var _sprinting := false
var _seen := false           # a first yaw and pitch have been given
var _lag := Vector2.ZERO     # radians: x about the up axis, y about the side axis
var _walk := 0.0             # smoothed bob strength
var _run := 0.0              # smoothed sprint, 0 to 1
var _stride := 0.0           # radians along the figure of eight
var _clock := 0.0            # seconds, for breathing
var _raise_t := 1.0          # 1 = up
var _still := 0.0            # 1 = held steady


func _init(tool_root: Vector3 = Vector3.ZERO) -> void:
	name = "HandCarry"
	raise.name = "Raise"
	add_child(raise)
	_pivot = tool_root
	_cfg = GameData.motions().get("fp_carry", {})


## A different thing is in the main hand: bring it up from below.
func hold(item_id: String) -> void:
	if item_id == _item:
		return
	if _item != "-":
		_raise_t = 0.0
		_pose_raise()
	_item = item_id
	_weight = 0.0 if item_id == "" else float(GameData.item(item_id).get("weight", 0.0))


## The player's look and movement this frame. `speed` is horizontal, 0 when
## not on the ground (swimming, climbing, flying, in the air).
func moving(yaw: float, pitch: float, speed: float, sprinting: bool) -> void:
	if _seen:
		var turn := Vector2(wrapf(yaw - _yaw, -PI, PI), pitch - _pitch)
		var most := max_lag()
		_lag.x = clampf(_lag.x - turn.x * _n("sway_gain", 0.3), -most, most)
		_lag.y = clampf(_lag.y - turn.y * _n("sway_gain", 0.3), -most, most)
	_seen = true
	_yaw = yaw
	_pitch = pitch
	_speed = speed
	_sprinting = sprinting


## The furthest the hands lag behind a turn, in radians: more for a heavy item.
func max_lag() -> float:
	var heavy := clampf(_weight / maxf(0.1, _n("heavy_kg", 2.0)), 0.0, 1.0)
	return deg_to_rad(lerpf(_n("sway_deg_light", 1.0), _n("sway_deg_heavy", 3.0), heavy))


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	_clock += delta
	_still = move_toward(_still, 1.0 if steady else 0.0, delta * 6.0)
	var motion := motion_scale * GameSettings.camera_motion()   # Options → Accessibility
	_lag *= exp(-_n("sway_follow", 9.0) * delta)
	_walk = move_toward(_walk, clampf(_speed / WALK_SPEED, 0.0, 1.4), delta * 6.0)
	_run = move_toward(_run, 1.0 if _sprinting else 0.0, delta * 5.0)
	# One side to side and two dips for each pair of steps.
	_stride = fmod(_stride + _speed * delta / maxf(0.1, _n("stride_m", 2.2)) * TAU, TAU)
	var walk := minf(_walk, 1.0 + 0.5 * _run)
	var bob := Vector3(
		sin(_stride) * _n("bob_side_m", 0.012),
		-absf(sin(_stride)) * _n("bob_down_m", 0.014),
		0.0) * walk * motion
	var breath := sin(_clock / maxf(0.5, _n("breath_s", 4.0)) * TAU) * (1.0 - minf(1.0, _walk))
	bob.y += breath * _n("breath_m", 0.004)
	var keep := 1.0 - _still
	position = bob * keep + work
	rotation = Vector3(
		_lag.y * motion + deg_to_rad(_n("breath_deg", 0.3)) * breath,
		_lag.x * motion,
		deg_to_rad(_n("bob_roll_deg", 0.8)) * sin(_stride) * walk * motion) * keep
	if _raise_t < 1.0:
		_raise_t = minf(1.0, _raise_t + delta / maxf(0.01, _n("raise_s", 0.18)))
	_pose_raise()


## Where a new item has got to on its way up, and the drop at a sprint.
func _pose_raise() -> void:
	var down := pow(1.0 - _raise_t, 2.0)   # fast at first, settling at the top
	var run := _run * (1.0 - _still)
	var turn := Basis(Vector3.RIGHT, -deg_to_rad(_n("raise_deg", 30.0) * down + _n("sprint_tilt_deg", 8.0) * run))
	var drop := Vector3(0.0, -_n("raise_drop_m", 0.18) * down - _n("sprint_drop_m", 0.05) * run, 0.0)
	# Tilt about the hand, not about the eye.
	raise.transform = Transform3D(turn, _pivot - turn * _pivot + drop)


## True once the thing in the main hand is fully raised.
func raised() -> bool:
	return _raise_t >= 1.0


func _n(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))
