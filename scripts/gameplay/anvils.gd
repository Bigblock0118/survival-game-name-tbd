class_name Anvils
extends RefCounted
## Anvils, Iron Age step 2 (Block, question 99803 (a), 2026-12-27: a
## dressed stone anvil you place and forge on instead of bare stone ground,
## then an iron anvil on a stump, forged from many blooms, which takes fewer
## blows and gives better quality; docs/roadmap/iron-forge.md).
##
## An anvil is set down on the ground and a workpiece is laid on its top
## (Workpieces.surface_at): the stone anvil is the surface "stone_anvil",
## the iron one "iron_anvil". Iron is worked only on an anvil; copper and
## bronze still work on any stone too (recipes' "surfaces"). On the iron
## anvil a hammering stage takes iron_anvil_blows more of its hits a blow
## (data/metal.json "iron_heat"), and recipes give it a better surface
## quality.
##
## The anvil is an entity {"type": "anvil", "pos": where it stands on the
## ground, "yaw", "stack": the item}.

const TYPE := "anvil"
const ITEMS := {"stone_anvil": "stone_anvil", "iron_anvil": "iron_anvil"}   # item -> surface
const TOP := {"stone_anvil": 0.45, "iron_anvil": 0.65}   # metres from the ground to its face (the models, tools/items/forge_art.py)
const RADIUS := 0.3


static func is_kit(item_id: String) -> bool:
	return ITEMS.has(item_id)


static func is_anvil(e: Dictionary) -> bool:
	return str(e.get("type", "")) == TYPE


static func item_of(e: Dictionary) -> String:
	return str((e.get("stack", {}) as Dictionary).get("item", "stone_anvil"))


static func surface_of(e: Dictionary) -> String:
	return str(ITEMS.get(item_of(e), "stone_anvil"))


## Where a workpiece lies on this anvil, as Workpieces.surface_at gives it.
static func spot(e: Dictionary) -> Dictionary:
	var it := item_of(e)
	return {"pos": (e["pos"] as Vector3) + Vector3(0, float(TOP.get(it, 0.45)), 0), "surface": surface_of(e),
		"where": "on the iron anvil" if it == "iron_anvil" else "on the stone anvil"}


## Extra hits a blow on a hammering stage for a workpiece on an iron anvil
## (question 99803 (a): fewer blows).
static func extra_blows(wp: Dictionary, sg: Dictionary) -> int:
	if str(wp.get("surface", "")) != "iron_anvil" or str(sg.get("tool", "")) != "forge":
		return 0
	return int(GameData.metal_cfg("iron_heat").get("iron_anvil_blows", 1))


# --- placing -------------------------------------------------------------

## Right-click the anvil onto the top of the ground.
static func set_down(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not is_kit(str(st["item"])):
		return a._fail(pid, "")
	var pos := place_at(a, target)
	if is_nan(pos.x):
		return a._fail(pid, "Set the anvil down on top of the ground.")
	if not a._in_reach(pid, pos):
		return a._fail(pid, "Too far away.")
	var mc: Vector3i = target["micro"]
	if a.world.get_micro(mc.x, mc.y + 1, mc.z) != VoxelDefs.AIR or a.world.get_micro(mc.x, mc.y + 2, mc.z) != VoxelDefs.AIR:
		return a._fail(pid, "No room for the anvil here.")
	if not PlacedThings.is_free(a, pos, RADIUS):   # one list for every placed thing (Block, question 1651)
		return a._fail(pid, "There's something there already.")
	var look: Vector3 = pos - (a.players[pid]["pos"] as Vector3)
	var yaw := roundf(atan2(look.x, look.z) / (PI * 0.5)) * PI * 0.5
	var piece := Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	var id := a.entities.add({"type": TYPE, "pos": pos, "yaw": yaw, "stack": piece, "by": pid}, true)
	var what := "iron anvil on its stump" if str(piece["item"]) == "iron_anvil" else "stone anvil"
	a.feedback.emit(pid, "You set the %s down. Lay hot work on its face (right-click) to forge it; keep a forge hearth beside it for iron." % what)
	return {"ok": true, "action": "set_anvil", "id": id, "position": pos}


## Where an anvil set down on this target stands, or a NAN vector.
static func place_at(a: GameAuthority, target: Dictionary) -> Vector3:
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return Vector3(NAN, NAN, NAN)
	var mc: Vector3i = target["micro"]
	var c := GameAuthority.micro_center(mc)
	return Vector3(c.x, float(mc.y + 1) * VoxelDefs.MICRO_SIZE, c.z)


# --- using ---------------------------------------------------------------

## E on the anvil: say what it is for.
static func interact(a: GameAuthority, pid: int, _id: int, e: Dictionary) -> Dictionary:
	a.feedback.emit(pid, describe(e))
	return {"ok": true, "action": "inspect"}


## Right-click with something held: work is laid on the anvil's face
## (Workpieces, its surface from spot()); anything else is refused.
static func use_on(a: GameAuthority, pid: int, id: int, _e: Dictionary, addr: String, st: Dictionary, _target: Dictionary) -> Dictionary:
	var lay := {"kind": "entity", "id": id, "lay": true}
	if Workpieces.wants(str(st["item"]), lay):
		return Workpieces.place(a, pid, addr, lay)
	return a._fail(pid, "Lay work to forge on the anvil; that has nothing to be made on it.")


## Hold E: pick the anvil up, unless work lies on it.
static func take(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not a._in_reach(pid, a._closest_on(pid, aabb(e))):
		return a._fail(pid, "Too far away.")
	if _work_on(a, e):
		return a._fail(pid, "Take the work off the anvil first.")
	var st: Dictionary = e.get("stack", Quality.make_stack(item_of(e), 1))
	if a.give_stack(pid, st) <= 0:
		return a._fail(pid, "No room to carry the anvil.")
	a.entities.remove(id)
	Ownership.tell_owner(a, e, pid, "took your anvil.")
	a.feedback.emit(pid, "You pick the anvil up.")
	return {"ok": true, "action": "take_anvil", "id": id}


static func _work_on(a: GameAuthority, e: Dictionary) -> bool:
	var top: Vector3 = spot(e)["pos"]
	return not a.entities.near(top, RADIUS, "workpiece").is_empty()


static func aabb(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	var h := float(TOP.get(item_of(e), 0.45))
	return AABB(p - Vector3(0.22, 0.0, 0.22), Vector3(0.44, h, 0.44))


static func mesh_hook(_ev: EntityViews, e: Dictionary, _root: Node3D, mi: MeshInstance3D, _mat: StandardMaterial3D) -> Material:
	var it := item_of(e)
	mi.mesh = VoxelItems.mesh(it) if VoxelItems.has_model(it) else null
	mi.rotation.y = float(e.get("yaw", 0.0))
	return mi.mesh.surface_get_material(0) if mi.mesh != null else null


## A line for the target box and E.
static func describe(e: Dictionary) -> String:
	if item_of(e) == "iron_anvil":
		return "An iron anvil on a sawn stump: hot work laid on its face takes fewer blows and comes out better."
	return "A dressed stone anvil: lay hot work on its face to forge it. Iron is worked only on an anvil, beside a blown forge hearth."


static func system_hooks() -> Dictionary:
	return {
		"types": {TYPE: {
			"aabb": aabb,
			"interact": interact,
			"use_on": use_on,
			"takes": true,
			"take_up": true,
			"take_step": take,
			"hint": AnvilHints.fill,
			"mesh": mesh_hook,
			"redraw": true,
		}},
		"place_item": [is_kit, set_down],
		"rmb_hint": AnvilHints.rmb_lay,
		"rmb_set_down": AnvilHints.rmb_set_down,
	}
