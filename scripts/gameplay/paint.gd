class_name Paint
extends RefCounted
## Pigments and painting (M5 leftovers, first draft; ROADMAP "Pigments and
## painting", decided by Block 2026-12-16: ochre and charcoal ground in the
## mortar and mixed with fat). Charcoal is picked out of a cold fire pit with
## E (each burned piece leaves `char_per_kg` of it, data/fire.json); red ochre
## and charcoal grind in the mortar into powder, which a recipe mixes with
## animal fat or tallow into paint. Paint right-clicked onto the face of a
## full solid block paints one mark there (C picks which); the mark is kept in
## that block's per-block data `paint` ({face: [mark, colour]}) and goes with
## the block. Drawn by PaintViews.

## Marks, in the order C cycles them and the paint atlas lays them out.
const MARKS := ["hand", "dots", "lines", "zigzag", "deer", "sun"]
const MARK_NAMES := {"hand": "a hand print", "dots": "rows of dots", "lines": "parallel lines",
	"zigzag": "a zigzag", "deer": "a deer", "sun": "a sun ring"}
## Face index by normal: +x, -x, +y, -y, +z, -z.
const FACES := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]


## The paint block of an item ({"colour": [r, g, b], "name": ...}), or {}.
static func paint_cfg(item_id: String) -> Dictionary:
	return GameData.item(item_id).get("paint", {})


static func is_paint(item_id: String) -> bool:
	return not paint_cfg(item_id).is_empty()


static func face_of(n: Vector3i) -> int:
	return FACES.find(n)


static func mark_index(mark: String) -> int:
	return maxi(0, MARKS.find(mark))


## The next mark after `mark` (C).
static func next_mark(mark: String) -> String:
	return MARKS[(MARKS.find(mark) + 1) % MARKS.size()]


## True when paint right-clicked at this target would paint a block face.
static func wants(a: GameAuthority, item_id: String, target: Dictionary) -> bool:
	return is_paint(item_id) and target.get("kind", "") == "voxel" and face_of(target.get("normal", Vector3i.ZERO)) >= 0


## Why this face can't take paint ("" when it can).
static func why_not(a: GameAuthority, b: Vector3i, n: Vector3i) -> String:
	var m := a.world.get_block(b.x, b.y, b.z)
	if m == VoxelDefs.SUBDIV or not VoxelDefs.solid(m):
		return "Paint takes only on the face of a whole solid block."
	var o := b + n
	var mo := a.world.get_block(o.x, o.y, o.z)
	if mo == VoxelDefs.SUBDIV or VoxelDefs.solid(mo):
		return "That face is covered."
	var tn := BlockRegistry.type_name(m)
	for wet in ["water"]:
		if tn.contains(wet):
			return "Paint won't take there."
	return ""


## Paint one mark on the aimed face with the held paint (target "mark").
static func apply(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null:
		return a._fail(pid, "Nothing to paint with.")
	var item := str(st["item"])
	var mi: Vector3i = target["micro"]
	var b := Vector3i(floori(mi.x / 2.0), floori(mi.y / 2.0), floori(mi.z / 2.0))
	var n: Vector3i = target["normal"]
	if not a._in_reach(pid, Vector3(b) + Vector3(0.5, 0.5, 0.5) + Vector3(n) * 0.5):
		return a._fail(pid, "Too far away to paint.")
	var why := why_not(a, b, n)
	if why != "":
		return a._fail(pid, why)
	var mark := str(target.get("mark", MARKS[0]))
	if not MARKS.has(mark):
		mark = MARKS[0]
	var colour := str(paint_cfg(item).get("name", "red"))
	var cur: Array = a.world.get_block_data(b, "paint")
	var faces: Dictionary = (cur[0] as Dictionary).duplicate() if not cur.is_empty() else {}
	faces[str(face_of(n))] = [mark, colour]
	a.world.set_block_data(b, "paint", faces, a.clock.hours)
	Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "You daub %s in %s paint." % [MARK_NAMES.get(mark, mark), colour])
	return {"ok": true, "action": "paint", "position": Vector3(b) + Vector3(0.5, 0.5, 0.5) + Vector3(n) * 0.5, "mark": mark}


## The marks painted on block b: {face index: [mark, colour]} ({} if none).
static func marks_at(a: GameAuthority, b: Vector3i) -> Dictionary:
	var cur: Array = a.world.get_block_data(b, "paint")
	if cur.is_empty():
		return {}
	var out := {}
	for k in (cur[0] as Dictionary):
		out[int(k)] = cur[0][k]
	return out


## Colour of a paint by its name (from the paint items in data/items.json).
static func colour_of(name: String) -> Color:
	for id in GameData.items():
		var pc: Dictionary = GameData.item(str(id)).get("paint", {})
		if str(pc.get("name", "")) == name:
			var c: Array = pc["colour"]
			return Color(float(c[0]), float(c[1]), float(c[2]))
	return Color(0.6, 0.25, 0.15)


# --- charcoal from a cold fire pit ------------------------------------------

## Whole charcoal pieces waiting in a fire's ashes.
static func charcoal_in(e: Dictionary) -> int:
	return int(floor(float(e.get("char", 0.0)) + 0.0001))


## What burning one piece leaves as charcoal (Fires._burn).
static func char_from(item_id: String) -> float:
	return float(GameData.item(item_id).get("weight", 0.0)) * float(Fires.cfg().get("char_per_kg", 0.0))


## E on a cold fire pit with charcoal in it: pick the pieces out.
static func take_charcoal(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if str(e.get("stage", "")) != "out" or charcoal_in(e) < 1:
		return {}
	var n := charcoal_in(e)
	var got := 0
	for i in n:
		if a.give_stack(pid, Quality.make_stack("charcoal")) == 0:
			break
		got += 1
	if got == 0:
		return a._fail(pid, a._room_for(pid, "charcoal"))
	e["char"] = float(e.get("char", 0.0)) - got
	a.entities.changed(id)
	a.feedback.emit(pid, "You pick %d piece%s of charcoal out of the cold ashes." % [got, "" if got == 1 else "s"])
	return {"ok": true, "action": "take_charcoal", "count": got}
