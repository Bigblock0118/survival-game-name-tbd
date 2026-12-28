class_name Carts
extends RefCounted
## The ox cart (Block, 2026-12-28: "Bronze, carts: oxen pull them, so roads
## become worth building"; first draft). Design in docs/design/draft-animals.md.
##
## A cart is placed storage and a hauler like the plank sledge, but only an ox
## pulls it (Draft), and it is put together where it stands: its bed is set
## down, then a wheel is right-clicked on at each side. The wheels' stacks are
## kept in the entity's "wheels" and come back whole, one at a time, with
## hold E once it is empty.
##
## It rolls at the ox's full pace on a road (packed trail, gravel path,
## paving, planks), crawls over open ground, worst in mud and wet ground, and
## a step higher than `step_m` stops it. Its numbers are in its item's
## `haul` block: "ox", "ground" and "cart".

const WHEEL := "cart_wheel"

static var _wet := {}   # cart id -> [hour bucket, ground wetness], a cache only


static func cfg(e: Dictionary) -> Dictionary:
	if str(e.get("type", "")) != "storage" or not e.has("item"):
		return {}
	return Haulers.haul_cfg(str((e["item"] as Dictionary).get("item", ""))).get("cart", {})


static func is_cart(e: Dictionary) -> bool:
	return not cfg(e).is_empty()


static func wheels_of(e: Dictionary) -> Array:
	var w = e.get("wheels")
	return w if w is Array else []


static func wheels_max(e: Dictionary) -> int:
	return int(cfg(e).get("wheels", 2))


static func is_whole(e: Dictionary) -> bool:
	return wheels_of(e).size() >= wheels_max(e)


# --------------------------------------------------------------------------
# Wheels on and off
# --------------------------------------------------------------------------

## Does right-clicking `item` at the target put a wheel on a cart?
static func wants(a: GameAuthority, item: String, target: Dictionary) -> bool:
	if item != WHEEL or target.get("kind", "") != "entity":
		return false
	var e := a.entities.get_entity(int(target["id"]))
	return is_cart(e) and not is_whole(e)


static func put_on(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	if not a._in_reach(pid, a._closest_on(pid, EntityManager.aabb_of(e))):
		return a._fail(pid, "Too far away.")
	var st: Dictionary = (Inventory.get_slot(a.inventory(pid), addr) as Dictionary).duplicate(true)
	st["count"] = 1
	Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	var on := wheels_of(e)
	on.append(st)
	e["wheels"] = on
	a.entities.changed(id)
	if is_whole(e):
		a.feedback.emit(pid, "You pin the last wheel on. Lead a yoked ox up to the cart and press Shift+E on it to hitch it.")
	else:
		a.feedback.emit(pid, "You slide the wheel onto the axle and pin it. It needs one more on the other side.")
	return {"ok": true, "action": "put_on", "item": WHEEL, "id": id}


## Why this cart can't be picked up as it stands, or "".
static func take_up_refusal(e: Dictionary) -> String:
	if not is_cart(e) or wheels_of(e).is_empty():
		return ""
	if Storage.used(e) > 0:
		return "Empty the cart before you take its wheels off."
	return "Take its wheels off first (hold E)."


## Hold E takes a wheel off: only from an empty cart with nothing in its shafts.
static func can_take_wheel(e: Dictionary) -> bool:
	return is_cart(e) and not wheels_of(e).is_empty() and Storage.used(e) == 0 \
		and Lifting.cargo_of(e).is_empty() and not e.has("ox")


static func take_wheel(a: GameAuthority, pid: int, e: Dictionary) -> Dictionary:
	var on := wheels_of(e)
	var st: Dictionary = (on[-1] as Dictionary).duplicate(true)
	if a.give_stack(pid, st) <= 0:
		return a._fail(pid, a._room_for(pid, WHEEL))
	on.pop_back()
	if on.is_empty():
		e.erase("wheels")
	a.entities.changed(int(e["id"]))
	a.feedback.emit(pid, "You knock the pin out and take a wheel off.")
	return {"ok": true, "action": "take_up", "item": WHEEL}


# --------------------------------------------------------------------------
# Rolling
# --------------------------------------------------------------------------

## Why nobody can take up this cart's shafts now, or "" (Draft.toggle has
## already looked for an ox).
static func hitch_refusal(e: Dictionary) -> String:
	if not is_cart(e):
		return ""
	if not is_whole(e):
		return "Put both wheels on first: right-click a cart wheel onto it."
	return "A cart is too heavy to pull yourself. Lead a yoked ox up to it, then press Shift+E on it."


## What the ground under the cart is: "road", "mud", "wet", or what
## Haulers.ground_at calls it. Snow, ice and frozen ground come first, as
## they lie on top of a road.
static func ground_at(a: GameAuthority, e: Dictionary) -> String:
	var p: Vector3 = e["pos"]
	var base := Haulers.ground_at(a, p)
	if base in ["snow", "ice"]:
		return base
	var c := cfg(e)
	if Trails.wear_at(a, Vector2i(floori(p.x), floori(p.z))) >= Trails.stage_at("packed"):
		return "road"
	var names := _blocks_under(a, p)
	for n in names:
		if (c.get("road", []) as Array).has(n):
			return "road"
	if base == "frozen":
		return base   # frozen mud carries it
	for n in names:
		if (c.get("mud", []) as Array).has(n):
			return "mud"
	if _wet_at(a, e) >= float(c.get("wet_from", 0.5)):
		return "wet"
	return base


## The block the cart stands in (thin paving) and the one under it.
static func _blocks_under(a: GameAuthority, p: Vector3) -> Array:
	var out := []
	for y: float in [p.y + 0.02, p.y - 0.1]:
		out.append(BlockRegistry.type_name(a.world.ground_block(floori(p.x), floori(y), floori(p.z))).trim_suffix("_half"))
	return out


## How wet the rain has left the ground there (0 to 1), read a few times an
## hour: Weather.ground_wet looks back over six hours.
static func _wet_at(a: GameAuthority, e: Dictionary) -> float:
	if a.clock == null or Climate.is_fixed():
		return 0.0
	var id := int(e.get("id", -1))
	var bucket := floori(a.clock.hours * 6.0)
	var had: Array = _wet.get(id, [])
	if had.is_empty() or int(had[0]) != bucket:
		if _wet.size() > 64:
			_wet.clear()
		had = [bucket, Weather.ground_wet(a.clock.hours, Weather.place(a.world, e["pos"]))]
		_wet[id] = had
	return float(had[1])


## Is the step from `from` to `to` more than its wheels can climb, or drop?
static func too_steep(e: Dictionary, from: Vector3, to: Vector3) -> bool:
	return is_cart(e) and absf(to.y - from.y) > float(cfg(e).get("step_m", 0.6))


# --------------------------------------------------------------------------
# What the target box says
# --------------------------------------------------------------------------

static func describe(e: Dictionary) -> String:
	if not is_cart(e) or is_whole(e):
		return ""
	var n := wheels_of(e).size()
	return "No wheels on yet" if n == 0 else "One wheel on, one to go"


## Its box in the world, turned with it (EntityManager.aabb_of).
static func aabb(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	var yaw := float(e.get("yaw", 0.0))
	var hx := 0.75
	var hz := 0.95
	var ex := absf(cos(yaw)) * hx + absf(sin(yaw)) * hz
	var ez := absf(sin(yaw)) * hx + absf(cos(yaw)) * hz
	return AABB(p - Vector3(ex, 0, ez), Vector3(2.0 * ex, 1.3, 2.0 * ez))
