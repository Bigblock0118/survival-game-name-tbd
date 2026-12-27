class_name RopeLadders
extends RefCounted
## Rope ladders (Block, question 1560, 2026-12-21: rope gets haulers,
## pulleys, bridges and ladders). Two laid ropes with stick rungs knotted
## between them, rolled up as an item. Right-click it onto the top of firm
## ground at an edge and it is pegged there and let down over the edge,
## hanging against the face until it reaches the ground below or its length
## runs out. Climbing it is movement only (Climbing, from the player
## controller); E at the top unties it and rolls it up again.
##
## The ladder is an entity {"type": "rope_ladder", "pos": the middle of the
## top edge it hangs from (y = the top of the ground there), "yaw": which way
## it hangs out from the edge (a quarter turn; local +z is away from the
## face), "len": metres it hangs down, "stack": the ladder item, "by": who hung it}.
## Settings: data/survival.json "rope_works" "ladder".

const TYPE := "rope_ladder"
const ITEM := "rope_ladder"


static func cfg() -> Dictionary:
	return (GameData.survival_cfg("rope_works").get("ladder", {}) as Dictionary)


## How far a body's centre can be out from the face and still hold on.
static func grab_out_m() -> float:
	return float(cfg().get("grab_out_m", 0.75))


## Half the width a body can hold on across (the ladder is about 0.45 m wide).
static func grab_side_m() -> float:
	return float(cfg().get("grab_side_m", 0.4))


## Any item with a "ladder" block hangs this way: the rope ladder, and the
## wooden ladder (kind "wood"; Block, 2026-12-27, question 95101 option B).
static func is_ladder_item(item_id: String) -> bool:
	return GameData.has_item(item_id) and GameData.item(item_id).has("ladder")


## True for a ladder of pole rails and pegged rungs, false for a rope one.
static func is_wooden(item_id: String) -> bool:
	return str((GameData.item(item_id).get("ladder", {}) as Dictionary).get("kind", "")) == "wood"


## The item a hung ladder was made from (its stack), "rope_ladder" when unset.
static func item_of(e: Dictionary) -> String:
	var st = e.get("stack")
	return str(st["item"]) if st is Dictionary and st.has("item") else ITEM


## How far a ladder item reaches, in metres.
static func length_of(item_id: String) -> float:
	return float(GameData.item(item_id).get("ladder", {}).get("length_m", cfg().get("length_m", 4.0)))


## The unit direction a ladder hangs out from its face.
static func out_dir(e: Dictionary) -> Vector3:
	var yaw := float(e.get("yaw", 0.0))
	return Vector3(roundf(sin(yaw)), 0.0, roundf(cos(yaw)))


## The ladder's foot (the bottom rung's height, the middle of the ladder).
static func foot(e: Dictionary) -> Vector3:
	return (e["pos"] as Vector3) - Vector3(0, float(e.get("len", 0.0)), 0)


## The aiming and reach box: a thin slab against the face, top to bottom.
static func aabb(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	var d := out_dir(e)
	var side := Vector3(absf(d.z), 0.0, absf(d.x))
	var a := p + d * 0.02 - side * 0.25 + Vector3(0, -float(e.get("len", 0.0)), 0)
	var b := p + d * 0.14 + side * 0.25 + Vector3(0, 0.05, 0)
	return AABB(Vector3(minf(a.x, b.x), a.y, minf(a.z, b.z)), (b - a).abs())


## True when a body whose feet are at `feet` can hold on to ladder `e`: in
## front of it (not behind the face), across its width, between a little
## under its foot and its top.
static func holds(e: Dictionary, feet: Vector3) -> bool:
	var p: Vector3 = e["pos"]
	var d := out_dir(e)
	var rel := feet - p
	var out := rel.dot(d)
	var across := absf(rel.dot(Vector3(d.z, 0.0, -d.x)))
	if out <= 0.0 or out > grab_out_m() or across > grab_side_m():
		return false
	return rel.y <= 0.05 and rel.y >= -float(e.get("len", 0.0)) - 0.3


## The ladder a body at `feet` can hold on to, or {}.
static func at(entities: EntityManager, feet: Vector3) -> Dictionary:
	var reach := float(cfg().get("length_m", 4.0)) + 1.5
	for e in entities.near(feet, reach, TYPE):
		if holds(e, feet):
			return e
	return {}


## A cell a ladder can be pegged to or stop at: solid ground, or a carrying
## building piece (a plank, stone or brick block, a floor, stairs; Block,
## 2026-12-27), which are shapes and not solid cells.
static func _firm(world: VoxelWorld, x: int, y: int, z: int) -> bool:
	if world.is_solid_micro(x, y, z):
		return true
	var m := world.get_micro(x, y, z)
	return VoxelDefs.is_shape(m) and VoxelDefs.carries(m)


## Where a ladder right-clicked onto `target` would hang: {ok, pos, yaw, len}
## or {ok: false, why}. `look` is the player's horizontal look direction: the
## ladder goes over the edge they face.
static func plan(world: VoxelWorld, target: Dictionary, look: Vector3, item_id: String, entities: EntityManager = null) -> Dictionary:
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return {"ok": false, "why": "Peg the ladder down on top of the ground at an edge, and let it down over the edge."}
	var mc: Vector3i = target["micro"]
	var m := world.get_micro(mc.x, mc.y, mc.z)
	if not _firm(world, mc.x, mc.y, mc.z) or VoxelDefs.is_loose(m):
		return {"ok": false, "why": "The peg won't hold in loose ground: peg the ladder into firm ground."}
	var dir := Vector3i(0, 0, 1)
	if absf(look.x) > absf(look.z):
		dir = Vector3i(1 if look.x > 0.0 else -1, 0, 0)
	else:
		dir = Vector3i(0, 0, 1 if look.z > 0.0 else -1)
	var col := mc + dir
	if _firm(world, col.x, mc.y, col.z) or _firm(world, col.x, mc.y + 1, col.z):
		return {"ok": false, "why": "There's no edge there to let the ladder down over: face the drop."}
	var top := float(mc.y + 1) * VoxelDefs.MICRO_SIZE
	var most := length_of(item_id)
	var drop := 0.0
	var y := mc.y
	while drop < most:
		if _firm(world, col.x, y, col.z):
			break
		drop += VoxelDefs.MICRO_SIZE
		y -= 1
	drop = minf(drop, most)
	if drop < float(cfg().get("min_drop_m", 1.0)) - 0.001:
		return {"ok": false, "why": "It's only a step down here: a ladder needs a drop."}
	var c := GameAuthority.micro_center(mc)
	var edge := Vector3(c.x, top, c.z) + Vector3(dir) * VoxelDefs.MICRO_SIZE * 0.5
	if entities != null and not entities.near(edge, 0.3, TYPE).is_empty():
		return {"ok": false, "why": "A ladder hangs here already."}
	return {"ok": true, "pos": edge, "yaw": atan2(float(dir.x), float(dir.z)), "len": drop}


## Right-click the ladder item onto the top of firm ground at an edge: peg it
## and let it down over the edge.
static func hang(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	# Over the edge the player faces: from their feet toward the spot aimed at
	# (or the way they look, when the aim has no spot).
	var yaw := float(a.players[pid].get("yaw", 0.0))
	var look := Vector3(-sin(yaw), 0.0, -cos(yaw))
	if target.has("position"):
		var to := (target["position"] as Vector3) - (a.players[pid]["pos"] as Vector3)
		if Vector2(to.x, to.z).length() > 0.05:
			look = to
	var p := plan(a.world, target, look, str(st["item"]), a.entities)
	if not p["ok"]:
		return a._fail(pid, str(p["why"]))
	var pos: Vector3 = p["pos"]
	if not a._in_reach(pid, pos):
		return a._fail(pid, "Too far away.")
	var piece := Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	var id := a.entities.add({"type": TYPE, "pos": pos, "yaw": snappedf(float(p["yaw"]), PI / 2.0), "len": float(p["len"]), "stack": piece, "by": pid}, true)
	var short := float(p["len"]) < length_of(str(piece["item"])) - 0.01
	a.feedback.emit(pid, "You peg the ladder down and let it over the edge: it reaches %s%s. Walk into it to climb (W up, S down, Space lets go)." % [
		Units.length(float(p["len"]), 1), " to the ground" if short else ", its whole length"])
	return {"ok": true, "action": "hang_ladder", "id": id, "position": pos}


## E on a ladder: untie it at the top and roll it up. Only from the top: the
## peg and knots are up there.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var feet: Vector3 = a.players[pid]["pos"]
	if not a._in_reach(pid, e["pos"]) or feet.y < (e["pos"] as Vector3).y - 1.0:
		return a._fail(pid, "Untie the ladder at the top, where it's pegged.")
	for q in a.players:
		var ap: Dictionary = a.players[q]
		if int(q) != pid and ap.has("pos") and holds(e, ap["pos"]) and (ap["pos"] as Vector3).y < (e["pos"] as Vector3).y - 0.2:
			return a._fail(pid, "Someone is on the ladder.")
	if a.give_stack(pid, e["stack"]) <= 0:
		return a._fail(pid, "No room to carry the ladder.")
	a.entities.remove(id)
	a.inventory_changed.emit(pid)
	var wood := is_wooden(item_of(e))
	Ownership.tell_owner(a, e, pid, "took up your wooden ladder." if wood else "rolled up your rope ladder.")
	a.feedback.emit(pid, "You pull the pegs and lift the ladder off the edge." if wood else "You pull the peg, haul the ladder up and roll it.")
	return {"ok": true, "action": "take_ladder", "id": id}


## A line for the target box.
static func describe(e: Dictionary) -> String:
	if is_wooden(item_of(e)):
		return "Reaches %s. Two pole rails with rungs pegged through them, pegged at the top." % Units.length(float(e.get("len", 0.0)), 1)
	return "Hangs %s. Two ropes with stick rungs knotted between them, pegged at the top." % Units.length(float(e.get("len", 0.0)), 1)


## Startup check of data/survival.json "rope_works" "ladder" (GameData).
static func validate(db: Dictionary, errors: Array[String]) -> void:
	var c: Dictionary = (db["survival"] as Dictionary).get("rope_works", {}).get("ladder", {})
	for k in ["length_m", "min_drop_m", "rung_m", "climb_mps", "side_mps", "let_go_push_mps", "climb_easy_kg", "climb_heavy_kg", "climb_slowest", "climb_moving_mps", "grab_out_m", "grab_side_m"]:
		if not c.has(k):
			errors.append("survival rope_works ladder: missing '%s'" % k)
		elif float(c[k]) <= 0.0:
			errors.append("survival rope_works ladder: '%s' must be above 0" % k)
	if not (db["items"] as Dictionary).has(ITEM):
		errors.append("items: missing '%s' (RopeLadders)" % ITEM)


static func system_hooks() -> Dictionary:
	return {
		"types": {TYPE: {
			"spot": false,   # hangs from an edge, posts or a beam: takes no spot on the ground (PlacedThings, question 1651)
			"aabb": aabb,
			"interact": interact,
			"take_up": true,
			"hint": LadderHints.fill,
			"mesh": LadderVoxels.mesh_hook,
		}},
		"place_item": [is_ladder_item, hang],
		"rmb_hint": LadderHints.rmb,
	}
