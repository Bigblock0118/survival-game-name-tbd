class_name TinTroughs
extends RefCounted
## The tinners' washing trough (Block, 2026-12-28: the old tinners' camp you
## repair; TinCamps, docs/design/tin-camp.md): a long trough of planks on posts
## in a moor stream. It is found choked with gravel and missing boards. E digs
## the gravel out a load at a time, then planks right-clicked onto it close the
## gaps, and from then on it washes gravel, sand and crushed ore as the plank
## sluice does (Sluices.add, step and interact do the work), but holds more,
## washes faster, loses less and wears its stretch of bed out more slowly. Its
## posts are driven into the bed, so it stays where it stands.
##
## An entity {"type": "tin_trough", "pos" (its floor, at the middle), "facing"
## (downstream, x/z), "bed" (column x, z), "legs" (floor to bed, metres),
## "silt" (loads of gravel choking it), "gaps" (boards missing)} and, once
## mended, the sluice's own fields. Numbers in data/metal.json "tin_trough",
## laid over the sluice's.

const TYPE := "tin_trough"
const LENGTH := 4.4    # metres, along the stream
const WIDTH := 0.88
const HIGH := 0.48
const SUNK := 0.3      # its floor below the water's surface, metres


## The sluice's settings with the trough's own over them.
static func cfg() -> Dictionary:
	var c := GameData.metal_cfg("sluice").duplicate()
	c.merge(GameData.metal_cfg("tin_trough"), true)
	return c


## The trough as the tinners left it, at a place from TinCamps.
static func make(at: Dictionary) -> Dictionary:
	var c := cfg()
	var d: Vector2 = at["dir"]
	var bed: Vector2i = at["bed"]
	return {"type": TYPE, "pos": at["pos"], "facing": [d.x, d.y], "bed": [bed.x, bed.y],
		"legs": float((at["pos"] as Vector3).y) - float(at["bed_y"]), "silt": int(c.get("silt", 8)), "gaps": int(c.get("gaps", 4)),
		"loads": 0, "ore_loads": 0, "washed": 0.0, "grains": 0, "nuggets": 0, "washed_h": 0.0}


static func mended(e: Dictionary) -> bool:
	return int(e.get("silt", 0)) <= 0 and int(e.get("gaps", 0)) <= 0


## E: dig a load of gravel out of a choked trough; take the catch from a
## mended one.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if int(e.get("silt", 0)) > 0:
		return _dig_out(a, pid, id, e)
	if int(e.get("gaps", 0)) > 0:
		return a._fail(pid, "Water runs out through the gaps. Right-click planks onto it: %d to go." % int(e["gaps"]))
	return Sluices.interact(a, pid, id, e)


static func _dig_out(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not a._in_reach(pid, _nearest(e, a.players[pid]["pos"])):
		return a._fail(pid, "Too far away.")
	e["silt"] = int(e["silt"]) - 1
	Panning.give_or_drop(a, pid, "gravel", 1, e["pos"])
	a.entities.changed(id)
	if int(e["silt"]) > 0:
		a.feedback.emit(pid, "You scoop a load of gravel out of the old trough. %d more to go." % int(e["silt"]))
	else:
		# What settled under the gravel since the tinners left.
		Panning.give_or_drop(a, pid, str(Panning.tcfg().get("item", "tin_sand")), int(cfg().get("silt_tin", 2)), e["pos"])
		a.feedback.emit(pid, "The trough is clear. Heavy black grains lay along its floor, under all that gravel."
			+ (" It needs %d planks to hold water again." % int(e["gaps"]) if int(e.get("gaps", 0)) > 0 else ""))
	return {"ok": true, "action": "clear_trough", "id": id, "silt": int(e["silt"])}


## Right-click: a plank closes a gap; gravel, sand or crushed ore goes in to
## wash once it is mended.
static func use_on(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String, st: Dictionary, _target: Dictionary) -> Dictionary:
	if not a._in_reach(pid, _nearest(e, a.players[pid]["pos"])):
		return a._fail(pid, "Too far away.")
	var plank := str(st.get("item", "")) == str(cfg().get("board", "plank"))
	if int(e.get("silt", 0)) > 0:
		return a._fail(pid, "The old trough is choked with gravel. Dig it out first.")
	if int(e.get("gaps", 0)) > 0:
		if not plank:
			return a._fail(pid, "It would run straight out through the gaps. Lay %d planks in it first." % int(e["gaps"]))
		Inventory.remove(a.inventory(pid), addr, 1)
		a.inventory_changed.emit(pid)
		e["gaps"] = int(e["gaps"]) - 1
		a.entities.changed(id)
		if int(e["gaps"]) > 0:
			a.feedback.emit(pid, "You wedge a new plank into the trough. %d more to go." % int(e["gaps"]))
		else:
			a.feedback.emit(pid, "The last plank goes in and the stream runs the length of the trough. Right-click gravel, sand or crushed ore into it.")
			Journal.note(a, pid, TinCamps.MENDED)
		return {"ok": true, "action": "mend_trough", "id": id, "gaps": int(e["gaps"])}
	if plank:
		return a._fail(pid, "The trough is sound. It needs no more planks.")
	return Sluices.add(a, pid, id, e, addr)


static func step(a: GameAuthority, id: int, e: Dictionary, hours: float) -> bool:
	return mended(e) and Sluices.step(a, id, e, hours)


## The point of the trough's length nearest `p`: it is long, so its middle can
## be out of reach from an end.
static func _nearest(e: Dictionary, p: Vector3) -> Vector3:
	var at: Vector3 = e["pos"]
	var f: Array = e.get("facing", [0.0, 1.0])
	var d := Vector3(float(f[0]), 0.0, float(f[1]))
	return at + d * clampf((p - at).dot(d), -LENGTH * 0.5, LENGTH * 0.5)


## Player-facing lines about the trough.
static func describe(e: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	if int(e.get("silt", 0)) > 0:
		out.append("Old washing trough")
		out.append("choked with gravel, boards missing")
		return out
	if int(e.get("gaps", 0)) > 0:
		out.append("Old washing trough")
		out.append("clear, but %d board%s missing" % [int(e["gaps"]), "" if int(e["gaps"]) == 1 else "s"])
		return out
	out = Sluices.describe(e)
	out[0] = "Washing trough"
	return out


# --- the system registry (Systems) ------------------------------------------------

static func system_hooks() -> Dictionary:
	return {"types": {TYPE: {
		"aabb": aabb_of,
		"interact": interact,
		"takes": true,
		"use_on": use_on,
		"step": step,
		"hint": TinTroughHints.fill,
		"mesh": TinTroughMesh.build,
		"redraw": true,
	}}, "rmb_hint": TinTroughHints.rmb}


static func aabb_of(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	var f: Array = e.get("facing", [0.0, 1.0])
	var fx := absf(float(f[0]))
	var fz := absf(float(f[1]))
	var sx := fx * LENGTH + fz * WIDTH
	var sz := fz * LENGTH + fx * WIDTH
	return AABB(p - Vector3(sx * 0.5, 0.0, sz * 0.5), Vector3(sx, HIGH, sz))
