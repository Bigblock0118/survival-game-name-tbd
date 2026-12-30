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
##
## Baked motions (data/motion_pack.json, "baked": true; Block's motion pack,
## retargeted by tools/animation/bake_motion_pack.gd) replace the hand-made
## motion of the same name. Their keys are dense and play linearly: rotations
## are quaternions from the joint's rest (slerped), the first-person key is
## {"pos": metres, "rot": quaternion} for the tool's pivot.

const JOINTS := ["held", "hips", "torso", "neck", "shoulder_l", "shoulder_r", "elbow_l", "elbow_r", "hip_l", "hip_r", "knee_l", "knee_r"]
const KINDS := ["swing", "scoop", "place", "throw", "shoot", "eat", "drink", "map", "spin", "gather", "join", "grind", "turn", "haul"]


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
	if kind in ["swing", "scoop", "gather"] and action != "":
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
	if kind == "scoop" and item_id in ["wooden_spade", "iron_shod_spade"]:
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


## Where the throw waits and lets go (motions.json "throw_windup").
static func throw_windup() -> Dictionary:
	return _data().get("throw_windup", {"hold": 0.45, "release": 0.56})


## Where a drawn motion waits and lets go: "throw" by hand, "shoot" for a bow.
static func windup(motion: String) -> Dictionary:
	if motion == "shoot":
		return _data().get("shoot_windup", {"hold": 0.65, "release": 0.7})
	return throw_windup()


## How long a motion plays when the action takes `wanted_s` seconds
## (the swing's cooldown): clamped to the motion's min_s..max_s.
static func duration(motion: String, wanted_s: float) -> float:
	var m: Dictionary = (_data().get("motions", {}) as Dictionary).get(motion, {})
	return clampf(wanted_s, float(m.get("min_s", 0.3)), float(m.get("max_s", 1.0)))


## The stretch of a motion it goes round while held (motions.json "loops"),
## as (from, to) in 0-1; zero for a motion that plays once.
static func loop_of(motion: String) -> Vector2:
	var l: Array = (_data().get("loops", {}) as Dictionary).get(motion, [])
	return Vector2.ZERO if l.size() != 2 else Vector2(float(l[0]), float(l[1]))


## When the blow lands, as a share of the motion (0-1).
static func impact(motion: String) -> float:
	var m: Dictionary = (_data().get("motions", {}) as Dictionary).get(motion, {})
	return float(m.get("impact", 0.4))


static func _ease(a: float) -> float:
	return a * a * (3.0 - 2.0 * a)


## The two keys around t in a key list (rest at 0 and 1) and the eased blend:
## [key_a or null, key_b or null, blend]. `hit` >= 0 is the impact of a
## motion that strikes ("snap"): see _strike_ease.
static func _bracket(keys: Array, t: float, eased := true, hit := -1.0) -> Array:
	t = clampf(t, 0.0, 1.0)
	var prev_t := 0.0
	var prev = null
	for i in keys.size():
		var k = keys[i]
		var kt: float = float(k[0])
		if t <= kt:
			var span := maxf(0.0001, kt - prev_t)
			var a := (t - prev_t) / span
			var next_t := float(keys[i + 1][0]) if i + 1 < keys.size() else 1.0
			return [prev, k, _strike_ease(a, prev_t, kt, next_t, hit) if eased else a]
		prev_t = kt
		prev = k
	var tail := maxf(0.0001, 1.0 - prev_t)
	var a2 := (t - prev_t) / tail
	return [prev, null, _strike_ease(a2, prev_t, 1.0, 1.0, hit) if eased else a2]


## A blow speeds up into its contact instead of slowing for it: the wind-up
## eases out to the top, the strike eases in to the impact, what follows the
## impact eases out. Every other stretch eases both ways.
static func _strike_ease(a: float, from_t: float, to_t: float, next_t: float, hit: float) -> float:
	if hit >= 0.0:
		if is_equal_approx(to_t, hit):
			return a * a
		if is_equal_approx(from_t, hit) or is_equal_approx(next_t, hit):
			return 1.0 - (1.0 - a) * (1.0 - a)
	return _ease(a)


## The impact of a hand-made motion that strikes, else -1.
static func _snap(motion: String) -> float:
	var m: Dictionary = (_data().get("motions", {}) as Dictionary).get(motion, {})
	return impact(motion) if m.get("snap", false) else -1.0


static func _q(a) -> Quaternion:
	if a == null:
		return Quaternion.IDENTITY
	var arr: Array = a
	return Quaternion(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3])).normalized()


## Whether a motion is baked from the motion pack (quaternion keys, linear).
static func is_baked(motion: String) -> bool:
	var m: Dictionary = (_data().get("motions", {}) as Dictionary).get(motion, {})
	return bool(m.get("baked", false))


static func _v(a) -> Vector3:
	if a == null:
		return Vector3.ZERO
	var arr: Array = a
	return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))


## Hand-made first-person keys that stand in for a baked motion's own
## (motions.json "fp_override"; the throw), [] when it has none.
static func fp_override(motion: String) -> Array:
	return (_data().get("fp_override", {}) as Dictionary).get(motion, [])


## First-person offset of the held tool at t: [position (m), rotation (deg)].
static func fp_sample(motion: String, t: float) -> Array:
	var m: Dictionary = (_data().get("motions", {}) as Dictionary).get(motion, {})
	var over := fp_override(motion)
	if over.is_empty() and bool(m.get("baked", false)):
		var bb := _bracket(m.get("fp", []), t, false)
		var ka: Dictionary = {} if bb[0] == null else bb[0][1]
		var kb: Dictionary = {} if bb[1] == null else bb[1][1]
		var pos := _v(ka.get("pos")).lerp(_v(kb.get("pos")), bb[2])
		var rot := _q(ka.get("rot")).slerp(_q(kb.get("rot")), bb[2])
		var turn := float((_data().get("fp_turn", {}) as Dictionary).get(motion, 0.0))
		if turn != 0.0:
			rot = unturn(rot, turn)
		var e := rot.get_euler() * (180.0 / PI)
		return [pos, e]
	var b := _bracket(m.get("fp", []) if over.is_empty() else over, t, not m.get("linear", false), _snap(motion))
	var pa := Vector3.ZERO if b[0] == null else _v(b[0][1])
	var ra := Vector3.ZERO if b[0] == null else _v(b[0][2])
	var pb := Vector3.ZERO if b[1] == null else _v(b[1][1])
	var rb := Vector3.ZERO if b[1] == null else _v(b[1][2])
	var w: float = b[2]
	return [pa.lerp(pb, w), ra.lerp(rb, w)]


## A baked motion's tool turn taken back out (motions.json "fp_turn"; the
## axe held the wrong way, Kyle, 2026-12-22): the motion pack swings an axe
## whose head sticks out to its left (-x) and turns it forward itself, by
## about turn_deg about the shaft, at the start of the motion and back at the
## end. A held axe faces forward at rest instead (turn_head), so the pivot's
## rotation is turned back by turn_deg about the shaft (leaning HOLD_TILT).
## The turn back grows with how far the pack has turned the tool, so the
## motion still starts and ends at rest without a twist; mid-swing the tool
## sits exactly as the pack swings it.
static func unturn(rot: Quaternion, turn_deg: float) -> Quaternion:
	if rot.w < 0.0:
		rot = -rot
	var w := clampf(rad_to_deg(rot.get_angle()) / absf(turn_deg), 0.0, 1.0)
	var tilt := Quaternion(Vector3.RIGHT, deg_to_rad(HeldModels.HOLD_TILT))
	return rot * tilt * Quaternion(Vector3.UP, deg_to_rad(turn_deg * w)) * tilt.inverse()


## The same for another player's tool turned by turn_head: the pack's own turn
## (fp_turn) taken back out while it swings, eased in and out at the ends.
static func _unturn_tp(rot: Quaternion, motion: String, t: float) -> Quaternion:
	var turn := float((_data().get("fp_turn", {}) as Dictionary).get(motion, 0.0))
	if turn == 0.0:
		return rot
	var w := smoothstep(0.0, 0.12, minf(t, 1.0 - t))
	var tilt := Quaternion(Vector3.RIGHT, deg_to_rad(HeldModels.HOLD_TILT))
	return rot * tilt * Quaternion(Vector3.UP, deg_to_rad(-turn * w)) * tilt.inverse()


## Turn a first-person held model (HeldModels.build) so its head faces
## forward, by motions.json "fp_head_turn" degrees for item_id about the
## shaft. Racks and fires keep the model as built. In another player's hand
## (holder: the "held" node) the tool points forward out of a hanging arm, so
## the head turns the other way round to face ahead of them (Kyle, 2026-12-28:
## a halberd's blade pointed back at its bearer), and pose() is told of it.
static func turn_head(model: Node3D, item_id: String, holder: Node3D = null) -> void:
	var table: Dictionary = _data().get("fp_head_turn", {})
	if holder != null:
		holder.set_meta("head_turned", table.has(item_id))
	if not table.has(item_id):
		return
	var deg := float(table[item_id]) + (180.0 if holder != null else 0.0)
	var spin := Transform3D(Basis(Vector3.UP, deg_to_rad(deg)), Vector3.ZERO)
	for c in model.get_children():
		if c is Node3D:
			(c as Node3D).transform = spin * (c as Node3D).transform


## Where a baked motion's forearms reach at t: the pack's shoulders, under
## ActionFeedback's tool root (not the pivot): {"arm_r", "arm_l"} -> Vector3,
## and "hand_l", where the left fist goes (two-handed tools),
## {} for a hand-made motion (FpHands.aim).
static func fp_arms(motion: String, t: float) -> Dictionary:
	var m: Dictionary = (_data().get("motions", {}) as Dictionary).get(motion, {})
	var over := fp_override(motion)
	if over.is_empty() and not bool(m.get("baked", false)):
		return {}
	var bb := _bracket(m.get("fp", []), t, false) if over.is_empty() else _bracket(over, t)
	var at := 1 if over.is_empty() else 3   # where a key holds its arms
	var ka: Dictionary = {} if bb[0] == null or (bb[0] as Array).size() <= at else bb[0][at]
	var kb: Dictionary = {} if bb[1] == null or (bb[1] as Array).size() <= at else bb[1][at]
	var out := {}
	for side in ["arm_r", "arm_l", "hand_l"]:
		if ka.has(side) and kb.has(side):
			out[side] = _v(ka[side]).lerp(_v(kb[side]), bb[2])
		elif ka.has(side) or kb.has(side):
			out[side] = _v(ka.get(side, kb.get(side)))
	return out


## Third-person joint offsets at t: joint -> degrees (and "hips_pos" -> m);
## for a baked motion joint -> Quaternion from the joint's rest. Joints
## missing from a key are at rest in it.
static func tp_sample(motion: String, t: float) -> Dictionary:
	var m: Dictionary = (_data().get("motions", {}) as Dictionary).get(motion, {})
	var baked := bool(m.get("baked", false))
	var b := _bracket(m.get("tp", []), t, not baked, _snap(motion))
	var ja: Dictionary = {} if b[0] == null else b[0][1]
	var jb: Dictionary = {} if b[1] == null else b[1][1]
	var w: float = b[2]
	var out := {}
	for j in ja.keys() + jb.keys():
		if out.has(j):
			continue
		if baked and j != "hips_pos":
			out[j] = _q(ja.get(j)).slerp(_q(jb.get(j)), w)
		else:
			out[j] = _v(ja.get(j)).lerp(_v(jb.get(j)), w)
	return out


## Pose a PlayerModel (the node PlayerModel.build returned) at t of a motion;
## motion "" puts it back at rest. `base` is a stance underneath (PlayerRig:
## walking, sitting, crouching, swimming; joint -> degrees, "hips_pos" -> m):
## the motion's joints replace the stance's, the rest keep the stance, so a
## crouched player knaps with the legs still bent. Rest rotations are kept on
## each joint the first time it is touched. `add` turns joints further over
## the result (degrees; LookPitch.lean).
static func pose(model: Node3D, motion: String, t: float, base: Dictionary = {}, from_pose: Dictionary = {}, blend := 1.0, leave: Array = [], add: Dictionary = {}) -> void:
	var offs := base.duplicate()
	if motion != "" and t > 0.0 and t < 1.0:
		var m := tp_sample(motion, t)
		# Keys already ease in from rest. Keep the underlying stance's
		# contribution at the two ends so walk/crouch -> action -> stance
		# doesn't snap; the authored motion is unchanged in mid-clip.
		var stance_weight := 1.0 - smoothstep(0.0, 0.1, minf(t, 1.0 - t))
		for j in m:
			if j in leave:
				continue   # the stance keeps this joint (legs that walk under a raised spear)
			var stance_offset: Vector3 = base.get(j, Vector3.ZERO)
			if m[j] is Quaternion:
				offs[j] = Quaternion.from_euler(stance_offset * (stance_weight * PI / 180.0)) * (m[j] as Quaternion)
			else:
				offs[j] = (m[j] as Vector3) + stance_offset * stance_weight
	for j in add:
		var turn: Vector3 = add[j]
		var now = offs.get(j, Vector3.ZERO)
		if now is Quaternion:
			offs[j] = Quaternion.from_euler(turn * (PI / 180.0)) * (now as Quaternion)
		else:
			offs[j] = (now as Vector3) + turn
	for j in JOINTS:
		var n := _joint(model, j)
		if n == null:
			continue
		if not n.has_meta("rest_rot"):
			n.set_meta("rest_rot", n.rotation)
			n.set_meta("rest_pos", n.position)
		var rest_r: Vector3 = n.get_meta("rest_rot")
		var off = offs.get(j, Vector3.ZERO)
		if j == "held" and off is Quaternion and bool(n.get_meta("head_turned", false)):
			off = _unturn_tp(off, motion, t)
		if off is Quaternion:
			n.quaternion = Quaternion.from_euler(rest_r) * (off as Quaternion)
		else:
			n.rotation = rest_r + (off as Vector3) * (PI / 180.0)
		if blend < 1.0 and from_pose.has(j):
			var from_q := Quaternion.from_euler(rest_r) * (from_pose[j] as Quaternion)
			n.quaternion = from_q.slerp(n.quaternion, blend)
		if j == "hips":
			var rest_p: Vector3 = n.get_meta("rest_pos")
			n.position = rest_p + (offs.get("hips_pos", Vector3.ZERO) as Vector3)
			if blend < 1.0 and from_pose.has("hips_pos"):
				n.position = (rest_p + (from_pose["hips_pos"] as Vector3)).lerp(n.position, blend)


## Capture the displayed joint offsets (relative to rest, including hips)
## so a new action or a rebuilt body can continue without a jump.
static func capture_pose(model: Node3D) -> Dictionary:
	var out := {}
	if model == null:
		return out
	for j in JOINTS:
		var n := _joint(model, j)
		if n == null or not n.has_meta("rest_rot"):
			continue
		var rest_q := Quaternion.from_euler(n.get_meta("rest_rot"))
		out[j] = rest_q.inverse() * n.quaternion
		if j == "hips":
			out["hips_pos"] = n.position - (n.get_meta("rest_pos") as Vector3)
	return out


## Short render-only transition; never changes action length or impact time.
static func transition_weight(elapsed: float, length: float) -> float:
	return smoothstep(0.0, maxf(0.001, minf(0.12, length * 0.2)), elapsed)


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
				if bool(m.get("baked", false)):
					if k.size() != 2 or not (k[1] is Dictionary):
						errors.append("motions.json: baked %s %s key needs [t, {...}]" % [name, view])
						continue
					for j in (k[1] as Dictionary):
						var size := 3 if j in ["pos", "hips_pos", "arm_r", "arm_l", "hand_l"] else 4
						if (view == "fp" and not j in ["pos", "rot", "arm_r", "arm_l", "hand_l"]) or (view == "tp" and not j in JOINTS and j != "hips_pos"):
							errors.append("motions.json: baked %s %s names unknown key '%s'" % [name, view, j])
						elif ((k[1] as Dictionary)[j] as Array).size() != size:
							errors.append("motions.json: baked %s %s '%s' needs %d numbers" % [name, view, j, size])
					continue
				if view == "fp" and (k.size() != 3 or (k[1] as Array).size() != 3 or (k[2] as Array).size() != 3):
					errors.append("motions.json: %s fp key needs [t, [x,y,z], [x,y,z]]" % name)
				if view == "tp":
					for j in (k[1] as Dictionary):
						if not j in JOINTS and j != "hips_pos":
							errors.append("motions.json: %s tp names unknown joint '%s'" % [name, j])
		if float(m.get("min_s", 0.3)) > float(m.get("max_s", 1.0)):
			errors.append("motions.json: %s min_s is above max_s" % name)
	for k: String in (mo.get("loops", {}) as Dictionary):
		var l: Array = mo["loops"][k]
		if not motions.has(k):
			errors.append("motions.json: loops names unknown motion '%s'" % k)
		if l.size() != 2 or float(l[0]) <= 0.0 or float(l[1]) <= float(l[0]) or float(l[1]) >= 1.0:
			errors.append("motions.json: loops %s needs [from, to] rising between 0 and 1" % k)
	var feels: Dictionary = mo.get("impact_feel", {})
	if not feels.has("default"):
		errors.append("motions.json: impact_feel needs a default")
	for k in feels:
		if k != "default" and not motions.has(k):
			errors.append("motions.json: impact_feel names unknown motion '%s'" % k)
	for k in (mo.get("fp_turn", {}) as Dictionary):
		if not motions.has(k):
			errors.append("motions.json: fp_turn names unknown motion '%s'" % k)
	for k in (mo.get("fp_override", {}) as Dictionary):
		if not motions.has(k):
			errors.append("motions.json: fp_override names unknown motion '%s'" % k)
		var prev := 0.0
		for key in (mo["fp_override"][k] as Array):
			if float(key[0]) <= prev or float(key[0]) >= 1.0 or key.size() < 3 or (key[1] as Array).size() != 3 or (key[2] as Array).size() != 3:
				errors.append("motions.json: fp_override %s key needs [t rising in 0-1, [x,y,z], [x,y,z]]" % k)
			prev = float(key[0])
	var tw: Dictionary = mo.get("throw_windup", {})
	if float(tw.get("hold", 0.0)) <= 0.0 or float(tw.get("release", 0.0)) <= float(tw.get("hold", 0.0)) or float(tw.get("release", 1.0)) >= 1.0:
		errors.append("motions.json: throw_windup needs 0 < hold < release < 1")
	for k in (mo.get("fp_head_turn", {}) as Dictionary):
		if GameData.item(str(k)).is_empty():
			errors.append("motions.json: fp_head_turn names unknown item '%s'" % k)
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
	PeopleLife.validate(mo.get("camp_life", {}), errors)
	WorkPose.validate(mo, errors)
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
