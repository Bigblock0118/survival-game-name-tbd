class_name WorkFit
extends RefCounted
## Another player's body goes down to the height of what they are working on
## (Block, 2026-12-29): between the job's own low stance and a standing one,
## as far as puts the working hand at the piece when the blow lands. Numbers
## in data/motions.json "work_poses" and "work_fit". Looks only.

## Where the soles are when standing, and the fist and sole in their joint.
const FLOOR := 0.03
const KNEE := 0.07
const FIST := Vector3(0, -0.31, 0.02)
const SOLE := Vector3(0, -0.45, 0)
const STEPS := 8
## The joints the stance keeps under any motion (hips_pos is where the hips are).
const LEGS := ["hip_l", "hip_r", "knee_l", "knee_r", "hips_pos"]


## The pose for `job` (a "work_poses" entry) under `motion`, the piece's top
## `height` metres above their feet: {"base": the stance, "add": turns on top}.
static func solve(job: Dictionary, motion: String, height: float, female := false) -> Dictionary:
	var rig := Node3D.new()
	PlayerModel._joints(rig, female, 1.0)
	var want := height + float(job.get("over", 0.15))
	var lo := 0.0   # 0 deepest, 1 standing at the work, 2 arms raised to it
	var hi := 2.0
	if _hand_y(rig, job, motion, lo) >= want:
		hi = lo
	elif _hand_y(rig, job, motion, hi) <= want:
		lo = hi
	else:
		for i in STEPS:
			var mid := (lo + hi) * 0.5
			if _hand_y(rig, job, motion, mid) < want:
				lo = mid
			else:
				hi = mid
	var out := at_level(job, (lo + hi) * 0.5)
	rig.free()
	return out


## The stance and added turns at one level between deepest (0) and raised (2).
static func at_level(job: Dictionary, level: float) -> Dictionary:
	var c: Dictionary = GameData.motions().get("work_fit", {})
	var low := PlayerRig.held(str(job.get("stance", "crouch")))
	var high := PlayerRig.held(str(c.get("high", "anvil")))
	var down := clampf(level, 0.0, 1.0)
	var base := {}
	for j in low.keys() + high.keys():
		base[j] = (low.get(j, Vector3.ZERO) as Vector3).lerp(high.get(j, Vector3.ZERO), down)
	var add := {}
	var reach: Dictionary = job.get("reach", {})
	for j: String in reach:
		add[j] = FpHands._v(reach[j], Vector3.ZERO) * (1.0 - down)
	if level > 1.0:
		var lift: Dictionary = c.get("raise", {})
		for j: String in lift:
			add[j] = (add.get(j, Vector3.ZERO) as Vector3) + FpHands._v(lift[j], Vector3.ZERO) * (level - 1.0)
	return {"base": base, "add": add}


## Keeps a body at work on the ground: its hips move until the lowest foot or
## knee touches, `weight` of the way (0-1).
static func plant(model: Node3D, weight := 1.0) -> void:
	var hips := model.get_node_or_null("hips") as Node3D
	if hips == null:
		return
	var low := INF
	for side in ["l", "r"]:
		var knee := model.get_node_or_null("hips/hip_%s/knee_%s" % [side, side]) as Node3D
		if knee == null:
			return
		var at := _in_model(knee, model)
		low = minf(low, minf((at * SOLE).y, at.origin.y - (KNEE - FLOOR)))
	hips.position.y += (FLOOR - low) * weight


## The working fist's height over the feet (metres), model posed.
static func hand_y(model: Node3D) -> float:
	var elbow := model.get_node("hips/torso/shoulder_r/elbow_r") as Node3D
	return (_in_model(elbow, model) * FIST).y


static func _hand_y(rig: Node3D, job: Dictionary, motion: String, level: float) -> float:
	var pose := at_level(job, level)
	ActionMotions.pose(rig, motion, ActionMotions.impact(motion), pose["base"], {}, 1.0, LEGS, pose["add"])
	plant(rig)
	return hand_y(rig)


static func _in_model(n: Node3D, model: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var c: Node = n
	while c != model and c != null:
		t = (c as Node3D).transform * t
		c = c.get_parent()
	return t
