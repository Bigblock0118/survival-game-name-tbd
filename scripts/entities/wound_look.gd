class_name WoundLook
extends RefCounted
## How a hit and a bad wound show on an animal (Block, 2026-12-28): it flinches
## when struck, and limps once it is badly hurt (`Wounds.limping`). Read from the
## animal's "hits", "hp" and "hurt_h", which a co-op client already has, so
## nothing new is sent. A blow that is still on its way (a spear in the air, a
## swing that has not arrived) holds the flinch and the cry until it lands.
## Visual only.

const LANDS := "survival_hit_lands"   # EntityManager meta: id -> ms the blow lands


## `id`'s flinch and cry wait `seconds` for the blow to arrive.
static func hold(entities: EntityManager, id: int, seconds: float) -> void:
	var d: Dictionary = entities.get_meta(LANDS) if entities.has_meta(LANDS) else {}
	d[id] = Time.get_ticks_msec() + int(seconds * 1000.0)
	entities.set_meta(LANDS, d)


## The blow arrived (the spear drawn flying got there).
static func release(entities: EntityManager, id: int) -> void:
	if entities.has_meta(LANDS):
		(entities.get_meta(LANDS) as Dictionary).erase(id)


static func held(entities: EntityManager, id: int) -> bool:
	if not entities.has_meta(LANDS):
		return false
	var d: Dictionary = entities.get_meta(LANDS)
	if not d.has(id):
		return false
	if Time.get_ticks_msec() < int(d[id]):
		return true
	d.erase(id)
	return false


## Your own swing or thrust hit: hold the flinch until the tool gets there.
static func on_acted(entities: EntityManager, tool_id: String, method: String, res: Dictionary) -> void:
	if not (method in ["request_swing", "request_thrust"]) or not res.get("hit", false) or not res.has("target"):
		return
	var motion := ActionMotions.pick(tool_id if tool_id != "" else "hands", "swing", str(res.get("action", "")))
	var length := ActionMotions.duration(motion, Hunting.swing_seconds(tool_id, 50.0))
	hold(entities, int(res["target"]), length * ActionMotions.impact(motion))


## Another player's blow, landing `seconds` from now as their body gets there.
static func after(entities: EntityManager, res: Dictionary, seconds: float) -> void:
	if seconds > 0.0 and res.get("hit", false) and res.has("target"):
		hold(entities, int(res["target"]), seconds)


## Which way an animal reels: away from what hurt it (+1 or -1, about its nose).
static func side(e: Dictionary) -> float:
	var from: Vector3 = e.get("threat", e["pos"])
	var yaw := float(e.get("yaw", 0.0))
	var d: Vector3 = from - (e["pos"] as Vector3)
	return 1.0 if d.x * cos(yaw) - d.z * sin(yaw) >= 0.0 else -1.0


## Bring an animal's node up to date (EntityViews, each frame it is drawn).
static func apply(entities: EntityManager, n: Node3D, e: Dictionary) -> void:
	var now := Vector2i(int(e.get("hits", 0)), 1 if Wounds.limping(e) else 0)
	var was: Vector2i = n.get_meta("wound", Vector2i(-1, 0))
	if was == now:
		return
	if held(entities, int(e.get("id", 0))):
		return
	var rig: AnimalRig = null
	for ch in n.get_children():
		if ch is AnimalRig:
			rig = ch
	if rig == null:
		return
	n.set_meta("wound", now)
	if was.x >= 0 and now.x > was.x:
		rig.flinch(side(e))
	rig.limp_leg = -1
	if now.y == 1 and not rig.legs.is_empty():
		rig.limp_leg = int(e.get("id", 0)) % rig.legs.size()
		rig.limp_dip = Animals.size_of(e).y * float(Wounds.cfg().get("limp_dip", 0.09))
