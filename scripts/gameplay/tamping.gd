class_name Tamping
extends RefCounted
## Tamping loose earth (early building, asked for by Block, 2026-12-20; the M5
## plan's "tamping makes the same packed earth block as trails"): swing a
## pole, raw timber, a post, a wall log or the tamping rammer (an item with a "tamp" entry in
## data/items.json) at a cell of loose dirt or loose clay and it is rammed
## down into packed earth, which no longer slumps, so a bank or a low wall of
## earth stands without a spade. Each swing adds the item's `power` to the
## cell's work; at the cell's toughness it is packed. The work is kept with
## the cell's other work (GameAuthority.work, saved). Called through the
## authority (request_swing, swing_seconds, work_progress).
## An item whose tamp entry has `patch` 2 (the rammer, Block, 2026-12-21,
## Q1364) packs a 2 by 2 patch of cells a swing: the aimed cell and its three
## neighbours on the same level that are loose too (`patch`). Each cell takes
## the swing's power, so a patch of clay and dirt packs cell by cell; poles
## and raw timber stay one cell.
## Gravel tamps into a gravel path (Block, 2026-12-20: give gravel a building
## use), which stands and is quick to walk on (Trails.ground_speed).

## Loose block type -> the block it is tamped into.
const TAMPS := {"loose_dirt": "packed_earth", "loose_clay": "packed_earth", "loose_subsoil": "packed_earth", "loose_gravel": "packed_gravel", "gravel": "packed_gravel"}


## The tamp entry of the held item, or {}.
static func tamper(a: GameAuthority, pid: int) -> Dictionary:
	var st = Inventory.held(a.inventory(pid))
	if st == null:
		return {}
	return GameData.item(str(st["item"])).get("tamp", {})


static func tamps(m: int) -> bool:
	return BlockRegistry.type_name(m) in TAMPS


## Does a swing at cell mc with what pid holds tamp it?
static func wants(a: GameAuthority, pid: int, mc: Vector3i) -> bool:
	return tamps(a.world.get_micro(mc.x, mc.y, mc.z)) and not tamper(a, pid).is_empty()


## The cells a swing at `target` works, aimed cell first: just it for a tamper
## without `patch`, else the aimed cell and its neighbours across the aimed
## cell's near edges (toward where the look line hit it; along a face that
## was hit from the side, into the block), keeping only cells that tamp.
## Reads the target's `position`; without one the patch reaches +x and +z.
static func patch(a: GameAuthority, pid: int, target: Dictionary) -> Array[Vector3i]:
	var mc: Vector3i = target["micro"]
	var out: Array[Vector3i] = [mc]
	if int(tamper(a, pid).get("patch", 1)) < 2:
		return out
	var n: Vector3i = target.get("normal", Vector3i.ZERO)
	var sx := 1
	var sz := 1
	if n.x != 0:
		sx = -n.x
	elif target.has("position"):
		sx = 1 if float((target["position"] as Vector3).x) >= (float(mc.x) + 0.5) * 0.5 else -1
	if n.z != 0:
		sz = -n.z
	elif target.has("position"):
		sz = 1 if float((target["position"] as Vector3).z) >= (float(mc.z) + 0.5) * 0.5 else -1
	for d in [Vector3i(sx, 0, 0), Vector3i(0, 0, sz), Vector3i(sx, 0, sz)]:
		var c: Vector3i = mc + d
		if tamps(a.world.get_micro(c.x, c.y, c.z)):
			out.append(c)
	return out


static func seconds(a: GameAuthority, pid: int) -> float:
	return float(tamper(a, pid).get("swing", 0.9))


static func progress(a: GameAuthority, mc: Vector3i) -> float:
	var m := a.world.get_micro(mc.x, mc.y, mc.z)
	return float(a.work.get(GameAuthority.work_key("tamp", mc), 0.0)) / maxf(0.01, VoxelDefs.toughness(m))


static func tamp(a: GameAuthority, pid: int, mc: Vector3i, target: Dictionary = {}) -> Dictionary:
	var m := a.world.get_micro(mc.x, mc.y, mc.z)
	if not a._in_reach(pid, GameAuthority.micro_center(mc)):
		return a._fail(pid, "Too far away.")
	if not a._rate_ok(pid, seconds(a, pid)):
		return {"ok": false, "reason": "rate"}
	var power := float(tamper(a, pid).get("power", 0.25))
	var cells: Array[Vector3i] = [mc]
	if not target.is_empty():
		cells = patch(a, pid, target)
	var done := 0
	var aimed_total := 0.0
	var aimed_done := false
	for c in cells:
		var cm := a.world.get_micro(c.x, c.y, c.z)
		var key := GameAuthority.work_key("tamp", c)
		var total := float(a.work.get(key, 0.0)) + power
		var tough := VoxelDefs.toughness(cm)
		if c == mc:
			aimed_total = total / tough
		if total + 0.0001 < tough:
			a.work[key] = total
			continue
		a.work.erase(key)
		a.world.set_micro(c.x, c.y, c.z, BlockRegistry.state_of(str(TAMPS[BlockRegistry.type_name(cm)])))
		a.disturb(c)
		done += 1
		if c == mc:
			aimed_done = true
	if not aimed_done:
		return {"ok": true, "action": "tamp", "material": m, "progress": aimed_total, "removed": 0, "packed": done}
	var into := a.world.get_micro(mc.x, mc.y, mc.z)
	return {"ok": true, "action": "tamp", "material": m, "into": into, "progress": 1.0, "removed": 0, "completed": true, "packed": done}


## The crosshair line for swinging at loose cell m with what pid holds ([] if it doesn't tamp).
static func hint(a: GameAuthority, pid: int, m: int) -> Array:
	if not tamps(m):
		return []
	if tamper(a, pid).is_empty():
		return ["Hold LMB", "Tamp it into %s: hold a rammer, a pole, raw timber or a post" % _into_name(m), false]
	return ["Hold LMB", "Tamp it down into %s%s" % [_into_name(m), " (a 2 by 2 patch)" if int(tamper(a, pid).get("patch", 1)) > 1 else ""], true]


static func _into_name(m: int) -> String:
	return "a gravel path" if str(TAMPS[BlockRegistry.type_name(m)]) == "packed_gravel" else "packed earth"
