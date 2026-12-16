class_name Hunting
extends RefCounted
## Hunting (M4.1, first draft; tools decided by Block): strike an animal
## within reach with a club, throwing stick or wooden spear (left click), or
## throw a throwing stick or spear at one further off (right click with
## nothing in reach). A kill leaves a carcass for Butchery. Called through
## GameAuthority. Numbers in data/animals.json "hunting" and the tools'
## strike / throw entries in data/items.json.


static func cfg() -> Dictionary:
	return GameData.animals_cfg("hunting")


static func can_strike(tool_id: String) -> bool:
	return ToolDefs.tool_data(tool_id).has("strike")


static func can_throw(tool_id: String) -> bool:
	return ToolDefs.tool_data(tool_id).has("throw")


## A tool's damage, moved by its quality (quality 100 = full damage).
static func damage(tool_id: String, action: String, q: float) -> float:
	var base := float(ToolDefs.tool_data(tool_id).get(action, {}).get("damage", 0.0))
	var qq := 50.0 if q < 0.0 else q
	var lo := float(cfg()["damage_q_min"])
	return base * (lo + qq / 100.0 * (1.0 - lo))


static func swing_seconds(tool_id: String, q: float) -> float:
	return float(ToolDefs.tool_data(tool_id).get("strike", {}).get("swing", 1.0)) / Quality.tool_speed(q)


## Left click on an animal in reach.
static func strike(a: GameAuthority, pid: int, id: int, e: Dictionary, tool_id: String, q: float) -> Dictionary:
	if not can_strike(tool_id):
		return a._fail(pid, "Strike it with a club, a throwing stick or a spear, or throw one from further off (right click).")
	if not a._rate_ok(pid, swing_seconds(tool_id, q)):
		return {"ok": false, "reason": "rate"}
	var res := {"ok": true, "action": "strike"}
	var dmg := damage(tool_id, "strike", q)
	# A leister's prongs are made for fish.
	if Animals.spec(e["species"]).get("habitat", "") == "water":
		dmg *= float(ToolDefs.tool_data(tool_id)["strike"].get("fish_mult", 1.0))
	_hit(a, pid, id, e, dmg, res)
	a._wear_held(pid, tool_id, -1, res)
	return res


static func _hit(a: GameAuthority, pid: int, id: int, e: Dictionary, dmg: float, res: Dictionary) -> void:
	var nm := Animals.name_of(e).to_lower()
	res["hit"] = true
	if Animals.hurt(a, e, dmg):
		var c := Butchery.make(e)
		a.entities.remove(id)
		res["carcass"] = a.entities.add(c)
		res["killed"] = true
		a.feedback.emit(pid, "You killed the %s. Butcher it with a sharp edge (left click)." % nm)
	else:
		a.entities.changed(id)
		a.feedback.emit(pid, "You hit the %s." % nm)


## Chance that a throw at distance d hits (1 close in, far_chance at range).
static func hit_chance(tool_id: String, d: float, running: bool) -> float:
	var c := cfg()
	var rng := float(ToolDefs.tool_data(tool_id)["throw"]["range_m"])
	var sure := rng * float(c["sure_share"])
	var ch := 1.0
	if d > sure:
		ch = lerpf(1.0, float(c["far_chance"]), clampf((d - sure) / maxf(0.01, rng - sure), 0.0, 1.0))
	if running:
		ch *= float(c["moving_mult"])
	return ch


## Right click with a throwable and nothing in reach: throw it along `dir`.
## `roll` (0..1) is for tests; by default it comes from the game clock.
static func throw(a: GameAuthority, pid: int, dir: Vector3, roll := -1.0) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.held(inv)
	if st == null or not can_throw(st["item"]):
		return a._fail(pid, "")
	var tool_id: String = st["item"]
	var q := float(st.get("q", -1.0))
	if not a._rate_ok(pid, swing_seconds(tool_id, q)):
		return {"ok": false, "reason": "rate"}
	var d := dir.normalized()
	var eye := a._eye(pid)
	var rng := float(ToolDefs.tool_data(tool_id)["throw"]["range_m"])
	var ground := VoxelRaycast.cast(a.world, eye, d, rng)
	var stop := rng
	if ground.get("hit", false):
		stop = float(ground["distance"])
	var target := {}
	var td := stop
	var slack := float(cfg().get("aim_slack_m", 0.25))
	for e in a.entities.typed("animal"):
		var box := Animals.aabb_of(e).grow(slack)
		var hit = box.intersects_ray(eye, d)
		if hit == null:
			continue
		var dist := (hit as Vector3).distance_to(eye)
		if dist < td:
			td = dist
			target = e
	var res := {"ok": true, "action": "throw"}
	var land := eye + d * maxf(0.0, stop - 0.2)
	if not target.is_empty():
		if roll < 0.0:
			roll = WorldGenerator.hash3(int(target["id"]), int(a.clock.hours * 3600.0), pid, 9917)
		if roll < hit_chance(tool_id, td, str(target["state"]) == "flee" or str(target["state"]) == "hunt"):
			land = target["pos"]
			_hit(a, pid, int(target["id"]), target, damage(tool_id, "throw", q), res)
		else:
			res["missed"] = true
			Animals.hurt(a, target, 0.0)
			target["hits"] = int(target["hits"]) - 1
			a.feedback.emit(pid, "You missed the %s." % Animals.name_of(target).to_lower())
	# The thrown tool wears, leaves the hand and lands on the ground.
	a._wear_held(pid, tool_id, -1, res)
	if res.has("broke"):
		return res
	var one := Inventory.remove(inv, Inventory.selected_addr(inv), 1)
	land.y = a.world.ground_height_at(land.x, land.z, land.y + 1.0)
	res["landed"] = a._spawn_item(one, land)
	a.inventory_changed.emit(pid)
	return res
