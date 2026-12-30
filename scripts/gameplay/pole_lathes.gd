class_name PoleLathes
extends RefCounted
## The pole lathe (automation slice 5; Block, questions 100807, 101906 and
## 101912, and the card of 2026-12-30 "Build it as planned";
## docs/design/lathes.md): a bench two blocks long with a head and a tail
## poppet, a springy pole over it and a cord from the pole's tip once round
## the work and down to a foot treadle. Put up piece by piece where it will
## stand (data/hand_moves/machines.json), like the anvil it is a surface:
## stock right-clicked onto it is laid between its centres as a workpiece on
## the "lathe" surface (Workpieces.surface_at), where only the turned recipes
## (data/recipes/lathe.json) are made, with a copper chisel, in about 60% of
## the strokes and a little better than by hand (their "lathe" surface
## factor). The workpiece keeps the lathe's id ("lathe") and facing
## ("lathe_yaw": HandMoveModels.place lays it along the axis), and each
## stroke counts up the lathe's "strokes" so its treadle and pole are seen
## to work (PoleLatheViews).
##
## The lathe is an entity {"type": "pole_lathe", "pos": the middle of its
## foot, "yaw" (its axis runs along its local x), "stack": the item,
## "strokes"}.

const TYPE := "pole_lathe"
const ITEM := "pole_lathe"
const SURFACE := "lathe"
const WORK_Y := 1.09     ## the work's foot above the lathe's, just under its centres (tools/items/lathe_art.py WORK_Y 1.12)
const BED_Y := 0.92      ## the bench's top: the box aimed at stops here, so the work above it is aimed at
const HALF_M := 0.95     ## half its length
const HALF_W := 0.3      ## half its width
const ROOM_Y := 2.3      ## how high it stands, pole and all


static func is_kit(item_id: String) -> bool:
	return item_id == ITEM


static func is_lathe(e: Dictionary) -> bool:
	return str(e.get("type", "")) == TYPE


## True when `item_id` is turned on a pole lathe (a recipe for it is made on its surface).
static func turned(item_id: String) -> bool:
	for rid in GameData.recipes_for_input(item_id):
		if (GameData.recipe(rid).get("surfaces", {}) as Dictionary).has(SURFACE):
			return true
	return false


## The way its axis runs, flat.
static func axis(e: Dictionary) -> Vector3:
	var yaw := float(e.get("yaw", 0.0))
	return Vector3(cos(yaw), 0.0, -sin(yaw))


## Where a workpiece lies on this lathe, as Workpieces.surface_at gives it.
static func spot(a: GameAuthority, id: int, e: Dictionary) -> Dictionary:
	if not work_on(a, id).is_empty():
		return {"error": "There's already work on this lathe: turn it, or press E on it to take it back."}
	return {"pos": (e["pos"] as Vector3) + Vector3(0, WORK_Y, 0), "surface": SURFACE, "where": "on the pole lathe", "lathe": id, "lathe_yaw": float(e.get("yaw", 0.0))}


## The workpiece on lathe `id`, or {}.
static func work_on(a: GameAuthority, id: int) -> Dictionary:
	for wp in a.entities.of_type("workpiece"):
		if int(wp.get("lathe", -1)) == id:
			return wp
	return {}


# --- placing -------------------------------------------------------------

## Where a lathe set down at `target` stands: [pos, yaw], or [] when it can't.
## Its axis runs across the way the player looks, so they stand at its front.
static func place_at(a: GameAuthority, pid: int, target: Dictionary) -> Array:
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return []
	var mc: Vector3i = target["micro"]
	var c := GameAuthority.micro_center(mc)
	var pos := Vector3(c.x, float(mc.y + 1) * VoxelDefs.MICRO_SIZE, c.z)
	var look: Vector3 = pos - (a.players[pid]["pos"] as Vector3)
	var yaw := fposmod(roundf((atan2(look.x, look.z) + PI) / (PI * 0.5)) * PI * 0.5, TAU)   # its front (+z) towards the player
	return [pos, yaw]


## Where a lathe set down at `target` would stand, or why it can't
## (Systems.plan_item: where its pieces go up, BuildSites). Read only.
static func plan_at(a: GameAuthority, pid: int, _item: String, target: Dictionary) -> Dictionary:
	var at := place_at(a, pid, target)
	if at.is_empty():
		return Systems.no("Set the lathe down on top of the ground.")
	var why := room_refusal(a, at[0], float(at[1]))
	if why != "":
		return Systems.no(why)
	return {"why": "", "e": {"type": TYPE, "pos": at[0], "yaw": float(at[1])}, "turn": float(at[1])}


## Right-click the lathe onto the top of the ground.
static func set_down(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not is_kit(str(st["item"])):
		return a._fail(pid, "")
	var at := place_at(a, pid, target)
	if at.is_empty():
		return a._fail(pid, "Set the lathe down on top of the ground.")
	var pos: Vector3 = at[0]
	if not a._in_reach(pid, pos):
		return a._fail(pid, "Too far away.")
	var why := room_refusal(a, pos, float(at[1]))
	if why != "":
		return a._fail(pid, why)
	var piece := Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	var id := a.entities.add({"type": TYPE, "pos": pos, "yaw": float(at[1]), "stack": piece, "by": pid, "strokes": 0}, true)
	a.feedback.emit(pid, "You set the pole lathe down. Right-click raw timber, a stick, pole or plank onto it to turn it with a copper chisel.")
	return {"ok": true, "action": "set_pole_lathe", "id": id, "position": pos}


## Why a lathe can't stand at `pos` turned `yaw` ("" when it can).
static func room_refusal(a: GameAuthority, pos: Vector3, yaw: float) -> String:
	var ax := Vector3(cos(yaw), 0.0, -sin(yaw))
	for k in [-0.8, -0.4, 0.0, 0.4, 0.8]:
		var p := pos + ax * float(k)
		for h in [0.25, 0.75, 1.25, 1.75]:
			if a.world.get_micro(floori(p.x * 2.0), floori((pos.y + float(h)) * 2.0), floori(p.z * 2.0)) != VoxelDefs.AIR:
				return "No room for the lathe here: it needs two blocks of clear, level ground."
	if not PlacedThings.is_free(a, pos, HALF_M):   # one list for every placed thing (Block, question 1651)
		return "There's something there already."
	return ""


# --- using ---------------------------------------------------------------

## E on the lathe: the work on it (its pick list), or what it is for.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var wp := work_on(a, id)
	if not wp.is_empty():
		return {"ok": true, "action": "workpiece", "id": int(wp["id"])}
	a.feedback.emit(pid, describe(e))
	return {"ok": true, "action": "inspect"}


## Right-click with stock held: it is laid between the centres to turn.
static func use_on(a: GameAuthority, pid: int, id: int, _e: Dictionary, addr: String, st: Dictionary, _target: Dictionary) -> Dictionary:
	if not turned(str(st["item"])):
		return a._fail(pid, "Only raw timber, sticks, poles and planks are turned on the lathe.")
	return Workpieces.place(a, pid, addr, {"kind": "entity", "id": id, "lay": true})


## Hold E: pick the lathe up, unless work is on it.
static func take(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not a._in_reach(pid, a._closest_on(pid, aabb(e))):
		return a._fail(pid, "Too far away.")
	if not work_on(a, id).is_empty():
		return a._fail(pid, "Take the work off the lathe first (press E on it).")
	var st: Dictionary = e.get("stack", Quality.make_stack(ITEM, 1))
	if a.give_stack(pid, st) <= 0:
		return a._fail(pid, "No room to carry the lathe.")
	a.entities.remove(id)
	Ownership.tell_owner(a, e, pid, "took your pole lathe.")
	a.feedback.emit(pid, "You take the pole lathe down.")
	return {"ok": true, "action": "take_pole_lathe", "id": id}


## A stroke was made on work on a lathe: its treadle and pole are seen to work.
static func stroked(a: GameAuthority, wp: Dictionary) -> void:
	var id := int(wp.get("lathe", -1))
	var e := a.entities.get_entity(id)
	if not is_lathe(e):
		return
	e["strokes"] = int(e.get("strokes", 0)) + 1
	a.entities.changed(id)


## The bench, up to its top: the work lying above it is aimed at on its own.
static func aabb(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	var along := absf(cos(float(e.get("yaw", 0.0)))) > 0.5
	var hx := HALF_M if along else HALF_W
	var hz := HALF_W if along else HALF_M
	return AABB(p - Vector3(hx, 0.0, hz), Vector3(hx * 2.0, BED_Y, hz * 2.0))


## A line for the target box and E.
static func describe(_e: Dictionary) -> String:
	return "A pole lathe: right-click raw timber, a stick, pole or plank onto it, then turn it with a copper chisel. The treadle spins the work and the pole pulls it back."


static func system_hooks() -> Dictionary:
	return {
		"types": {TYPE: {
			"aabb": aabb,
			"interact": interact,
			"use_on": use_on,
			"takes": true,
			"take_up": true,
			"take_step": take,
			"hint": PoleLatheHints.fill,
			"mesh": PoleLatheViews.mesh_for,
			"restyle": PoleLatheViews.restyle,
			"redraw": true,
		}},
		"place_item": [is_kit, set_down],
		"plan_item": plan_at,
		"rmb_hint": PoleLatheHints.rmb_lay,
		"rmb_set_down": PoleLatheHints.rmb_set_down,
		"views": [PoleLatheViews],
	}
