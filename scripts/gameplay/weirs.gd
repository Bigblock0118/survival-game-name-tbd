class_name Weirs
extends RefCounted
## Weir upkeep (decided by Block, 2026-12-18, question 125; first draft):
## pen hurdles standing in running water (fish weirs, driven into the bed with
## Shapes) slowly lose condition, over about a season, and wash out, falling
## as their item for the current to carry off, unless mended with fresh
## withies. Static, called through the authority.
##
## A hurdle in water keeps the game hour it was set or last mended in its
## block's per-block data (`weir`), so it saves and reaches co-op clients with
## the chunk. Its condition is worked out from the clock (`condition`): it
## wears at 1 / life_h an hour, faster in a stronger current (flow_ref), and
## not at all in still water. `step` (the curing pass) looks over the weirs
## near players and washes out any that reached 0; hurdles set before this
## (no `weir` key) start counting when it first finds them. Withies
## right-clicked onto a worn hurdle mend it (`mend`). Numbers in
## data/animals.json "weirs" "upkeep".

const KEY := "weir"


static func cfg() -> Dictionary:
	return GameData.animals_cfg("weirs").get("upkeep", {})


static func piece() -> String:
	return str(GameData.animals_cfg("weirs").get("piece", "pen_hurdle"))


## Is block b a weir hurdle: the weir piece standing in water?
static func is_weir(world: VoxelWorld, b: Vector3i) -> bool:
	var s := world.get_block(b.x, b.y, b.z)
	if not VoxelDefs.is_shape(s) or VoxelDefs.drops(s) != piece():
		return false
	for o in [Vector3i.UP, Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		var n: Vector3i = b + o
		if world.in_bounds_block(n.x, n.y, n.z) and world.get_block(n.x, n.y, n.z) == VoxelDefs.WATER:
			return true
	return false


## Condition lost per game hour at block b (0 in still water).
static func wear_per_hour(world: VoxelWorld, b: Vector3i) -> float:
	var c := cfg()
	var flow := world.flow_at(b.x, b.z).length()
	if flow < float(GameData.animals_cfg("weirs").get("min_flow", 0.05)):
		return 0.0
	var k := clampf(flow / maxf(0.001, float(c.get("flow_ref", 0.3))), float(c.get("min_mult", 0.5)), float(c.get("max_mult", 2.0)))
	return k / maxf(1.0, float(c.get("life_days", 28.0)) * 24.0) * WoodFinish.weir_mult(world, b)   # an oiled hurdle weathers slower (question 1757)


## The game hour the hurdle at b was set or last mended (-1: not dated yet).
## An oiled hurdle's date can lie before the game began (keep_condition), so
## ask `dated` whether it has one.
static func since_h(world: VoxelWorld, b: Vector3i) -> float:
	var d := world.get_block_data(b, KEY)
	return -1.0 if d.is_empty() else float(d[0])


static func dated(world: VoxelWorld, b: Vector3i) -> bool:
	return not world.get_block_data(b, KEY).is_empty()


## Condition 0-1 of the weir hurdle at b at game hour `now`.
static func condition(world: VoxelWorld, b: Vector3i, now: float) -> float:
	if not dated(world, b):
		return 1.0
	var h := since_h(world, b)
	return clampf(1.0 - (now - h) * wear_per_hour(world, b), 0.0, 1.0)


## A hurdle was just driven into the bed at b (Shapes.place).
static func on_set(a: GameAuthority, b: Vector3i) -> void:
	a.world.set_block_data(b, KEY, a.clock.hours, a.clock.hours)
	if WoodFinish.weir_oiled(a.world, b):
		a.world.set_block_data(b, WoodFinish.WEIR_KEY, false, a.clock.hours)   # fresh rods: the oil went with the old ones


## Keep the hurdle at b at condition `cond` now, after its rate changed
## (oiled): its date moves so the clock-based condition carries on from cond.
static func keep_condition(a: GameAuthority, b: Vector3i, cond: float) -> void:
	var rate := wear_per_hour(a.world, b)
	if rate <= 0.0:
		return
	var h := a.clock.hours - (1.0 - clampf(cond, 0.0, 1.0)) / rate
	a.world.set_block_data(b, KEY, h, a.clock.hours)


## Wash out worn-out weirs near players (from the curing pass). Hurdles in
## water with no date start counting now.
static func step(a: GameAuthority) -> void:
	var r := int(ceil(float(cfg().get("check_m", 64.0)) / 16.0))
	var seen := {}
	var out: Array = []
	for pid in a.players:
		var p: Vector3 = a.players[pid]["pos"]
		var cx := floori(p.x / 16.0)
		var cz := floori(p.z / 16.0)
		for z in range(cz - r, cz + r + 1):
			for x in range(cx - r, cx + r + 1):
				for y in a.world.size_chunks.y:
					var cc := Vector3i(x, y, z)
					if seen.has(cc):
						continue
					seen[cc] = true
					var c: ChunkData = a.world._chunk_raw(cc)
					if c == null or c.data.is_empty():
						continue
					for key in c.data:
						var k := int(key)
						if k >= ChunkData.CELL_KEY_BASE or not (c.data[key] as Dictionary).has(Shapes.DATA_KEY):
							continue
						out.append(c.coord * 16 + Vector3i(k & 15, (k >> 8) & 15, (k >> 4) & 15))
	for b in out:
		if not is_weir(a.world, b):
			continue
		if not dated(a.world, b):
			on_set(a, b)
			continue
		if condition(a.world, b, a.clock.hours) <= 0.0:
			wash_out(a, b)


## The current tears the hurdle out: it falls as its item (worn) and floats off.
static func wash_out(a: GameAuthority, b: Vector3i) -> int:
	var s := a.world.get_block(b.x, b.y, b.z)
	var st := Shapes._stack_of(a.world, b, s)
	if float(st.get("q", -1.0)) >= 0.0:
		st["q"] = maxf(1.0, float(st["q"]) * float(cfg().get("washed_q_mult", 0.6)))
	Shapes._remove(a, b)
	var id := Shapes._drop(a, b, st)
	var at := Vector3(b) + Vector3(0.5, 0.5, 0.5)
	for pid in a.players:
		if (a.players[pid]["pos"] as Vector3).distance_to(at) <= 24.0:
			a.feedback.emit(pid, "The current has torn a worn weir hurdle out of the stream bed.")
	return id


# --- mending ------------------------------------------------------------------------

static func mend_item() -> String:
	return str(cfg().get("mend_with", "withies"))


## The weir block a right-click aims at: the hurdle itself, or the bed under
## the water surface aimed at. Vector3i(-1, -1, -1) when none.
static func aimed(a: GameAuthority, target: Dictionary) -> Vector3i:
	if not target.has("micro"):
		return Vector3i(-1, -1, -1)
	var b := GameAuthority.block_of(target["micro"])
	if str(target.get("kind", "")) == "water":
		b = Shapes.bed_block(a.world, b)
		if not is_weir(a.world, b):
			b += Vector3i.DOWN   # the hurdle under the bottom water block
	return b if is_weir(a.world, b) else Vector3i(-1, -1, -1)


static func wants_mend(a: GameAuthority, item: String, target: Dictionary) -> bool:
	var k := str(target.get("kind", ""))
	return item == mend_item() and (k == "voxel" or k == "water") and aimed(a, target) != Vector3i(-1, -1, -1)


static func mend(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var b := aimed(a, target)
	if b == Vector3i(-1, -1, -1):
		return a._fail(pid, "")
	var at := Vector3(b) + Vector3(0.5, 0.5, 0.5)
	if not a._in_reach(pid, at):
		return a._fail(pid, "Too far away.")
	var cond := condition(a.world, b, a.clock.hours)
	if cond >= float(cfg().get("mend_below", 0.9)):
		return a._fail(pid, "The weir hurdle is sound (%d%%): it doesn't need mending yet." % roundi(cond * 100.0))
	var need := int(cfg().get("mend_count", 2))
	if a.count_item(pid, mend_item()) < need:
		return a._fail(pid, "Mending it takes %d %s." % [need, ItemDefs.item_name(mend_item()).to_lower()])
	if not a._rate_ok(pid, float(cfg().get("mend_seconds", 2.0))):
		return {"ok": false, "reason": "rate"}
	Inventory.take_item(a.inventory(pid), mend_item(), need)
	a.inventory_changed.emit(pid)
	on_set(a, b)
	a.feedback.emit(pid, "You weave fresh willow rods into the worn hurdle (it was at %d%%): it will stand another season." % roundi(cond * 100.0))
	return {"ok": true, "action": "mend_weir", "block": b, "position": at, "was": cond}


## A line about the weir hurdle at b ("" when it isn't one).
static func describe(a: GameAuthority, b: Vector3i) -> String:
	if not is_weir(a.world, b):
		return ""
	if wear_per_hour(a.world, b) <= 0.0:
		return "A weir hurdle in still water: no current wears at it."
	var cond := condition(a.world, b, a.clock.hours)
	return "A weir hurdle in the current, %d%% sound%s.%s" % [roundi(cond * 100.0), ", oiled" if WoodFinish.weir_oiled(a.world, b) else "", "  Mend it with fresh willow rods before it washes out." if cond < 0.5 else ""]
