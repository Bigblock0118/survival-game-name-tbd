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


## Whether the held tool thrusts (its strike names a reach_m).
static func can_thrust(tool_id: String) -> bool:
	if tool_id == "" or tool_id == ToolDefs.HAND:
		return false
	return Hunting.strike_data(tool_id).has("reach_m")


## How far a thrust reaches, metres from the eye.
static func reach_m(tool_id: String) -> float:
	return float(Hunting.strike_data(tool_id).get("reach_m", ToolDefs.REACH))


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
	for e: Dictionary in em.near(eye + d * (rng * 0.5), rng * 0.5 + 2.0 + slack, "animal"):
		var hit = Animals.aabb_of(e).grow(slack).intersects_ray(eye, d)
		if hit == null:
			continue
		var dist := (hit as Vector3).distance_to(eye)
		if dist < best_d:
			best_d = dist
			best = {"id": int(e["id"]), "at": hit, "distance": dist}
	return best


## A thrust from player `pid` along `dir` with the held tool.
static func thrust(a: GameAuthority, pid: int, dir: Vector3) -> Dictionary:
	var ht := a.held_tool(pid)
	var tool_id: String = ht[0]
	var q: float = ht[1]
	if not can_thrust(tool_id):
		return a._fail(pid, "")
	var busy := Hands.busy_reason(a, pid, tool_id)   # a spear takes both hands
	if busy != "":
		return a._fail(pid, busy)
	if not a._rate_ok(pid, Hunting.swing_seconds(tool_id, q)):
		return {"ok": false, "reason": "rate"}
	var eye := a._eye(pid)
	var f := find(a.world, a.entities, eye, dir, tool_id)
	if f.is_empty():
		return {"ok": true, "action": "thrust", "missed": true, "position": eye + dir.normalized() * reach_m(tool_id)}
	var id: int = f["id"]
	var res := Hunting.land_strike(a, pid, id, a.entities.get_entity(id), tool_id, q)
	res["action"] = "thrust"
	res["position"] = f["at"]
	return res
