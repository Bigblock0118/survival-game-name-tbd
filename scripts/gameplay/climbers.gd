class_name Climbers
extends RefCounted
## Animals that run up trees (the red squirrel and the pine marten, picked by
## Kyle, 2026-12-28). Scared near a tree, one runs to the trunk and up it, and
## keeps to the far side of the trunk from whoever is nearest, as squirrels do;
## it comes down once the scare is over. States: "climb" with "tree" (the tree's
## id), "up_m" its height above "foot", the ground at the trunk (WildFliers.foot:
## where it drops when shot). Host only, from Animals.step; numbers in each
## species' "climbs".


static func cfg(species: String) -> Dictionary:
	return Animals.spec(species).get("climbs", {})


static func on_trunk(e: Dictionary) -> bool:
	return str(e.get("state", "")) == "climb"


## Step a climber. True while it is on a tree or running to one.
static func step(a: GameAuthority, e: Dictionary, dt: float) -> bool:
	var c := cfg(e["species"])
	if c.is_empty() or Husbandry.is_kept(e):
		return false
	if on_trunk(e):
		_on_tree(a, e, c, dt)
		return true
	if str(e["state"]) != "flee" or a.clock.hours >= float(e.get("scared_h", 0.0)):
		e.erase("tree")
		return false
	var t := a.entities.get_entity(int(e.get("tree", -1)))
	if t.is_empty() or str(t.get("type", "")) != "tree":
		if a.clock.hours < float(e.get("tree_pick_h", -1.0)):
			return false
		e["tree_pick_h"] = a.clock.hours + WildFliers._s(1.0)
		t = _pick(a, e, c)
		if t.is_empty():
			return false   # no tree near: it runs like other prey
		e["tree"] = int(t["id"])
	var pos: Vector3 = e["pos"]
	var tp: Vector3 = t["pos"]
	if Vector2(tp.x - pos.x, tp.z - pos.z).length() <= _hold(t) + 0.35:
		e["state"] = "climb"
		e["up_m"] = 0.0
		e["foot"] = pos
		return true
	e["goal"] = Vector3(tp.x, pos.y, tp.z)
	if not Animals._move(a, e, float(Animals.spec(e["species"])["run"]), dt):
		e.erase("tree")
		return false
	return true


## How far from the trunk's middle it clings.
static func _hold(t: Dictionary) -> float:
	return float(t.get("radius", 0.2)) + 0.05


## The nearest tree tall enough within look_m that isn't on the threat's side.
static func _pick(a: GameAuthority, e: Dictionary, c: Dictionary) -> Dictionary:
	var pos: Vector3 = e["pos"]
	var threat: Vector3 = e.get("threat", pos)
	var best := {}
	var best_d := INF
	for t in a.entities.near(pos, float(c.get("look_m", 10.0)), "tree"):
		if float(t.get("height", 0.0)) < float(c.get("tree_m", 4.0)):
			continue
		var tp: Vector3 = t["pos"]
		var d := tp.distance_to(pos)
		if tp.distance_to(threat) < d:
			continue   # they would get there first
		if d < best_d:
			best_d = d
			best = t
	return best


static func _on_tree(a: GameAuthority, e: Dictionary, c: Dictionary, dt: float) -> void:
	var t := a.entities.get_entity(int(e.get("tree", -1)))
	if t.is_empty() or str(t.get("type", "")) != "tree":
		_down(a, e)   # felled under it
		return
	var tp: Vector3 = t["pos"]
	var np := Animals._nearest_player(a, e["pos"])
	var watched: bool = np[0] >= 0 and float(np[1]) < float(Animals.spec(e["species"])["flee_m"]) * 1.5
	if watched:
		e["scared_h"] = maxf(float(e.get("scared_h", 0.0)), a.clock.hours + WildFliers._s(float(c.get("wait_s", 10.0))))
	var up := float(e.get("up_m", 0.0))
	var top := minf(float(c.get("up_m", 4.0)), float(t.get("height", 6.0)) * 0.6)
	var going_down := a.clock.hours >= float(e.get("scared_h", 0.0))
	up = move_toward(up, 0.0 if going_down else top, float(c.get("speed", 2.0)) * dt)
	if going_down and up <= 0.0:
		_down(a, e)
		return
	e["up_m"] = up
	# Round to the side of the trunk away from the player.
	var foot: Vector3 = e["foot"]
	var ang := atan2(foot.z - tp.z, foot.x - tp.x)
	if watched:
		var pp: Vector3 = a.players[np[0]]["pos"]
		ang = rotate_toward(ang, atan2(tp.z - pp.z, tp.x - pp.x), 2.5 * dt)
	var r := _hold(t)
	foot = Vector3(tp.x + cos(ang) * r, foot.y, tp.z + sin(ang) * r)
	e["foot"] = foot
	e["pos"] = foot + Vector3(0.0, up, 0.0)
	e["yaw"] = atan2(tp.x - foot.x, tp.z - foot.z)   # facing the bark
	a.entities.moved(int(e["id"]))


## Back on the ground beside the trunk.
static func _down(a: GameAuthority, e: Dictionary) -> void:
	var foot := WildFliers.foot(e)
	var g := a.world.ground_height_at(foot.x, foot.z, foot.y + 1.6)
	e["pos"] = Vector3(foot.x, g, foot.z)
	for k in ["foot", "up_m", "tree", "steer", "prog"]:
		e.erase(k)
	e["state"] = "idle"
	e["goal"] = e["pos"]
	e["until_h"] = a.clock.hours
	a.entities.moved(int(e["id"]))
