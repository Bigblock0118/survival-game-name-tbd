class_name OvershotWheels
extends RefCounted
## The big water mill's overshot wheel (automation step 3, slice 2; Block's
## bronze landmark, 2026-12-28: "a dam feeds a large wheel that runs your
## saw, winch and grindstone"; question 1474 (b): an overshot wheel fed from
## a dam). A 4 m wheel of buckets with bronze bands stands below a dam's
## spill, in line with it, and brings its own plank flume and spill gate
## (the flume three blocks long; Block chose that it goes up piece by
## piece, 2026-12-28). Its axle runs into a wheelhouse beside it, whose gearing
## turns a drive shaft leaving the house's far wall: lay shafts, belts and
## machines on from there, as from a waterwheel mill. It has no millstones,
## so all its power goes down the drive.
##
## It is a mill (Mills.TYPE) of kind "overshot", so the drive takes it as a
## source like the other mills (DriveTrain, DriveParts) and the curing pass
## steps it (Mills.step). Its entity: "pos" (the house's far end, on the
## ground, where the shaft leaves: the drive's cell), "at" (the wheel's
## column on the ground), "hub" (the wheel's centre), "col" (the dam's spill
## column it takes water from), "f" (the block step from the wheel toward
## the dam), "out" (the step from the wheel toward the house and its shaft),
## "mirror" (true when the house stands on the wheel's left as you face the
## dam), "flume" ([blocks from the wheel to the spill, the pool's surface
## height]), "yaw" (the look's turn) and the mill fields (Mills).
##
## Power: the dam's water (its pool's stream, `q`, while it spills, through
## the seasons as WaterPower.flow_mult) falling the wheel's own height into
## its buckets, rho g Q share h eff with `overshot_eff`. Numbers in
## data/survival.json "mills" "overshot". Host only.

const ITEM := "overshot_wheel"
const KIND := "overshot"


static func cfg() -> Dictionary:
	return (Mills.cfg().get("overshot", {}) as Dictionary)


static func is_overshot(e: Dictionary) -> bool:
	return Mills.is_mill(e) and str(e.get("kind", "")) == KIND


## The drive's one side on the wheelhouse: its far wall, away from the wheel.
static func ports(e: Dictionary) -> Array:
	var o: Array = e.get("out", [1, 0])
	return [Vector2i(int(o[0]), int(o[1]))]


## The wheel's fall: its own height (the water poured on top rides the
## buckets down to the bottom; what falls in the flume before is lost).
static func fall_m() -> float:
	return 2.0 * float(cfg().get("radius_m", 2.0))


## The lowest pool surface over the wheel's ground that reaches the flume
## above the wheel's top: the hub, the radius and the flume's clearance.
static func need_head_m() -> float:
	var c := cfg()
	return float(c.get("hub_m", 2.3)) + float(c.get("radius_m", 2.0)) + float(c.get("flume_m", 0.25)) + float(c.get("over_m", 0.1))


## The dam (an id in a.dams) whose spill runs at column (x, z), within a
## block, or -1 when no pool spills there now.
static func dam_at(a: GameAuthority, x: int, z: int) -> int:
	for id in a.dams:
		for sp in (a.dams[id] as Dictionary).get("spill", []):
			var s: Vector2i = sp
			if absi(s.x - x) <= 1 and absi(s.y - z) <= 1:
				return int(id)
	return -1


## Watts at wheel `e` at game time `hours`: nothing while its dam doesn't
## spill (still filling, drained, broken).
static func power_w(a: GameAuthority, e: Dictionary, hours: float) -> float:
	var col: Array = e.get("col", [0, 0])
	var id := dam_at(a, int(col[0]), int(col[1]))
	if id < 0:
		return 0.0
	var q := maxf(0.0, float((a.dams[id] as Dictionary).get("q", 0.0))) * WaterPower.flow_mult(hours)
	var pc := WaterPower.cfg()
	return float(pc.get("water_kg_m3", 1000.0)) * float(pc.get("gravity", 9.81)) * q * clampf(float(cfg().get("share", 0.9)), 0.0, 1.0) \
		* fall_m() * float(pc.get("overshot_eff", 0.65))


## The crosshair's box: the wheel and its pit, and the wheelhouse.
static func aabb_of(e: Dictionary) -> AABB:
	var r := float(cfg().get("radius_m", 2.0))
	var h: Vector3 = e.get("hub", e["pos"])
	var f: Array = e.get("f", [0, -1])
	var along := Vector3(absf(float(f[0])), 0.0, absf(float(f[1])))
	var across := Vector3(1.0, 0.0, 1.0) - along
	var half := along * r + across * 0.5
	var box := AABB(h - half - Vector3(0, r + 0.3, 0), 2.0 * half + Vector3(0, 2.0 * r + 0.3, 0))
	var at: Vector3 = e.get("at", e["pos"])
	var p: Vector3 = e["pos"]
	var house := AABB(Vector3(minf(at.x, p.x), p.y, minf(at.z, p.z)), Vector3(absf(p.x - at.x), 3.4, absf(p.z - at.z)))
	return box.merge(house.grow(0.5))


## Where the wheel set down at `target` would stand, or why it can't
## (Systems.plan_item, through Mills.plan_at; read only). The target is the
## wheel's own column below a dam's spill, three blocks out in line with it;
## its house stands on its right as you face the dam, or on its left when the
## target says "flip" (C, BuildFlip; Block on question 1311: "It should be
## switchable"), and it goes up piece by piece that way round (BuildSites,
## layout BuildParts.FLIPPED). "site" is where the
## pieces go up: the wheel's foot, not the house's far end where the drive
## leaves (the entity's "pos").
static func plan_item(a: GameAuthority, pid: int, target: Dictionary) -> Dictionary:
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return Systems.no("Set the overshot wheel on the ground below a dam's spill, in line with it.")
	var mc: Vector3i = target["micro"]
	var g := float(mc.y + 1) * VoxelDefs.MICRO_SIZE
	var c := Vector2i(mc.x >> 1, mc.z >> 1)
	var at := Vector3(c.x + 0.5, g, c.y + 0.5)
	if not a._in_reach(pid, at):
		return Systems.no("Too far away.")
	var plan := plan_at(a, c, g, bool(target.get("flip", false)))
	if plan.has("why"):
		return Systems.no(str(plan["why"]))
	var pos: Vector3 = plan["pos"]
	if not PlacedThings.is_free(a, at, 1.5) or not PlacedThings.is_free(a, pos, 0.8):   # one list for every placed thing (Block, question 1651)
		return Systems.no("There's something there already.")
	if not DriveTrain.at_cell(a, Vector3i(floori(pos.x), roundi(pos.y), floori(pos.z))).is_empty():
		return Systems.no("There's a piece where the wheelhouse goes.")
	if not a.entities.near(pos, float(Mills.cfg().get("apart_m", 4.0)), Mills.TYPE).is_empty():
		return Systems.no("Too close to another mill.")
	var e := {"type": Mills.TYPE, "kind": KIND, "wheel": KIND, "load": {}, "work": 0.0, "done": [], "w": 0.0, "w_h": -INF, "spin": 1}
	e.merge(plan)
	return {"why": "", "e": e, "turn": float(plan["yaw"]), "site": at}


## Right-click the wheel onto the ground below a dam's spill (plan_item).
static func set_down(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or str(st["item"]) != ITEM:
		return a._fail(pid, "")
	var p := plan_item(a, pid, target)
	if str(p["why"]) != "":
		return a._fail(pid, str(p["why"]))
	var e: Dictionary = p["e"]
	var pos: Vector3 = e["pos"]
	e["stack"] = Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	Mills.refresh_power(a, e, true)
	var id := a.entities.add(e, true)
	var turn := " Its buckets fill and it turns now." if Mills.usable_w(float(e["w"])) > 0.0 else " It turns once the dam spills."
	a.feedback.emit(pid, "You set the wheel in its pit below the dam, the flume carrying the spill onto its top.%s Lay a shaft from the wheelhouse's far wall to your machines." % turn)
	return {"ok": true, "action": "set_mill", "id": id, "position": pos, "kind": KIND}


## Where the wheel at column `c` (ground top `g`) would stand, or {"why"}:
## the spill it takes, the way to it, the house's side and the room for all.
static func plan_at(a: GameAuthority, c: Vector2i, g: float, left := false) -> Dictionary:
	var oc := cfg()
	var reach := int(oc.get("reach_blocks", 8))
	var best := {}
	var best_k := 1 << 20
	for id in a.dams:
		var d: Dictionary = a.dams[id]
		for sp in d.get("spill", []):
			var v: Vector2i = (sp as Vector2i) - c
			if v.x != 0 and v.y != 0:
				continue
			var k := absi(v.x) + absi(v.y)
			if k < 3 or k > reach or k >= best_k:
				continue
			best = {"sp": sp, "level": int(d["level"]), "k": k}
			best_k = k
	if best.is_empty():
		var far := "three blocks out" if reach <= 3 else "three to %d blocks out" % reach
		return {"why": "Set the overshot wheel below a dam's spill, %s in line with it. The pool must be full and spilling." % far}
	var sp2: Vector2i = best["sp"]
	var k2 := int(best["k"])
	var f := Vector2i(signi(sp2.x - c.x), signi(sp2.y - c.y))
	var surface := float(int(best["level"]) + 1)
	if surface - g < need_head_m() - 0.01:
		return {"why": "The dam's pool is too low over this ground: its water must stand %s above the wheel's foot to pour on its top (%s here). Raise the dam or dig the wheel's pit lower." % [Units.length(need_head_m(), 1), Units.length(maxf(0.0, surface - g), 1)]}
	var why := _wheel_room(a, c, g, f)
	if why != "":
		return {"why": why}
	why = _flume_room(a, c, g, f, k2, surface)
	if why != "":
		return {"why": why}
	# The house on the wheel's right as you face the dam, or its left.
	var side := Vector2i(f.y, -f.x) if left else Vector2i(-f.y, f.x)
	why = _house_room(a, c, g, side)
	if why != "":
		return {"why": why + " It stands on the wheel's %s as you face the dam: C sets it on the other side." % ("left" if left else "right")}
	var n := int(oc.get("house_blocks", 3))
	var pos := Vector3(c.x + side.x * n + 0.5, g, c.y + side.y * n + 0.5)
	var legs: Array = []   # the ground under each block of flume, over the wheel's foot (the trestles' feet)
	for j in range(3, k2):
		var bx := c.x + f.x * j
		var bz := c.y + f.y * j
		legs.append(snappedf(a.world.ground_height_at(bx + 0.5, bz + 0.5, surface) - g, 0.01))
	var at := Vector3(c.x + 0.5, g, c.y + 0.5)
	return {"pos": pos, "at": at, "hub": at + Vector3(0, float(oc.get("hub_m", 2.3)), 0), "col": [sp2.x, sp2.y],
		"f": [f.x, f.y], "out": [side.x, side.y], "mirror": left, "flume": [k2, surface], "legs": legs,
		"yaw": atan2(-float(f.x), -float(f.y))}


static func _free_cell(a: GameAuthority, mx: int, my: int, mz: int, water_ok: bool) -> bool:
	var b := a.world.get_micro(mx, my, mz)
	return b == VoxelDefs.AIR or (water_ok and b == VoxelDefs.WATER)


## Room for the wheel to turn: five blocks along the way to the dam, from
## the ground to its top (tail water in its pit is fine).
static func _wheel_room(a: GameAuthority, c: Vector2i, g: float, f: Vector2i) -> String:
	var oc := cfg()
	var r := float(oc.get("radius_m", 2.0))
	var hub := float(oc.get("hub_m", 2.3))
	var y0 := floori(g / VoxelDefs.MICRO_SIZE + 0.01)
	for j in range(-2, 3):
		var lo := g if absi(j) < 2 else g + hub - r * 0.5
		var hi := g + hub + r if absi(j) < 2 else g + hub + r * 0.5
		var bx := c.x + f.x * j
		var bz := c.y + f.y * j
		for my in range(maxi(y0, floori(lo / VoxelDefs.MICRO_SIZE + 0.01)), ceili(hi / VoxelDefs.MICRO_SIZE)):
			for dx in 2:
				for dz in 2:
					if not _free_cell(a, bx * 2 + dx, my, bz * 2 + dz, true):
						return "No room for the wheel to turn here: it needs %s clear along the way to the dam and %s up." % [Units.length(2.0 * r, 0), Units.length(hub + r, 1)]
	return ""


## Room for the flume between the wheel's rim and the spill.
static func _flume_room(a: GameAuthority, c: Vector2i, g: float, f: Vector2i, k: int, surface: float) -> String:
	var oc := cfg()
	var low := g + float(oc.get("hub_m", 2.3)) + float(oc.get("radius_m", 2.0)) + float(oc.get("flume_m", 0.25))
	for j in range(3, k):
		var t := float(j - 2) / float(maxi(1, k - 2))
		var y := lerpf(low, surface - 0.15, t)
		var my := floori(y / VoxelDefs.MICRO_SIZE)
		for dx in 2:
			for dz in 2:
				if not _free_cell(a, (c.x + f.x * j) * 2 + dx, my, (c.y + f.y * j) * 2 + dz, false):
					return "Something stands in the way of the flume from the dam to the wheel's top."
	return ""


## Room for the wheelhouse: house_blocks blocks out from the wheel on side
## `s`, on ground level with the wheel's, three metres clear.
static func _house_room(a: GameAuthority, c: Vector2i, g: float, s: Vector2i) -> String:
	var n := int(cfg().get("house_blocks", 3))
	var y0 := floori(g / VoxelDefs.MICRO_SIZE + 0.01)
	for j in range(1, n + 1):
		var bx := c.x + s.x * j
		var bz := c.y + s.y * j
		var gh := a.world.ground_height_at(bx + 0.5, bz + 0.5, g + 1.0)
		if gh < g - 0.51 or gh > g + 0.01:
			return "The wheelhouse needs level ground beside the wheel, %d blocks out." % n
		for my in range(y0, y0 + 6):
			for dx in 2:
				for dz in 2:
					if not _free_cell(a, bx * 2 + dx, my, bz * 2 + dz, false):
						return "No room for the wheelhouse beside the wheel."
	return ""


## Lines for the target box (Mills.describe).
static func describe(e: Dictionary) -> PackedStringArray:
	var out := PackedStringArray(["Overshot waterwheel"])
	var w := float(e.get("w", 0.0))
	if Mills.usable_w(w) <= 0.0:
		out.append("still: the dam isn't spilling into its flume")
	else:
		out.append("turning, %s down the shaft" % Units.power(w))
	out.append("no millstones: lay a shaft on from the wheelhouse's far wall")
	return out
