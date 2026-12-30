class_name Treadwheels
extends RefCounted
## The treadwheel (Block, question 100805 (a), 2026-12-28: "treadwheel now,
## horse whim later"; docs/roadmap/automation.md, step 2): a 3 m wheel a
## person walks inside, turning a shaft anywhere, with no stream or wind,
## slower than a mill and tiring.
##
## An entity {"type": "tread", "pos" (its foot, the middle of its block),
## "axis" ("x" or "z", the way its axle lies), "stack" (the item), "w" (watts
## it gives now), "w_h" (when w was read), "walker" (the id of the player
## walking it, while one is)}. It is a power source of the drive networks
## like a mill (DriveTrain.NODE_TYPES): its axle's two ends are its ports,
## so a shaft laid at either end takes the power. E steps in and the player
## walks it in place (player.gd holds them on the treads; the player dict's
## "tread" names the wheel, as "boat" names a canoe), Space steps out
## (request_tread). While someone walks it, it gives walk_w, or tired_share
## of that once they are too tired to sprint, and walking it tires them like
## the activity it names (PlayerSurvival.move_activity). Numbers in
## data/survival.json "power" "tread". Host only for changes.

const TYPE := "tread"
const ITEM := "treadwheel"


static func cfg() -> Dictionary:
	return DriveTrain.cfg().get("tread", {})


static func is_tread(e: Dictionary) -> bool:
	return str(e.get("type", "")) == TYPE


static func is_tread_item(item_id: String) -> bool:
	return item_id == ITEM


## Its axle's two ends, as block steps.
static func ports(e: Dictionary) -> Array:
	return DriveTrain.axis_dirs(str(e.get("axis", "x")))


# --- walking ---------------------------------------------------------------

## The wheel `pid` walks in, or {} (a stale "tread" on the player is cleared).
static func riding(a: GameAuthority, pid: int) -> Dictionary:
	if not a.players.has(pid):
		return {}
	var id := int((a.players[pid] as Dictionary).get("tread", -1))
	if id < 0:
		return {}
	var e := a.entities.get_entity(id)
	if e.is_empty() or int(e.get("walker", -1)) != pid:
		a.players[pid].erase("tread")
		return {}
	return e


## Where the walker stands: on the treads at the bottom of the wheel.
static func seat_pos(e: Dictionary) -> Vector3:
	return (e["pos"] as Vector3) + Vector3(0, float(cfg().get("seat_m", 0.2)), 0)


## The activity walking a wheel counts as (Survival "activity"), or -1 when
## `pid` isn't walking one.
static func activity(a: GameAuthority, pid: int) -> float:
	if riding(a, pid).is_empty():
		return -1.0
	return float(Survival.cfg("activity").get(str(cfg().get("activity", "sprint")), 1.0))


## The power wheel `e` gives at game hour `hours`: walk_w while someone
## walks it, tired_share of that once they are too tired to sprint.
static func power_at(a: GameAuthority, e: Dictionary, _hours: float) -> float:
	var pid := int(e.get("walker", -1))
	if pid < 0 or not a.players.has(pid) or int((a.players[pid] as Dictionary).get("tread", -1)) != int(e.get("id", -2)):
		return 0.0
	var c := cfg()
	var w := float(c.get("walk_w", 90.0))
	if not a.can_sprint(pid):
		w *= float(c.get("tired_share", 0.5))
	return w


## Take a reading; true when it started, stopped or moved enough to show.
static func note_power(e: Dictionary, w: float, now: float) -> bool:
	var old := float(e.get("w", 0.0))
	e["w"] = w
	e["w_h"] = now
	return (old > 0.0) != (w > 0.0) or absf(w - old) > 0.2 * maxf(old, 1.0)


## Keep the reading current and let go of a walker who has left.
static func step(a: GameAuthority, id: int, e: Dictionary, _hours: float) -> bool:
	var shown := false
	var pid := int(e.get("walker", -1))
	if pid >= 0 and (not a.players.has(pid) or int((a.players[pid] as Dictionary).get("tread", -1)) != id):
		e.erase("walker")
		shown = true
	return note_power(e, power_at(a, e, a.clock.hours), a.clock.hours) or shown


## E on a wheel: step in and walk it, or step out if you are in it.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if int(e.get("walker", -1)) == pid:
		return step_out(a, pid)
	if not a._in_reach(pid, a._closest_on(pid, aabb_of(e))):
		return a._fail(pid, "Too far away.")
	var other := int(e.get("walker", -1))
	if other >= 0 and a.players.has(other) and int((a.players[other] as Dictionary).get("tread", -1)) == id:
		return a._fail(pid, "Someone is walking the treadwheel already.")
	if not Canoes.riding(a, pid).is_empty() or not riding(a, pid).is_empty():
		return a._fail(pid, "Get out first.")
	e["walker"] = pid
	a.players[pid]["tread"] = id
	note_power(e, power_at(a, e, a.clock.hours), a.clock.hours)
	a.entities.changed(id)
	var line := "You step onto the treads and start walking: the wheel turns. Space steps out."
	if (DriveTrain.net_for(a, id).get("consumers", []) as Array).is_empty():
		line += " Lay a shaft from either end of its axle to drive something."
	a.feedback.emit(pid, line)
	return {"ok": true, "action": "tread_in", "id": id, "position": seat_pos(e)}


## Step out of the wheel `pid` walks (Space, request_tread).
static func step_out(a: GameAuthority, pid: int) -> Dictionary:
	if not a.players.has(pid):
		return {"ok": false}
	var e := riding(a, pid)
	a.players[pid].erase("tread")
	if e.is_empty():
		return {"ok": true, "action": "tread_out"}
	e.erase("walker")
	note_power(e, 0.0, a.clock.hours)
	a.entities.changed(int(e["id"]))
	a.feedback.emit(pid, "You step off the treads and the wheel slows to a stop.")
	return {"ok": true, "action": "tread_out", "id": int(e["id"])}


## The request: only stepping out comes this way (E steps in).
static func tread(a: GameAuthority, pid: int, on: bool) -> Dictionary:
	if on:
		return a._fail(pid, "")
	return step_out(a, pid)


# --- placing ---------------------------------------------------------------

## Where a treadwheel set down at `target` would stand, or why it can't
## (Systems.plan_item). Read only.
static func plan_at(a: GameAuthority, pid: int, _item: String, target: Dictionary) -> Dictionary:
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return Systems.no("Set the treadwheel down on top of level ground.")
	var mc: Vector3i = target["micro"]
	var top := float(mc.y + 1) * VoxelDefs.MICRO_SIZE
	var c := Vector3i(mc.x >> 1, roundi(top), mc.z >> 1)
	var pos := Vector3(c.x + 0.5, top, c.z + 0.5)
	if not a._in_reach(pid, pos):
		return Systems.no("Too far away.")
	var axis := DriveTrain.choose_axis(a, pid, c, pos)
	var side := Vector3i(0, 0, 1) if axis == "x" else Vector3i(1, 0, 0)
	var y0 := floori(top + 0.01)
	for k: int in [-1, 0, 1]:
		var cc := c + side * k
		if k != 0 and not DriveTrain.at_cell(a, cc).is_empty():
			return Systems.no("No room for the wheel: a shaft is in the way.")
		for y in range(y0, y0 + ceili(float(cfg().get("height_m", 3.2)))):
			if a.world.get_block(cc.x, y, cc.z) != VoxelDefs.AIR:
				return Systems.no("No room for the wheel here: it needs %s of clear space across and up." % Units.length(3.0, 0))
	if not DriveTrain.at_cell(a, c).is_empty() or not PlacedThings.is_free(a, pos, 0.9):
		return Systems.no("There's something there already.")
	var e := {"type": TYPE, "pos": pos, "axis": axis, "w": 0.0, "w_h": -INF}
	return {"why": "", "e": e, "turn": DriveViews.turn_of(e)}


## Right-click a treadwheel on the ground: it stands across its block, the
## wheel's plane taking the blocks to either side up to its top.
static func set_down(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not is_tread_item(st["item"]):
		return a._fail(pid, "")
	var p := plan_at(a, pid, str(st["item"]), target)
	if str(p["why"]) != "":
		return a._fail(pid, str(p["why"]))
	var e: Dictionary = p["e"]
	e["stack"] = Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	var id := a.entities.add(e, true)
	a.feedback.emit(pid, "You raise the treadwheel on its frames. E steps in to walk it; a shaft laid at either end of its axle takes the power.")
	return {"ok": true, "action": "set_tread", "id": id, "axis": e["axis"]}


## Hold E: take it back up, unless someone is walking it.
static func take(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var w := int(e.get("walker", -1))
	if w >= 0 and a.players.has(w) and int((a.players[w] as Dictionary).get("tread", -1)) == id:
		return a._fail(pid, "Someone is walking it. Wait for them to step out.")
	var ps: Dictionary = e["stack"]
	if a.give_stack(pid, ps.duplicate(true)) == 0:
		return a._fail(pid, a._room_for(pid, ps["item"]))
	a.entities.remove(id)
	return {"ok": true, "action": "take_tread", "item": ps["item"]}


static func aabb_of(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	var h := float(cfg().get("height_m", 3.2))
	if str(e.get("axis", "x")) == "x":
		return AABB(p + Vector3(-0.5, 0, -1.55), Vector3(1.0, h, 3.1))
	return AABB(p + Vector3(-1.55, 0, -0.5), Vector3(3.1, h, 1.0))


## Player-facing lines: the name, who walks it, its power, its drive.
static func describe(a: GameAuthority, e: Dictionary) -> PackedStringArray:
	var out := PackedStringArray(["Treadwheel"])
	var w := float(e.get("w", 0.0))
	if int(e.get("walker", -1)) >= 0 and w > 0.0:
		out.append("walked, turning: %s" % Units.power(w))
	else:
		out.append("still: step in (E) and walk it to turn it")
	var net := DriveTrain.net_for(a, int(e["id"]))
	var n := (net.get("consumers", []) as Array).size()
	out.append("%d machine%s on its drive" % [n, "" if n == 1 else "s"] if n > 0 else "no machine on its drive: lay a shaft from either end of its axle")
	return out


## What the shared dispatchers call for a treadwheel (Systems, question 1603).
static func system_hooks() -> Dictionary:
	return {
		"types": {TYPE: {
			"aabb": aabb_of,
			"interact": interact,
			"take_up": true,
			"take_step": take,
			"takes": true,
			"step": step,
			"hint": TreadHints.fill,
			"mesh": DriveViews.mesh_for,
			"restyle": DriveViews.restyle,
			"redraw": true,
		}},
		"place_item": [is_tread_item, set_down],
		"plan_item": plan_at,
		"rmb_hint": TreadHints.rmb,
		"views": [DriveViews],
	}
