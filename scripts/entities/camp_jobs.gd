class_name CampJobs
extends RefCounted
## Camp people drawn at a real job (Block, 2026-12-29: people "at their real
## jobs, with the tool in hand"; docs/design/camp-people.md): which job is the
## entity's (CampLessons.job_of), how it looks is data/motions.json
## "camp_life.jobs". Each has a stance (PlayerRig), the arms' own angles
## ("over"), a stroke done over and over ("strokes" of it, one every "every_s",
## then "rest_s" of looking the work over): either a whole "motion"
## (ActionMotions) or its own "stroke", [[0 to 1, {joint: degrees more}], ...], a "tool" in the right hand and
## "props": the piece in the hands or on the ground before them.
## A smith's differ by where they stand: "casting@0" at the anvil,
## "casting@1" at the furnace. PeopleLife asks; visual only.

const PREFIX := "job:"
const HOLDS := ["l", "r", "mid", "ground"]


static func cfg() -> Dictionary:
	return PeopleLife.cfg().get("jobs", {})


## The activity (PeopleLife) of person `e` while they are at a job, or "".
static func activity(e: Dictionary, hours: float) -> String:
	var job := CampLessons.job_of(e, hours)
	if job == "":
		return ""
	var at := "%s@%d" % [job, int(e.get("bench", -1))]
	if cfg().has(at):
		return PREFIX + at
	return PREFIX + job if cfg().has(job) else ""


static func is_job(act: String) -> bool:
	return act.begins_with(PREFIX)


static func of(act: String) -> Dictionary:
	return cfg().get(act.trim_prefix(PREFIX), {}) if is_job(act) else {}


## The tool in their right hand, once they have settled to the work.
static func tool(s: Dictionary) -> String:
	return str(of(str(s["act"])).get("tool", "")) if float(s["w"]) > 0.5 else ""


## Between strokes, looking the work over?
static func resting(s: Dictionary) -> bool:
	var j := of(str(s["act"]))
	return not j.is_empty() and _into(j, float(s["t"])) >= float(j.get("strokes", 6)) * float(j.get("every_s", 1.0))


static func _into(j: Dictionary, t: float) -> float:
	return fposmod(t, float(j.get("strokes", 6)) * float(j.get("every_s", 1.0)) + float(j.get("rest_s", 2.0)))


## Their stance with the job's arms over it, and the stroke they are in, as
## PeopleLife.pose gives it.
static func pose(s: Dictionary, base: Dictionary) -> Dictionary:
	var j := of(str(s["act"]))
	var out := {"pose": base, "motion": "", "t": 0.0, "leave": PeopleLife.LEGS}
	var over := PlayerRig.held(str(j.get("stance", "sit")))
	for k in j.get("over", {}):
		over[k] = PeopleLife._vec(j["over"][k], Vector3.ZERO)
	var w := smoothstep(0.0, 1.0, float(s["w"]))
	var mixed := base.duplicate()
	for k in over:
		mixed[k] = (mixed.get(k, Vector3.ZERO) as Vector3).lerp(over[k], w)
	out["pose"] = mixed
	if float(s["w"]) >= 1.0 and not resting(s):
		var every := maxf(0.2, float(j.get("every_s", 1.0)))
		var long := minf(every, float(j.get("long_s", every)))
		var into := fposmod(_into(j, float(s["t"])), every)
		if into < long and j.has("motion"):
			out["motion"] = str(j["motion"])
			out["t"] = into / long
		elif into < long:
			var add := stroke(j.get("stroke", []), into / long)
			for k in add:
				mixed[k] = (mixed.get(k, Vector3.ZERO) as Vector3) + (add[k] as Vector3)
	return out


## A job's own stroke at `t` (0 to 1): what each joint turns beyond the pose,
## eased from key to key, from nothing and back to it.
static func stroke(keys: Array, t: float) -> Dictionary:
	var out := {}
	var t0 := 0.0
	var before := {}
	for i in keys.size() + 1:
		var t1 := float(keys[i][0]) if i < keys.size() else 1.0
		var after: Dictionary = keys[i][1] if i < keys.size() else {}
		if t <= t1:
			var w := smoothstep(0.0, 1.0, (t - t0) / maxf(0.001, t1 - t0))
			for k in before:
				out[k] = PeopleLife._vec(before[k], Vector3.ZERO) * (1.0 - w)
			for k in after:
				out[k] = (out.get(k, Vector3.ZERO) as Vector3) + PeopleLife._vec(after[k], Vector3.ZERO) * w
			return out
		t0 = t1
		before = after
	return out


## The things of the job, to be held to the hands by `hold`.
static func build(act: String) -> Node3D:
	var j := of(act)
	if (j.get("props", []) as Array).is_empty():
		return null
	var root := Node3D.new()
	for p: Dictionary in j["props"]:
		var n: Node3D = null
		var mesh := VoxelItems.mesh(str(p["item"]))
		if mesh != null and not bool(p.get("tool", false)):
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			n = mi
		else:
			n = HeldModels.build(str(p["item"]), PlayerModel.material)
		if n == null:
			n = Node3D.new()
		var holder := Node3D.new()
		holder.add_child(n)
		holder.rotation_degrees = PeopleLife._vec(p.get("turn"), Vector3.ZERO)
		holder.scale = Vector3.ONE * float(p.get("scale", 1.0))
		root.add_child(holder)
	return root


## Keep each thing at its hand (or where it lies) this frame.
static func hold(s: Dictionary, prop: Node3D, right: Vector3, left: Vector3) -> void:
	var props: Array = of(str(s["prop_act"])).get("props", [])
	for i in mini(props.size(), prop.get_child_count()):
		var p: Dictionary = props[i]
		var at := Vector3.ZERO
		match str(p.get("hold", "ground")):
			"r":
				at = right
			"l":
				at = left
			"mid":
				at = (right + left) * 0.5
		var n := prop.get_child(i) as Node3D
		n.position = at + PeopleLife._vec(p.get("at"), Vector3.ZERO)
		if p.has("spin"):   # turned a little with every stroke
			n.rotation_degrees.y = PeopleLife._vec(p.get("turn"), Vector3.ZERO).y + float(p["spin"]) * float(s["t"])
	prop.visible = float(s["w"]) > 0.6


## data/motions.json "camp_life.jobs" checks (PeopleLife.validate).
static func validate(errors: Array[String]) -> void:
	for job in CampLessons.cfg().get("jobs", {}):
		if not cfg().has(job) and not cfg().has(str(job) + "@0"):
			errors.append("motions.json: camp_life has no job '%s'" % job)
	for name: String in cfg():
		var j: Dictionary = cfg()[name]
		if PlayerRig.held(str(j.get("stance", "sit"))).is_empty():
			errors.append("motions.json: camp_life job %s has unknown stance '%s'" % [name, str(j.get("stance", ""))])
		if j.has("motion") == j.has("stroke"):
			errors.append("motions.json: camp_life job %s needs one of motion and stroke" % name)
		if j.has("motion") and not (GameData.motions().get("motions", {}) as Dictionary).has(str(j["motion"])):
			errors.append("motions.json: camp_life job %s has unknown motion '%s'" % [name, str(j.get("motion", ""))])
		var joints: Array = (j.get("over", {}) as Dictionary).keys()
		for key: Array in j.get("stroke", []):
			joints.append_array((key[1] as Dictionary).keys())
		for k: String in joints:
			if k != "hips_pos" and not k in ActionMotions.JOINTS:
				errors.append("motions.json: camp_life job %s names unknown joint '%s'" % [name, k])
		var items := [str(j.get("tool", ""))] if j.has("tool") else []
		for p: Dictionary in j.get("props", []):
			items.append(str(p.get("item", "")))
			if not str(p.get("hold", "ground")) in HOLDS:
				errors.append("motions.json: camp_life job %s has unknown hold '%s'" % [name, str(p["hold"])])
		for it in items:
			if GameData.item(it).is_empty():
				errors.append("motions.json: camp_life job %s names unknown item '%s'" % [name, it])
