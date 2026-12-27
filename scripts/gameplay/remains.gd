class_name Remains
extends RefCounted
## Your remains where you fell (Block, question 95501, 2026-12-27: "a body
## lying where you fell, with your gear heaped beside it as one pile",
## from the Vintage Story mod Player Corpse; docs/design/remains.md).
##
## Dying leaves one entity, {"type": "remains", "pos", "yaw", "by": the
## player id, "name", "body", "look", "worn": what the body is drawn
## wearing, "gear": the carried stacks, "left_h": the game hour of the death}.
## It is drawn as the player's own body lying on its back with the gear
## heaped at its side (RemainsMeshes), so it shows from a distance, and it
## is aimed at like any placed thing. E takes the next stack that fits, hold E
## takes everything that fits (TakeUp, the registry's `take_up`); the body
## goes with the last of the gear.
##
## The gear lies out in the open: food in it spoils as on the ground and
## things cure as they do lying there. After `remains_fade_days` game days
## (data/survival.json "respawn") the body is gone and what is still in the
## heap is left lying as loose stacks, as dying left them before, so nothing
## piles up in a world.
##
## Anyone may take from it, as with anything on the ground (question 95502
## is open: until it is answered, today's rule stands); the owner is told who
## did (Ownership).

const TYPE := "remains"
## Most stacks drawn in the heap beside the body (the rest are under them).
const SHOWN := 6
## Where the heap lies beside the body, in the body's own frame (it lies
## along -Z from its feet, the heap at its right side, mid-body).
const HEAP_AT := Vector3(0.55, 0.0, -0.8)


## Days until the body is gone and the gear is left lying loose.
static func fade_days() -> float:
	return float(Survival.cfg("respawn").get("remains_fade_days", 30.0))


## Leave player `pid`'s remains at `at`, holding `stacks` (what they carried).
## Returns the new entity's id, or -1 when there was nothing to leave.
static func leave(a: GameAuthority, pid: int, at: Vector3, stacks: Array) -> int:
	var gear: Array = []
	for st in stacks:
		if st != null and int(st.get("count", 1)) > 0:
			gear.append((st as Dictionary).duplicate(true))
	if gear.is_empty():
		return -1
	var p: Dictionary = a.players[pid]
	var pos := at
	if a.world != null:
		pos.y = a.world.ground_height_at(pos.x, pos.z, at.y + 1.0)
	pos = FireClear.off_fire(a, pos)   # never on a lit fire (finding 26)
	var inv := a.inventory(pid)
	var worn := Inventory.worn_ids(inv)
	worn.erase("back")   # what was on the back lies in the heap
	worn["mats"] = Clothing.worn_materials(inv)
	worn["tints"] = PlayerModel.worn_tints(inv)
	var e := {
		"type": TYPE,
		"pos": pos,
		"yaw": float(p.get("yaw", 0.0)),
		"by": pid,
		"name": Ownership.name_of(a, pid),
		"body": str(p.get("body", "male")),
		"look": PlayerLook.of(p),
		"worn": worn,
		"gear": gear,
		"left_h": a.clock.hours if a.clock != null else 0.0,
	}
	return a.entities.add(e, true)


## Everything in the heap, as stacks.
static func gear(e: Dictionary) -> Array:
	return e.get("gear", [])


## How many things lie in the heap, counting each stack's count.
static func count(e: Dictionary) -> int:
	var n := 0
	for st in gear(e):
		n += int(st.get("count", 1))
	return n


## The reach and aiming box: the body and the heap at its side.
static func aabb(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	return AABB(p + Vector3(-1.0, 0.0, -1.0), Vector3(2.0, 0.5, 2.0))


## E: take the next stack that fits, whole or as much of it as fits.
## The body goes with the last of the gear.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	var list := gear(e)
	if list.is_empty():
		a.entities.remove(id)
		return a._fail(pid, "Nothing is left there.")
	for i in list.size():
		var st: Dictionary = list[i]
		var have := int(st.get("count", 1))
		var n := a.give_stack(pid, st)
		if n <= 0:
			continue
		var name := ItemDefs.item_name(str(st["item"])).to_lower()
		if n >= have:
			list.remove_at(i)
		elif Bundles.is_bundle(st):
			Bundles.drop_front(st, n, true)
		else:
			st["count"] = have - n
		var whose := "your" if Ownership.owner_of(e) == pid else "%s's" % str(e.get("name", "someone"))
		Ownership.tell_owner(a, e, pid, "took %d %s from your remains." % [n, name])
		if list.is_empty():
			a.entities.remove(id)
			a.feedback.emit(pid, "You take the last of %s things (%d %s) and leave the body to the earth." % [whose, n, name])
			return {"ok": true, "action": "take_remains", "id": id, "last": true}
		a.entities.changed(id)
		a.feedback.emit(pid, "You take %d %s from %s things. %d left in the heap." % [n, name, whose, count(e)])
		return {"ok": true, "action": "take_remains", "id": id}
	return a._fail(pid, a._room_for(pid, str((list[0] as Dictionary)["item"])))


## The curing pass: the gear lies out in the open, and after fade_days the
## body is gone and the gear is left lying loose. True when it changed.
static func step(a: GameAuthority, id: int, e: Dictionary, hours: float) -> bool:
	var now := a.clock.hours if a.clock != null else 0.0
	if now - float(e.get("left_h", now)) >= fade_days() * 24.0:
		fade(a, id, e)
		return true
	var changed := false
	for st in gear(e):
		var s: Dictionary = st
		if Curing.advance(s, hours, Curing.GROUND):
			changed = true
		s["pos"] = e["pos"]   # Spoilage reads where it lies
		if Spoilage.step_item(a, s, hours, now):
			changed = true
		s.erase("pos")
	if changed:
		a.entities.changed(id)
	return changed


## The body is gone: what is still in the heap is left lying loose round
## where it lay, as dying left things before the remains.
static func fade(a: GameAuthority, id: int, e: Dictionary) -> void:
	var at: Vector3 = e["pos"]
	var k := 0
	for st in gear(e):
		var off := Vector3(cos(k * 1.3) * 0.5, 0.0, sin(k * 1.3) * 0.5)
		var pos := at + off
		if a.world != null:
			pos.y = a.world.ground_height_at(pos.x, pos.z, at.y + 1.0)
		a._spawn_item(st, pos)
		k += 1
	a.entities.remove(id)


## A line for the target box.
static func describe(e: Dictionary) -> String:
	var names: PackedStringArray = []
	for st in gear(e):
		if names.size() >= 4:
			names.append("...")
			break
		names.append(ItemDefs.item_name(str(st["item"])).to_lower())
	return "%d things heaped beside the body: %s." % [count(e), ", ".join(names)]


## What the hint and the view call the remains for player `pid`.
static func title_for(e: Dictionary, pid: int) -> String:
	if Ownership.owner_of(e) == pid:
		return "Your remains"
	return "Remains of %s" % str(e.get("name", "someone"))


## Startup check of data/survival.json "respawn" (GameData).
static func validate(db: Dictionary, errors: Array[String]) -> void:
	var r: Dictionary = (db.get("survival", {}) as Dictionary).get("respawn", {})
	if float(r.get("remains_fade_days", 0.0)) <= 0.0:
		errors.append("survival.json respawn: remains_fade_days must be above 0")


static func system_hooks() -> Dictionary:
	return {
		"types": {TYPE: {
			"aabb": aabb,
			"interact": interact,
			"take_up": true,
			"step": step,
			"hint": RemainsHints.fill,
			"mesh": RemainsMeshes.mesh_hook,
			"redraw": true,
		}},
	}
