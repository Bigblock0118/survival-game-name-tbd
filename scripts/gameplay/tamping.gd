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
## Gravel tamps into a gravel path (Block, 2026-12-20: give gravel a building
## use), which stands and is quick to walk on (Trails.ground_speed).

## Loose block type -> the block it is tamped into.
const TAMPS := {"loose_dirt": "packed_earth", "loose_clay": "packed_earth", "loose_gravel": "packed_gravel", "gravel": "packed_gravel"}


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


static func seconds(a: GameAuthority, pid: int) -> float:
	return float(tamper(a, pid).get("swing", 0.9))


static func progress(a: GameAuthority, mc: Vector3i) -> float:
	var m := a.world.get_micro(mc.x, mc.y, mc.z)
	return float(a.work.get(GameAuthority.work_key("tamp", mc), 0.0)) / maxf(0.01, VoxelDefs.toughness(m))


static func tamp(a: GameAuthority, pid: int, mc: Vector3i) -> Dictionary:
	var m := a.world.get_micro(mc.x, mc.y, mc.z)
	if not a._in_reach(pid, GameAuthority.micro_center(mc)):
		return a._fail(pid, "Too far away.")
	if not a._rate_ok(pid, seconds(a, pid)):
		return {"ok": false, "reason": "rate"}
	var key := GameAuthority.work_key("tamp", mc)
	var total := float(a.work.get(key, 0.0)) + float(tamper(a, pid).get("power", 0.25))
	var tough := VoxelDefs.toughness(m)
	if total + 0.0001 < tough:
		a.work[key] = total
		return {"ok": true, "action": "tamp", "material": m, "progress": total / tough, "removed": 0}
	a.work.erase(key)
	var into := BlockRegistry.state_of(str(TAMPS[BlockRegistry.type_name(m)]))
	a.world.set_micro(mc.x, mc.y, mc.z, into)
	a.disturb(mc)
	return {"ok": true, "action": "tamp", "material": m, "into": into, "progress": 1.0, "removed": 0, "completed": true}


## The crosshair line for swinging at loose cell m with what pid holds ([] if it doesn't tamp).
static func hint(a: GameAuthority, pid: int, m: int) -> Array:
	if not tamps(m):
		return []
	if tamper(a, pid).is_empty():
		return ["Hold LMB", "Tamp it into %s: hold a rammer, a pole, raw timber or a post" % _into_name(m), false]
	return ["Hold LMB", "Tamp it down into %s" % _into_name(m), true]


static func _into_name(m: int) -> String:
	return "a gravel path" if str(TAMPS[BlockRegistry.type_name(m)]) == "packed_gravel" else "packed earth"
