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
	# Q473: the eating forearm must not flip abruptly at either source jump.
	var eat_worst := 0.0
	var eat_last := Quaternion.IDENTITY
	for i in 401:
		var q: Quaternion = ActionMotions.tp_sample("eat", float(i) / 400.0).get("elbow_r", Quaternion.IDENTITY)
		eat_worst = maxf(eat_worst, rad_to_deg(q.angle_to(eat_last)))
		eat_last = q
	t.check(eat_worst < 18.0, "eating turns the forearm smoothly (worst step %.1f degrees; question 473)" % eat_worst)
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
	# The axe held the wrong way (Kyle, 2026-12-22): at rest a held axe's head
	# faces forward, not off to the left until the first swing; mid-chop it
	# sits as the pack swings it, and the chop still starts and ends at rest.
	for id in ["hafted_stone_axe", "hafted_ground_axe", "copper_axe", "wooden_mallet"]:
		fb.set_tool(id)
		var reach := _head_reach(fb)
		t.check(reach[1].z > -reach[0].z - 0.005 and reach[1].z - reach[0].z > 1.3 * (reach[1].x - reach[0].x),
			"a held %s faces its head (its blade, or both faces) forward at rest, before any swing (head %s to %s)" % [id, str(reach[0]), str(reach[1])])
	fb.set_tool("hafted_stone_axe")
	var turned_at_rest := _head_offset(fb)
	var up := Vector3(0, cos(deg_to_rad(HeldModels.HOLD_TILT)), sin(deg_to_rad(HeldModels.HOLD_TILT)))
	var head := Vector3.RIGHT * turned_at_rest.x + up * turned_at_rest.y + up.cross(Vector3.RIGHT) * turned_at_rest.z
	var mo: Dictionary = GameData.motions()
	var turns: Dictionary = mo["fp_turn"]
	var u := ActionMotions.impact("chop")
	var now_rot := Quaternion.from_euler((ActionMotions.fp_sample("chop", u)[1] as Vector3) * (PI / 180.0))
	mo["fp_turn"] = {}
	var pack_rot := Quaternion.from_euler((ActionMotions.fp_sample("chop", u)[1] as Vector3) * (PI / 180.0))
	mo["fp_turn"] = turns
	var tilt := Quaternion(Vector3.RIGHT, deg_to_rad(HeldModels.HOLD_TILT))
	var unturned := tilt * Quaternion(Vector3.UP, deg_to_rad(90.0)) * tilt.inverse() * head
	var a := now_rot * head
	var b := pack_rot * unturned
	t.check(rad_to_deg(a.angle_to(b)) < 2.0 and pack_rot.angle_to(now_rot) > 0.5,
		"mid-chop the axe head sits where the motion pack swings it (%.1f degrees off)" % rad_to_deg(a.angle_to(b)))
	fb.play_motion("chop", 1.6)
	fb._process(0.8)
	fb._process(2.0)
	t.check(_head_offset(fb).distance_to(turned_at_rest) < 0.001, "after a chop the axe is back facing forward, as before it")
	cam.queue_free()


## Where the held tool's head sits off its shaft: the middle of _head_points
## (z above 0 is in front of the shaft).
static func _head_offset(fb: ActionFeedback) -> Vector3:
	var pts := _head_points(fb)
	var sum := Vector3.ZERO
	for p in pts:
		sum += p
	return sum / maxf(1.0, float(pts.size()))


## How far the held tool's head reaches across (x) and forward and back (z)
## of its shaft: [lowest, highest] of _head_points. The longer side of an
## axe's head is its blade.
static func _head_reach(fb: ActionFeedback) -> Array:
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for p in _head_points(fb):
		lo = lo.min(p)
		hi = hi.max(p)
	return [lo, hi]


## The held tool's top quarter, each point as (x: across to your right, y:
## up the shaft, z: forward, away from you), about the tool's pivot.
static func _head_points(fb: ActionFeedback) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	var top := -INF
	var low := INF
	for c in fb._tool_pivot.get_children():
		if str(c.name).contains("FpHands") or c.is_queued_for_deletion():
			continue
		for mi in (c as Node).find_children("*", "MeshInstance3D", true, false):
			var x := fb._tool_pivot.transform * _rel(mi as Node3D, fb._tool_pivot)
			var mesh: Mesh = (mi as MeshInstance3D).mesh
			for s in mesh.get_surface_count():
				for v in mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
					pts.append(x * (v as Vector3))
	var axis := fb._tool_pivot.transform.basis * Vector3(0, cos(deg_to_rad(HeldModels.HOLD_TILT)), sin(deg_to_rad(HeldModels.HOLD_TILT)))
	for p in pts:
		top = maxf(top, p.dot(axis))
		low = minf(low, p.dot(axis))
	var fwd := axis.cross(Vector3.RIGHT)   # across the shaft, away from you
	var out: Array[Vector3] = []
	for p in pts:
		if p.dot(axis) > low + (top - low) * 0.75:
			var q := p - fb._tool_pivot.transform.origin
			out.append(Vector3(q.x, q.dot(axis), q.dot(fwd)))
	return out


static func _rel(n: Node3D, up_to: Node) -> Transform3D:
	var tr := n.transform
	var p := n.get_parent()
	while p is Node3D and p != up_to:
		tr = (p as Node3D).transform * tr
		p = p.get_parent()
	return tr


static func _global(n: Node3D) -> Transform3D:
	var tr := n.transform
	var p := n.get_parent()
	while p is Node3D:
		tr = (p as Node3D).transform * tr
		p = p.get_parent()
	return tr
