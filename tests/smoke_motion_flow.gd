extends RefCounted
## Held motions running on and the lift of a finished craft (MotionFlow; Block's
## animation notes, 2026-12-28): a looping motion goes round while its button is
## down instead of starting from rest each stroke, plays out when let go or when
## no more strokes come, and what a craft made is lifted in the hands.


## Frames of 1/30 s: the button down or not, a stroke of `every` seconds asked
## for on time while `asking`. Returns the motion time of each frame.
static func _run(fb: ActionFeedback, motion: String, seconds: float, every: float, held: bool, asking: bool) -> Array:
	var seen := []
	var next := 0.0
	var t := 0.0
	while t < seconds:
		if held:
			fb.keep_motion()
		if asking and t >= next:
			fb.play_motion(motion, every)
			next += every
		fb._process(1.0 / 30.0)
		seen.append(fb.motion_t() if fb.current_motion() == motion else -1.0)
		t += 1.0 / 30.0
	return seen


static func run(t) -> void:
	var cam := Camera3D.new()
	var fb := ActionFeedback.new()
	fb.setup(cam)
	fb.set_tool("hands")
	var loops: Dictionary = GameData.motions()["loops"]
	for motion: String in ["grind", "turn", "haul", "drill", "saw", "spin", "eat"]:
		t.check(loops.has(motion) and ActionMotions.has_motion(motion), "%s runs on while held" % motion)
		# The join of the loop: the poses at its two ends are close.
		var l := ActionMotions.loop_of(motion)
		var a := ActionMotions.fp_sample(motion, l.x)
		var b := ActionMotions.fp_sample(motion, l.y)
		var turned := Basis.from_euler((a[1] as Vector3) * PI / 180.0).get_rotation_quaternion().angle_to(
			Basis.from_euler((b[1] as Vector3) * PI / 180.0).get_rotation_quaternion())
		t.check((a[0] as Vector3).distance_to(b[0]) < 0.04 and turned < 0.1,
			"%s's loop ends where it began (%.3f m, %.3f rad)" % [motion, (a[0] as Vector3).distance_to(b[0]), turned])
	t.check(ActionMotions.loop_of("strike") == Vector2.ZERO, "a blow plays once")
	t.check(ActionMotions.pick("hands", "grind") == "grind" and ActionMotions.pick("hands", "turn") == "turn"
		and ActionMotions.pick("hands", "haul") == "haul", "grinding, the great wheel and hauling have their own motions")

	var held := _run(fb, "grind", 4.0, 0.6, true, true)
	var lo := ActionMotions.loop_of("grind").x
	t.check(held.slice(30).all(func(v: float) -> bool: return v >= lo - 0.001 and v <= 0.9),
		"held at the grindstone the hands never go back to rest between strokes")
	var after := _run(fb, "grind", 1.5, 0.6, false, false)
	t.check(after.back() == -1.0 and fb.current_motion() == "", "let go, the motion plays out and the hands rest")
	var unasked := _run(fb, "grind", 0.1, 0.6, true, true)
	unasked = _run(fb, "grind", 4.0, 0.6, true, false)
	t.check(unasked.back() == -1.0, "with no more strokes it ends although the button is down")
	var click := _run(fb, "grind", 0.1, 5.0, true, true) + _run(fb, "grind", 1.2, 5.0, false, false)
	var rises := true
	for i in range(1, click.size()):
		rises = rises and (click[i] == -1.0 or click[i] >= click[i - 1])
	t.check(rises and click.back() == -1.0, "a click plays it once")
	fb._end_motion()

	var made := {"ok": true, "completed": true, "output": {"item": "stone_knife", "count": 1}}
	fb.finish_beat({"ok": true, "completed": true})   # ground dug through: nothing made
	fb._process(1.0 / 30.0)
	t.check(not fb.flow.lifting, "only a made thing is lifted")
	fb.finish_beat(made)
	fb._process(1.0 / 30.0)
	t.check(fb.flow.lifting and fb.current_motion() == "lift" and fb._tool_id == "stone_knife",
		"what a craft made is lifted in the hands")
	fb.set_tool("hands")   # asked every frame by the player
	t.check(fb._tool_id == "stone_knife", "it stays there through the lift")
	for i in 40:
		fb._process(1.0 / 30.0)
	fb.set_tool("hands")
	t.check(not fb.flow.lifting and fb._tool_id == "hands", "and what you hold is back after")
	fb.finish_beat(made)
	fb._process(1.0 / 30.0)
	fb.play_motion("strike", 0.5)
	fb.set_tool("hands")
	t.check(not fb.flow.lifting and fb.current_motion() == "strike" and fb._tool_id == "hands",
		"a swing cuts the lift short")
	fb.free()
	cam.free()
