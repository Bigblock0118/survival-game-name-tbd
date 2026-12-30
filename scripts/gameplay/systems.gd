class_name Systems
extends RefCounted
## The registry of placed-thing systems (Block, question 1603, 2026-12-21).
##
## The waterwheel mill changed 13 existing script files when it went in: a
## line in the curing `match`, E, right-click, hold E, the box under the
## crosshair, the right-click hint, the entity box, the views and more. Those
## shared lines are where parallel branches conflicted. Now a system that
## owns a kind of placed entity lists its hooks once, in its own file
## (`static func system_hooks() -> Dictionary`), and is named once in
## `_list()` below; each shared dispatcher asks this registry for the types
## it doesn't handle itself.
##
## A new system: write `system_hooks()` in its own helper, add its class to
## `_list()` (in the order its right-click checks should be tried) and stop.
## How, with every hook and its arguments: docs/design/system-registry.md.
##
## Behaviour is the same as the lines it replaced: each dispatcher asks here
## at the place the old lines were, and the types are each system's own, so
## no other check sees them first or later than it used to.
##
## The tables are built once and kept in `Engine` metadata (static vars on a
## class_name script can be re-initialised; see GameData). They hold
## Callables to static functions, never resources.

const META := "systems_registry"


## Every registered system, in the order their item checks run (placing a
## kit, the right-click hint). They sit in the dispatchers where the sluice's
## checks were, which is where the mills' lines were before the registry; the
## sluice comes first so its checks keep their place (question 1650).
static func _list() -> Array:
	return [
		Sluices,
		TinTroughs,
		Pounding,
		Compost,
		Mills,
		DriveTrain,
		Treadwheels,
		Grindstones,
		Machines,
		Chutes,
		JuicePress,
		RopeLadders,
		RopeBridges,
		Hoists,
		PotBellows,
		Anvils,
		PoleLathes,
		TrailMarkers,
		Settlements,
		Bandits,
		Traders,
		AutumnGathering,
		ShellfishFarms,
		Seines,
		Remains,
	]


## The built tables: {"types": {type: hooks}, "systems": [hooks...],
## "views": [view scripts]}.
static func _db() -> Dictionary:
	if Engine.has_meta(META):
		return Engine.get_meta(META)
	var types := {}
	var systems: Array = []
	var views: Array = []
	var colliders: Array = []
	for s in _list():
		var h: Dictionary = s.system_hooks()
		systems.append(h)
		if h.get("colliders") is Callable:
			colliders.append(h["colliders"])
		var tt: Dictionary = h.get("types", {})
		for t in tt:
			assert(not types.has(t), "Systems: type %s registered twice" % t)
			types[t] = tt[t]
		for v in h.get("views", []):
			if not v in views:
				views.append(v)
	var db := {"types": types, "systems": systems, "views": views, "colliders": colliders}
	Engine.set_meta(META, db)
	return db


## The hooks for entity type `t` ({} when no registered system owns it).
static func of(t: String) -> Dictionary:
	return _db()["types"].get(t, {})


## True when a registered system owns entity type `t`.
static func owns(t: String) -> bool:
	return _db()["types"].has(t)


## Every registered entity type.
static func types() -> Array:
	return _db()["types"].keys()


## True when entity type `t` has the boolean hook `key` set ("takes",
## "take_up", "redraw").
static func flag(t: String, key: String) -> bool:
	return bool(of(t).get(key, false))


## The Callable hook `key` for type `t`, or an invalid Callable.
static func hook(t: String, key: String) -> Callable:
	var c = of(t).get(key)
	return c if c is Callable else Callable()


# ---------------------------------------------------------------------------
# Gameplay (authority side)
# ---------------------------------------------------------------------------

## The entity's box for reach and aiming (EntityManager.aabb_of), or an
## empty AABB when no system owns it.
static func aabb_of(e: Dictionary) -> AABB:
	var c := hook(str(e.get("type", "")), "aabb")
	return c.call(e) if c.is_valid() else AABB()


## E on the entity (Interactions.route). {} when no system owns it.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var c := hook(str(e.get("type", "")), "interact")
	return c.call(a, pid, id, e) if c.is_valid() else {}


## One step of hold E on the entity (TakeUp): its own "take_step" hook
## when its E does something else (a clutch's lever), otherwise its E.
static func take_step(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var c := hook(str(e.get("type", "")), "take_step")
	return c.call(a, pid, id, e) if c.is_valid() else interact(a, pid, id, e)


## True when hold E takes the entity up (TakeUp.holds): its own
## "take_up_if" hook when hold E only sometimes picks it up (pot bellows,
## which hold E pumps while a fire burns in front of them), otherwise its
## "take_up" flag.
static func take_up_ok(e: Dictionary) -> bool:
	var t := str(e.get("type", ""))
	if not flag(t, "take_up"):
		return false
	var c := hook(t, "take_up_if")
	return c.call(e) if c.is_valid() else true


## True when holding E works the entity again and again (its "hold_e" hook:
## pot bellows), for the player to pace (Player, request_hold_e).
static func holds_e(e: Dictionary) -> bool:
	return hook(str(e.get("type", "")), "hold_e").is_valid()


## One beat of holding E on the entity (GameAuthority.request_hold_e). {}
## when it has no "hold_e" hook.
static func hold_e(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var c := hook(str(e.get("type", "")), "hold_e")
	return c.call(a, pid, id, e) if c.is_valid() else {}


## The curing pass for one entity (Gathering.cure_entity): true when its
## system stepped it and it changed.
static func step(a: GameAuthority, id: int, e: Dictionary, hours: float) -> bool:
	var c := hook(str(e.get("type", "")), "step")
	return c.call(a, id, e, hours) if c.is_valid() else false


## True when the entity's system has a curing step.
static func steps(t: String) -> bool:
	return hook(t, "step").is_valid()


## A held item right-clicked onto the entity (PlaceUses.route).
## {} when no system owns the type.
static func use_on(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String, st: Dictionary, target: Dictionary) -> Dictionary:
	var c := hook(str(e.get("type", "")), "use_on")
	return c.call(a, pid, id, e, addr, st, target) if c.is_valid() else {}


## The first system whose kit `item` is, set down at `target`
## (PlaceUses.route). {} when none.
static func place_item(a: GameAuthority, pid: int, addr: String, item: String, target: Dictionary) -> Dictionary:
	for h in _db()["systems"]:
		var p = h.get("place_item")
		if p is Array and (p[0] as Callable).call(item):
			return (p[1] as Callable).call(a, pid, addr, target)
	return {}


## True when `item` is the kit of some registered system (RightClick.sends).
static func is_kit(item: String) -> bool:
	for h in _db()["systems"]:
		var p = h.get("place_item")
		if p is Array and (p[0] as Callable).call(item):
			return true
	return false


## Where `item`, a registered system's kit, set down at `target` would stand:
## {"why" ("" when it can), "e" (the entity it would be, without its stack),
## "turn" (how far its model is turned from the way it is drawn at yaw 0), and for
## a waterwheel mill "hub" (where its wheel hangs, in the model's space)}. {}
## when its system has no "plan_item" hook. Read only (BuildSites puts a machine
## up piece by piece where its own system says it can stand).
static func plan_item(a: GameAuthority, pid: int, item: String, target: Dictionary) -> Dictionary:
	for h in _db()["systems"]:
		var p = h.get("place_item")
		if p is Array and (p[0] as Callable).call(item):
			return (h["plan_item"] as Callable).call(a, pid, item, target) if h.has("plan_item") else {}
	return {}


## Has the kit `item` a "plan_item" hook?
static func plans(item: String) -> bool:
	for h in _db()["systems"]:
		var p = h.get("place_item")
		if p is Array and (p[0] as Callable).call(item):
			return h.has("plan_item")
	return false


## A plan that can't be, and the whole sentence why.
static func no(why: String) -> Dictionary:
	return {"why": why}


## True when `item` is the kit of a registered system whose kit needs tall
## grass pulled or cut first (its "clear_grass" key; TallGrass.placing_blocked,
## decided by Kyle, 2026-12-20): the crushing stone, the compost bin.
static func kit_needs_clear_ground(item: String) -> bool:
	for h in _db()["systems"]:
		var p = h.get("place_item")
		if bool(h.get("clear_grass", false)) and p is Array and (p[0] as Callable).call(item):
			return true
	return false


## True when some registered system has a use for `item` right-clicked at
## `target` itself (its "place_on" hook: a rope onto a post ties a bridge),
## not as a kit (RightClick.sends).
static func wants_place_on(a: GameAuthority, item: String, target: Dictionary) -> bool:
	for h in _db()["systems"]:
		var p = h.get("place_on")
		if p is Array and (p[0] as Callable).call(a, item, target):
			return true
	return false


## The first system with a use for `item` right-clicked at `target`
## (PlaceUses.route). {} when none.
static func place_on(a: GameAuthority, pid: int, addr: String, item: String, target: Dictionary) -> Dictionary:
	for h in _db()["systems"]:
		var p = h.get("place_on")
		if p is Array and (p[0] as Callable).call(a, item, target):
			return (p[1] as Callable).call(a, pid, addr, target)
	return {}


## Solid boxes from registered systems near `pos`, added to `out`, for the
## mover (EntityManager.colliders_near; a rope bridge's deck). Read only, so
## clients run it too.
static func add_colliders(entities: EntityManager, pos: Vector3, out: Array) -> void:
	for f in _db()["colliders"]:
		(f as Callable).call(entities, pos, out)


## Seconds between left-click swings at the entity (swing_seconds), or -1.0
## when its system has no left-click work.
static func work_seconds(a: GameAuthority, pid: int, e: Dictionary) -> float:
	var c := hook(str(e.get("type", "")), "work_seconds")
	return float(c.call(a, pid, e)) if c.is_valid() else -1.0


## One left-click swing at the entity (GameAuthority._swing_entity).
## {} when its system has no left-click work.
static func work(a: GameAuthority, pid: int, id: int, e: Dictionary, tool_id: String, q: float) -> Dictionary:
	var c := hook(str(e.get("type", "")), "work")
	return c.call(a, pid, id, e, tool_id, q) if c.is_valid() else {}


# ---------------------------------------------------------------------------
# The box under the crosshair (read only, client side too)
# ---------------------------------------------------------------------------

## Fill the target box for the entity (TargetHints._entity). False when no
## system owns its type.
static func fill_hint(c: HintCtx, e: Dictionary, b: HintBox) -> bool:
	var f := hook(str(e.get("type", "")), "hint")
	if not f.is_valid():
		return false
	f.call(c, e, b)
	return true


## The right-click line from the registered systems, tried in `_list()`
## order (RmbHints.action): null when none answers.
static func rmb_hint(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	for h in _db()["systems"]:
		var f = h.get("rmb_hint")
		if f is Callable:
			var r: Variant = (f as Callable).call(c, t, st, item, name)
			if r != null:
				return r
	return null


## The registered systems' right-click lines for setting their own things
## down (their "rmb_set_down" hook), asked late in RmbHints.action, after the
## lines for things already placed (a crushing stone held at a woodpile
## still says only wood goes there). Null when none answers.
static func rmb_set_down_hint(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	for h in _db()["systems"]:
		var f = h.get("rmb_set_down")
		if f is Callable:
			var r: Variant = (f as Callable).call(c, t, st, item, name)
			if r != null:
				return r
	return null


# ---------------------------------------------------------------------------
# Views (EntityViews)
# ---------------------------------------------------------------------------

## The view helpers EntityViews keeps one of each (scripts with `new()`,
## `process(delta, entities, cam_pos, has_cam)`, `is_empty()`,
## `forget(id)`, `clear()` and a static `prewarm()`), in `_list()` order.
static func view_scripts() -> Array:
	return _db()["views"]


## Build the entity's look under `root` (EntityViews._spawn_node). Returns
## the material for `mi` like the other mesh builders, or null.
static func mesh(ev: EntityViews, e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	var c := hook(str(e.get("type", "")), "mesh")
	return c.call(ev, e, root, mi, mat) if c.is_valid() else null


## A changed entity whose view only needs its moving parts set again (a
## mill's speed): true when that was done and the node can stay.
static func restyle(ev: EntityViews, e: Dictionary) -> bool:
	var c := hook(str(e.get("type", "")), "restyle")
	return bool(c.call(ev, e)) if c.is_valid() else false


# --- right click (RmbTable) ----------------------------------------------


static func rmb_use() -> RmbRow:
	# A registered system's own (a sluice, a threshing floor, a compost bin, a mill's hopper, a machine...).
	return RmbRow.make("system.use",
		func(c: RmbClick) -> bool: return Systems.owns(c.type),
		func(c: RmbClick) -> Dictionary: return Systems.use_on(c.a, c.pid, c.id, c.e, c.addr, c.st, c.target)).at(RmbRow.ANY_ENTITY)


static func rmb_kit() -> RmbRow:
	# A registered system's kit (a sluice, a crushing stone, mills, shafts, machines, the press...).
	return RmbRow.make("system.kit",
		func(c: RmbClick) -> bool: return Systems.is_kit(c.item),
		func(c: RmbClick) -> Dictionary: return Systems.place_item(c.a, c.pid, c.addr, c.item, c.target)).sent()


static func rmb_place_on() -> RmbRow:
	# A registered system's own use for it (ears spread to thresh, a rope onto a post ties a bridge).
	return RmbRow.make("system.place_on",
		func(c: RmbClick) -> bool: return Systems.wants_place_on(c.a, c.item, c.target),
		func(c: RmbClick) -> Dictionary: return Systems.place_on(c.a, c.pid, c.addr, c.item, c.target)).sent()
