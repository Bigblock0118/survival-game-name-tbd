extends RefCounted
## The hands between swings in first person (HandCarry; Block's animation
## notes, 2026-12-28): breathing, the walking bob, the lag behind a turn and a
## new item coming up from below.
## Found by tests/step_finder.gd; run from smoke_test.gd with `t` = the test.

const DT := 1.0 / 60.0


static func run(t) -> void:
	var cam := Camera3D.new()
	t.get_root().add_child(cam)
	var fb := ActionFeedback.new()
	cam.add_child(fb)
	fb.setup(cam)
	var carry := fb.carry
	carry.set_process(false)   # stepped by hand below
	t.check(fb._tool_root.get_parent() == fb.stance and fb.stance.get_parent() == carry.raise \
		and fb._off_root.get_parent() == carry,
		"both hands hang from the carry node, the tool side under its raise")

	_raise(t, fb)
	_breath_and_bob(t, carry)
	_sway(t, fb)
	_steady(t, fb)
	cam.queue_free()


static func _raise(t, fb: ActionFeedback) -> void:
	var carry := fb.carry
	fb.set_tool("hammerstone")
	t.check(carry.raised(), "the first thing in hand is just there")
	fb.set_tool("chert_flake")
	var low := (carry.raise.transform * ActionFeedback.TOOL_ROOT).y
	t.check(not carry.raised() and low < ActionFeedback.TOOL_ROOT.y - 0.1, "a new item starts below (%.2f m)" % low)
	for i in 6:
		carry.step(DT)
	t.check(not carry.raised(), "it is still coming up after 0.1 s")
	for i in 8:
		carry.step(DT)
	t.check(carry.raised() and carry.raise.transform.origin.length() < 0.001, "it is up after about 0.18 s")
	fb.set_tool("chert_flake", PlayerModel.SKIN, "")
	t.check(carry.raised(), "the same item with other hands doesn't dip")


## The furthest the carry node gets from rest over `seconds`: [side, down].
static func _reach(carry: HandCarry, seconds: float, speed: float, sprinting: bool) -> Vector2:
	var side := 0.0
	var down := 0.0
	for i in int(seconds / DT):
		carry.moving(0.0, 0.0, speed, sprinting)
		carry.step(DT)
		side = maxf(side, absf(carry.position.x))
		down = maxf(down, -carry.position.y)
	return Vector2(side, down)


static func _breath_and_bob(t, carry: HandCarry) -> void:
	var still := _reach(carry, 8.0, 0.0, false)
	t.check(still.x < 0.0001 and still.y > 0.002 and still.y < 0.008, "at rest the hands only breathe (%.1f mm)" % (still.y * 1000.0))
	var walk := _reach(carry, 3.0, 4.3, false)
	t.check(walk.x > 0.008 and walk.y > 0.008, "walking bobs them side to side and down")
	_reach(carry, 1.0, 6.8, true)
	var low := (carry.raise.transform * ActionFeedback.TOOL_ROOT).y
	t.check(low < ActionFeedback.TOOL_ROOT.y - 0.03, "a sprint lowers the tool (%.1f cm)" % ((ActionFeedback.TOOL_ROOT.y - low) * 100.0))
	_reach(carry, 2.0, 0.0, false)
	t.check(absf(carry.position.x) < 0.0001 and carry.raise.transform.origin.length() < 0.001, "stopping brings them back")


static func _sway(t, fb: ActionFeedback) -> void:
	var carry := fb.carry
	var lag := {}
	for item in ["chert_flake", "hafted_stone_axe"]:
		fb.set_tool(item)
		for i in 30:
			carry.moving(0.0, 0.0, 0.0, false)
			carry.step(DT)
		var yaw := 0.0
		for i in 20:
			yaw += 0.1   # a quick turn to the left
			carry.moving(yaw, 0.0, 0.0, false)
			carry.step(DT)
		lag[item] = -carry.rotation.y
		t.check(carry.rotation.y < 0.0 and lag[item] <= carry.max_lag() + 0.001, "%s lags behind a turn (%.1f deg)" % [item, rad_to_deg(lag[item])])
		for i in 90:
			carry.moving(yaw, 0.0, 0.0, false)
			carry.step(DT)
		t.check(absf(carry.rotation.y) < 0.001, "and catches up")
	t.check(lag["hafted_stone_axe"] > lag["chert_flake"] * 1.4, "a heavy axe lags more than a flake")


static func _steady(t, fb: ActionFeedback) -> void:
	var carry := fb.carry
	carry.motion_scale = 0.0
	_reach(carry, 1.0, 0.0, false)
	var quiet := _reach(carry, 2.0, 4.3, false)
	t.check(quiet.x < 0.0001 and quiet.y < 0.005, "turned down to nothing, walking doesn't bob them (breathing only)")
	carry.motion_scale = 1.0
	fb.show_joint(true, Vector3(0, -0.2, -0.5))
	_reach(carry, 1.0, 4.3, false)
	t.check(carry.position.length() < 0.0001 and carry.rotation.length() < 0.0001, "a piece held up to be worked stays steady")
	fb.show_joint(false)
	t.check(not carry.steady, "and the hands move again after")
