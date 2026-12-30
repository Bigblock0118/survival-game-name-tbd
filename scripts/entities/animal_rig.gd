class_name AnimalRig
extends Node3D

## Motion for a wildlife model built by AnimalModels. EntityViews only moves
## the model's root (position and yaw), so the rig works out its own speed
## from how far it moved each frame and swings the legs, bobs the head and
## beats the tail to match. Visual only: nothing here touches game state, and
## the clock is the render clock, never game time.

var gait := "quad"           # quad (wolf), bound (hare), bird, fish, fluke, crab, hermit
var legs: Array[Node3D] = []  # hip pivots; swing about X
var leg_phase: PackedFloat32Array = PackedFloat32Array()
var head: Node3D = null
var tail: Node3D = null
var ears: Array[Node3D] = []
## A flier's spread wings (WingL, WingR) and the same wings folded: one or the
## other shows, by `flying` (LandModels.pose sets it and `climbing`).
var wings: Array[Node3D] = []
var folded: Node3D = null
var flying := false:
	set(v):
		if v == flying:
			return
		flying = v
		for w in wings:
			w.visible = v
		if folded != null:
			folded.visible = not v
## Head up on a tree trunk (Climbers).
var climbing := false
var stride_m := 0.5          # metres per full gait cycle at a walk
var jitter := 0.0
## Bedded down (AnimalBeds, state "bed"): EntityViews sets these; the body
## sinks by lie_drop metres with the legs folded under it.
var lying := false
var lie_drop := 0.0
## A hermit crab drawn back into its shell (ShoreLife, state "hide"):
## EntityViews sets it; its legs, claws and feelers slip out of sight.
var tucked := false
## Its head down in a crop, and how far down it is, 0 to 1 (FeedPose).
var feeding := false
var feed := 0.0
var _out := 1.0              # how far out of its shell it is, 0 to 1
var _rest_at := PackedVector3Array()   # its legs' and head's own places
## Drawn as one joined mesh from far off (AnimalFar): its parts are hidden, so
## the legs, head, tail and ears aren't moved (question 1613).
var far := false:
	set(v):
		if far and not v:
			_have_last = false   # it stood still while far: no speed from a stale spot
		far = v
var _base_y := NAN
var _rest_y := 0.0           # its height without the flinch and limp sags
## A blow and a bad wound, set by WoundLook: it reels for FLINCH_S when
## struck, and a hurt leg is held up with the body sagging past it.
const FLINCH_S := 0.45
const LIMP_LIFT := 0.6       # radians the hurt leg is held off its stride
var limp_leg := -1           # the hurt leg, -1 when sound
var limp_dip := 0.0          # metres the body sags on the limp
var _flinch_t := FLINCH_S
var _flinch_side := 1.0

var _last := Vector3.ZERO
var _have_last := false
var _speed := 0.0
var _phase := 0.0
var _t := 0.0


## Reel from a blow, away to `side` (+1 or -1).
func flinch(side: float) -> void:
	_flinch_t = 0.0
	_flinch_side = side


## How far into the reel it is, 0 to 1 and back (0 at rest).
func flinch_amount() -> float:
	if _flinch_t >= FLINCH_S:
		return 0.0
	return sin(PI * pow(_flinch_t / FLINCH_S, 0.6))


func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_step(delta)
	FrameTimes.add("animal bodies (AnimalRig, all)", t0)   # F10 report: where frame time goes


func _process_step(delta: float) -> void:
	if delta <= 0.0:
		return
	_t += delta
	var gp := WorldOrigin.world_of(self)
	if _have_last:
		var v := Vector2(gp.x - _last.x, gp.z - _last.z).length() / delta
		_speed = lerpf(_speed, minf(v, 15.0), clampf(delta * 8.0, 0.0, 1.0))
	_last = gp
	_have_last = true
	if is_nan(_base_y):
		_base_y = position.y
		_rest_y = position.y
	_rest_y = move_toward(_rest_y, _base_y - (lie_drop if lying else 0.0), delta * 0.8)
	var sag := 0.0
	if _flinch_t < FLINCH_S:
		_flinch_t += delta
		var k := flinch_amount()
		sag = k * 0.04
		if gait == "fish" or gait == "fluke":
			rotation.y = sin(_flinch_t * 40.0) * 0.3 * k
		else:
			rotation.z = _flinch_side * 0.22 * k   # knocked aside, forequarters up
			if not climbing:   # one up a trunk stays head up
				rotation.x = -0.16 * k
			position.z = -0.08 * k
	var hurt_step := 0.0   # weight on the hurt leg, 0 to 1
	if limp_leg >= 0 and limp_leg < legs.size() and not lying:
		hurt_step = maxf(0.0, sin(_phase + leg_phase[limp_leg])) * clampf(_speed / 0.4, 0.0, 1.0)
		sag += limp_dip * hurt_step
	position.y = _rest_y - sag
	if far:
		return
	if lying and gait != "fish" and gait != "fluke":
		for i in legs.size():
			legs[i].rotation.x = lerpf(legs[i].rotation.x, 1.3 if i % 2 == 0 else -1.3, clampf(delta * 3.0, 0.0, 1.0))
		if head != null:
			head.rotation = Vector3(0.25, sin(_t * 0.2 + jitter) * 0.3, 0.0)
		return
	if not wings.is_empty() or climbing or rotation.x != 0.0:
		rotation.x = lerp_angle(rotation.x, -PI * 0.5 if climbing else (0.28 if flying else 0.0), clampf(delta * 8.0, 0.0, 1.0))
	if flying:
		_fly(delta)
		return
	if _flinch_t >= FLINCH_S:   # a reel holds its lean
		rotation.z = 0.0
	var moving := clampf(_speed / 0.4, 0.0, 1.0)
	_phase += delta * (_speed / stride_m) * TAU
	match gait:
		"crab":
			# Crabs and the lobster (sea life): the legs scuttle to and fro
			# about their hips, the claws lift and lower slowly.
			for i in legs.size():
				legs[i].rotation.y = sin(_phase + leg_phase[i]) * 0.35 * moving
			if head != null:
				head.rotation.x = sin(_t * 0.6 + jitter) * 0.08
			if tail != null:
				tail.rotation.x = sin(_t * 0.4 + jitter) * 0.05
		"snake":
			# The adder: curves run back along it as it slides, and it lies still.
			if tail != null:
				tail.rotation.y = sin(_phase) * 0.45 * moving
			if head != null:
				head.rotation.y = sin(_phase + 1.6) * 0.3 * moving + sin(_t * 0.3 + jitter) * 0.12 * (1.0 - moving)
		"hermit":
			_hermit_step(delta, moving)
		"fluke":
			# Porpoises, dolphins and whales (sea animals) drive with their
			# flukes up and down, slower than a fish's tail.
			if tail != null:
				tail.rotation.x = sin(_t * (1.6 + _speed * 1.8) + jitter) * (0.16 + 0.14 * moving)
		"jelly":
			# Jellyfish (sea animals that hurt you): the bell pulses and the
			# tentacles sway slowly under it.
			if head != null:
				var pulse := 1.0 + sin(_t * 1.6 + jitter) * 0.08
				head.scale = Vector3(pulse, 1.0 / pulse, pulse)
			if tail != null:
				tail.rotation.x = sin(_t * 0.7 + jitter) * 0.12
				tail.rotation.z = cos(_t * 0.5 + jitter) * 0.1
		"fish":
			# The tail always beats; faster and wider when swimming.
			if tail != null:
				tail.rotation.y = sin(_t * (4.0 + _speed * 6.0) + jitter) * (0.25 + 0.2 * moving)
			if head != null:
				head.rotation.y = -sin(_t * (4.0 + _speed * 6.0) + jitter) * 0.06
		_:
			var amp := 0.55 if gait != "bird" else 0.7
			if gait == "bound" and _speed > 2.0:
				amp = 0.9
			for i in legs.size():
				legs[i].rotation.x = sin(_phase + leg_phase[i]) * amp * moving
				if i == limp_leg:   # barely used, held off the ground
					legs[i].rotation.x = legs[i].rotation.x * 0.2 + LIMP_LIFT
			if head != null:
				if moving > 0.05:
					# Head bob with the stride (birds jerk the head forward).
					var bob := sin(_phase * 2.0) * (0.12 if gait == "bird" else 0.04)
					head.rotation = Vector3(bob * moving, 0.0, 0.0)
				else:
					# Idle: look about slowly, now and then lower the head.
					var look := sin(_t * 0.37 + jitter) * 0.5 + sin(_t * 0.11 + jitter * 2.0) * 0.3
					var dip := maxf(0.0, sin(_t * 0.23 + jitter * 3.0) - 0.6) * 1.2
					head.rotation = Vector3(dip, look * 0.6, 0.0)
				# Thrown up by a blow; hung low when badly hurt.
				head.rotation.x += (0.22 if limp_leg >= 0 else 0.0) - 0.45 * flinch_amount()
				FeedPose.apply(self, delta)
			if tail != null:
				tail.rotation.x = -moving * 0.25 + sin(_t * 1.3 + jitter) * 0.05
			for i in ears.size():
				# Ears flick now and then, and lie back when running fast.
				var flick := maxf(0.0, sin(_t * 0.9 + jitter + float(i) * 1.7) - 0.92) * 6.0
				ears[i].rotation.x = -clampf((_speed - 2.0) / 4.0, 0.0, 1.0) * 0.9 + flick * 0.3


## In the air: long glides on wings held a little up, now and then a few slow
## beats; the bird leans into its circle, and its legs are tucked away.
func _fly(delta: float) -> void:
	_phase += delta * 9.0
	var beat := clampf(sin(_t * 0.55 + jitter) * 3.0 - 1.2, 0.0, 1.0)
	var flap := 0.12 + sin(_phase) * 0.55 * beat
	for i in wings.size():
		wings[i].rotation.z = flap if i % 2 == 1 else -flap
	for l in legs:
		l.rotation.x = 1.35
	if head != null:
		head.rotation = Vector3(0.1, sin(_t * 0.4 + jitter) * 0.25, 0.0)
	rotation.z = lerpf(rotation.z, -0.22, clampf(delta * 2.0, 0.0, 1.0))


## A hermit crab walks on its legs with its feelers twitching; frightened, it
## snaps back into its shell, which drops onto the bed, and it creeps out
## again much more slowly.
func _hermit_step(delta: float, moving: float) -> void:
	if head == null:
		return
	if _rest_at.is_empty():
		_rest_at.append(head.position)
		for l in legs:
			_rest_at.append(l.position)
	_out = move_toward(_out, 0.0 if tucked else 1.0, delta * (7.0 if tucked else 0.7))
	var k := maxf(_out, 0.001)
	head.visible = _out > 0.02
	head.scale = Vector3.ONE * k
	head.position = _rest_at[0] * Vector3(1.0, 1.0, _out)
	head.rotation = Vector3(sin(_t * 1.7 + jitter) * 0.05, sin(_t * 0.6 + jitter) * 0.15, 0.0) * _out
	for i in legs.size():
		legs[i].visible = head.visible
		legs[i].scale = Vector3.ONE * k
		legs[i].position = _rest_at[i + 1] * Vector3(1.0, 1.0, _out)
		legs[i].rotation.y = sin(_phase + leg_phase[i]) * 0.4 * moving
