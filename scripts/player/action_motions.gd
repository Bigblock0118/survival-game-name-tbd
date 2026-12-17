class_name ActionMotions
extends RefCounted
## Player action motions (asked for by Block): how the held tool moves in
## first person (ActionFeedback) and how the body moves in third person
## (PlayerModel, what co-op players see; RemotePlayers). Keyframes live in
## data/motions.json; this file picks a motion for an action and samples it.
## Visual only: nothing here reads or changes game state beyond the data.
##
## A motion runs over t = 0..1. Its keys sit between an implied rest key at
## each end, so every motion starts and ends at the rest pose; between keys
## the pose eases (smoothstep). First-person keys move the held tool's pivot
## (metres, degrees); third-person keys turn PlayerModel joints by degrees
## from their rest rotation, and "hips_pos" moves the hips (metres) for
## kneeling and crouching. "held" turns the tool in the hand (the holder
## RemotePlayers puts under elbow_r).

const JOINTS := ["held", "hips", "torso", "neck", "shoulder_l", "shoulder_r", "elbow_l", "elbow_r", "hip_l", "hip_r", "knee_l", "knee_r"]
const KINDS := ["swing", "scoop", "place", "throw", "shoot", "eat", "drink", "map", "gather"]


static func _data() -> Dictionary:
	return GameData.motions()


static func has_motion(motion: String) -> bool:
	return (_data().get("motions", {}) as Dictionary).has(motion)


static func names() -> Array:
	return (_data().get("motions", {}) as Dictionary).keys()


## The motion for an action. kind: what the player did (KINDS); item_id: what
## was in the hand ("hands" when nothing); action: the authority's result
## action, when known (a co-op client's pending result has none).
static func pick(item_id: String, kind: String, action := "") -> String:
	var d := _data()
	if kind in ["swing", "scoop"] and action != "":
		var by_a: String = str((d.get("by_action", {}) as Dictionary).get(action, ""))
		if by_a != "":
			return by_a
	if kind in ["swing"]:
		var by_i: String = str((d.get("by_item", {}) as Dictionary).get(item_id, ""))
		if by_i != "":
			return by_i
		var form := ToolDefs.form_of(item_id) if item_id != "" and item_id != "hands" else ""
		var by_f: String = str((d.get("by_form", {}) as Dictionary).get(form, ""))
		if by_f != "":
			return by_f
	if kind == "scoop" and item_id == "wooden_spade":
		return "scoop"
	if kind in ["throw", "shoot"]:
		# A launcher names how it is used: the bow is drawn, the spear-thrower thrown.
		var launch: String = str((d.get("by_item", {}) as Dictionary).get(item_id, ""))
		if launch in ["throw", "shoot"]:
			return launch
	var by_k: String = str((d.get("by_kind", {}) as Dictionary).get(kind, ""))
	if by_k != "":
		return by_k
	return str(d.get("default", "strike"))


## How long a motion plays when the action takes `wanted_s` seconds
## (the swing's cooldown): clamped to the motion's min_s..max_s.
static func duration(motion: String, wanted_s: float) -> float:
	var m: Dictionary = (_data().get("motions", {}) as Dictionary).get(motion, {})
	return clampf(wanted_s, float(m.get("min_s", 0.3)), float(m.get("max_s", 1.0)))


## When the blow lands, as a share of the motion (0-1).
static func impact(motion: String) -> float:
	var m: Dictionary = (_data().get("motions", {}) as Dictionary).get(motion, {})
	return float(m.get("impact", 0.4))


static func _ease(a: float) -> float:
	return a * a * (3.0 - 2.0 * a)


## The two keys around t in a key list (rest at 0 and 1) and the eased blend:
## [key_a or null, key_b or null, blend].
static func _bracket(keys: Array, t: float) -> Array:
	t = clampf(t, 0.0, 1.0)
	var prev_t := 0.0
	var prev = null
	for k in keys:
		var kt: float = float(k[0])
		if t <= kt:
			var span := maxf(0.0001, kt - prev_t)
			return [prev, k, _ease((t - prev_t) / span)]
		prev_t = kt
		prev = k
	var tail := maxf(0.0001, 1.0 - prev_t)
	return [prev, null, _ease((t - prev_t) / tail)]


static func _v(a) -> Vector3:
	if a == null:
		return Vector3.ZERO
	var arr: Array = a
	return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))


## First-person offset of the held tool at t: [position (m), rotation (deg)].
static func fp_sample(motion: String, t: float) -> Array:
	var m: Dictionary = (_data().get("motions", {}) as Dictionary).get(motion, {})
	var b := _bracket(m.get("fp", []), t)
	var pa := Vector3.ZERO if b[0] == null else _v(b[0][1])
	var ra := Vector3.ZERO if b[0] == null else _v(b[0][2])
	var pb := Vector3.ZERO if b[1] == null else _v(b[1][1])
	var rb := Vector3.ZERO if b[1] == null else _v(b[1][2])
	var w: float = b[2]
	return [pa.lerp(pb, w), ra.lerp(rb, w)]


## Third-person joint offsets at t: joint -> degrees (and "hips_pos" -> m).
## Joints missing from a key are at rest in it.
static func tp_sample(motion: String, t: float) -> Dictionary:
	var m: Dictionary = (_data().get("motions", {}) as Dictionary).get(motion, {})
	var b := _bracket(m.get("tp", []), t)
	var ja: Dictionary = {} if b[0] == null else b[0][1]
	var jb: Dictionary = {} if b[1] == null else b[1][1]
	var w: float = b[2]
	var out := {}
	for j in ja.keys() + jb.keys():
		if out.has(j):
			continue
		out[j] = _v(ja.get(j)).lerp(_v(jb.get(j)), w)
	return out


## Pose a PlayerModel (the node PlayerModel.build returned) at t of a motion;
## motion "" puts it back at rest. `base` is a stance underneath (PlayerRig:
## walking, sitting, crouching, swimming; joint -> degrees, "hips_pos" -> m):
## the motion's joints replace the stance's, the rest keep the stance, so a
## crouched player knaps with the legs still bent. Rest rotations are kept on
## each joint the first time it is touched.
static func pose(model: Node3D, motion: String, t: float, base: Dictionary = {}) -> void:
	var offs := base.duplicate()
	if motion != "":
		var m := tp_sample(motion, t)
		for j in m:
			offs[j] = m[j]
	for j in JOINTS:
		var n := _joint(model, j)
		if n == null:
			continue
		if not n.has_meta("rest_rot"):
			n.set_meta("rest_rot", n.rotation)
			n.set_meta("rest_pos", n.position)
		var rest_r: Vector3 = n.get_meta("rest_rot")
		var off: Vector3 = offs.get(j, Vector3.ZERO)
		n.rotation = rest_r + off * (PI / 180.0)
		if j == "hips":
			var rest_p: Vector3 = n.get_meta("rest_pos")
			n.position = rest_p + (offs.get("hips_pos", Vector3.ZERO) as Vector3)


static func _joint(model: Node3D, j: String) -> Node3D:
	var cache: Dictionary = model.get_meta("motion_joints", {})
	if cache.has(j):
		var c = cache[j]
		return c if is_instance_valid(c) else null
	var n := model.find_child(j, true, false) as Node3D
	cache[j] = n
	model.set_meta("motion_joints", cache)
	return n


## data/motions.json checks (GameData).
static func validate(mo: Dictionary, errors: Array[String]) -> void:
	var motions: Dictionary = mo.get("motions", {})
	if motions.is_empty():
		errors.append("motions.json: no motions")
	for name in motions:
		var m: Dictionary = motions[name]
		for view in ["fp", "tp"]:
			var last := 0.0
			for k in m.get(view, []):
				var kt: float = float(k[0])
				if kt <= last or kt >= 1.0:
					errors.append("motions.json: %s %s keys must have t rising between 0 and 1" % [name, view])
				last = kt
				if view == "fp" and (k.size() != 3 or (k[1] as Array).size() != 3 or (k[2] as Array).size() != 3):
					errors.append("motions.json: %s fp key needs [t, [x,y,z], [x,y,z]]" % name)
				if view == "tp":
					for j in (k[1] as Dictionary):
						if not j in JOINTS and j != "hips_pos":
							errors.append("motions.json: %s tp names unknown joint '%s'" % [name, j])
		if float(m.get("min_s", 0.3)) > float(m.get("max_s", 1.0)):
			errors.append("motions.json: %s min_s is above max_s" % name)
	for table in ["by_action", "by_item", "by_form", "by_kind"]:
		var tb: Dictionary = mo.get(table, {})
		for k in tb:
			var v := str(tb[k])
			if v != "" and not motions.has(v):
				errors.append("motions.json: %s '%s' names unknown motion '%s'" % [table, k, v])
	for k in (mo.get("by_kind", {}) as Dictionary):
		if not k in KINDS:
			errors.append("motions.json: by_kind has unknown kind '%s'" % k)
	if not motions.has(str(mo.get("default", ""))):
		errors.append("motions.json: default names no motion")
	var st: Dictionary = mo.get("stances", {})
	for key in ["gait", "idle", "sit", "crouch", "swim"]:
		if not st.has(key):
			errors.append("motions.json: stances has no '%s'" % key)
	for key in ["sit", "crouch"]:
		for j in (st.get(key, {}) as Dictionary):
			if not j in JOINTS and j != "hips_pos":
				errors.append("motions.json: stance %s names unknown joint '%s'" % [key, j])
	for j in ((st.get("swim", {}) as Dictionary).get("pose", {}) as Dictionary):
		if not j in JOINTS:
			errors.append("motions.json: stance swim names unknown joint '%s'" % j)
