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
	t.check(is_equal_approx(ActionMotions.duration("strike", 5.0), 1.0) and is_equal_approx(ActionMotions.duration("strike", 0.1), 0.3)
		and is_equal_approx(ActionMotions.duration("strike", 0.5), 0.5), "a motion stretches to the action's time within its limits")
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
	t.check(fb._tool_pivot.get_node_or_null("FpHands") != null, "your own hands hold the tool in first person (question 175)")
	_transitions(t, fb)
	cam.queue_free()
	_hands(t)
	_rig(t)


## Rapidly interrupted actions and changed appearance preserve the render pose.
static func _transitions(t, fb: ActionFeedback) -> void:
	fb.set_tool("digging_stick_basic")
	fb.play_motion("dig", 0.6)
	fb._process(0.31)
	var pivot := fb._tool_pivot.transform
	var arm: Dictionary = fb._arm_points()
	fb.play_motion("knap", 0.6)
	fb._process(0.0)
	t.check(fb._tool_pivot.transform.is_equal_approx(pivot), "a rapid first-person action starts at the displayed tool pose")
	t.check((fb._arm_points()["arm_r"] as Vector3).distance_to(arm["arm_r"]) < 0.001, "the right forearm also starts from its displayed endpoint")
	fb.set_tool("digging_stick_basic", PlayerLook.skin_look({"skin": 4}))
	t.check((fb._arm_points()["arm_r"] as Vector3).distance_to(arm["arm_r"]) < 0.001, "changing the skin without changing the grip keeps the forearm pose")
	var hands: Node3D = fb._tool_pivot.get_node("FpHands")
	var mat := (hands.get_node("arm_r") as MeshInstance3D).material_override as ShaderMaterial
	t.check(mat != null and mat.shader.resource_path == PlayerModel.PLAYER_SHADER, "first-person skin uses the approved pixel-textured body material")
	fb._process(1.0)
	var rest := fb._arm_points(true)
	t.check(fb._tool_pivot.transform.is_equal_approx(Transform3D.IDENTITY) and (fb._arm_points()["arm_r"] as Vector3).distance_to(rest["arm_r"]) < 0.001, "the interrupted action ends at the actual grip")
	var model := PlayerModel.build({})
	var sh: Node3D = model.get_node("hips/torso/shoulder_r")
	ActionMotions.pose(model, "chop", 0.5)
	var previous := sh.quaternion
	var capture := ActionMotions.capture_pose(model)
	ActionMotions.pose(model, "knap", 0.0, {}, capture, 0.0)
	t.check(sh.quaternion.angle_to(previous) < 0.001, "the next third-person motion starts exactly at the displayed pose")
	ActionMotions.pose(model, "knap", 0.5, {}, capture, 1.0)
	t.check(sh.quaternion.angle_to(previous) > 0.01, "the blend completes into the new third-person motion")
	model.free()
	var remote := RemotePlayers.new()
	t.get_root().add_child(remote)
	var inv := Inventory.create()
	var p := {"pos": Vector3.ZERO, "name": "Test"}
	var s := remote._refresh_body({}, 7, p, inv, "male", PlayerLook.of(p), "a")
	remote.act(7, "request_swing", {"action": "chop"})
	remote._step_motion(s, 0.25, Vector3.ZERO)
	var old: Node3D = s["node"].get_node("PlayerModel")
	old.rotation.y = 1.2
	var prev: Dictionary = ActionMotions.capture_pose(old)
	var phase := float(s["motion_t"])
	var look := PlayerLook.of({"look": {"height": 4}})
	s = remote._refresh_body(s, 7, p, inv, "male", look, "b")
	var fresh: Node3D = s["node"].get_node("PlayerModel")
	var refreshed := ActionMotions.capture_pose(fresh)
	t.check(is_equal_approx(float(s["motion_t"]), phase) and is_equal_approx(fresh.rotation.y, 1.2) and (prev["shoulder_r"] as Quaternion).angle_to(refreshed["shoulder_r"]) < 0.001, "rebuilding a co-op body preserves motion phase, yaw and arm pose")
	t.check(is_equal_approx(fresh.scale.y, PlayerLook.height_scale(look)), "appearance rebuild preserves the new body's scale")
	remote.queue_free()


## Your own hands in first person (FpHands; Block, question 175).
static func _hands(t) -> void:
	var one := FpHands.layout("stone_knife")
	var two := FpHands.layout("digging_stick_basic")
	var map := FpHands.layout("map_bound")   # bark is one-handed since Block's 2026-12-20 ask (smoke_map_signs)
	t.check(one["left"] == null and two["left"] != null, "a one-handed tool shows the right hand only, a two-handed tool both")
	t.check(two["left"] != null and (two["left"] as Vector3).y > (two["right"] as Vector3).y and (two["left"] as Vector3).z < (two["right"] as Vector3).z,
		"the left hand holds a two-handed tool further up the shaft")
	t.check(map["left"] != null and (map["left"] as Vector3).x < 0.0 and (map["right"] as Vector3).x > 0.0 and FpHands.layout("map_bark")["left"] == null, "a bound map is held by both edges, and a bark map (one-handed now) by one hand")
	t.check(FpHands.layout("hands")["right"] != FpHands.layout("stone_knife")["right"], "an empty hand sits lower than a fist round a grip")
	var holder := Node3D.new()
	var built := FpHands.build(holder, "digging_stick_basic", PlayerModel.SKIN, PlayerModel.material)
	var hl := built.get_node_or_null("hand_l")
	t.check(built.get_child_count() == 7 and hl != null and hl.get_child_count() == 2,
		"two fists with thumbs (the left in its own node), two forearms and their wrists are built (%d parts)" % built.get_child_count())
	holder.free()
	t.check(FpHands.look_of({"worn": []}) == PlayerModel.SKIN, "bare hands are skin")
	var worn := []
	worn.resize(Inventory.WORN_SLOTS.size())
	var mitts := Quality.make_stack("fur_mitts")
	worn[Inventory.WORN_SLOTS.find("gloves")] = mitts
	t.check(FpHands.look_of({"worn": worn}) != PlayerModel.SKIN, "worn fur mitts draw the hands in fur")


## Other players' stances (PlayerRig; Block, question 176) and crafting
## behind the panel (question 177).
static func _rig(t) -> void:
	var st := PlayerRig.new_state()
	var r: Dictionary = {}
	for i in 30:
		r = PlayerRig.step(st, Vector3(0, 0, i * 0.07), 1.0 / 20.0, false, false)
	t.check(st["stance"] == "move" and absf(float(st["speed"]) - 1.4) < 0.3 and (r["pose"] as Dictionary).has("hip_l"),
		"a player walking at 1.4 m/s is in the walk cycle (%.2f m/s)" % float(st["speed"]))
	var walking_pose: Dictionary = r["pose"]
	t.check((walking_pose["hips"] as Vector3).y * (walking_pose["torso"] as Vector3).y <= 0.0,
		"walking twists the pelvis and torso in opposite directions")
	var walk_hip: float = absf((r["pose"]["hip_l"] as Vector3).x)
	st = PlayerRig.new_state()
	var big := 0.0
	for i in 40:
		r = PlayerRig.step(st, Vector3(0, 0, i * 0.21), 1.0 / 20.0, false, false)
		big = maxf(big, absf(((r["pose"] as Dictionary).get("hip_l", Vector3.ZERO) as Vector3).x))
	t.check(big > 30.0 and big > walk_hip, "running swings the legs wider than walking (%.0f degrees)" % big)
	st = PlayerRig.new_state()
	for i in 80:
		r = PlayerRig.step(st, Vector3.ZERO, 1.0 / 20.0, true, false)
	t.check(st["stance"] == "sit" and float((r["pose"]["hips_pos"] as Vector3).y) < -0.5, "standing still by a burning fire, a player sits down")
	r = PlayerRig.step(st, Vector3.ZERO, 0.05, false, false)
	var rising: Vector3 = r["pose"]["hips_pos"]
	t.check(st["stance"] == "stand" and rising.y > -0.72 and rising.y < -0.5, "rising from the fire blends from sitting")
	r = PlayerRig.step(st, Vector3.ZERO, 0.01, false, false, true)
	var crouching: Vector3 = r["pose"]["hips_pos"]
	t.check(absf(crouching.y - rising.y) < 0.02, "an interrupted stance blend starts from its currently displayed pose")
	st = PlayerRig.new_state()
	for i in 80:
		r = PlayerRig.step(st, Vector3.ZERO, 1.0 / 20.0, false, false)
	t.check(st["stance"] == "stand" and not (r["pose"] as Dictionary).has("hips_pos"), "standing still away from fire, a player stays standing and breathes")
	r = PlayerRig.step(st, Vector3.ZERO, 1.0 / 20.0, false, true)
	t.check(st["stance"] == "swim" and float(r["tilt"]) > 0.0 and float(r["tilt"]) < 0.4, "entering deep water eases into the swim instead of snapping")
	for i in 6:
		r = PlayerRig.step(st, Vector3.ZERO, 1.0 / 20.0, false, true)
	t.check(float(r["tilt"]) > 0.8, "in deep water a player completes the face-down swim transition")
	r = PlayerRig.step(st, Vector3.ZERO, 1.0 / 20.0, false, false)
	t.check(float(r["tilt"]) > 0.8, "leaving deep water also eases back toward standing")
	for i in 6:
		r = PlayerRig.step(st, Vector3.ZERO, 1.0 / 20.0, false, false)
	t.check(is_zero_approx(float(r["tilt"])), "on dry land the swim tilt settles to zero")
	r = PlayerRig.step(st, Vector3(20, 0, 0), 1.0 / 20.0, false, false)
	t.check(st["stance"] == "stand" and is_zero_approx(float(st["speed"])), "a large network correction does not trigger a running animation")
	st = PlayerRig.new_state()
	st["worked_s"] = 0.0
	r = PlayerRig.step(st, Vector3.ZERO, 1.0 / 20.0, false, false)
	t.check(st["stance"] == "crouch", "working a workpiece crouches the player")
	# An action plays over the stance: the knap moves the arms, the legs stay crouched.
	var model := PlayerModel.build({})
	ActionMotions.pose(model, "knap", 0.3, r["pose"])
	var knee: Node3D = model.get_node("hips/hip_l/knee_l")
	var sh: Node3D = model.get_node("hips/torso/shoulder_r")
	t.check(rad_to_deg(knee.rotation.x - float((knee.get_meta("rest_rot") as Vector3).x)) > 80.0
		and rad_to_deg(sh.quaternion.angle_to(Quaternion.from_euler(sh.get_meta("rest_rot")))) > 20.0,
		"a crouched player knapping keeps the legs bent while the arm strikes")
	# A running pose is still present at both action endpoints.
	var running := {"shoulder_r": Vector3(-23, 0, 0), "hips_pos": Vector3(0.02, -0.03, 0)}
	ActionMotions.pose(model, "", 0.0, running)
	var running_arm := sh.quaternion
	for endpoint in [0.0, 1.0]:
		ActionMotions.pose(model, "chop", endpoint, running)
		t.check(sh.quaternion.angle_to(running_arm) < 0.001, "the chop returns to its running stance at endpoint %.1f" % endpoint)
	model.free()
	# A co-op player who knaps at a workpiece crouches on the other screen.
	var view := RemotePlayers.new()
	var s := {"node": Node3D.new(), "held": "hammerstone"}
	view._shown[7] = s
	view.act(7, "request_craft_strike", {"ok": true, "action": "strike"})
	t.check(str(s["motion"]) == "knap" and float((s["rig"] as Dictionary)["worked_s"]) == 0.0,
		"another player's strike at a workpiece plays the knap and crouches them")
	(s["node"] as Node3D).free()
	view.free()
	# Weaving and coiling where the piece lies (the crafting window is gone,
	# Block, question 782): each crossing or coil plays the hands' motion.
	var src: String = FileAccess.get_file_as_string("res://scripts/player/player.gd")
	t.check(src.contains("feedback.play_motion(ActionMotions.pick(\"hands\", \"gather\"), secs)"),
		"each crossing woven or coil laid on the piece plays the hands' motion")
