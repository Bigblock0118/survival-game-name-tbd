extends RefCounted
## Smoke checks for Block's motion pack v03 baked onto the game's rigs
## (data/motion_pack.json, tools/animation/bake_motion_pack.gd, ActionMotions'
## baked motions, FpHands.aim). Run from smoke_test.gd with `t` = the test.

const PACKED := ["chop", "dig", "knap", "drill", "throw", "eat"]


static func run(t) -> void:
	print("-- motion pack")
	var errs: Array[String] = []
	ActionMotions.validate(GameData.motions(), errs)
	t.check(errs.is_empty(), "motions with the baked pack pass their checks %s" % str(errs))
	var all_baked := true
	for m in PACKED:
		all_baked = all_baked and ActionMotions.is_baked(m)
	t.check(all_baked and not ActionMotions.is_baked("strike") and not ActionMotions.is_baked("saw"),
		"the pack's six clips replace chop, dig, knap, drill, throw and eat; hand-made motions stay")
	t.check(absf(ActionMotions.impact("chop") - 0.86 / 1.6) < 0.01 and is_equal_approx(ActionMotions.duration("chop", 9.0), 1.6),
		"the axe chop lands at the pack's chop_impact event and plays at most its own 1.6 seconds")
	# Every baked motion starts and ends at rest and turns smoothly (no flips).
	var rest_ok := true
	var smooth_ok := true
	var worst := 0.0
	for m in PACKED:
		for end in [0.0, 1.0]:
			var tp := ActionMotions.tp_sample(m, end)
			for j in tp:
				if tp[j] is Quaternion and (tp[j] as Quaternion).angle_to(Quaternion.IDENTITY) > 0.001:
					rest_ok = false
			var fp := ActionMotions.fp_sample(m, end)
			if (fp[0] as Vector3).length() > 0.0001 or (fp[1] as Vector3).length() > 0.01:
				rest_ok = false
		var prev := {}
		var prev_fp := Quaternion.IDENTITY
		for i in 401:
			var u := float(i) / 400.0
			var tp := ActionMotions.tp_sample(m, u)
			for j in tp:
				if tp[j] is Quaternion:
					var q: Quaternion = tp[j]
					var d := rad_to_deg(q.angle_to(prev.get(j, Quaternion.IDENTITY) as Quaternion))
					worst = maxf(worst, d)
					prev[j] = q
			var fq := Quaternion.from_euler((ActionMotions.fp_sample(m, u)[1] as Vector3) * (PI / 180.0))
			worst = maxf(worst, rad_to_deg(fq.angle_to(prev_fp)))
			prev_fp = fq
	# The pack itself has a few fast forearm twists (eat: about 43 degrees in
	# one 1/120 s frame); a flip from bad interpolation would be near 180.
	smooth_ok = worst < 60.0
	t.check(rest_ok, "every baked motion starts and ends at the game's rest pose")
	t.check(smooth_ok, "baked motions turn smoothly, without flips between keys (worst step %.1f degrees)" % worst)
	# Third person: the chop raises the axe overhead; the drill kneels; eating
	# leaves the legs to the stance.
	var model := PlayerModel.build({})
	var el: Node3D = model.get_node("hips/torso/shoulder_r/elbow_r")
	var held := Node3D.new()
	held.name = "held"
	held.position = RemotePlayers.HELD_POS
	held.rotation_degrees = RemotePlayers.HELD_ROT
	el.add_child(held)
	var top := -10.0
	for i in 40:
		ActionMotions.pose(model, "chop", float(i) / 40.0)
		top = maxf(top, _global(held).origin.y)
	t.check(top > 1.6, "the chop lifts the axe hand above the head (%.2f m)" % top)
	ActionMotions.pose(model, "drill", 0.5)
	t.check((model.get_node("hips") as Node3D).position.y < 0.6, "the fire drill kneels the body down")
	t.check(not ActionMotions.tp_sample("eat", 0.4).has("hip_l") and ActionMotions.tp_sample("chop", 0.4).has("hip_l"),
		"eating leaves the legs to the stance; chopping moves them")
	ActionMotions.pose(model, "chop", 0.5, {"knee_l": Vector3(30, 0, 0)})
	ActionMotions.pose(model, "", 0.0)
	var sh: Node3D = model.get_node("hips/torso/shoulder_r")
	t.check(sh.quaternion.angle_to(Quaternion.from_euler(sh.get_meta("rest_rot"))) < 0.001 and held.quaternion.angle_to(Quaternion.from_euler(RemotePlayers.HELD_ROT * (PI / 180.0))) < 0.001,
		"after a baked motion the body and the tool holder are back at rest")
	model.free()
	# First person: the pack moves the arms and the left fist, then puts them back.
	var arms := ActionMotions.fp_arms("chop", 0.3)
	t.check(arms.has("arm_r") and arms.has("arm_l") and arms.has("hand_l") and ActionMotions.fp_arms("strike", 0.3).is_empty(),
		"baked motions say where the first-person arms reach; hand-made ones don't")
	var cam := Camera3D.new()
	var fb := ActionFeedback.new()
	t.get_root().add_child(cam)
	cam.add_child(fb)
	fb.setup(cam)
	fb.set_tool("hafted_stone_axe")
	var hands: Node3D = null
	for c in fb._tool_pivot.get_children():
		if str(c.name).contains("FpHands"):
			hands = c
	var arm_l: Node3D = hands.get_node("arm_l")
	var hl: Node3D = hands.get_node("hand_l")
	var rest_arm := arm_l.transform
	var rest_hl := hl.position
	fb.play_motion("chop", 1.6)
	fb._process(0.5)
	t.check(arm_l.transform.origin.distance_to(rest_arm.origin) > 0.02 and hl.position.distance_to(rest_hl) > 0.02,
		"during the chop the left arm and fist follow the pack")
	fb._process(2.0)
	t.check(arm_l.transform.origin.distance_to(rest_arm.origin) < 0.0001 and hl.position.distance_to(rest_hl) < 0.0001,
		"when the motion ends the first-person arms are back at rest")
	cam.queue_free()


static func _global(n: Node3D) -> Transform3D:
	var tr := n.transform
	var p := n.get_parent()
	while p is Node3D:
		tr = (p as Node3D).transform * tr
		p = p.get_parent()
	return tr
