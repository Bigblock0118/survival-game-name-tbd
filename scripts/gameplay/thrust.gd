class_name Thrust
extends RefCounted
## Spear thrust (asked for by Block, 2026-12-19: "Spears need a melee
## attack"). Left click with a spear, leister or harpoon jabs straight along
## the look direction: it reaches further than a club (the tool's
## strike.reach_m) and still connects when the aim is a little off a moving
## animal (hunting.thrust_aim_m in data/animals.json). Only solid ground
## stops it; it passes plants and water, so fish under the surface can be
## speared. A hit does the tool's strike (Hunting.land_strike); a miss still
## takes the swing's time. Called through GameAuthority.request_thrust.
##
## Every other strike goes along the same line (Block, 2026-12-20, question
## 912): a club, throwing stick, any other held thing or bare hands strike
## the first animal within the same aim slack of the look line, out to the
## usual 3.5 m reach, and swing at the air when nothing is there (action
## "blow"; only thrusting tools make a "thrust"). Kept animals are the
## exception (question 1010): they are hit only with the look line on them.
##
## A thrust made at a sprint hits harder and takes longer to recover from
## (Block, 2026-12-20, question 911): hunting.sprint_thrust in
## data/animals.json, judged from the host's own track of the player's
## ground speed (AnimalSenses.speed_of), never a client's say-so.


## Whether the held tool thrusts (its strike names a reach_m).
static func can_thrust(tool_id: String) -> bool:
	if tool_id == "" or tool_id == ToolDefs.HAND:
		return false
	return Hunting.strike_data(tool_id).has("reach_m")


## Whether the held tool or hands can strike along the look line (question
## 912): everything can, as Hunting.strike_data makes an improvised blow for
## anything without its own strike.
static func can_strike_line(tool_id: String) -> bool:
	return not Hunting.strike_data(tool_id).is_empty()


## How far a thrust (or another strike along the line) reaches, metres from the eye.
static func reach_m(tool_id: String) -> float:
	return float(Hunting.strike_data(tool_id).get("reach_m", ToolDefs.reach_m()))


## The animal a thrust from `eye` along `dir` meets first, or {} (and where
## it meets it, under "at"). Reads only the world and entities, so the player
## can ask it before sending the request, and the host asks it again.
static func find(world: VoxelWorld, em: EntityManager, eye: Vector3, dir: Vector3, tool_id: String) -> Dictionary:
	var d := dir.normalized()
	var rng := reach_m(tool_id)
	var ground := VoxelRaycast.cast(world, eye, d, rng)
	var stop := rng
	if ground.get("hit", false):
		stop = float(ground["distance"])
	var slack := float(Hunting.cfg().get("thrust_aim_m", 0.3))
	var best := {}
	var best_d := stop
	# Every animal whose box could reach the line: centre within the reach,
	# plus room for a big animal's half-length and the aim slack.
	for e: Dictionary in em.near(eye + d * (rng * 0.5), rng * 0.5 + 2.0 + slack + SeaWaves.roughness(world, eye.x, eye.z), "animal"):
		# Kept animals get no aim slack (Block, 2026-12-21, question 1010): a
		# near miss never hits a penned goat or a dog, only the crosshair on it.
		var hit = Animals.aabb_of(e).grow(0.0 if Husbandry.is_kept(e) else slack).intersects_ray(eye, d)
		if hit == null:
			continue
		var dist := (hit as Vector3).distance_to(eye)
		if dist < best_d:
			best_d = dist
			best = {"id": int(e["id"]), "at": hit, "distance": dist}
	return best


## How far along the line from `eye` a blow with `tool_id` goes before solid
## ground stops it (its reach when nothing does).
static func ground_stop(world: VoxelWorld, eye: Vector3, dir: Vector3, tool_id: String) -> float:
	var rng := reach_m(tool_id)
	var ground := VoxelRaycast.cast(world, eye, dir.normalized(), rng)
	return float(ground["distance"]) if ground.get("hit", false) else rng


## The sprint thrust's numbers (question 911): min_mps, damage_mult, recover_mult.
static func sprint_cfg() -> Dictionary:
	return Hunting.cfg().get("sprint_thrust", {})


## Whether player `pid` is sprinting fast enough for a sprint thrust with
## `tool_id`: only thrusting tools get it, judged from the host's smoothed
## ground speed.
static func sprinting(a: GameAuthority, pid: int, tool_id: String) -> bool:
	var sc := sprint_cfg()
	if sc.is_empty() or not can_thrust(tool_id):
		return false
	return AnimalSenses.speed_of(a, pid) >= float(sc.get("min_mps", 5.2))


## How long the player must wait after this strike: the swing's time, or
## recover_mult times it after a sprint thrust.
static func recover_seconds(tool_id: String, q: float, sprint: bool) -> float:
	var s := Hunting.swing_seconds(tool_id, q)
	if sprint:
		s *= float(sprint_cfg().get("recover_mult", 1.0))
	return s


## A thrust (or, with any other tool or bare hands, a strike) from player
## `pid` along `dir` with the held tool.
static func thrust(a: GameAuthority, pid: int, dir: Vector3) -> Dictionary:
	var ht := a.held_tool(pid)
	var tool_id: String = ht[0]
	var q: float = ht[1]
	if not can_strike_line(tool_id):
		return a._fail(pid, "")
	var busy := Hands.busy_reason(a, pid, tool_id)   # a spear takes both hands
	if busy != "":
		return a._fail(pid, busy)
	var swing := Hunting.swing_seconds(tool_id, q)
	if not a._rate_ok(pid, swing):
		return {"ok": false, "reason": "rate"}
	var action := "thrust" if can_thrust(tool_id) else "blow"
	var sprint := sprinting(a, pid, tool_id)
	var recover := recover_seconds(tool_id, q, sprint)
	if recover > swing:
		# The longer recovery: the next swing of any kind waits the extra time.
		a.players[pid]["last_swing"] = int(a.players[pid]["last_swing"]) + int((recover - swing) * 1000.0)
	var eye := a._eye(pid)
	var f := find(a.world, a.entities, eye, dir, tool_id)
	var res: Dictionary
	# PvP (Kyle, 2026-12-28): another player nearer on the line than any animal takes the blow.
	var stop_d := float(f["distance"]) if not f.is_empty() else ground_stop(a.world, eye, dir, tool_id)
	var pf := Pvp.find(a, pid, eye, dir, stop_d)
	var person_stop := float(pf["distance"]) if not pf.is_empty() else stop_d
	var nf := SettlementRaids.find_on_ray(a.world, a.entities, eye, dir, person_stop, float(Hunting.cfg().get("thrust_aim_m", 0.3)))
	if not nf.is_empty():
		var nmult := float(sprint_cfg().get("damage_mult", 1.0)) if sprint else 1.0
		var pid_e: int = nf["id"]
		res = SettlementRaids.land_strike(a, pid, pid_e, a.entities.get_entity(pid_e), tool_id, q, nmult)
		res["position"] = nf["at"]
	elif not pf.is_empty():
		var pmult := float(sprint_cfg().get("damage_mult", 1.0)) if sprint else 1.0
		res = {"ok": true, "action": "strike"}
		Pvp.hit(a, pid, int(pf["pid"]), Hunting.damage(tool_id, "strike", q) * pmult * Classes.mult(a, pid, "melee"), res)
		a._wear_held(pid, tool_id, -1, res)
		res["position"] = pf["at"]
	elif f.is_empty():
		res = {"ok": true, "missed": true, "position": eye + dir.normalized() * reach_m(tool_id)}
	else:
		var id: int = f["id"]
		var mult := float(sprint_cfg().get("damage_mult", 1.0)) if sprint else 1.0
		res = Hunting.land_strike(a, pid, id, a.entities.get_entity(id), tool_id, q, mult)
		res["position"] = f["at"]
	res["action"] = action
	res["recover_s"] = recover
	if sprint:
		res["sprint"] = true
	return res
