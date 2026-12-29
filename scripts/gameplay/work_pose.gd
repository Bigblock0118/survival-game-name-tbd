class_name WorkPose
extends RefCounted
## What kind of work a swing or strike is, as other players should see it
## (Block's animation notes, 2026-12-28): the authority puts it on the result
## as "work_pose", and RemotePlayers takes the stance and motion from
## data/motions.json "work_poses". Looks only: nothing here changes state.

const KEY := "work_pose"
## The world height of the top of what is worked (WorkFit goes down to it).
const TOP := "work_y"


## The job's pose for working entity `id`, "" for none.
static func of(a: GameAuthority, id: int) -> String:
	var e := a.entities.get_entity(id)
	match str(e.get("type", "")):
		"mortar":
			return "mortar"
		"fire":
			return "drill"
		"pounding":
			match str(e.get("kind", "")):
				Pounding.QUERN:
					return "quern"
				Pounding.STONE:
					return "crush"
		"workpiece":
			return of_piece(e)
	return ""


static func of_piece(e: Dictionary) -> String:
	var r := Crafting.recipe_of(e)
	if r.is_empty():
		return ""
	var tool := str(Crafting.current_stage(e).get("tool", r.get("tool", "")))
	if Smithing.handles(e) or tool in ["hammer", "forge"]:
		return "hammer"
	match tool:
		"knap", "flake":
			return "knap"
		"scrape":
			return "scrape"
		"crush":
			return "crush"
	return "piece"


## What to tag a blow's result with: {"pose", "top"}, or {}. Ask before the
## blow lands: the last one can take the piece away.
static func ask(a: GameAuthority, id: int) -> Dictionary:
	var pose := of(a, id)
	if pose == "":
		return {}
	var e := a.entities.get_entity(id)
	# A fire is drilled at its hearth, whatever is built round or lies on it.
	var top := (e["pos"] as Vector3).y + 0.05 if pose == "drill" else EntityManager.aabb_of(e).end.y
	return {"pose": pose, "top": top}


## `res` with the job on it, when the work was done. A swing at a fire is
## only drilling when it drills (not tongs or clearing ash).
static func tag(res: Dictionary, work: Dictionary) -> Dictionary:
	if work.is_empty() or not res.get("ok", false) or (work["pose"] == "drill" and str(res.get("action", "")) != "drill"):
		return res
	res[KEY] = work["pose"]
	res[TOP] = work["top"]
	return res


## The stance and motion for a result's pose: {"stance", "motion"?}, or {}.
static func look(res: Dictionary) -> Dictionary:
	return (GameData.motions().get("work_poses", {}) as Dictionary).get(str(res.get(KEY, "")), {})


## data/motions.json "work_poses" and "work_fit" checks (ActionMotions.validate).
static func validate(mo: Dictionary, errors: Array[String]) -> void:
	var stances: Dictionary = mo.get("stances", {})
	var poses: Dictionary = mo.get("work_poses", {})
	var used := [str((mo.get("work_fit", {}) as Dictionary).get("high", "anvil"))]
	for k: String in poses:
		var w: Dictionary = poses[k]
		used.append(str(w.get("stance", "")))
		for j in (w.get("reach", {}) as Dictionary):
			if not j in ActionMotions.JOINTS:
				errors.append("motions.json: work_poses %s reaches with unknown joint '%s'" % [k, j])
		if w.has("motion") and not (mo.get("motions", {}) as Dictionary).has(str(w["motion"])):
			errors.append("motions.json: work_poses %s names unknown motion '%s'" % [k, str(w["motion"])])
	for j in ((mo.get("work_fit", {}) as Dictionary).get("raise", {}) as Dictionary):
		if not j in ActionMotions.JOINTS:
			errors.append("motions.json: work_fit raise names unknown joint '%s'" % j)
	for stance: String in used:
		if not stances.has(stance):
			errors.append("motions.json: work_poses names unknown stance '%s'" % stance)
		for j in (stances.get(stance, {}) as Dictionary):
			if not j in ActionMotions.JOINTS and j != "hips_pos":
				errors.append("motions.json: stance %s names unknown joint '%s'" % [stance, j])
