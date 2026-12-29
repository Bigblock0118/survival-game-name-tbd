class_name PotBellows
extends RefCounted
## Paired pot bellows: bronze step 5 (Block, question 3970, 2026-12-24:
## pot bellows in the Bronze Age, the cranked wooden fan with iron).
## Two fired clay pots with leather tied over their mouths and a stick on
## each cover, set down beside a fire or furnace with their pipes to it.
## Holding E works the covers up and down in turn, so the air never stops
## (Block, question 3971: hold E to pump, a steady blast for as long as it is
## held and a moment after). The blast runs hotter than a hand bellows' and
## a shaft furnace smelts faster under it; the hand leather bellows still work,
## only weaker (Block, question 3972).
##
## The bellows are an entity {"type": "pot_bellows", "pos": the middle of
## its block on the ground, "yaw": the way the pipes point (a quarter turn,
## toward the fire), "stack": the item, "lit": a fire burns in front of it}.
## Each pump keeps the fire's "blast_until" (Smelting.blasting) and
## "hot_until" (hot) keep_h ahead. Settings: data/metal.json "pot_bellows".

const TYPE := "pot_bellows"
const ITEM := "pot_bellows"


static func cfg() -> Dictionary:
	return GameData.metal_cfg("pot_bellows")


static func is_kit(item_id: String) -> bool:
	return item_id == ITEM


## True while the fire `f` is blown by pot bellows (hotter than a hand
## bellows' blast). `a` may be null (no blast then).
static func hot(a: GameAuthority, f: Dictionary) -> bool:
	return a != null and a.clock != null and float(f.get("hot_until", 0.0)) > a.clock.hours


## The degrees the pot bellows' blast adds over a hand bellows' blast.
static func hot_c() -> float:
	return float(cfg().get("hot_c", 100.0))


## Multiplier on the time a shaft furnace's charge takes to smelt under it.
static func smelt_mult(a: GameAuthority, f: Dictionary) -> float:
	return float(cfg().get("smelt_mult", 0.75)) if hot(a, f) else 1.0


## Seconds between pumps while E is held (the player paces them).
static func stroke_s() -> float:
	return float(cfg().get("stroke_s", 0.5))


# --- placing -------------------------------------------------------------

## Where the bellows set down at `target` would stand, or why it can't
## (Systems.plan_item). Read only.
static func plan_at(a: GameAuthority, pid: int, _item: String, target: Dictionary) -> Dictionary:
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return Systems.no("Set the pot bellows down on top of the ground beside a fire.")
	var mc: Vector3i = target["micro"]
	var top := float(mc.y + 1) * VoxelDefs.MICRO_SIZE
	var pos := Vector3(float(mc.x >> 1) + 0.5, top, float(mc.z >> 1) + 0.5)
	if not a._in_reach(pid, pos):
		return Systems.no("Too far away.")
	var y0 := floori(top / VoxelDefs.MICRO_SIZE + 0.01)
	for dx in 2:
		for dz in 2:
			if a.world.get_micro((mc.x >> 1) * 2 + dx, y0, (mc.z >> 1) * 2 + dz) != VoxelDefs.AIR:
				return Systems.no("No room for the pot bellows here.")
	if not PlacedThings.is_free(a, pos, float(cfg().get("radius_m", 0.4))):   # one list for every placed thing (Block, question 1651)
		return Systems.no("There's something there already.")
	var yaw := Machines._face_fire(a, pos, pos - (a.players[pid]["pos"] as Vector3))
	if is_nan(yaw):
		return Systems.no("Set the pot bellows down beside a fire or furnace: their pipes blow into the block in front of them.")
	return {"why": "", "e": {"type": TYPE, "pos": pos, "yaw": yaw, "lit": false}, "turn": yaw}


## Right-click the bellows onto the ground beside a fire or furnace.
static func set_down(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not is_kit(str(st["item"])):
		return a._fail(pid, "")
	var p := plan_at(a, pid, str(st["item"]), target)
	if str(p["why"]) != "":
		return a._fail(pid, str(p["why"]))
	var e: Dictionary = p["e"]
	var pos: Vector3 = e["pos"]
	e["stack"] = Inventory.remove(a.inventory(pid), addr, 1)
	e["by"] = pid
	a.inventory_changed.emit(pid)
	var f := Machines.fire_in_front(a, e)
	e["lit"] = _burning(f)
	var id := a.entities.add(e, true)
	a.feedback.emit(pid, "You set the pot bellows down with their pipes to the fire. Hold E to work them: the blast keeps up as long as you pump.")
	return {"ok": true, "action": "set_pot_bellows", "id": id, "position": pos}


static func _burning(f: Dictionary) -> bool:
	return not f.is_empty() and str(f.get("stage", "")) in ["kindling", "fuel", "embers"]


# --- using ---------------------------------------------------------------

## E on the bellows: one pump while a fire burns in front of them; with none
## it says so (hold E picks them up then: TakeUp, take_up_if).
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	return pump(a, pid, id, e)


## One pump: keep the fire in front blasting, hot, keep_h ahead.
static func pump(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not a._in_reach(pid, a._closest_on(pid, aabb(e))):
		return a._fail(pid, "Too far away.")
	var f := Machines.fire_in_front(a, e)
	var lit := _burning(f)
	if lit != bool(e.get("lit", false)):
		e["lit"] = lit
		a.entities.changed(id)
	if not lit:
		return a._fail(pid, "There's nothing burning in front of the pipes to blow on. Hold E to pick the bellows up.")
	if not a._rate_ok(pid, stroke_s() * 0.8):
		return {"ok": false, "reason": "rate"}
	var now := a.clock.hours
	var until := now + float(cfg().get("keep_h", 0.02))
	var first := not hot(a, f)
	f["blast_until"] = maxf(float(f.get("blast_until", 0.0)), until)
	f["hot_until"] = maxf(float(f.get("hot_until", 0.0)), until)
	a.entities.changed(int(f["id"]))
	if first:
		a.feedback.emit(pid, "You work the pot bellows, one cover then the other: the blast roars steady through the pipes and the coals go white.")
	return {"ok": true, "action": "pump_pot_bellows", "id": id, "fire": int(f["id"])}


## Hold E picks the bellows up only while nothing burns in front of them;
## while a fire burns, hold E pumps them (Player, request_hold_e).
static func take_up_if(e: Dictionary) -> bool:
	return not bool(e.get("lit", false))


## One step of hold E with nothing burning: pick the bellows up.
static func take(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not a._in_reach(pid, a._closest_on(pid, aabb(e))):
		return a._fail(pid, "Too far away.")
	if _burning(Machines.fire_in_front(a, e)):
		return a._fail(pid, "Let the fire die down before you take the bellows away.")
	var st: Dictionary = e.get("stack", Quality.make_stack(ITEM, 1))
	if a.give_stack(pid, st) <= 0:
		return a._fail(pid, "No room to carry the pot bellows.")
	a.entities.remove(id)
	Ownership.tell_owner(a, e, pid, "took your pot bellows.")
	a.feedback.emit(pid, "You pick the pot bellows up.")
	return {"ok": true, "action": "take_pot_bellows", "id": id}


## The curing pass: note whether a fire burns in front (the target box and
## hold E read it).
static func step(a: GameAuthority, _id: int, e: Dictionary, _hours: float) -> bool:
	var lit := _burning(Machines.fire_in_front(a, e))
	if lit == bool(e.get("lit", false)):
		return false
	e["lit"] = lit
	return true


static func aabb(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	return AABB(p - Vector3(0.42, 0.0, 0.42), Vector3(0.84, 0.66, 0.84))


static func mesh_hook(_ev: EntityViews, e: Dictionary, _root: Node3D, mi: MeshInstance3D, _mat: StandardMaterial3D) -> Material:
	mi.mesh = VoxelItems.mesh(ITEM) if VoxelItems.has_model(ITEM) else null
	mi.rotation.y = float(e.get("yaw", 0.0))
	return mi.mesh.surface_get_material(0) if mi.mesh != null else null


## A line for the target box.
static func describe(a: GameAuthority, e: Dictionary) -> String:
	if not bool(e.get("lit", false)):
		return "Two clay pots under leather, their pipes to the fire. Nothing burns there yet."
	var f := Machines.fire_in_front(a, e)
	if hot(a, f):
		return "The blast roars through the pipes: the fire burns %s hotter than a hand bellows makes it." % Units.temp_diff(hot_c())
	return "Two clay pots under leather, their pipes to the fire. Hold E to pump a steady blast."


## Startup check of data/metal.json "pot_bellows" (GameData).
static func validate(db: Dictionary, errors: Array[String]) -> void:
	var c: Dictionary = (db.get("metal", {}) as Dictionary).get("pot_bellows", {})
	for k in ["keep_h", "hot_c", "smelt_mult", "stroke_s", "radius_m"]:
		if not c.has(k):
			errors.append("metal.json pot_bellows: missing %s" % k)
	if float(c.get("keep_h", 0.0)) * GameClock.REAL_SECONDS_PER_DAY / 24.0 <= float(c.get("stroke_s", 0.5)):
		errors.append("metal.json pot_bellows: keep_h must outlast one stroke_s, or a steady pump lets the blast lapse")


static func system_hooks() -> Dictionary:
	return {
		"types": {TYPE: {
			"aabb": aabb,
			"interact": interact,
			"take_up": true,
			"take_up_if": take_up_if,
			"take_step": take,
			"hold_e": pump,
			"step": step,
			"hint": PotBellowsHints.fill,
			"mesh": mesh_hook,
			"redraw": true,
		}},
		"place_item": [is_kit, set_down],
		"plan_item": plan_at,
		"rmb_set_down": PotBellowsHints.rmb_set_down,
	}
