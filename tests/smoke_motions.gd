extends RefCounted
## Smoke checks for player action motions (ActionMotions, data/motions.json;
## asked for by Block). Kept in their own file so parallel branches don't
## collide in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- action motions")
	var errs: Array[String] = []
	ActionMotions.validate(GameData.motions(), errs)
	t.check(errs.is_empty(), "motions.json passes its checks %s" % str(errs))
	# Picking: the result's action, then the held item, its tool form, the kind.
	t.check(ActionMotions.pick("hafted_stone_axe", "swing", "chop") == "chop", "an axe chopping a tree plays the chop motion")
	t.check(ActionMotions.pick("digging_stick_basic", "swing", "loosen") == "dig", "a digging stick loosening soil plays the dig motion")
	t.check(ActionMotions.pick("chert_flake", "swing", "") == "cut", "a flake (form flake) plays the cut motion")
	t.check(ActionMotions.pick("stone_knife", "swing", "strip") == "cut", "stripping bark with a knife plays the cut motion")
	t.check(ActionMotions.pick("hammerstone", "swing", "break") == "knap", "a hammerstone plays the knap motion")
	t.check(ActionMotions.pick("fire_drill", "swing", "") == "drill" and ActionMotions.pick("bow_drill", "swing", "") == "saw",
		"the fire drill spins and the bow drill saws")
	t.check(ActionMotions.pick("wooden_spade", "swing", "scoop") == "scoop" and ActionMotions.pick("hands", "scoop", "scoop") == "scoop"
		and ActionMotions.pick("hands", "scoop", "") == "hand_scoop", "the spade levers; scooping with no answer yet uses the hand scoop")
	t.check(ActionMotions.pick("wooden_spear", "throw") == "throw" and ActionMotions.pick("bow", "shoot") == "shoot"
		and ActionMotions.pick("spear_thrower", "shoot") == "throw", "spears are thrown, the bow is drawn, the spear-thrower is thrown")
	t.check(ActionMotions.pick("meat_cooked", "eat") == "eat" and ActionMotions.pick("hands", "drink") == "drink"
		and ActionMotions.pick("stone_map", "map") == "map", "eating, drinking and marking a map have their own motions")
	t.check(ActionMotions.pick("some_unknown_item", "swing", "") == "strike", "anything else strikes")
	for motion in ["chop", "dig", "knap", "drill", "throw", "eat"]:
		t.check(ActionMotions.has_motion(motion), "motion '%s' exists" % motion)
	# Sampling: every motion starts and ends at rest and moves in between.
	var all_rest := true
	var all_move := true
	for motion in ActionMotions.names():
		var a: Array = ActionMotions.fp_sample(motion, 0.0)
		var b: Array = ActionMotions.fp_sample(motion, 1.0)
		var mid: Array = ActionMotions.fp_sample(motion, ActionMotions.impact(motion))
		if (a[0] as Vector3).length() > 0.0001 or (a[1] as Vector3).length() > 0.0001 or (b[0] as Vector3).length() > 0.0001 or (b[1] as Vector3).length() > 0.0001:
			all_rest = false
		if (mid[0] as Vector3).length() + (mid[1] as Vector3).length() < 0.01 or ActionMotions.tp_sample(motion, ActionMotions.impact(motion)).is_empty():
			all_move = false
	t.check(all_rest, "every motion starts and ends at rest (first person)")
	t.check(all_move, "every motion moves the held tool and the body at its impact")
	t.check(is_equal_approx(ActionMotions.duration("chop", 5.0), 1.4) and is_equal_approx(ActionMotions.duration("chop", 0.1), 0.35)
		and is_equal_approx(ActionMotions.duration("chop", 0.8), 0.8), "a motion stretches to the action's time within its limits")
	# Third person: posing turns the joints and returns them to rest.
	var model := PlayerModel.build({})
	var sh: Node3D = model.get_node("hips/torso/shoulder_r")
	var rest := sh.rotation
	ActionMotions.pose(model, "chop", ActionMotions.impact("chop"))
	t.check(sh.rotation.distance_to(rest) > 0.3, "the chop motion swings the right arm on the body")
	ActionMotions.pose(model, "drill", 0.5)
	t.check((model.get_node("hips") as Node3D).position.y < 0.6, "the fire drill motion crouches the body")
	ActionMotions.pose(model, "", 0.0)
	t.check(sh.rotation.distance_to(rest) < 0.0001 and absf((model.get_node("hips") as Node3D).position.y - 0.94) < 0.0001,
		"posing with no motion puts the body back at rest")
	model.free()
	# First person: ActionFeedback plays a motion over its time and comes back to rest.
	var cam := Camera3D.new()
	var fb := ActionFeedback.new()
	t.get_root().add_child(cam)
	cam.add_child(fb)
	fb.setup(cam)
	fb.set_tool("hafted_stone_axe")
	fb.on_swing({"ok": false, "reason": "rate"}, {}, 0.6)
	t.check(fb.current_motion() == "chop", "a swing with an axe starts the chop motion in first person")
	fb._process(0.25)
	t.check(fb._tool_pivot.rotation.length() > 0.1, "the held axe moves while the motion plays")
	fb._process(1.0)
	t.check(fb.current_motion() == "" and fb._tool_pivot.rotation.length() < 0.0001 and fb._tool_pivot.position.length() < 0.0001,
		"the held tool is back at rest when the motion ends")
	cam.queue_free()
