class_name GroundSpots
extends RefCounted
## Setting things down on the ground on purpose, and keeping them there
## (asked for by Block, 2026-12-20: "being able to place/store items on the
## ground"; he chose aimed, tidy spots where piles grow, on a card).
##
## Q (or dragging out of the inventory) sets the held item down where you
## aim, within reach. The top of every block has 4 spots, one per 0.5 m cell
## (the game's cell grid). Like things set on the same spot join one pile, up
## to `pile_stacks` inventory stacks, and the pile is drawn growing
## (EntityViews._pile_xfs). A different thing takes another spot of the same
## block. Long or wide things take 2 spots in a line, or the whole block top,
## lying along the way you face (`footprint`, from data/ground_spots.json,
## which tools/ground/write_ground_spots.gd measures from the ground models).
## E on a pile takes one; Hold E takes as much of it as fits (GameAuthority._pickup).
##
## A pile is an ordinary item entity (so pickup, settling, spoilage and
## curing work as before) with two more keys: "spot" (true) and "yaw" (the
## way it was set down, a multiple of 90 degrees). Items dropped by other
## systems (a felled tree's sticks, butchery) still lie loose, each taking
## the spot it lies in.

const FILE := "res://data/ground_spots.json"
const META := "survival_ground_spots"
## Size of one spot: a quarter of a block top, one cell.
const SPOT := 0.5
## A model side longer than this takes 2 spots (tools/ground/write_ground_spots.gd).
const LONG_M := 0.75
## How far above or below a pile still counts as the same spot (half a cell).
const SAME_Y := 0.25
## Entity keys that are not part of the item's stack (GameAuthority.entity_stack, Curing).
const ENTITY_KEYS := ["type", "pos", "id", "spot", "yaw"]


## Most layers a pile on the ground is drawn in (EntityViews._pile_xfs).
const PILE_LAYERS := 3
## How far up each layer of a pile lies, a share of one thing's height.
const PILE_RISE := 0.8


## The settings of data/ground_spots.json (footprints, boxes for ItemPick).
static func config() -> Dictionary:
	return _cfg()


static func _cfg() -> Dictionary:
	if not Engine.has_meta(META):
		var f := FileAccess.get_file_as_string(FILE)
		var parsed = JSON.parse_string(f) if f != "" else null
		Engine.set_meta(META, parsed if parsed is Dictionary else {})
	return Engine.get_meta(META)


## How many inventory stacks of a thing one pile holds.
static func pile_stacks() -> int:
	return maxi(1, int(_cfg().get("pile_stacks", 4)))


## Most copies of a thing drawn in one pile (the rest are under them).
static func max_shown() -> int:
	return maxi(1, int(_cfg().get("max_shown", 24)))


## The most of `item_id` one pile holds.
static func cap(item_id: String) -> int:
	return Inventory.stack_limit(item_id) * pile_stacks()


## Spots an item takes: x across, y along the way it was set down.
static func footprint(item_id: String) -> Vector2i:
	var fp = (_cfg().get("footprints", {}) as Dictionary).get(item_id, null)
	if fp is Array and (fp as Array).size() == 2:
		return Vector2i(clampi(int(fp[0]), 1, 2), clampi(int(fp[1]), 1, 2))
	return Vector2i(1, 1)


## The footprint for a ground model `size_a` by `size_b` metres across the
## ground: each side longer than LONG_M takes 2 spots, the longer side along.
static func rule(size_a: float, size_b: float) -> Vector2i:
	var across := 2 if minf(size_a, size_b) > LONG_M else 1
	var along := 2 if maxf(size_a, size_b) > LONG_M else 1
	return Vector2i(across, along)


## The spot (cell column) a point lies in.
static func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / SPOT), floori(p.z / SPOT))


## The yaw something set down from `from` towards `at` lies at: the way the
## setter faced, to the nearest 90 degrees (0 = along +z).
static func facing_yaw(from: Vector3, at: Vector3) -> float:
	var d := at - from
	if Vector2(d.x, d.z).length() < 0.01:
		return 0.0
	return snappedf(atan2(d.x, d.z), PI * 0.5)


static func along_x(yaw: float) -> bool:
	return absf(sin(yaw)) > 0.5


## The spots a thing with footprint `fp` takes when set down on spot `c`
## lying at `yaw`. A side of 2 spots keeps to its block (the aimed half).
static func cells_for(c: Vector2i, fp: Vector2i, yaw: float) -> Array[Vector2i]:
	var size := Vector2i(fp.y, fp.x) if along_x(yaw) else Vector2i(fp.x, fp.y)
	var start := Vector2i(c.x - posmod(c.x, 2) if size.x == 2 else c.x, c.y - posmod(c.y, 2) if size.y == 2 else c.y)
	var out: Array[Vector2i] = []
	for dz in size.y:
		for dx in size.x:
			out.append(start + Vector2i(dx, dz))
	return out


## The spots a ground item takes (a loose one: the spot it lies in).
static func cells_of(e: Dictionary) -> Array[Vector2i]:
	var p: Vector3 = e["pos"]
	if not bool(e.get("spot", false)):
		var one: Array[Vector2i] = [cell_of(p)]
		return one
	var fp := footprint(str(e.get("item", "")))
	var yaw := float(e.get("yaw", 0.0))
	# The centre of a 2-spot side is on a cell edge: nudge into the first cell.
	var size := Vector2i(fp.y, fp.x) if along_x(yaw) else Vector2i(fp.x, fp.y)
	var first := cell_of(p - Vector3((size.x - 1) * SPOT * 0.5, 0.0, (size.y - 1) * SPOT * 0.5))
	return cells_for(first, fp, yaw)


## How many things a row and a column of a pile hold (EntityViews._pile_xfs):
## one thing is `size` (as turned on the ground), its spots `area` across.
## A little overlapped where it is smaller than its spots (a heap, not a shelf).
static func pile_grid(size: Vector3, area: Vector2) -> Vector2i:
	var cols := maxi(1 if size.x > area.x * 0.9 else 2, roundi(area.x / (size.x * 0.85)))
	var rows := maxi(1 if size.z > area.y * 0.9 else 2, roundi(area.y / (size.z * 0.85)))
	return Vector2i(cols, rows)


## How many layers a pile of `count` things of `size` on spots `area` across
## is drawn in (each layer above holds a row and a column fewer).
static func pile_layers(size: Vector3, area: Vector2, count: int) -> int:
	var n := mini(count, max_shown())
	if n <= 1:
		return 1
	var s := Vector3(maxf(size.x, 0.02), maxf(size.y, 0.01), maxf(size.z, 0.02))
	var grid := pile_grid(s, area)
	var left := n
	var layer := 0
	while left > 0 and layer < PILE_LAYERS:
		left -= maxi(1, grid.x - layer) * maxi(1, grid.y - layer)
		layer += 1
	return maxi(1, layer)


## The ground size (x, z metres) of the spots a ground item takes.
static func extent(e: Dictionary) -> Vector2:
	if not bool(e.get("spot", false)):
		return Vector2(SPOT, SPOT)
	var fp := footprint(str(e.get("item", "")))
	if along_x(float(e.get("yaw", 0.0))):
		return Vector2(fp.y, fp.x) * SPOT
	return Vector2(fp.x, fp.y) * SPOT


static func _centre(cells: Array[Vector2i]) -> Vector2:
	var s := Vector2.ZERO
	for c in cells:
		s += (Vector2(c) + Vector2(0.5, 0.5)) * SPOT
	return s / float(cells.size())


## The ground item lying on spot `c` at about height `y`, or -1.
static func occupant(a: GameAuthority, c: Vector2i, y: float) -> int:
	var corner := Vector2(c) * SPOT - Vector2(1.0, 1.0)
	for id in a.entities.item_ids_in_square(corner, SPOT + 2.0):
		var e := a.entities.get_entity(id)
		if e.is_empty() or absf((e["pos"] as Vector3).y - y) > SAME_Y:
			continue
		if c in cells_of(e):
			return id
	return -1


## The ground height on each of `cells`, if they are all level (else NAN).
static func _level_y(a: GameAuthority, cells: Array[Vector2i], from_y: float) -> float:
	var y := NAN
	for c in cells:
		var cy := a.world.ground_height_at((c.x + 0.5) * SPOT, (c.y + 0.5) * SPOT, from_y)
		if is_nan(y):
			y = cy
		elif absf(cy - y) > 0.01:
			return NAN
	return y


## Spots to try for something set down at `at`: the aimed one first, then
## the rest of its block, nearest first.
static func _tries(at: Vector3) -> Array[Vector2i]:
	var c := cell_of(at)
	var base := Vector2i(c.x - posmod(c.x, 2), c.y - posmod(c.y, 2))
	var rest: Array[Vector2i] = []
	for dz in 2:
		for dx in 2:
			var o := base + Vector2i(dx, dz)
			if o != c:
				rest.append(o)
	var p := Vector2(at.x, at.z)
	rest.sort_custom(func(u: Vector2i, v: Vector2i) -> bool:
		return p.distance_squared_to((Vector2(u) + Vector2(0.5, 0.5)) * SPOT) < p.distance_squared_to((Vector2(v) + Vector2(0.5, 0.5)) * SPOT))
	var out: Array[Vector2i] = [c]
	out.append_array(rest)
	return out


## `count` for set_down: everything like the held thing (or like the aimed
## pile) that you carry, not just the held stack (Ctrl+Q; Block, 2026-12-20:
## "bulk placing items should pull from inventory").
const ALL_CARRIED := -2
## Inventory areas Ctrl+Q pulls from: what you carry, not what you wear or
## an open box (Inventory.addresses).
const PULL_AREAS := ["hotbar", "pack", "pouch"]


## Set `count` (-1 = the whole stack, ALL_CARRIED = all like it you carry)
## of the stack at `addr` down at `at` (a point on the ground the player
## aimed at, or just above it), lying the way the player faces: onto a pile
## of the same kind with room, else a free spot of that block. What doesn't
## fit stays in the inventory. The result's "id" is the pile the first of it
## went to. With ALL_CARRIED aimed at a pile of something you carry, that
## pile is topped up whatever you hold.
static func set_down(a: GameAuthority, pid: int, addr: String, count: int, at: Vector3) -> Dictionary:
	var inv := a.inventory(pid)
	var addrs: Array[String] = [addr]
	if count == ALL_CARRIED:
		addrs = _carried_like(a, inv, addr, at)
		count = -1
	if addrs.is_empty() or Inventory.get_slot(inv, addrs[0]) == null:
		return a._fail(pid, "Nothing to drop.")
	var aimed := at
	at = FireClear.off_fire(a, at, a.players[pid]["pos"], SPOT * 0.75)   # aimed at a lit fire: set down beside it, the spot it falls in clear too
	var yaw := facing_yaw(a.players[pid]["pos"], at)
	var placed := 0
	var first := -1
	var left := 0
	for from in addrs:
		var r := _put(a, pid, from, count, at, yaw)
		placed += int(r[0])
		left = int(r[1])
		if first < 0:
			first = int(r[2])
		if left > 0:
			break   # no room for more on that block
	if placed <= 0:
		if at != aimed:
			return a._fail(pid, "Not on the lit fire: set it down clear of the flames.")
		return a._fail(pid, "No room to set it down there.")
	a.inventory_changed.emit(pid)
	var message := "Set down %d; the rest doesn't fit there." % placed if left > 0 else ""
	var dropped := a.entities.get_entity(first)
	if not dropped.is_empty() and Storage.is_placeable(str(dropped.get("item", ""))):
		message = (message + " " if message != "" else "") + "Dropped as an item. For openable storage, pick it up, then use right mouse on clear ground (or Tab: Set it down if worn)."
	if message != "":
		a.feedback.emit(pid, message)
	return {"ok": true, "action": "drop", "id": first, "count": placed, "partial": left > 0}


## The slots Ctrl+Q empties: every carried stack like the aimed pile, if you
## carry any, else like the one at `addr` (that one first).
static func _carried_like(a: GameAuthority, inv: Dictionary, addr: String, at: Vector3) -> Array[String]:
	var out: Array[String] = []
	var c := cell_of(at)
	var y := a.world.ground_height_at((c.x + 0.5) * SPOT, (c.y + 0.5) * SPOT, at.y + 0.3)
	var on := -1 if is_nan(y) else occupant(a, c, y)
	if on >= 0:
		out = like_slots(inv, GameAuthority.entity_stack(a.entities.get_entity(on)))
	if out.is_empty():
		var held = Inventory.get_slot(inv, addr)
		if held != null:
			out = like_slots(inv, held)
			out.erase(addr)
			out.push_front(addr)
	return out


## Every carried slot (PULL_AREAS) holding the same kind of thing as `st`.
static func like_slots(inv: Dictionary, st: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for addr in Inventory.addresses(inv):
		if not Inventory.area_of(addr) in PULL_AREAS:
			continue
		var o = Inventory.get_slot(inv, addr)
		if o != null and Inventory.same_kind(o, st):
			out.append(addr)
	return out


## Set `count` (-1 = all) of the stack at `addr` down: [placed, left, first pile id].
static func _put(a: GameAuthority, pid: int, addr: String, count: int, at: Vector3, yaw: float) -> Array:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null:
		return [0, 0, -1]
	var item := str(st["item"])
	var left := int(st["count"]) if count < 0 else mini(count, int(st["count"]))
	var fp := footprint(item)
	var from_y := at.y + 0.3
	var placed := 0
	var first := -1
	var cap_n := cap(item)
	for c in _tries(at):
		if left <= 0:
			break
		var fit := _fit(a, c, fp, yaw, from_y, st, cap_n)
		if fit.is_empty():
			continue
		var on := int(fit["on"])
		if on >= 0:
			var pe := a.entities.get_entity(on)
			var room := int(fit["room"])
			var n := mini(room, left)
			var piece := Inventory.remove(a.inventory(pid), addr, n)
			Inventory.merge_stack(pe, piece, n)
			a.entities.changed(on)
			left -= n
			placed += n
			if first < 0:
				first = on
			continue
		var k := mini(cap_n, left)
		var piece := Inventory.remove(a.inventory(pid), addr, k)
		var mid := _centre(fit["cells"])
		var id := a._spawn_item(piece, Vector3(mid.x, float(fit["y"]), mid.y))
		var ne := a.entities.get_entity(id)
		ne["spot"] = true
		ne["yaw"] = yaw
		a.entities.changed(id)
		left -= k
		placed += k
		if first < 0:
			first = id
	return [placed, left, first]


## Read-only check shared by Q's target hint and the actual drop.
static func refusal(a: GameAuthority, pid: int, st: Dictionary, at: Vector3) -> String:
	if (a.players[pid]["pos"] as Vector3).distance_to(at) > BodyBuild.reach_m(a, pid) + 0.5:
		return "Too far away."
	var item := str(st["item"])
	var aimed := at
	at = FireClear.off_fire(a, at, a.players[pid]["pos"], SPOT * 0.75)   # as set_down does
	var yaw := facing_yaw(a.players[pid]["pos"], at)
	for c in _tries(at):
		if not _fit(a, c, footprint(item), yaw, at.y + 0.3, st, cap(item)).is_empty():
			return ""
	return "Not on the lit fire: set it down clear of the flames." if at != aimed else "No room to set it down there."


static func _fit(a: GameAuthority, c: Vector2i, fp: Vector2i, yaw: float, from_y: float, st: Dictionary, cap_n: int) -> Dictionary:
	var cells := cells_for(c, fp, yaw)
	var y := _level_y(a, cells, from_y)
	if is_nan(y):
		return {}
	var mid := _centre(cells)
	if not FireClear.fire_under(a.entities, Vector3(mid.x, y, mid.y)).is_empty():
		return {}   # no tidy spot on a lit fire (finding 26)
	var on := occupant(a, c, y)
	if on >= 0:
		var pe := a.entities.get_entity(on)
		var room := cap_n - int(pe.get("count", 1))
		var stack := GameAuthority.entity_stack(pe)
		if room <= 0 or not Inventory.same_kind(stack, st) or not Spoilage.close(stack, st):
			return {}
		return {"on": on, "room": room}
	for oc in cells:
		if oc != c and occupant(a, oc, y) >= 0:
			return {}
	return {"on": -1, "cells": cells, "y": y}
