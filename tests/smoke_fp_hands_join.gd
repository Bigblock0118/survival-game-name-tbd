extends RefCounted
## Your hands in first person while working and joining parts (Block,
## 2026-12-27, from the promo clips: the hand didn't look attached to the arm,
## and the parts weren't visible in the hands while combining them).
## Found by tests/step_finder.gd; run from smoke_test.gd with `t` = the test.


static func run(t) -> void:
	var cam := Camera3D.new()
	t.get_root().add_child(cam)
	var fb := ActionFeedback.new()
	cam.add_child(fb)
	fb.setup(cam)
	_parts_show(t, fb)
	_hands_come_together(t, fb)
	_forearms_stay_joined(t, fb)
	_no_gap_at_wrist(t, fb)
	cam.queue_free()


static func _models(root: Node3D, skip: String) -> int:
	var n := 0
	for c in root.get_children():
		if c.is_queued_for_deletion() or str(c.name).contains(skip):
			continue
		n += (c as Node).find_children("*", "MeshInstance3D", true, false).size() + (1 if c is MeshInstance3D else 0)
	return n


## A part with no tool model shows in either hand, held in a fist.
static func _parts_show(t, fb: ActionFeedback) -> void:
	fb.set_tool("haft")
	t.check(_models(fb._tool_pivot, "FpHands") > 0, "a haft held to join shows in the right hand, not just an empty fist")
	fb.set_offhand("stone_axe_head")
	var off_hand := fb._off_root.get_node_or_null("FpHandsOff")
	t.check(_models(fb._off_root, "FpHandsOff") > 0 and off_hand != null and off_hand.get_node_or_null("arm_l") != null,
		"the notched axe head shows in the off-hand, held in a left fist with its forearm")
	# A long thin part stands up through the fist; a small one sits on it.
	var long := FpHands.item_model("haft")
	var ab := _bounds(long)
	t.check(ab.size.y > 0.6 * FpHands.long_size() and ab.size.x < 0.1, "a held haft stands up in the hand, leaning with the fist (%s)" % str(ab.size))
	long.free()
	# While the off-hand holds something, a two-handed tool's left hand isn't
	# drawn on its shaft as well.
	fb.set_tool("hafted_stone_axe")   # the off-hand turned busy: rebuilt next frame
	fb.set_tool("hafted_stone_axe")
	t.check(fb._tool_pivot.get_node("FpHands").get_node_or_null("hand_l") == null, "with the off-hand full, the axe isn't also gripped by a second left hand")
	fb.set_offhand("")
	t.check(fb._off_root.get_child_count() == 0 or fb._off_root.get_children().all(func(c): return c.is_queued_for_deletion()), "an empty off-hand draws nothing")
	fb.set_tool("hafted_stone_axe")
	t.check(fb._tool_pivot.get_node("FpHands").get_node_or_null("hand_l") != null, "with the off-hand empty the left hand grips the axe's shaft again")


static func _bounds(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var bb := (m.transform * m.mesh.get_aabb())
		out = bb if first else out.merge(bb)
		first = false
	return out


## Holding R to join parts brings both hands up into view together, and they
## go back down after the last join motion.
static func _hands_come_together(t, fb: ActionFeedback) -> void:
	fb.set_tool("haft")
	fb.set_offhand("stone_axe_head")
	t.check(ActionMotions.pick("hands", "join") == ActionFeedback.JOIN_MOTION and ActionMotions.has_motion(ActionFeedback.JOIN_MOTION), "joining in the hands has its own motion")
	var c := FpHands.join_cfg()
	var right := FpHands._v(c.get("right"), ActionFeedback.TOOL_ROOT)
	var left := FpHands._v(c.get("left"), ActionFeedback.OFF_ROOT)
	fb.play_motion(ActionFeedback.JOIN_MOTION, 0.6)
	for i in 30:
		fb._process(1.0 / 60.0)
	var gap0 := ActionFeedback.TOOL_ROOT.distance_to(ActionFeedback.OFF_ROOT)
	var gap := fb._tool_root.position.distance_to(fb._off_root.position)
	t.check(fb.join_amount() > 0.9 and fb._tool_root.position.distance_to(right) < 0.02 and fb._off_root.position.distance_to(left) < 0.02 and gap < gap0 - 0.1,
		"holding R brings both hands up together (%.2f m apart, %.2f at rest)" % [gap, gap0])
	for i in 120:
		fb._process(1.0 / 60.0)
	t.check(fb.join_amount() == 0.0 and fb._tool_root.position.is_equal_approx(ActionFeedback.TOOL_ROOT) and fb._off_root.position.is_equal_approx(ActionFeedback.OFF_ROOT),
		"after the last join the hands go back to rest")


## During a swing (baked or hand-made) each forearm runs on from its fist
## below the wrist and in front of the eye, never pointing at the camera, and
## a hand-made swing doesn't swing the forearm round the grip with the tool.
static func _forearms_stay_joined(t, fb: ActionFeedback) -> void:
	fb.set_offhand("")
	var vc: Dictionary = FpHands.cfg().get("view", {})
	var front := float(vc.get("front_m", 0.1))
	var drop := float(vc.get("drop_m", 0.1))
	var worst := ""
	for pair in [["hafted_stone_axe", "chop"], ["hammerstone", "strike"], ["stone_knife", "cut"], ["digging_stick_basic", "dig"]]:
		fb.set_tool(str(pair[0]))
		fb.set_tool(str(pair[0]))
		for i in range(1, 10):
			fb.play_motion(str(pair[1]), 1.0)
			fb._process(float(i) / 10.0 * fb._motion_len)
			var hands: Node3D = fb._tool_pivot.get_node("FpHands")
			for side in ["r", "l"]:
				var arm := hands.get_node_or_null("arm_" + side) as Node3D
				if arm == null:
					continue
				var pts := FpHands.points(hands)
				var hand = null if side == "r" or not pts.has("hand_l") else pts["hand_l"]
				var wrist: Vector3 = fb._tool_root.position + fb._tool_pivot.transform * (FpHands.wrist_of(hands, side, hand) as Vector3)
				var elbow: Vector3 = fb._tool_root.position + fb._tool_pivot.transform * (pts["arm_" + side] as Vector3)
				if elbow.z > -front + 0.005 or elbow.y > wrist.y - drop + 0.005:
					worst = "%s %s t=%.1f arm_%s elbow %s wrist %s" % [pair[0], pair[1], float(i) / 10.0, side, str(elbow), str(wrist)]
		fb._motion = ""
		fb._process(0.0)
	t.check(worst == "", "mid-swing every forearm runs down from its fist, in front of the eye%s" % ("" if worst == "" else ": " + worst))
	# A hand-made swing turns the tool, not the forearm with it.
	fb.set_tool("hammerstone")
	var rest := FpHands.points(fb._tool_pivot.get_node("FpHands"), true)
	fb.play_motion("strike", 1.0)
	fb._process(ActionMotions.impact("strike") * fb._motion_len)
	var now := fb._arm_points()
	var piv := fb._tool_pivot.transform
	var rigid: Vector3 = piv * (rest["arm_r"] as Vector3)
	var kept: Vector3 = (rest["arm_r"] as Vector3) + piv.origin * FpHands.shoulder_follow()
	t.check((now["arm_r"] as Vector3).distance_to(rigid) > 0.05 or rigid.distance_to(kept) < 0.05,
		"mid-strike the elbow stays on the shoulder instead of swinging round the grip with the tool")
	fb._motion = ""
	fb._process(0.0)


## Each forearm's box starts inside its fist, at rest and mid-swing, so no
## gap or end face shows at the wrist, and the fist turns with its forearm
## (Block, 2026-12-27, circled on the before and after stills: "the hand and
## arm should connect more realistically").
static func _no_gap_at_wrist(t, fb: ActionFeedback) -> void:
	var fist_sz := FpHands._v(FpHands.cfg().get("fist"), Vector3(0.09, 0.1, 0.085))
	var bad := ""
	var crooked := ""
	for st in [["hands", "", "", 0.0], ["haft", "stone_axe_head", "", 0.0], ["hafted_stone_axe", "", "chop", 0.6], ["hammerstone", "", "strike", 0.4]]:
		fb.set_offhand(str(st[1]))
		fb.set_tool(str(st[0]))
		fb.set_tool(str(st[0]))
		if str(st[2]) != "":
			fb.play_motion(str(st[2]), 1.0)
			fb._process(float(st[3]) * fb._motion_len)
		var holders: Array = [fb._tool_pivot.get_node_or_null("FpHands"), fb._off_root.get_node_or_null("FpHandsOff")]
		for hands in holders:
			if hands == null or (hands as Node).is_queued_for_deletion():
				continue
			for arm_n in ["arm_r", "arm_l"]:
				var arm := (hands as Node3D).get_node_or_null(arm_n) as MeshInstance3D
				if arm == null:
					continue
				var near_end: Vector3 = arm.position - arm.basis.y * arm.mesh.get_aabb().size.y * 0.5
				var inside := false
				for f in (hands as Node3D).find_children("*", "MeshInstance3D", true, false):
					var mi := f as MeshInstance3D
					if not str(mi.name).begins_with("fist_") or mi.mesh.get_aabb().size.distance_to(fist_sz) > 0.002:
						continue
					var local: Vector3 = near_end if mi.get_parent() == hands else (mi.get_parent() as Node3D).transform.affine_inverse() * near_end
					local = mi.transform.affine_inverse() * local
					if absf(local.x) <= fist_sz.x * 0.5 and absf(local.y) <= fist_sz.y * 0.5 and absf(local.z) <= fist_sz.z * 0.5:
						inside = true
				if not inside:
					bad += " %s %s %s;" % [st[0], st[2], arm_n]
				# The fist is the forearm's end, turned with it (one straight limb).
				var s: String = str(arm_n).substr(4)
				var fist_holder: Node3D = (hands as Node3D).get_node_or_null("hand_l") if s == "l" and (hands as Node3D).get_node_or_null("hand_l") != null else hands
				var fist_n := fist_holder.get_node_or_null("fist_" + s) as Node3D
				if fist_n == null or fist_n.basis.y.normalized().dot(-arm.basis.y.normalized()) < 0.99:
					crooked += " %s %s %s;" % [st[0], st[2], arm_n]
		fb._motion = ""
		fb._process(0.0)
	fb.set_offhand("")
	t.check(bad == "", "every forearm starts inside its fist, at rest and mid-swing%s" % bad)
	t.check(crooked == "", "every fist runs on in line with its forearm, as other blocky games draw the arm%s" % crooked)
