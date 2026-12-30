class_name PoundingVoxels
extends RefCounted
## Threshing floors and crushing stones (Pounding) in the blocky voxel style:
## a rawhide or reed mat spread flat (nothing on bare ground), or a flat
## pecked sandstone slab, with what lies on it as small heaps: unthreshed
## ears as a sheaf of stalks, straw as a loose flat pile, grain, chaff,
## bone meal, grit, gravel and ore as mounds in their own colours. Each look
## is built once from VoxelShapes and shared. Look only.

const CELL := 0.03
const FLOOR_X := 0.5     # half width across (x before turning)
const FLOOR_Z := 0.4
const STONE_X := 0.3
const STONE_Z := 0.24
const STONE_H := 0.12
const QUERN_X := 0.4
const QUERN_Z := 0.22
const QUERN_H := 0.15
const MAX_HEAPS := 4

const HIDE := [Color8(150, 112, 72), Color8(138, 102, 64), Color8(162, 122, 80), Color8(128, 94, 60)]
const MAT := [Color8(150, 140, 86), Color8(132, 124, 74), Color8(164, 152, 96)]
const SAND := [Color8(184, 158, 118), Color8(170, 144, 106), Color8(196, 170, 128), Color8(160, 136, 100)]
const SAND_PECKED := [Color8(150, 128, 94), Color8(204, 180, 140)]
const GRANITE := [Color8(150, 144, 140), Color8(136, 130, 126), Color8(164, 156, 150), Color8(118, 112, 110)]
const GRANITE_PECKED := [Color8(112, 106, 106), Color8(184, 176, 168)]
const BASALT := [Color8(78, 78, 84), Color8(66, 66, 72), Color8(90, 90, 96), Color8(56, 56, 62)]
const BASALT_PECKED := [Color8(52, 52, 58), Color8(104, 104, 110)]
const STALK := [Color8(176, 150, 82), Color8(156, 132, 70)]


## Where each heap sits on a floor or stone (before turning), by slot.
const SLOTS_FLOOR := [Vector3(-0.18, 0, -0.1), Vector3(0.2, 0, 0.12), Vector3(0.22, 0, -0.18), Vector3(-0.22, 0, 0.18)]
const SLOTS_QUERN := [Vector3(-0.18, 0, 0.0), Vector3(0.0, 0, 0.0), Vector3(0.18, 0, 0.0), Vector3(0.0, 0, 0.08)]
const SLOTS_STONE := [Vector3(-0.08, 0, 0.0), Vector3(0.12, 0, 0.06), Vector3(0.12, 0, -0.1), Vector3(-0.12, 0, 0.12)]


## The same while something is worked place by place (StationMarks): what is
## finished lies clear of the places.
const SLOTS_WORK := {
	Pounding.FLOOR: [Vector3(0.33, 0, -0.22), Vector3(0.34, 0, 0.03), Vector3(0.32, 0, 0.26), Vector3(0.1, 0, 0.31)],
	Pounding.QUERN: [Vector3(0.18, 0, 0.1), Vector3(-0.02, 0, 0.1), Vector3(-0.22, 0, 0.1), Vector3(0.28, 0, 0.1)],
	Pounding.STONE: [Vector3(0.17, 0, -0.1), Vector3(0.18, 0, 0.09), Vector3(0.03, 0, -0.14), Vector3(0.07, 0, 0.17)],
}


static func turned(e: Dictionary) -> bool:
	return absi(roundi(float(e.get("yaw", 0.0)) / (PI * 0.5))) % 2 == 1


static func aabb(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	var floor := str(e.get("kind", "")) == Pounding.FLOOR
	var quern := str(e.get("kind", "")) == Pounding.QUERN
	var hx := FLOOR_X if floor else (QUERN_X if quern else STONE_X)
	var hz := FLOOR_Z if floor else (QUERN_Z if quern else STONE_Z)
	if turned(e):
		var t := hx
		hx = hz
		hz = t
	return AABB(p - Vector3(hx, 0, hz), Vector3(2.0 * hx, 0.22 if floor else (QUERN_H if quern else STONE_H) + 0.12, 2.0 * hz))


## A heap's size step (1 to 4) from how many portions it holds.
static func size_step(count: int) -> int:
	if count >= 12:
		return 4
	if count >= 6:
		return 3
	if count >= 3:
		return 2
	return 1


## The look key of a place: kind, base, turned, and each heap's item and size.
static func look_key(e: Dictionary) -> String:
	var base: Dictionary = e["stack"]
	var parts := [str(e["kind"]), str(base.get("item", "")), str(turned(e)), Pounding.stone_material(base)]
	for h: Array in _heaps(e):
		parts.append("%s:%d" % h)
	return "pounding." + ("w." if StationMarks.slot(e) >= 0 else "") + ",".join(parts)


## What lies on it in heaps, [item, size]: all but what is worked place by
## place, which StationMarks draws; smaller heaps on the stones then.
static func _heaps(e: Dictionary) -> Array:
	var skip := StationMarks.slot(e)
	var most := 2 if skip >= 0 and str(e["kind"]) != Pounding.FLOOR else 4
	var out := []
	var heap: Array = e["heap"]
	for i in heap.size():
		if i != skip and out.size() < MAX_HEAPS:
			out.append([str(heap[i]["item"]), mini(most, size_step(int(heap[i]["count"])))])
	return out


static func mesh(e: Dictionary) -> Mesh:
	return VoxelShapes.cached(look_key(e), _build.bind(str(e["kind"]), str((e["stack"] as Dictionary).get("item", "")), turned(e), _heaps(e), Pounding.stone_material(e["stack"]), StationMarks.slot(e) >= 0))


static func _build(kind: String, base: String, turn: bool, heaps: Array, rock := "sandstone", working := false) -> Mesh:
	var g := VoxelShapes.new(CELL)
	var floor := kind == Pounding.FLOOR
	var top := 0.0
	if floor:
		if base != "":
			var col := MAT if base == "woven_mat" else HIDE
			# A hide: a rough oval, ragged at the edge; a mat: a neat oblong.
			for x in range(-int(FLOOR_X / CELL), int(FLOOR_X / CELL)):
				for z in range(-int(FLOOR_Z / CELL), int(FLOOR_Z / CELL)):
					var p := Vector2((x + 0.5) * CELL / FLOOR_X, (z + 0.5) * CELL / FLOOR_Z)
					var rag := 0.86 + 0.14 * float(absi((x * 7 + z * 13) % 5)) / 4.0
					if base == "woven_mat" or p.length() <= rag:
						g.put(_turn(Vector3i(x, 0, z), turn), col)
			top = CELL
	elif kind == Pounding.QUERN:
		# A long bedstone with a shallow dish worn into its top.
		var qx := int(QUERN_X / CELL)
		var qz := int(QUERN_Z / CELL)
		var qh := int(QUERN_H / CELL)
		for x in range(-qx, qx):
			for z in range(-qz, qz):
				if absi(x) >= qx - 1 and absi(z) >= qz - 1:
					continue
				var dish := absi(x) < qx - 4 and absi(z) < qz - 2
				for y in (qh - 1 if dish else qh):
					var col: Variant = {"granite": GRANITE, "basalt": BASALT}.get(rock, SAND)
					if y == qh - 2 and dish:
						col = {"granite": GRANITE_PECKED, "basalt": BASALT_PECKED}.get(rock, SAND_PECKED)
					g.put(_turn(Vector3i(x, y, z), turn), col)
		top = QUERN_H - CELL
	else:
		for x in range(-int(STONE_X / CELL), int(STONE_X / CELL)):
			for z in range(-int(STONE_Z / CELL), int(STONE_Z / CELL)):
				var corner := absi(x) >= int(STONE_X / CELL) - 1 and absi(z) >= int(STONE_Z / CELL) - 1
				if corner:
					continue
				var h := int(STONE_H / CELL)
				for y in h:
					var col: Variant = {"granite": GRANITE, "basalt": BASALT}.get(rock, SAND)
					if y == h - 1 and absi(x) < int(STONE_X / CELL) - 1 and absi(z) < int(STONE_Z / CELL) - 1:
						col = {"granite": GRANITE_PECKED, "basalt": BASALT_PECKED}.get(rock, SAND_PECKED)
					g.put(_turn(Vector3i(x, y, z), turn), col)
		top = STONE_H
	var slots: Array = SLOTS_FLOOR if floor else (SLOTS_QUERN if kind == Pounding.QUERN else SLOTS_STONE)
	if working:
		slots = SLOTS_WORK[kind]
	for i in heaps.size():
		var item := str(heaps[i][0])
		var step := int(heaps[i][1])
		var c: Vector3 = slots[i]
		c.y = top
		if turn:
			c = Vector3(c.z, c.y, -c.x)
		_heap(g, item, step, c, turn)
	return g.mesh()


static func _turn(k: Vector3i, turn: bool) -> Vector3i:
	return Vector3i(k.z, k.y, -k.x - 1) if turn else k


## The look colour of an item, as a few shades.
static func shades(item: String) -> Array:
	var c: Array = (GameData.item(item).get("look", {}) as Dictionary).get("color", [0.6, 0.55, 0.45])
	# A little darker than the item's look colour, so heaps read against the
	# hide or stone in the placed-piece shading (as StoreVoxels' meal does).
	var base := Color(float(c[0]), float(c[1]), float(c[2])).darkened(0.22)
	return [base, base.darkened(0.14), base.lightened(0.08)]


static func _heap(g: VoxelShapes, item: String, step: int, c: Vector3, turn: bool) -> void:
	var r := 0.05 + 0.03 * step
	var shape := str((GameData.item(item).get("look", {}) as Dictionary).get("shape", "pile"))
	if item.ends_with("_ears"):
		# A sheaf laid flat: stalks one way, the heads bunched at one end.
		var along := Vector3(0, 0, 1) if turn else Vector3(1, 0, 0)
		var side := Vector3(1, 0, 0) if turn else Vector3(0, 0, 1)
		var n := 2 + step
		for s in n:
			var off := side * (float(s) - float(n - 1) * 0.5) * CELL
			var y := c.y + (CELL if s % 2 == 1 else 0.0)
			g.box(c + off - along * 0.16 + Vector3(0, y - c.y, 0), c + off + along * 0.06 + Vector3(0, y - c.y + CELL, 0), STALK)
			g.box(c + off + along * 0.06 + Vector3(0, y - c.y, 0), c + off + along * 0.15 + Vector3(0, y - c.y + CELL * 1.5, 0), shades(item))
		return
	if shape == "bundle":
		# Straw: a loose, flat pile.
		g.ball(c + Vector3(0, CELL * 0.5, 0), r * 1.25, shades(item), Vector3(1.0, 0.32, 0.8))
		return
	g.ball(c + Vector3(0, CELL * 0.5, 0), r, shades(item), Vector3(1.0, 0.5, 1.0))
