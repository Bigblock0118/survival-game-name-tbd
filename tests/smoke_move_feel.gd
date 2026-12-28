extends RefCounted
## Smoke checks for how walking and jumping feel (MoveFeel; Block,
## 2026-12-28): a step up reports its height and the view eases over it, a
## jump pressed just early or just late still happens and never twice, and the
## view angle opens at a sprint, closes under a load and leaves the player's
## own setting alone. Run by smoke_test.gd with `t` = the smoke test.

const DT := 1.0 / 60.0


static func run(t) -> void:
	print("-- Movement feel: step easing, forgiving jumps, view angle")
	_step(t)
	_stairs_view(t)
	_jumps(t)
	_view_angle(t)


## A half step in the sky: the mover says how far it lifted the body.
static func _step(t) -> void:
	var w: VoxelWorld = t.world
	var mover := VoxelMover.new(w, null)
	var base := Vector3i(40, 120, 40)
	var g := BlockRegistry.state_of("granite")
	var set_floor := func(state: int) -> void:
		for i in 8:
			for zc in 4:
				w.set_micro(base.x * 2 + i, base.y * 2 - 1, base.z * 2 + zc, state)
				if i >= 4:
					w.set_micro(base.x * 2 + i, base.y * 2, base.z * 2 + zc, state)
	set_floor.call(g)
	var pos := Vector3(base.x + 1.0, base.y, base.z + 1.0)
	var lifted := 0.0
	var flat := 0.0
	for i in 40:
		var r := mover.move(pos, Vector3(4.3 * DT, -0.01, 0), true)
		pos = r["pos"]
		if i < 5:
			flat += float(r["stepped"])
		lifted += float(r["stepped"])
	t.check(flat == 0.0 and absf(lifted - 0.5) < 0.02 and absf(pos.y - (base.y + 0.5)) < 0.02,
		"walking up a half step reports the half metre it lifted the body (%.2f m), flat ground none" % lifted)
	set_floor.call(VoxelDefs.AIR)


static func _stairs_view(t) -> void:
	var f := MoveFeel.new()
	var eye := Player.EYE
	var y := f.eye_y(eye, eye, 0.5, DT)
	t.check(absf((y + 0.5) - eye) < 0.001, "on the step itself the view stays where it was in the world")
	var last := y
	var biggest := 0.0
	for i in 30:
		y = f.eye_y(y, eye, 0.0, DT)
		biggest = maxf(biggest, y - last)
		last = y
	t.check(biggest < 0.12 and absf(y - eye) < 0.01, "then rises to its place within half a second, at most %.0f cm a frame" % (biggest * 100.0))
	# A sprint up a long stair: a step every 0.075 s.
	f = MoveFeel.new()
	y = eye
	var low := eye
	for i in 120:
		y = f.eye_y(y, eye, 0.5 if i % 5 == 0 else 0.0, DT)
		low = minf(low, y)
	t.check(low >= eye - MoveFeel.STEP_LAG_MAX - 0.001, "on a long stair the view never trails more than %.2f m (%.2f m)" % [MoveFeel.STEP_LAG_MAX, eye - low])
	f = MoveFeel.new()
	t.check(f.eye_y(1.62, 1.1, 0.0, DT) == move_toward(1.62, 1.1, DT * 3.0), "with no step it moves to a sneaking eye as before")


## Frames of `keys` (held) and `ground` (on the floor), the body rising or
## falling by `vy`; returns the frames a jump started on.
static func _play(f: MoveFeel, keys: Array, ground: Array, vy := -1.0) -> Array:
	var out := []
	for i in keys.size():
		if f.jump(bool(keys[i]), true, bool(ground[i]), 0.0 if ground[i] else vy, DT):
			out.append(i)
	return out


static func _frames(n: int, v: int) -> Array:
	var a := []
	a.resize(n)
	a.fill(v)
	return a


static func _jumps(t) -> void:
	t.check(_play(MoveFeel.new(), [0, 1, 0], [1, 1, 1]) == [1], "a tap on the ground jumps")
	# Landing on frame 20: tapped 6 frames (0.1 s) before, and 12 (0.2 s) before.
	var ground := _frames(20, 0) + _frames(5, 1)
	var keys := _frames(25, 0)
	keys[14] = 1
	t.check(_play(MoveFeel.new(), keys, ground) == [20], "a tap 0.1 s before landing jumps on landing")
	keys = _frames(25, 0)
	keys[8] = 1
	t.check(_play(MoveFeel.new(), keys, ground) == [], "a tap 0.2 s before landing does not")
	# Walking off an edge after frame 4: pressed 3 frames later, and 9 later.
	ground = _frames(5, 1) + _frames(20, 0)
	keys = _frames(25, 0)
	keys[7] = 1
	t.check(_play(MoveFeel.new(), keys, ground) == [7], "a tap just after walking off an edge still jumps")
	keys = _frames(25, 0)
	keys[14] = 1
	t.check(_play(MoveFeel.new(), keys, ground) == [], "a late one does not")
	# No second jump off the air after a jump.
	keys = [1, 0, 1, 0, 0]
	t.check(_play(MoveFeel.new(), keys, [1, 0, 0, 0, 0], 6.0) == [0], "after a jump a second tap in the air does nothing")
	t.check(_play(MoveFeel.new(), _frames(6, 1), [1, 0, 0, 1, 1, 0]) == [0, 3, 4], "a held key jumps again on each landing, as before")
	# Letting go of a ladder with Space near the ground: still held, not a new press.
	var f := MoveFeel.new()
	f.forget_jump()
	t.check(_play(f, [1, 0, 0, 0], [0, 0, 1, 1]) == [], "the key that let go of a ladder doesn't jump on landing")
	f = MoveFeel.new()
	t.check(not f.jump(true, false, true, 0.0, DT) and not f.jump(true, false, true, 0.0, DT), "no jump asleep or with a panel open")


static func _view_angle(t) -> void:
	var slowest := float(GameData.carry_cfg()["slowest_speed"])
	var f := MoveFeel.new()
	var fov := 75.0
	for i in 90:
		fov = f.fov(fov, true, 1.0, slowest, DT)
	t.check(absf(fov - (75.0 + MoveFeel.FOV_SPRINT)) < 0.05, "a sprint opens the view (%.1f degrees)" % fov)
	for i in 90:
		fov = f.fov(fov, false, slowest, slowest, DT)
	t.check(absf(fov - (75.0 + MoveFeel.FOV_LOADED)) < 0.05, "a full load closes it (%.1f degrees)" % fov)
	for i in 90:
		fov = f.fov(fov, false, 1.0, slowest, DT)
	t.check(absf(fov - 75.0) < 0.05, "and it returns to the player's own angle (%.2f degrees)" % fov)
	for i in 30:
		fov = f.fov(fov, true, 1.0, slowest, DT)
	fov = 90.0   # the options set a new angle mid-sprint
	f.fov_reset()
	for i in 90:
		fov = f.fov(fov, false, 1.0, slowest, DT)
	t.check(fov == 90.0, "changing the angle in the options takes over cleanly (%.1f degrees)" % fov)
