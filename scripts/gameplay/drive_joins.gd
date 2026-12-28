class_name DriveJoins
extends RefCounted
## How machines join the drive, and why a piece is not joined (Block,
## 2026-12-28, playing the forge test on build 7: "none of the mechanical
## stuff seems to attach together"). He set the trip hammer beside the
## middle of a shaft run, which passes its power on only at its two ends, so
## it got nothing and nothing said why; a machine could be drawn with its
## shaft side-on to the shaft that turned it; and machines took power from
## every side and passed it on, so the fan beyond the hammer ran through a
## cam shaft lying across the drive ("the hammer physically cant transfer
## power through the way it was placed", Block, 2026-12-28).
## - A machine takes and passes power only at the ends of its own shaft, in
##   line, like a length of shaft (Machines.ports), except the blowers (at
##   their axle's ends, across the way they blow), the carriers and the rope
##   walk, as before.
## - Side belt: a machine right beside the side of a shaft, pulley or
##   flywheel lying the same way joins it by itself, drawn as a small pulley
##   on each and a short belt ("b joins by itself if within a block", Block,
##   2026-12-28); one further off is belted from a pulley in the run to a
##   pulley at its shaft's end ("a belt and pulley over one block away").
## - `machine_axis`: a machine set down turns its shaft to a drive piece or
##   mill whose port faces it, else to lie the same way as a shaft beside it.
## - `align_beside`: a drive piece laid against a machine turns the machine
##   to meet it, at its end or by a side belt, unless the machine is already
##   joined along its own shaft.
## - `why_unjoined`: a line for the target box and the set-down message.
## Host only, except `side_of` and `is_side`, which the views use too.

## Drive kinds a machine beside them takes a side belt from.
const SIDE_KINDS := ["shaft", "pulley", "flywheel"]


## Kinds whose shaft is fixed by what they do (blowers face their fire,
## carriers and the rope walk their run).
static func turns(e: Dictionary) -> bool:
	var k := str(e.get("kind", ""))
	return Machines.is_machine(e) and e.has("axis") and not k in Machines.BLOWERS and not k in Machines.CARRIERS and k != "rope_walk"


## True when the piece in cell c + d joins `e` (ports facing each other).
static func _joined(a: GameAuthority, e: Dictionary, d: Vector2i) -> bool:
	var c := DriveTrain.cell_of(e)
	var ne := DriveTrain.at_cell(a, c + Vector3i(d.x, 0, d.y))
	return not ne.is_empty() and DriveTrain.ports(e).has(d) and DriveTrain.ports(ne).has(-d)


static func _is_source(e: Dictionary) -> bool:
	return Mills.is_mill(e) or str(e.get("type", "")) == Treadwheels.TYPE


## True when drive piece `e` can belt a machine beside its side.
static func belts_side(e: Dictionary) -> bool:
	return DriveTrain.is_drive(e) and e.has("axis") and str(e.get("kind", "")) in SIDE_KINDS


## The two block steps across axis `ax`.
static func across(ax: String) -> Array:
	return DriveTrain.axis_dirs("z" if ax == "x" else "x")


## True when `e` and `o` are a machine and a shaft lying the same way side by
## side, one block apart: a side belt joins them.
static func is_side(e: Dictionary, o: Dictionary) -> bool:
	var m := e
	var s := o
	if not turns(m):
		m = o
		s = e
	if not turns(m) or not belts_side(s) or str(m.get("axis", "x")) != str(s.get("axis", "x")):
		return false
	var dc := DriveTrain.cell_of(s) - DriveTrain.cell_of(m)
	return dc.y == 0 and across(str(m.get("axis", "x"))).has(Vector2i(dc.x, dc.z))


## Ids joined to `e` by a side belt, from the drive cell map `cell`
## (DriveTrain.nets): the shafts beside a machine, or the machines beside a
## shaft.
static func side_of(ents: EntityManager, cell: Dictionary, e: Dictionary) -> Array:
	var out := []
	if not (turns(e) or belts_side(e)):
		return out
	var c := DriveTrain.cell_of(e)
	for d: Vector2i in across(str(e.get("axis", "x"))):
		var nc := c + Vector3i(d.x, 0, d.y)
		if cell.has(nc):
			var ne := ents.get_entity(int(cell[nc]))
			if not ne.is_empty() and is_side(e, ne):
				out.append(int(cell[nc]))
	return out


## What a side belt keeps of the power through it (power.belt.side_loss).
static func side_keep() -> float:
	return 1.0 - float((DriveTrain.cfg().get("belt", {}) as Dictionary).get("side_loss", 0.05))


## The machines a side belt joins drive piece `e` to are drawn again (their
## belt comes or goes). Call after laying `e`, and before taking it up.
static func touch_sides(a: GameAuthority, e: Dictionary) -> void:
	var n := DriveTrain.nets(a.entities, a.drive_nets)
	for mid in side_of(a.entities, n["cell"], e):
		a.entities.changed(int(mid))


## The axis for a machine set down in cell c: toward a drive piece, mill or
## treadwheel beside it whose port faces it (the one most along the player's
## look), else DriveTrain.choose_axis (any piece, then the look).
static func machine_axis(a: GameAuthority, pid: int, c: Vector3i, pos: Vector3) -> String:
	var look: Vector3 = pos - (a.players[pid]["pos"] as Vector3)
	var lv := Vector2(look.x, look.z).normalized()
	var best := ""
	var best_dot := -INF
	for d: Vector2i in DriveTrain.DIRS:
		var ne := DriveTrain.at_cell(a, c + Vector3i(d.x, 0, d.y))
		if ne.is_empty() or not (DriveTrain.is_drive(ne) or _is_source(ne)) or not DriveTrain.ports(ne).has(-d):
			continue
		var dot := absf(Vector2(d).dot(lv))
		if dot > best_dot:
			best_dot = dot
			best = "x" if d.x != 0 else "z"
	if best != "":
		return best
	# Else lie the same way as a shaft beside it, for a side belt.
	for d: Vector2i in DriveTrain.DIRS:
		var se := DriveTrain.at_cell(a, c + Vector3i(d.x, 0, d.y))
		if belts_side(se) and across(str(se["axis"])).has(-d):
			var dot := absf(Vector2(d).dot(lv))
			if dot > best_dot:
				best_dot = dot
				best = str(se["axis"])
	return best if best != "" else DriveTrain.choose_axis(a, pid, c, pos)


## A drive piece `e` was just laid: each machine beside it that its port
## reaches turns its shaft to meet it, and each machine beside the side of a
## shaft turns to lie the same way (a side belt), when nothing joins the
## machine along its own shaft yet. Returns how many turned.
static func align_beside(a: GameAuthority, e: Dictionary) -> int:
	var c := DriveTrain.cell_of(e)
	var n := 0
	var wants := {}   # block step -> the axis a machine there should take
	for d: Vector2i in DriveTrain.ports(e):
		wants[d] = "x" if d.x != 0 else "z"
	if belts_side(e):
		for d: Vector2i in across(str(e["axis"])):
			if not wants.has(d):
				wants[d] = str(e["axis"])
	for d: Vector2i in wants:
		var m := DriveTrain.at_cell(a, c + Vector3i(d.x, 0, d.y))
		if m.is_empty() or not turns(m) or str(m.get("axis", "x")) == str(wants[d]):
			continue
		if _held(a, m):
			continue
		m["axis"] = wants[d]
		a.entities.changed(int(m["id"]))
		n += 1
	if n > 0:
		a.entities.bump_type(Machines.TYPE)   # its ports moved: work the networks out again
	return n


## True when something joins machine `m` along its own shaft already (at an
## end, or by a side belt).
static func _held(a: GameAuthority, m: Dictionary) -> bool:
	for md: Vector2i in DriveTrain.axis_dirs(str(m.get("axis", "x"))):
		if _joined(a, m, md):
			return true
	var n := DriveTrain.nets(a.entities, a.drive_nets)
	return not side_of(a.entities, n["cell"], m).is_empty()


## Why `e` (a drive piece or machine with no mill in its run) isn't joined,
## or "" when nothing beside it explains it.
static func why_unjoined(a: GameAuthority, e: Dictionary) -> String:
	var c := DriveTrain.cell_of(e)
	var mine := DriveTrain.ports(e)
	var machine := Machines.is_machine(e)
	var beside := 0
	for d: Vector2i in DriveTrain.DIRS:
		var ne := DriveTrain.at_cell(a, c + Vector3i(d.x, 0, d.y))
		if ne.is_empty():
			continue
		beside += 1
		if (mine.has(d) and DriveTrain.ports(ne).has(-d)) or is_side(e, ne):
			continue
		if machine and turns(e) and belts_side(ne):
			return "its shaft lies across the shaft beside it: a machine takes a belt from beside a shaft only when the two lie the same way"
		if not DriveTrain.ports(ne).has(-d):
			# Its neighbour's ports point elsewhere: the side of a shaft, mostly.
			if DriveTrain.is_drive(ne) and ne.has("axis") and not str(ne.get("kind", "")) in DriveParts.UPRIGHT_KINDS:
				return "it lies beside the side of a shaft, which passes its power on only at its ends: a gear box turns a run round a corner"
			if Machines.is_machine(ne) and str(ne.get("kind", "")) in Machines.BLOWERS:
				return "a fan or bellows takes its drive only at the ends of its axle, across the way it blows"
			if Machines.is_machine(ne):
				return "a machine passes its power on only at the ends of its own shaft, in line"
			continue
		# Its own ports point elsewhere.
		if machine and str(e.get("kind", "")) in Machines.BLOWERS:
			return "it takes its drive only at the ends of its axle, across the way it blows: lay the shaft to its side"
		if machine:
			return "it takes its drive only at the ends of its own shaft, or by a belt from a shaft lying the same way right beside it"
		if DriveTrain.is_drive(e) and e.has("axis"):
			return "its ends don't face the piece beside it: a gear box turns a run round a corner"
	if machine and beside == 0:
		return "set it at a shaft's end, or right beside a shaft lying the same way; for one further off, belt a pulley in the run to a pulley at its shaft's end"
	return ""
