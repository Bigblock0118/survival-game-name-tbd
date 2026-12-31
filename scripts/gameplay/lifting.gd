class_name Lifting
extends RefCounted
## Carrying a full basket, box or jar in both hands (Block, question 95505
## (a), 2026-12-27; from the Carry On mod): Shift+E at placed storage whose
## container is marked `lift` in data/items.json takes it up whole, with
## what is in it, up to a weight limit. While it is carried you walk slower
## by its weight, can't sprint, climb a ladder, swim or pull a hauler, and
## both hands are busy: tools, E, eating and drinking wait until it is set
## down. Right click sets it down where you aim, or onto a drag sled, sledge
## or boat you aim at (it rides there as cargo); Shift+E sets it down on the
## ground just ahead. Heavier ones still have to be emptied or hauled.
##
## While carried the storage is not an entity: it is kept on the player as
## `players[pid]["lifted"]` (the entity's dictionary without its id and
## place, so a soaking jar's or a pickle's state comes along), saved with the
## player and seen by others in co-op through the player's state. Set down
## it becomes placed storage again (a new entity id, as any pick up and set
## down gives). On a hauler or boat it is kept the same way in the hauler's
## `cargo` list, weighs on the hauler and spoils as placed storage does.
## Dying, a fall that hurts, deep water or a jump (a teleport) set it down
## where you are, so nothing is ever lost.
##
## Settings: data/items.json "carry" "lift" (the weight limit and the
## walking speeds; tuning numbers, question 96003).

const KEY := "lifted"
const CARGO := "cargo"
## Entity keys that are the place, not the thing: dropped when it is lifted.
const PLACE_KEYS := ["id", "pos", "yaw", "hitched", "ox", "moved_m", "snow_kg"]   # packed snow stays behind (ColdStores)


static func cfg() -> Dictionary:
	return GameData.carry_cfg().get("lift", {})


static func max_kg() -> float:
	return float(cfg().get("max_kg", 40.0))


## True when placed storage `e` is a kind that can be lifted whole (its
## container has `lift`); the weight is checked when it is lifted.
static func liftable(e: Dictionary) -> bool:
	if str(e.get("type", "")) != "storage" or not e.has("item") or Storage.is_pit(e):
		return false
	return liftable_item(str((e["item"] as Dictionary).get("item", "")))


static func liftable_item(item_id: String) -> bool:
	return bool(Storage.cdef(item_id).get("lift", false))


## What `pid` carries in both hands (a storage entity without its place), or {}.
static func held(a: GameAuthority, pid: int) -> Dictionary:
	if not a.players.has(pid):
		return {}
	var v = a.players[pid].get(KEY)
	return v if v is Dictionary else {}


static func is_lifting(a: GameAuthority, pid: int) -> bool:
	return not held(a, pid).is_empty()


## Weight of a lifted thing or a piece of cargo: the container and all in it.
static func kg_of(ent: Dictionary) -> float:
	return Inventory.stack_weight(ent.get("item"))


## Weight carried in both hands (0 when nothing).
static func kg(a: GameAuthority, pid: int) -> float:
	var h := held(a, pid)
	return 0.0 if h.is_empty() else kg_of(h)


## Its name in lower case ("plank box").
static func name_of(ent: Dictionary) -> String:
	return ItemDefs.item_name(str((ent.get("item", {}) as Dictionary).get("item", ""))).to_lower()


## "" when both hands are free, else why the work has to wait.
static func hands_full(a: GameAuthority, pid: int) -> String:
	var h := held(a, pid)
	if h.is_empty():
		return ""
	return "Your hands are full with the %s: set it down first (right click, or Shift+E)." % name_of(h)


## Walking speed while carrying: from empty_speed with an empty one down to
## full_speed at the weight limit (1 when nothing is carried).
static func speed_mult(a: GameAuthority, pid: int) -> float:
	var h := held(a, pid)
	if h.is_empty():
		return 1.0
	var c := cfg()
	var share := clampf(kg_of(h) / maxf(1.0, max_kg()), 0.0, 1.0)
	return lerpf(float(c.get("empty_speed", 0.85)), float(c.get("full_speed", 0.6)), share)


## Why `pid` can't lift `e` ("" when they can).
static func lift_refusal(a: GameAuthority, pid: int, e: Dictionary) -> String:
	if not liftable(e):
		return "That can't be lifted whole."
	if is_lifting(a, pid):
		return "Your hands are already full."
	var busy := hands_refusal(a, pid)
	if busy != "":
		return busy
	var w := kg_of(e)
	if w > max_kg():
		return "The %s is too heavy to lift full (%s, at most %s): take some out, or load it on a hauler." % [
			name_of(e), Units.mass(w), Units.mass(max_kg(), 0)]
	return ""


## Why `pid`'s two hands aren't free to take a container up ("" when they
## are), wherever it stands: on the ground or loaded on a hauler.
static func hands_refusal(a: GameAuthority, pid: int) -> String:
	var p: Dictionary = a.players[pid]
	if p.has("hauling"):
		return "Let go of the hauler first (Shift+E)."
	if int(p.get("boat", -1)) >= 0:
		return "Not while you sit in a boat."
	if not Treadwheels.riding(a, pid).is_empty():
		return "Not while you walk the treadwheel."
	if bool(p.get("climbing", false)):
		return "Not while you climb."
	if Hands.offhand(a, pid) != null:
		return "Lifting it takes both hands: put the %s away first (F)." % ItemDefs.item_name(str(Hands.offhand(a, pid)["item"])).to_lower()
	return ""


## Shift+E (request_lift): lift placed storage `id`, or, with `id` -1 while
## carrying, set the carried one down on the ground just ahead.
static func request(a: GameAuthority, pid: int, id: int) -> Dictionary:
	if not a.players.has(pid):
		return {"ok": false}
	if is_lifting(a, pid):
		return set_down_ahead(a, pid)
	var e := a.entities.get_entity(id) if id >= 0 else {}
	if e.is_empty():
		return a._fail(pid, "Aim at a storage basket, plank box or storage jar and press Shift+E to lift it.")
	if not a._in_reach(pid, a._closest_on(pid, EntityManager.aabb_of(e))):
		return a._fail(pid, "Too far away.")
	return lift(a, pid, e)


static func lift(a: GameAuthority, pid: int, e: Dictionary) -> Dictionary:
	var keep := Smithies.hands_off(a, pid, e)
	if not keep.is_empty():
		return keep
	var why := lift_refusal(a, pid, e)
	if why != "":
		return a._fail(pid, why)
	var id := int(e["id"])
	var full := Storage.used(e) > 0
	Ownership.tell_owner(a, e, pid, "lifted your %s%s and carried it off." % [name_of(e), " with what was in it" if full else ""])
	for other in a.players:
		if int(a.players[other].get("open_store", -1)) == id:
			Storage.close(a, other)
	a.players[pid][KEY] = _without_place(e)
	a.entities.remove(id)
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "You lift the %s in both hands (%s). You walk slower and can't sprint, climb or swim with it; right click sets it down where you aim, or onto a sled, sledge or boat." % [
		name_of(e), Units.mass(kg_of(a.players[pid][KEY]))])
	return {"ok": true, "action": "lift", "id": id}


static func _without_place(e: Dictionary) -> Dictionary:
	var out := e.duplicate(true)
	for k in PLACE_KEYS:
		out.erase(k)
	return out


## Right click while carrying (request_lift_down): set it down on the ground
## where you aim, or onto the hauler or boat aimed at.
static func set_down(a: GameAuthority, pid: int, target: Dictionary) -> Dictionary:
	var h := held(a, pid)
	if h.is_empty():
		return a._fail(pid, "You aren't carrying anything in your arms.")
	if target.get("kind", "") == "entity":
		var e := a.entities.get_entity(int(target.get("id", -1)))
		if Haulers.is_hauler(e):
			return load_onto(a, pid, e)
		if str(e.get("type", "")) == "animal" and Husbandry.is_kept(e) and not e.has("village"):
			return Packs.load_onto(a, pid, e)   # onto a pack saddle
		return a._fail(pid, "Set it down on the ground, or onto a sled, sledge, boat or pack saddle.")
	var why := Storage.placement_refusal(a, pid, str(h["item"]["item"]), target)
	if why != "":
		return a._fail(pid, why)
	var mc: Vector3i = target["micro"]
	var c := GameAuthority.micro_center(mc)
	return _put_down(a, pid, Vector3(c.x, (mc.y + 1) * VoxelDefs.MICRO_SIZE, c.z), false)


## Shift+E while carrying: on the ground about a step ahead.
static func set_down_ahead(a: GameAuthority, pid: int) -> Dictionary:
	var t := ahead_target(a, pid)
	if t.is_empty():
		return a._fail(pid, "No ground to set it down on just ahead: aim at the ground and right click.")
	return set_down(a, pid, t)


## A voxel target on the ground about `ahead_m` in front of the player.
static func ahead_target(a: GameAuthority, pid: int) -> Dictionary:
	var p: Dictionary = a.players[pid]
	var pos: Vector3 = p["pos"]
	var yaw := float(p.get("yaw", 0.0))
	var at := pos + Vector3(-sin(yaw), 0.0, -cos(yaw)) * float(cfg().get("ahead_m", 1.0))
	var y := a.world.ground_height_at(at.x, at.z, pos.y + 1.0)
	if not is_finite(y) or absf(y - pos.y) > 1.0:
		return {}
	var mc := Vector3i(floori(at.x / VoxelDefs.MICRO_SIZE), floori((y - 0.01) / VoxelDefs.MICRO_SIZE), floori(at.z / VoxelDefs.MICRO_SIZE))
	return {"kind": "voxel", "normal": Vector3i.UP, "micro": mc}


## Placed storage again at `pos`, from what `pid` carries. `forced`: dropped
## (dying, a fall, water), said differently.
static func _put_down(a: GameAuthority, pid: int, pos: Vector3, forced: bool) -> Dictionary:
	var h: Dictionary = a.players[pid][KEY]
	a.players[pid].erase(KEY)
	var ent := h.duplicate(true)
	ent["type"] = "storage"
	ent["pos"] = pos
	var id := a.entities.add(ent, true)
	a.inventory_changed.emit(pid)
	if not forced:
		a.feedback.emit(pid, "You set the %s down." % name_of(h))
	return {"ok": true, "action": "lift_down", "id": id, "position": pos}


## Set what `pid` carries down at or near `at` whatever is there (dying, a
## fall that hurts, deep water, a teleport): on the ground, beside anything
## placed there if it can, never lost. `why` is told to the player.
static func drop(a: GameAuthority, pid: int, at: Vector3, why := "") -> int:
	if not is_lifting(a, pid):
		return -1
	var spot := spot_near(a, at)
	var nm := name_of(held(a, pid))
	var r := _put_down(a, pid, spot, true)
	if why != "":
		a.feedback.emit(pid, why % nm if "%s" in why else why)
	return int(r["id"])


## Where a container can stand at or near `at`: on the ground, out of the
## water, beside anything placed there if it can.
static func spot_near(a: GameAuthority, at: Vector3) -> Vector3:
	var spot := at
	for i in 9:
		var off := Vector3.ZERO if i == 0 else Vector3(cos(i * 0.785), 0.0, sin(i * 0.785)) * 0.75
		var p := at + off
		p.y = a.world.ground_height_at(p.x, p.z, at.y + 1.0)
		if not is_finite(p.y):
			continue
		if Animals._water_at(a, p + Vector3(0, 0.1, 0)):
			continue
		spot = p
		if Storage.free_spot(a, p):
			break
	return spot if is_finite(spot.y) else at


## The player moved (update_player_position): a jump of 3 m or more (a
## respawn, a load) or deep water sets it down where they were, at the
## water's edge (Block's answer: no swimming with it).
static func follow(a: GameAuthority, pid: int, from: Vector3, to: Vector3) -> void:
	if not is_lifting(a, pid):
		return
	if from.distance_to(to) >= 3.0:
		drop(a, pid, from, "You set the %s down.")
		return
	if Animals._water_at(a, to + Vector3(0, float(cfg().get("wade_m", 0.9)), 0)):
		drop(a, pid, from, "The water is too deep to carry the %s through: you set it down at the edge.")


# --------------------------------------------------------------------------
# Cargo on a hauler or boat
# --------------------------------------------------------------------------

## The containers riding on hauler or boat `e` (entity dictionaries without
## their place), first loaded first.
static func cargo_of(e: Dictionary) -> Array:
	var c = e.get(CARGO)
	return c if c is Array else []


static func cargo_kg(e: Dictionary) -> float:
	var w := 0.0
	for c in cargo_of(e):
		w += kg_of(c)
	return w


## How many lifted containers hauler or boat `e` takes (its haul or boat
## block's "cargo", 1 when it says none).
static func cargo_max(e: Dictionary) -> int:
	var item := str((e.get("item", {}) as Dictionary).get("item", ""))
	if Canoes.is_canoe(e):
		return int(Canoes.cfg(e).get("cargo", 1))
	return int(Haulers.haul_cfg(item).get("cargo", 1))


## Every stack inside the cargo on `e`.
static func cargo_stacks(e: Dictionary) -> Array:
	var out := []
	for c in cargo_of(e):
		for st in (c["item"] as Dictionary).get("contents", []):
			if st != null:
				out.append(st)
	return out


## Every stack inside what `pid` carries in both arms.
static func held_stacks(a: GameAuthority, pid: int) -> Array:
	var h := held(a, pid)
	if h.is_empty():
		return []
	return ((h["item"] as Dictionary).get("contents", []) as Array).filter(func(st: Variant) -> bool: return st != null)


## What is inside what `pid` carries in both arms, as [stack, the rate it
## spoils at in there] (Spoilage.step_players): a sealed jar keeps food as
## well in your arms as set down.
static func held_food(a: GameAuthority, pid: int) -> Array:
	var h := held(a, pid)
	if h.is_empty():
		return []
	var mult := Storage.spoil_mult(h)
	return held_stacks(a, pid).map(func(st: Dictionary) -> Array: return [st, mult])


## Food under vinegar or brine goes on soaking in a jar that is carried in
## both arms (from the curing pass).
static func soak_held(a: GameAuthority, hours: float) -> void:
	for pid in a.players:
		var h := held(a, pid)
		if not h.is_empty() and (Pickling.soak(h, hours) or BrineJars.soak(h, hours)):
			a.inventory_changed.emit(pid)


## Why what `pid` carries can't ride on hauler or boat `e` ("" when it can).
static func load_refusal(a: GameAuthority, pid: int, e: Dictionary) -> String:
	var h := held(a, pid)
	if h.is_empty():
		return "You aren't carrying anything in your arms."
	if not a._in_reach(pid, e["pos"]):
		return "Too far away."
	if cargo_of(e).size() >= cargo_max(e):
		return "The %s has no room for another: it takes %d." % [ItemDefs.item_name(str(e["item"]["item"])).to_lower(), cargo_max(e)]
	if Canoes.is_canoe(e) and Canoes.load_kg(e) + kg_of(h) > Canoes.max_load_kg(e):
		return "The %s would sink too low with it (%s aboard, it takes %s)." % [Canoes.noun(e), Units.mass(Canoes.load_kg(e)), Units.mass(Canoes.max_load_kg(e), 0)]
	return ""


static func load_onto(a: GameAuthority, pid: int, e: Dictionary) -> Dictionary:
	var why := load_refusal(a, pid, e)
	if why != "":
		return a._fail(pid, why)
	var h: Dictionary = a.players[pid][KEY]
	a.players[pid].erase(KEY)
	if not e.has(CARGO):
		e[CARGO] = []
	(e[CARGO] as Array).append(h)
	a.entities.changed(int(e["id"]))
	a.inventory_changed.emit(pid)
	var where := ItemDefs.item_name(str(e["item"]["item"])).to_lower()
	a.feedback.emit(pid, "You set the %s on the %s. Open the %s (E) to lift it off again." % [name_of(h), where, where])
	return {"ok": true, "action": "lift_load", "id": int(e["id"])}


## The open hauler's or boat's "Lift it off" (request_lift_cargo): the last
## container loaded comes back into both hands.
static func lift_cargo(a: GameAuthority, pid: int) -> Dictionary:
	var e := Storage.open_entity(a, pid)
	var r := take_cargo(a, pid, e)
	if r.get("ok", false):
		Storage.close(a, pid)
	return r


## The last container loaded on `e` (a hauler, a boat, a pack animal) into
## both hands.
static func take_cargo(a: GameAuthority, pid: int, e: Dictionary) -> Dictionary:
	if e.is_empty() or cargo_of(e).is_empty():
		return a._fail(pid, "Nothing on it to lift off.")
	if is_lifting(a, pid):
		return a._fail(pid, "Your hands are already full.")
	var busy := hands_refusal(a, pid)
	if busy != "":
		return a._fail(pid, busy)
	var c: Dictionary = (e[CARGO] as Array).pop_back()
	if (e[CARGO] as Array).is_empty():
		e.erase(CARGO)
	a.players[pid][KEY] = c
	a.entities.changed(int(e["id"]))
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "You lift the %s off (%s). Right click sets it down." % [name_of(c), Units.mass(kg_of(c))])
	return {"ok": true, "action": "lift", "cargo": true}


## The hauler panel's line for its cargo, or "".
static func cargo_line(e: Dictionary) -> String:
	var names := PackedStringArray()
	for c in cargo_of(e):
		names.append(name_of(c))
	if names.is_empty():
		return ""
	return "Carrying: %s (%s)" % [", ".join(names), Units.mass(cargo_kg(e))]
