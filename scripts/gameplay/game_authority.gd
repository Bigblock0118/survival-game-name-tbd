class_name GameAuthority
extends Node
## The single gateway for world changes. Input/UI code calls request_*; this
## node validates (reach, tool, swing rate, inventory room) and applies the
## change. Crafting (Workpieces) and gathering (Gathering) are static helpers
## that it forwards to. The tool used is always the item in the player's selected hotbar
## slot, read here, never claimed by the caller. Tools wear with use.
## Survival meters (M3) live here too: each player's "vitals" are stepped in
## game time by survive_now(), and eating, drinking and sleeping are requests.
## In solo it runs in-process; for co-op these calls become client->server
## messages and this node runs on the host.

signal feedback(player_id: int, text: String)
signal inventory_changed(player_id: int)
signal player_died(player_id: int, cause: String, at: Vector3)
signal player_respawned(player_id: int, pos: Vector3)

const EYE_HEIGHT := 1.62

var world: VoxelWorld
var entities: EntityManager
var clock: GameClock
var players := {}          # id -> {"pos": Vector3, "inv": Inventory dict, "last_swing": int}
var work := {}             # persistent world workpieces, e.g. "cut:x,y,z" -> swings done
var grass := TallGrass.new_state()   # pulled tall grass stands (see TallGrass)
## Granular slumping runs in waves so a collapse visibly cascades: each wave
## checks the cells queued by the previous one.
const SETTLE_WAVE_SECONDS := 0.06
const SETTLE_WAVE_BUDGET := 4000
const HORIZONTAL := [Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(-1, 0, 0), Vector3i(0, 0, -1)]
var _settle_next := {}     # Vector3i -> true, cells to check in the next wave
var _settle_accum := 0.0
var _cure_accum := 0.0
var cured_until := -1.0    # game hour that curing has been applied up to
var survived_until := -1.0  # game hour that survival meters have been stepped to
## Warmth hooks: name -> Callable(pid: int) -> float, degrees C added to the
## air the player feels. Fire (M4) and shelter (M5) register here.
var warmth_sources := {}
var debug_warmth_c := 0.0   # F6 stand-in for fire and shelter
var survival_frozen := false   # F6 / tests: meters don't change
const MAX_SURVIVAL_HOURS := 48.0   # longer jumps (debug) skip the excess
## Milliseconds source for swing-rate validation (tests replace it).
var now_ms: Callable = func() -> int: return Time.get_ticks_msec()


func setup(w: VoxelWorld, e: EntityManager, c: GameClock) -> void:
	world = w
	entities = e
	clock = c
	warmth_sources["fire"] = func(pid: int) -> float: return Fires.warmth_for(self, pid)


func add_player(id: int, pos: Vector3) -> void:
	if not players.has(id):
		players[id] = {"pos": pos, "inv": Inventory.create(), "last_swing": -100000, "spawn": pos,
			"vitals": Survival.new_vitals(), "active_until": -1.0, "deaths": 0}
	else:
		players[id]["pos"] = pos
	players[id]["move_m"] = 0.0
	players[id]["last_sip"] = -100000


func update_player_position(id: int, pos: Vector3) -> void:
	var d := (players[id]["pos"] as Vector3).distance_to(pos)
	if d < 3.0:   # larger jumps are teleports (respawn, load), not walking
		players[id]["move_m"] = float(players[id].get("move_m", 0.0)) + d
	players[id]["pos"] = pos


func vitals(id: int) -> Dictionary:
	return players[id]["vitals"]


func inventory(id: int) -> Dictionary:
	return players[id]["inv"]


func count_item(id: int, item: String) -> int:
	return Inventory.count_item(inventory(id), item)


## Crafting skill 0-100 for a kind of work ("knap", "carve", "" = assembly).
func skill_level(id: int, kind: String) -> float:
	return Skills.level(players[id], kind) if players.has(id) else 0.0


# --------------------------------------------------------------------------
# Carrying
# --------------------------------------------------------------------------

func carry_kg(pid: int) -> float:
	return Inventory.weight(inventory(pid))


## Weight at which the player is as slow as they get. Not a limit: slots and
## stack sizes decide how much fits.
func heavy_kg() -> float:
	return float(GameData.carry_cfg()["heavy_kg"])


## Movement speed multiplier from carried weight (1 = unhindered).
func load_speed_factor(pid: int) -> float:
	var c := GameData.carry_cfg()
	var w := carry_kg(pid)
	var lo := float(c["comfortable_kg"])
	var hi := float(c["heavy_kg"])
	if w <= lo:
		return 1.0
	return lerpf(1.0, float(c["slowest_speed"]), clampf((w - lo) / maxf(hi - lo, 0.001), 0.0, 1.0))


## Movement speed multiplier: carried weight times the body's state.
func speed_factor(pid: int) -> float:
	return load_speed_factor(pid) * Survival.speed_mult(vitals(pid))


func can_sprint_load(pid: int) -> bool:
	return carry_kg(pid) <= float(GameData.carry_cfg()["no_sprint_above_kg"])


func can_sprint(pid: int) -> bool:
	return can_sprint_load(pid) and Survival.can_sprint(vitals(pid))


## Add a stack (as much as fits in free slots and stacks).
## Returns how many units were taken.
func give_stack(pid: int, st: Dictionary) -> int:
	var n := Inventory.add(inventory(pid), st)
	if n > 0:
		inventory_changed.emit(pid)
	return n


## Convenience: give n of an item made from its default materials.
func give(pid: int, item: String, n: int) -> int:
	if n <= 0 or not GameData.has_item(item):
		return 0
	return give_stack(pid, Quality.make_stack(item, n))


## Remove n of an item from anywhere in the inventory. False if not enough.
func take(pid: int, item: String, n: int) -> bool:
	if count_item(pid, item) < n:
		return false
	Inventory.take_item(inventory(pid), item, n)
	inventory_changed.emit(pid)
	return true


## Would one more unit of `item` fit in a slot? Returns "" or why not.
func _room_for(pid: int, item: String) -> String:
	var test: Dictionary = inventory(pid).duplicate(true)
	if Inventory.add(test, Quality.make_stack(item, 1)) == 1:
		return ""
	return "No room for %s: hotbar and basket are full." % ItemDefs.item_name(item).to_lower()


## [tool_id, quality] of what the player works with: the selected hotbar item
## if it is a tool, otherwise bare hands.
func held_tool(pid: int) -> Array:
	var st = Inventory.held(inventory(pid))
	if st != null and ToolDefs.is_tool_item(st["item"]):
		return [st["item"], float(st["q"])]
	return [ToolDefs.HAND, -1.0]


## Debug (F6): the test kit from data/items.json, added to what the player
## has (nothing is overwritten). Items marked "ground" are dropped beside `at`.
func give_test_kit(pid: int, at: Vector3) -> void:
	var kit := GameData.test_kit()
	var inv := inventory(pid)
	if kit.get("back", "") != "" and inv["back"][0] == null:
		inv["back"][0] = Quality.make_stack(kit["back"])
	var bar: Array = kit.get("hotbar", [])
	for i in bar.size():
		var st := Quality.make_stack(bar[i])
		if i < Inventory.hotbar_size(inv) and inv["hotbar"][i] == null:
			inv["hotbar"][i] = st
		elif Inventory.add(inv, st) == 0:
			_spawn_item(st, at)
	var k := 0
	for iid in kit.get("ground", []):
		var p := at + Vector3(1.0 + k * 0.6, 0.0, 0.8)
		p.y = world.ground_height_at(p.x, p.z, at.y + 2.0)
		_spawn_item(Quality.make_stack(iid), p)
		k += 1
	inventory_changed.emit(pid)


func _spawn_item(st: Dictionary, pos: Vector3) -> int:
	var e := st.duplicate(true)
	e["type"] = "item"
	e["pos"] = pos
	return entities.add(e, true)


## The stack data of a dropped-item entity.
static func entity_stack(e: Dictionary) -> Dictionary:
	var st := {}
	for k in e:
		if not k in ["type", "pos", "id"]:
			st[k] = e[k]
	st["count"] = int(st.get("count", 1))
	st["q"] = float(st.get("q", -1.0))
	if not st.has("state"):
		st["state"] = {}
	return st


func _fail(pid: int, text: String) -> Dictionary:
	if text != "":
		feedback.emit(pid, text)
	return {"ok": false, "reason": text}


func _eye(pid: int) -> Vector3:
	return (players[pid]["pos"] as Vector3) + Vector3(0, EYE_HEIGHT, 0)


func _in_reach(pid: int, point: Vector3) -> bool:
	return _eye(pid).distance_to(point) <= ToolDefs.REACH + 0.75


## Swing-rate check: the client paces swings, the authority refuses ones
## that arrive faster than the tool allows.
func _rate_ok(pid: int, swing_seconds: float) -> bool:
	var now: int = now_ms.call()
	var last: int = players[pid]["last_swing"]
	if now - last < int(swing_seconds * 1000.0 * 0.9):
		return false
	players[pid]["last_swing"] = now
	# A swing is work: it counts as full exertion for a couple of game minutes.
	players[pid]["active_until"] = clock.hours + float(Survival.cfg("activity")["work_minutes"]) / 60.0
	return true


func _asleep(pid: int) -> bool:
	return bool(vitals(pid).get("asleep", false))


func _closest_on(pid: int, box: AABB) -> Vector3:
	var eye := _eye(pid)
	return Vector3(clampf(eye.x, box.position.x, box.end.x), clampf(eye.y, box.position.y, box.end.y),
		clampf(eye.z, box.position.z, box.end.z))


static func micro_center(m: Vector3i) -> Vector3:
	return (Vector3(m) + Vector3(0.5, 0.5, 0.5)) * VoxelDefs.MICRO_SIZE


static func work_key(kind: String, b: Vector3i) -> String:
	return "%s:%d,%d,%d" % [kind, b.x, b.y, b.z]


static func block_of(mc: Vector3i) -> Vector3i:
	return Vector3i(mc.x >> 1, mc.y >> 1, mc.z >> 1)


## Seconds the client should wait between swings at this target, with the
## held tool (or bare hands when `hand` is true: the E scoop).
func swing_seconds(pid: int, target: Dictionary, hand := false) -> float:
	var ht := [ToolDefs.HAND, -1.0] if hand else held_tool(pid)
	var tool_id: String = ht[0]
	if target.get("kind", "") == "entity":
		var e := entities.get_entity(target["id"])
		match e.get("type", ""):
			"tree", "log":
				if Gathering.can_strip(tool_id) and e["species"] == "birch":
					return Gathering.strip_seconds(tool_id, ht[1])
				if ToolDefs.can_chop(tool_id):
					return ToolDefs.chop_time(tool_id, ht[1])
			"workpiece":
				return Workpieces.swing_seconds(self, pid, e)
			"fire":
				return Fires.stroke_seconds(tool_id, ht[1]) if Fires.can_ignite(tool_id) else 0.0
		return 0.0
	if target.get("kind", "") == "voxel":
		var mc: Vector3i = target["micro"]
		var b := block_of(mc)
		var bm := world.get_block(b.x, b.y, b.z)
		var cutting := ToolDefs.can_cut(tool_id, bm)
		return ToolDefs.swing_time(tool_id, bm if cutting else world.get_micro(mc.x, mc.y, mc.z), cutting, ht[1])
	return 0.0


## Progress (0..1) of the work stored on a target: cell damage, spade cut,
## or chopping. Used by the HUD and the highlight.
func work_progress(pid: int, target: Dictionary) -> float:
	var tool_id: String = held_tool(pid)[0]
	match target.get("kind", ""):
		"voxel":
			var mc: Vector3i = target["micro"]
			var b := block_of(mc)
			if ToolDefs.can_cut(tool_id, world.get_block(b.x, b.y, b.z)):
				return float(work.get(work_key("cut", b), 0)) / ToolDefs.cut_swings(tool_id, world.get_block(b.x, b.y, b.z))
			var m := world.get_micro(mc.x, mc.y, mc.z)
			return float(work.get(work_key("cell", mc), 0.0)) / VoxelDefs.TOUGHNESS[m] if VoxelDefs.SOLID[m] == 1 else 0.0
		"entity":
			var e := entities.get_entity(int(target["id"]))
			match e.get("type", ""):
				"tree":
					return float(e["chops"]) / float(e["required"])
				"log":
					return float(e.get("buck", 0)) / float(Gathering.buck_needed(e))
				"workpiece":
					return Crafting.progress(e)
				"fire":
					var ht := held_tool(pid)
					var need := Fires.strokes_needed(e, ht[0], ht[1], Survival.craft_mult(vitals(pid)))
					return float(e.get("drill", 0)) / need if need > 0 else 0.0
	return 0.0


# --------------------------------------------------------------------------
# Swing (primary action)
# --------------------------------------------------------------------------

func request_swing(pid: int, target: Dictionary) -> Dictionary:
	if not players.has(pid) or _asleep(pid):
		return _fail(pid, "")
	var ht := held_tool(pid)
	match target.get("kind", ""):
		"entity":
			return _swing_entity(pid, ht[0], ht[1], int(target["id"]))
		"voxel":
			return _swing_voxel(pid, ht[0], ht[1], target["micro"])
	return _fail(pid, "")


## Collect a loose cell by hand, whatever is selected (hold E).
func request_scoop(pid: int, target: Dictionary) -> Dictionary:
	if not players.has(pid) or target.get("kind", "") != "voxel" or _asleep(pid):
		return _fail(pid, "")
	var mc: Vector3i = target["micro"]
	if not VoxelDefs.is_loose(world.get_micro(mc.x, mc.y, mc.z)):
		return _fail(pid, "")
	return _swing_voxel(pid, ToolDefs.HAND, -1.0, mc)


func _swing_voxel(pid: int, tool_id: String, q: float, mc: Vector3i) -> Dictionary:
	var m := world.get_micro(mc.x, mc.y, mc.z)
	if VoxelDefs.SOLID[m] == 0:
		return _fail(pid, "")
	if not _in_reach(pid, micro_center(mc)):
		return _fail(pid, "Too far away.")
	if VoxelDefs.HARVEST_CLASS[m] == VoxelDefs.CLASS_UNBREAKABLE:
		return _fail(pid, "%s cannot be broken." % VoxelDefs.material_name(m))
	var b := block_of(mc)
	var bm := world.get_block(b.x, b.y, b.z)
	var cutting := ToolDefs.can_cut(tool_id, bm)
	var swing := ToolDefs.swing_time(tool_id, bm if cutting else m, cutting, q)
	if swing <= 0.0:
		var tool_name := ToolDefs.label(tool_id).to_lower()
		match ToolDefs.action_for(m):
			"scoop":
				return _fail(pid, "%s is loose: scoop it up by hand (hold E) or with a spade. A %s only breaks ground up." % [
					VoxelDefs.material_name(m), GameData.item(tool_id).get("name", tool_id).to_lower()])
			"break":
				return _fail(pid, "%s is too hard to break with %s." % [VoxelDefs.material_name(m), tool_name])
		return _fail(pid, "You can't dig %s with %s." % [VoxelDefs.material_name(m).to_lower(), tool_name])
	if ToolDefs.action_for(m) == "scoop" and not cutting:
		var why := _room_for(pid, VoxelDefs.CELL_YIELD[m])
		if why != "":
			return _fail(pid, why)
	if not _rate_ok(pid, swing):
		return {"ok": false, "reason": "rate"}
	var res := _cut(pid, tool_id, b, bm) if cutting else _hit_cell(pid, tool_id, mc, m)
	_wear_held(pid, tool_id, m, res)
	return res


## The tool in the selected slot loses durability for a swing that did work;
## at 0 it breaks and the slot empties.
func _wear_held(pid: int, tool_id: String, m: int, res: Dictionary) -> void:
	if tool_id == ToolDefs.HAND or not res.get("ok", false):
		return
	var inv := inventory(pid)
	var st = Inventory.held(inv)
	if st == null or st["item"] != tool_id:
		return
	if Durability.wear(st, Durability.wear_cost(tool_id, m)):
		inv["hotbar"][Inventory.selected(inv)] = null
		res["broke"] = tool_id
		feedback.emit(pid, "Your %s broke." % ToolDefs.label(tool_id).to_lower())
	inventory_changed.emit(pid)


## One swing damages the aimed cell. When the damage reaches the toughness
## the cell's step completes: compact soil turns loose in place, stone turns
## to rubble in place, and a loose cell is collected as an item. Damage is
## stored on the cell (persists, saved).
func _hit_cell(pid: int, tool_id: String, mc: Vector3i, m: int) -> Dictionary:
	var action := ToolDefs.action_for(m)
	var dmg: float = ToolDefs.profile_for(tool_id, m)["damage"]
	var key := work_key("cell", mc)
	var total: float = float(work.get(key, 0.0)) + dmg
	var tough: float = VoxelDefs.TOUGHNESS[m]
	if total + 0.0001 < tough:
		work[key] = total
		return {"ok": true, "action": action, "material": m, "progress": total / tough, "removed": 0}
	work.erase(key)
	if action == "scoop":
		_remove_cell(mc)
		give(pid, VoxelDefs.CELL_YIELD[m], 1)   # room was checked before the swing
		return {"ok": true, "action": action, "material": m, "progress": 1.0, "removed": 1, "completed": true}
	var into: int = VoxelDefs.BREAKS_TO[m]
	world.set_micro(mc.x, mc.y, mc.z, into)
	work.erase(work_key("cut", block_of(mc)))
	disturb(mc)
	return {"ok": true, "action": action, "material": m, "into": into, "progress": 1.0, "removed": 0,
		"completed": true}


## Remove a cell, then let granular material around it slump and items settle.
func _remove_cell(mc: Vector3i) -> void:
	world.set_micro(mc.x, mc.y, mc.z, VoxelDefs.AIR)
	work.erase(work_key("cut", block_of(mc)))
	disturb(mc)
	_settle_items(micro_center(mc))


# --------------------------------------------------------------------------
# Granular slumping (angle of repose)
# --------------------------------------------------------------------------

## Something changed at cell p: queue every cell whose stability could depend
## on it (p itself, the cell above, the 4 side cells and the 4 above those).
func disturb(p: Vector3i) -> void:
	_settle_next[p] = true
	var up := p + Vector3i(0, 1, 0)
	_settle_next[up] = true
	for h in HORIZONTAL:
		_settle_next[p - h] = true
		_settle_next[up - h] = true


func settling() -> bool:
	return not _settle_next.is_empty()


## Advance slumping by game time (called every frame by main).
## Apply curing (seasoning, retting) up to the clock's current time.
func cure_now() -> void:
	if cured_until < 0.0:
		cured_until = clock.hours
	Gathering.cure_all(self, clock.hours - cured_until)
	cured_until = clock.hours


func tick(delta: float) -> void:
	_cure_accum += delta
	if _cure_accum >= Gathering.CURE_INTERVAL:
		_cure_accum = 0.0
		cure_now()
	survive_now()
	if _settle_next.is_empty():
		_settle_accum = 0.0
		return
	_settle_accum += delta
	var waves := 0
	while _settle_accum >= SETTLE_WAVE_SECONDS and waves < 3:
		_settle_accum -= SETTLE_WAVE_SECONDS
		settle_wave()
		waves += 1


## Run waves until everything is at rest (tests, saving).
func settle_all(max_waves := 2000) -> int:
	var waves := 0
	while not _settle_next.is_empty() and waves < max_waves:
		settle_wave()
		waves += 1
	return waves


## Check every cell queued by the previous wave. Returns cells moved.
func settle_wave() -> int:
	var batch := _settle_next.keys()
	_settle_next = {}
	var moved := 0
	for i in batch.size():
		if i >= SETTLE_WAVE_BUDGET:
			_settle_next[batch[i]] = true   # carry over
			continue
		if _settle_cell(batch[i]):
			moved += 1
	return moved


## A granular cell falls straight down through air; if it rests on something
## but the drop beside it is deeper than its repose, it slides off that side
## and falls. Water counts as support for now.
func _settle_cell(c: Vector3i) -> bool:
	var m := world.get_micro(c.x, c.y, c.z)
	if m >= VoxelDefs.MATERIAL_COUNT or VoxelDefs.FALLS[m] != 1:
		return false
	var dest := c
	if world.get_micro(c.x, c.y - 1, c.z) != VoxelDefs.AIR:
		var repose: int = VoxelDefs.REPOSE[m]
		var start := (c.x * 7 + c.y * 3 + c.z * 13) & 3   # varies the side tried first
		var found := false
		for k in 4:
			var n: Vector3i = c + HORIZONTAL[(start + k) & 3]
			if not world.in_bounds_block(n.x >> 1, n.y >> 1, n.z >> 1) or world.get_micro(n.x, n.y, n.z) != VoxelDefs.AIR:
				continue
			var steep := true
			for d in range(1, repose + 1):
				if world.get_micro(n.x, n.y - d, n.z) != VoxelDefs.AIR:
					steep = false
					break
			if steep:
				dest = n
				found = true
				break
		if not found:
			return false
	while dest.y > 0 and world.get_micro(dest.x, dest.y - 1, dest.z) == VoxelDefs.AIR:
		dest.y -= 1
	world.set_micro(c.x, c.y, c.z, VoxelDefs.AIR)
	world.set_micro(dest.x, dest.y, dest.z, m)
	work.erase(work_key("cell", c))
	work.erase(work_key("cut", block_of(c)))
	work.erase(work_key("cut", block_of(dest)))
	disturb(c)
	_settle_next[dest] = true
	_settle_items(micro_center(c))
	return true


## Full-block cut with a spade. Progress is stored on the block, so stopping
## and coming back keeps it (the world-workpiece rule).
func _cut(pid: int, tool_id: String, b: Vector3i, bm: int) -> Dictionary:
	var needed := ToolDefs.cut_swings(tool_id, bm)
	var key := work_key("cut", b)
	var done := int(work.get(key, 0)) + 1
	if done < needed:
		work[key] = done
		return {"ok": true, "action": "cut", "material": bm, "progress": float(done) / needed}
	work.erase(key)
	world.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	for ci in VoxelDefs.MICRO_CELLS:
		var c := VoxelDefs.cell_coords(ci)
		work.erase(work_key("cell", b * 2 + c))
	for ci in VoxelDefs.MICRO_CELLS:
		disturb(b * 2 + VoxelDefs.cell_coords(ci))
	var item: String = ToolDefs.CUT_YIELD[bm]
	var res := {"ok": true, "action": "cut", "material": bm, "progress": 1.0, "completed": true, "removed": 8}
	if give(pid, item, 1) == 0:
		# No room: the block is left lying in its hole.
		var at := Vector3(b) + Vector3(0.5, 0.0, 0.5)
		at.y = world.ground_height_at(at.x, at.z, at.y + 0.5)
		res["item_entity"] = _spawn_item(Quality.make_stack(item, 1), at)
		feedback.emit(pid, "Cut out an intact %s, but you have no room for it: it's left in the hole." % ItemDefs.item_name(item).to_lower())
	_settle_items(Vector3(b) + Vector3(0.5, 0.5, 0.5))
	return res


func _swing_entity(pid: int, tool_id: String, q: float, id: int) -> Dictionary:
	var e := entities.get_entity(id)
	if e.is_empty():
		return _fail(pid, "")
	if not _in_reach(pid, _closest_on(pid, EntityManager.aabb_of(e))):
		return _fail(pid, "Too far away.")
	if e["type"] == "workpiece":
		return Workpieces.swing(self, pid, id)
	if e["type"] == "fire":
		return Fires.drill(self, pid, id, e, tool_id, q)
	if (e["type"] == "tree" or e["type"] == "log") and Gathering.can_strip(tool_id):
		return Gathering.strip(self, pid, id, e, tool_id, q)
	if e["type"] == "log" and ToolDefs.can_chop(tool_id):
		return Gathering.buck(self, pid, id, e, tool_id, q)
	if e["type"] == "log":
		return _fail(pid, "Cut raw timber from a log with an axe; peel birch bark with a sharp flake.")
	if e["type"] != "tree":
		return _fail(pid, "Nothing to do here with %s (press E)." % ToolDefs.label(tool_id).to_lower())
	if not ToolDefs.can_chop(tool_id):
		return _fail(pid, "You need an axe to fell a tree.")
	if not _rate_ok(pid, ToolDefs.chop_time(tool_id, q)):
		return {"ok": false, "reason": "rate"}
	var had_notch: bool = int(e["notch"]) >= 0
	var side := TreeLogic.chop(e, players[pid]["pos"])
	if not had_notch and int(e["notch"]) >= 0:
		feedback.emit(pid, "Notch cut on the %s side. Back-cut from the %s side to drop it %s." % [
			TreeLogic.SIDES[side], TreeLogic.SIDES[(side + 4) % 8], TreeLogic.SIDES[side]])
	if int(e["chops"]) < int(e["required"]):
		entities.changed(id)
		var r := {"ok": true, "action": "chop", "progress": float(e["chops"]) / float(e["required"]), "side": side}
		_wear_held(pid, tool_id, -1, r)
		return r
	var fall := TreeLogic.fall_direction(e)
	var dir: Vector3 = fall[0]
	var quality: String = fall[1]
	var parts := TreeLogic.fell(e, dir)
	entities.remove(id)
	var stump_id := entities.add(parts[0], false)
	parts[1]["bark"] = Gathering.BARK_ON_LOG - (Gathering.BARK_ON_TREE - Gathering.bark_left(e))
	var log_id := entities.add(parts[1], true)
	for st in Gathering.crown_sticks(e, dir, float(parts[1]["length"])):
		var sp_pos: Vector3 = st["pos"]
		st.erase("pos")
		_spawn_item(st, Vector3(sp_pos.x, world.ground_height_at(sp_pos.x, sp_pos.z, sp_pos.y + 3.0), sp_pos.z))
	var sp: Dictionary = TreeLogic.SPECIES[e["species"]]
	var to_player: Vector3 = (players[pid]["pos"] as Vector3) - (e["pos"] as Vector3)
	to_player.y = 0.0
	var toward_you := to_player.length() > 0.01 and dir.dot(to_player.normalized()) > 0.6
	var how: String = {"clean": "Clean fell: it dropped where you notched it.",
		"rough": "Rough fell: the back cut was off-line and it twisted.",
		"one-sided": "Cut from one side only: it fell toward the cut.",
		"uncontrolled": "No notch: it went with its lean."}[quality]
	feedback.emit(pid, "The %s falls. %s%s" % [sp["name"].to_lower(), how,
		"  It came down toward you!" if toward_you else ""])
	var res := {"ok": true, "action": "chop", "progress": 1.0, "completed": true, "stump": stump_id,
		"log": log_id, "quality": quality, "dir": dir, "toward_player": toward_you}
	_wear_held(pid, tool_id, -1, res)
	return res


# --------------------------------------------------------------------------
# Interact / place / drop
# --------------------------------------------------------------------------

func request_interact(pid: int, target: Dictionary) -> Dictionary:
	match target.get("kind", ""):
		"entity":
			var e := entities.get_entity(int(target["id"]))
			if e.is_empty():
				return _fail(pid, "")
			if not _in_reach(pid, _closest_on(pid, EntityManager.aabb_of(e))):
				return _fail(pid, "Too far away.")
			match e["type"]:
				"item":
					return _pickup(pid, int(target["id"]), e)
				"plant":
					return Gathering.gather_plant(self, pid, int(target["id"]), e)
				"workpiece":
					return {"ok": true, "action": "workpiece", "id": int(target["id"])}
				"fire":
					return Fires.interact(self, pid, int(target["id"]), e)
			feedback.emit(pid, TreeLogic.describe(e))
			return {"ok": true, "action": "inspect"}
		"voxel":
			var mc: Vector3i = target["micro"]
			var b := block_of(mc)
			if TallGrass.at_block(self, b) >= 0.0 and _in_reach(pid, micro_center(mc)):
				return TallGrass.gather(self, pid, b)
			var m := world.get_micro(mc.x, mc.y, mc.z)
			var left := 0
			for v in world.get_cells(b.x, b.y, b.z):
				if VoxelDefs.SOLID[v] == 1:
					left += 1
			var extra := ""
			if work.has(work_key("cell", mc)):
				extra += "  Cell %.0f%% worked." % (100.0 * float(work[work_key("cell", mc)]) / VoxelDefs.TOUGHNESS[m])
			if work.has(work_key("cut", b)):
				extra += "  Spade cut in progress."
			feedback.emit(pid, "%s. Block has %d/8 cells.%s" % [VoxelDefs.material_name(m), left, extra])
			return {"ok": true, "action": "inspect"}
	return _fail(pid, "")


## Place one unit from inventory slot `addr` ("" = the selected hotbar slot)
## at the aimed face.
func request_place(pid: int, addr: String, target: Dictionary) -> Dictionary:
	if addr == "":
		addr = Inventory.selected_addr(inventory(pid))
	var st = Inventory.get_slot(inventory(pid), addr)
	if st == null:
		return _fail(pid, "Nothing selected to place.")
	var item: String = st["item"]
	if target.get("kind", "") == "entity":
		var fe := entities.get_entity(int(target["id"]))
		if fe.get("type", "") == "fire":
			return Fires.add(self, pid, int(target["id"]), fe, addr)
	if Fires.is_tinder(item):
		return Fires.lay_new(self, pid, addr, target)
	if Survival.is_food(item):
		return request_eat(pid, addr)
	if not GameData.recipes_for_input(item).is_empty():
		return Workpieces.place(self, pid, addr, target)
	if target.get("kind", "") != "voxel":
		return _fail(pid, "Aim at the ground or a block face.")
	if ItemDefs.places_block(item) >= 0:
		return _place_block(pid, addr, item, target)
	if ItemDefs.places_cell(item) >= 0:
		return _place_cell(pid, addr, item, target)
	return _fail(pid, "%s can't be placed." % ItemDefs.item_name(item))


func _blocked_by_bodies(pid: int, box: AABB) -> String:
	for p in players.values():
		var pp: Vector3 = p["pos"]
		if box.intersects(AABB(pp - Vector3(0.3, 0, 0.3), Vector3(0.6, 1.75, 0.6))):
			return "You're standing there."
	for a in entities.colliders_near(box.get_center()):
		if box.intersects(a):
			return "Something is in the way."
	return ""


## Intact cut block -> whole 1 m block of its cut material.
func _place_block(pid: int, addr: String, item: String, target: Dictionary) -> Dictionary:
	var b := block_of(target["micro"] + target["normal"])
	if not world.in_bounds_block(b.x, b.y, b.z):
		return _fail(pid, "Out of bounds.")
	var cur := world.get_block(b.x, b.y, b.z)
	if cur != VoxelDefs.AIR and cur != VoxelDefs.WATER:
		return _fail(pid, "An intact block needs a fully clear %s space." % Units.length(1.0, 0))
	var box := AABB(Vector3(b), Vector3.ONE)
	if not _in_reach(pid, box.get_center()):
		return _fail(pid, "Too far away.")
	var why := _blocked_by_bodies(pid, box)
	if why != "":
		return _fail(pid, why)
	Inventory.remove(inventory(pid), addr, 1)
	inventory_changed.emit(pid)
	world.set_block(b.x, b.y, b.z, ItemDefs.places_block(item))
	return {"ok": true, "action": "place", "block": b, "position": box.get_center()}


## Loose item -> one 0.5 m cell of its loose/rubble form. It drops until it
## rests on something solid.
func _place_cell(pid: int, addr: String, item: String, target: Dictionary) -> Dictionary:
	var c: Vector3i = target["micro"] + target["normal"]
	var b := block_of(c)
	if not world.in_bounds_block(b.x, b.y, b.z):
		return _fail(pid, "Out of bounds.")
	var cur := world.get_micro(c.x, c.y, c.z)
	if cur == VoxelDefs.WATER:
		return _fail(pid, "Can't place into water yet.")
	if cur != VoxelDefs.AIR:
		return _fail(pid, "That space is taken.")
	while c.y > 0 and world.get_micro(c.x, c.y - 1, c.z) == VoxelDefs.AIR:
		c.y -= 1
	if world.get_micro(c.x, c.y - 1, c.z) == VoxelDefs.WATER:
		return _fail(pid, "Can't place into water yet.")
	var center := micro_center(c)
	if not _in_reach(pid, center) and not _in_reach(pid, micro_center(target["micro"])):
		return _fail(pid, "Too far away.")
	var why := _blocked_by_bodies(pid, AABB(Vector3(c) * 0.5, Vector3.ONE * 0.5))
	if why != "":
		return _fail(pid, why)
	Inventory.remove(inventory(pid), addr, 1)
	inventory_changed.emit(pid)
	world.set_micro(c.x, c.y, c.z, ItemDefs.places_cell(item))
	_settle_next[c] = true   # it may slump off a steep edge
	return {"ok": true, "action": "place", "cell": c, "position": center}


## Drop `count` units (-1 = all) from a slot onto the ground at `at`.
## A dropped basket keeps its contents.
func request_drop(pid: int, addr: String, count: int, at: Vector3) -> Dictionary:
	var st = Inventory.get_slot(inventory(pid), addr)
	if st == null:
		return _fail(pid, "Nothing to drop.")
	if (players[pid]["pos"] as Vector3).distance_to(at) > 3.0:
		return _fail(pid, "Too far away.")
	var piece := Inventory.remove(inventory(pid), addr, int(st["count"]) if count < 0 else count)
	inventory_changed.emit(pid)
	var y := world.ground_height_at(at.x, at.z, at.y + 1.0)
	var id := _spawn_item(piece, Vector3(at.x, y, at.z))
	return {"ok": true, "action": "drop", "id": id, "count": int(piece["count"])}


## Pick up a dropped item: as much as fits; the rest stays on the ground.
func _pickup(pid: int, id: int, e: Dictionary) -> Dictionary:
	var st := entity_stack(e)
	var n := give_stack(pid, st)
	if n <= 0:
		var why := _room_for(pid, st["item"])
		return _fail(pid, why if why != "" else "Can't pick that up.")
	if n >= int(st["count"]):
		entities.remove(id)
		return {"ok": true, "action": "pickup", "count": n}
	e["count"] = int(st["count"]) - n
	entities.changed(id)
	feedback.emit(pid, "Picked up %d; the rest doesn't fit." % n)
	return {"ok": true, "action": "pickup", "count": n, "partial": true}


# --------------------------------------------------------------------------
# Inventory requests
# --------------------------------------------------------------------------

## Move units between slots (merge, move into an empty slot, or swap).
func request_move(pid: int, from: String, to: String, count := -1) -> Dictionary:
	var why := Inventory.move(inventory(pid), from, to, count)
	if why != "":
		return _fail(pid, why)
	inventory_changed.emit(pid)
	return {"ok": true, "action": "move"}


## Keys 1-6 / mouse wheel: choose the hotbar slot you hold.
func request_select(pid: int, index: int) -> Dictionary:
	var inv := inventory(pid)
	inv["sel"] = posmod(index, Inventory.hotbar_size(inv))
	inventory_changed.emit(pid)
	return {"ok": true, "action": "select", "sel": inv["sel"]}


## Shift-click: send a stack between the hotbar and the basket.
func request_quick_move(pid: int, addr: String) -> Dictionary:
	var why := Inventory.quick_move(inventory(pid), addr)
	if why != "":
		return _fail(pid, why)
	inventory_changed.emit(pid)
	return {"ok": true, "action": "move"}


# --------------------------------------------------------------------------
# Crafting requests (Workpieces does the work)
# --------------------------------------------------------------------------

## Choose what to make from a workpiece (only before work starts).
func request_craft_choose(pid: int, id: int, recipe_id: String) -> Dictionary:
	return Workpieces.choose(self, pid, id, recipe_id)


## Pattern workpiece, before the first strike: move ("left", "right", "up",
## "down"), turn or flip ("flip", "flip_v") the outline on the stock.
func request_craft_orient(pid: int, id: int, op: String) -> Dictionary:
	return Workpieces.orient(self, pid, id, op)


## Pattern workpiece: strike/carve away grid cell `cell` with the held tool.
func request_craft_strike(pid: int, id: int, cell: int) -> Dictionary:
	return Workpieces.strike(self, pid, id, cell)


## Take an untouched workpiece back, or abandon a started one.
func request_craft_take_back(pid: int, id: int) -> Dictionary:
	return Workpieces.take_back(self, pid, id)


## Debug only (F6 spawn panel): add a ready-made stack; whatever doesn't fit
## is dropped at the player's feet.
func debug_give_stack(pid: int, st: Dictionary) -> int:
	var n := Inventory.add(inventory(pid), st)
	if n < int(st["count"]):
		var rest := st.duplicate(true)
		rest["count"] = int(st["count"]) - n
		var p: Vector3 = players[pid]["pos"]
		_spawn_item(rest, Vector3(p.x, world.ground_height_at(p.x, p.z, p.y + 1.0), p.z))
	inventory_changed.emit(pid)
	return n


## Debug: move the clock forward (never back), then cure everything for the
## skipped time at once, so the inventory shows it straight away.
func debug_skip_hours(pid: int, h: float) -> void:
	if h <= 0.0:
		return
	clock.hours += h
	cure_now()
	inventory_changed.emit(pid)


## Items resting near an edit drop onto whatever is below them now.
func _settle_items(near: Vector3) -> void:
	for id in entities.items_near(near, 2.5):
		var e := entities.get_entity(id)
		var p: Vector3 = e["pos"]
		var y := world.ground_height_at(p.x, p.z, p.y + 0.1)
		if absf(y - p.y) > 0.001:
			e["pos"] = Vector3(p.x, y, p.z)
			entities.changed(id)


func to_save() -> Dictionary:
	settle_all()
	return {"players": players.duplicate(true), "work": work.duplicate(), "cured_until": cured_until,
		"survived_until": survived_until, "grass": TallGrass.to_save(grass)}


func from_save(d: Dictionary) -> void:
	players = (d["players"] as Dictionary).duplicate(true)
	work = (d["work"] as Dictionary).duplicate()
	cured_until = float(d.get("cured_until", -1.0))
	survived_until = float(d.get("survived_until", -1.0))
	grass = TallGrass.from_save(d.get("grass"))
	_settle_next = {}
	for pid in players:
		players[pid]["last_swing"] = -100000
		players[pid]["last_sip"] = -100000
		players[pid]["move_m"] = 0.0
		inventory_changed.emit(pid)
	_update_time_scale()


# --------------------------------------------------------------------------
# Survival meters (M3). Survival does the maths; this applies it per player.
# --------------------------------------------------------------------------

## Degrees C added to the air this player feels, by source (fire, shelter...).
func warmth_breakdown(pid: int) -> Dictionary:
	var out := {}
	for k in warmth_sources:
		var c: float = float((warmth_sources[k] as Callable).call(pid))
		if absf(c) > 0.001:
			out[k] = c
	if absf(debug_warmth_c) > 0.001:
		out["debug warmth"] = debug_warmth_c
	return out


func warmth_c(pid: int) -> float:
	var t := 0.0
	for k in warmth_sources:
		t += float((warmth_sources[k] as Callable).call(pid))
	return t + debug_warmth_c


func air_c() -> float:
	return Survival.air_c(clock.hours)


## Air plus warmth sources: what the player's body feels now.
func felt_c(pid: int) -> float:
	return air_c() + warmth_c(pid)


## How deep the water is where the player stands, in metres (0 = dry).
## The water line is the top of the column of water cells from the feet up.
func water_depth(pid: int) -> float:
	var p: Vector3 = players[pid]["pos"]
	var x := floori(p.x * 2.0)
	var z := floori(p.z * 2.0)
	var y := floori((p.y + 0.05) * 2.0)
	if world.get_micro(x, y, z) != VoxelDefs.WATER:
		return 0.0
	var top := y
	while top - y < 8 and world.get_micro(x, top + 1, z) == VoxelDefs.WATER:
		top += 1
	return maxf(0.0, (top + 1) * 0.5 - p.y)


## Movement exertion over the last `real_s` real seconds, from distance moved.
func _move_activity(pid: int, real_s: float) -> float:
	var a := Survival.cfg("activity")
	var mps := float(players[pid].get("move_m", 0.0)) / maxf(real_s, 0.001)
	if mps > float(a["sprint_above_mps"]):
		return float(a["sprint"])
	if mps > float(a["walk_above_mps"]):
		return float(a["walk"])
	return 0.0


## Step every player's meters, and every fire, up to the clock's time, in
## fixed game-minute steps (deterministic). Fires step first in each minute,
## so the warmth a player feels follows the fire as it burns down. Called
## every frame by tick().
func survive_now() -> void:
	if survived_until < 0.0 or clock.hours < survived_until:
		survived_until = clock.hours
	var step := Survival.STEP_HOURS
	if clock.hours - survived_until > MAX_SURVIVAL_HOURS:
		# Debug jumps: fires burn through the skipped time in one go.
		Fires.step_all(self, clock.hours - MAX_SURVIVAL_HOURS - survived_until)
		survived_until = clock.hours - MAX_SURVIVAL_HOURS
	var steps := int((clock.hours - survived_until) / step)
	if steps <= 0:
		return
	var real_s := steps * step * GameClock.REAL_SECONDS_PER_DAY / 24.0 / maxf(clock.time_scale, 1.0)
	var work_level := float(Survival.cfg("activity")["work"])
	var live := {}   # pid -> [move activity, water depth, status before]
	for pid in players:
		var p: Dictionary = players[pid]
		var move_act := _move_activity(pid, real_s)
		p["move_m"] = 0.0
		if not survival_frozen:
			live[pid] = [move_act, water_depth(pid), Survival.status_key(p["vitals"])]
	for i in steps:
		var t := survived_until + (i + 0.5) * step
		Fires.step_all(self, step)
		for pid in live.keys():
			var p: Dictionary = players[pid]
			var v: Dictionary = p["vitals"]
			var act := work_level if t < float(p.get("active_until", -1.0)) else float(live[pid][0])
			var ctx := {"air_c": Survival.air_c(t), "warmth_c": warmth_c(pid), "activity": act, "water_depth_m": live[pid][1]}
			for ev in Survival.step(v, step, ctx):
				if ev["kind"] == "death":
					_die(pid, ev["cause"])
					live.erase(pid)
					break
				feedback.emit(pid, ev["text"])
	for pid in live:
		var after := Survival.status_key(players[pid]["vitals"])
		if after != live[pid][2]:
			_announce_status(pid, live[pid][2], after)
	survived_until += steps * step
	_update_time_scale()


## Tell the player when a meter crosses into a new stage.
func _announce_status(pid: int, before: String, after: String) -> void:
	var b := before.split("|")
	var a := after.split("|")
	var labels := ["Body", "Water", "Food", "Rest", "Clothes"]
	for i in mini(a.size(), labels.size()):
		if i < b.size() and a[i] != b[i] and a[i] != "Asleep" and b[i] != "Asleep":
			feedback.emit(pid, "%s: %s." % [labels[i], a[i]])
	if a.size() > 5 and b.size() > 5 and a[5] != b[5] and a[5] != "":
		var groups: Dictionary = Survival.cfg("nutrition")["groups"]
		for g in a[5].split(","):
			if not b[5].split(",").has(g):
				feedback.emit(pid, "%s." % groups[g]["low_name"])


## While every player sleeps, time runs faster.
func _update_time_scale() -> void:
	if clock == null:
		return
	var all_asleep := not players.is_empty()
	for pid in players:
		if not bool(players[pid]["vitals"].get("asleep", false)):
			all_asleep = false
	clock.time_scale = float(Survival.cfg("fatigue")["sleep_time_scale"]) if all_asleep else 1.0


## Death: everything carried stays where the player fell; they start again
## at their spawn point with fresh meters.
func _die(pid: int, cause: String) -> void:
	var p: Dictionary = players[pid]
	var at: Vector3 = p["pos"]
	var inv := inventory(pid)
	var k := 0
	for addr in ["back:0"] + _hotbar_addrs(inv):
		var st = Inventory.get_slot(inv, addr)
		if st == null:
			continue
		var off := Vector3(cos(k * 1.3) * 0.5, 0.0, sin(k * 1.3) * 0.5)
		var pos := at + off
		pos.y = world.ground_height_at(pos.x, pos.z, at.y + 1.0)
		_spawn_item(st, pos)
		k += 1
	p["inv"] = Inventory.create()
	p["vitals"] = Survival.respawn_vitals()
	p["pos"] = p.get("spawn", at)
	p["move_m"] = 0.0
	p["active_until"] = -1.0
	p["deaths"] = int(p.get("deaths", 0)) + 1
	var why: String = {"hypothermia": "the cold (hypothermia)", "thirst": "thirst", "starvation": "starvation"}.get(cause, cause)
	feedback.emit(pid, "You died of %s. Everything you carried lies where you fell (%d, %d)." % [why, roundi(at.x), roundi(at.z)])
	inventory_changed.emit(pid)
	player_died.emit(pid, cause, at)
	player_respawned.emit(pid, p["pos"])
	_update_time_scale()


func _hotbar_addrs(inv: Dictionary) -> Array:
	var out := []
	for i in Inventory.hotbar_size(inv):
		out.append("hotbar:%d" % i)
	return out


## Drink a sip from the water cell `mc` (aimed at with E).
func request_drink(pid: int, mc: Vector3i) -> Dictionary:
	if not players.has(pid) or _asleep(pid):
		return _fail(pid, "")
	if world.get_micro(mc.x, mc.y, mc.z) != VoxelDefs.WATER:
		return _fail(pid, "There's no water there.")
	if not _in_reach(pid, micro_center(mc)):
		return _fail(pid, "Too far away to drink.")
	var hy := Survival.cfg("hydration")
	var now: int = now_ms.call()
	if now - int(players[pid]["last_sip"]) < int(float(hy["sip_seconds"]) * 1000.0 * 0.9):
		return {"ok": false, "reason": "rate"}
	var v := vitals(pid)
	if float(v["water"]) >= 99.5:
		return _fail(pid, "You're not thirsty.")
	players[pid]["last_sip"] = now
	Survival.drink(v)
	return {"ok": true, "action": "drink", "water": float(v["water"])}


## Eat one portion of the food in slot `addr` ("" = the selected hotbar slot).
func request_eat(pid: int, addr: String) -> Dictionary:
	if not players.has(pid) or _asleep(pid):
		return _fail(pid, "")
	if addr == "":
		addr = Inventory.selected_addr(inventory(pid))
	var st = Inventory.get_slot(inventory(pid), addr)
	if st == null or not Survival.is_food(st["item"]):
		return _fail(pid, "Select some food to eat it.")
	var item: String = st["item"]
	var v := vitals(pid)
	var why := Survival.refuse_eat(v, item)
	if why != "":
		return _fail(pid, why)
	Inventory.remove(inventory(pid), addr, 1)
	Survival.eat(v, item)
	inventory_changed.emit(pid)
	feedback.emit(pid, "You eat the %s (+%d kcal)." % [ItemDefs.item_name(item).to_lower(), int(Survival.food_of(item)["kcal"])])
	return {"ok": true, "action": "eat", "item": item}


## Lie down and sleep where you are (Z). Time runs faster once every player
## is asleep. You wake when rested, when too cold, or on request_wake.
func request_sleep(pid: int) -> Dictionary:
	if not players.has(pid):
		return _fail(pid, "")
	var v := vitals(pid)
	if _asleep(pid):
		return _fail(pid, "")
	var fa := Survival.cfg("fatigue")
	if float(v["awake"]) < float(fa["min_to_sleep"]):
		return _fail(pid, "You're not tired enough to sleep.")
	if float(v["core"]) < float(fa["sleep_min_core_c"]):
		return _fail(pid, "Too cold to sleep. Warm up first: sit by a fire.")
	if water_depth(pid) > 0.0:
		return _fail(pid, "You can't sleep in the water.")
	v["asleep"] = true
	_update_time_scale()
	return {"ok": true, "action": "sleep"}


func request_wake(pid: int) -> Dictionary:
	if not players.has(pid) or not _asleep(pid):
		return _fail(pid, "")
	vitals(pid)["asleep"] = false
	_update_time_scale()
	feedback.emit(pid, "You get up.")
	return {"ok": true, "action": "wake"}


## Process modifiers the player's state adds to what they craft now
## (fatigue, cold hands, thirst, hunger). Empty when they are fine.
func craft_mods(pid: int) -> Array:
	var m := Survival.craft_mult(vitals(pid))
	return [] if m >= 0.999 else [m]


## "Tired, mild hypothermia": the states that hold the player back now.
func body_summary(pid: int) -> String:
	var v := vitals(pid)
	var parts := PackedStringArray()
	for pair in [[Survival.rest_stage(v), "craft"], [Survival.temp_stage(v), "craft"], [Survival.water_stage(v), "craft"],
			[Survival.food_stage(v), "craft"]]:
		var st: Dictionary = pair[0]
		if not st.is_empty() and float(st.get("craft", 1.0)) < 0.999:
			parts.append(st["name"])
	var groups: Dictionary = Survival.cfg("nutrition")["groups"]
	for g in Survival.low_groups(v):
		if float(groups[g].get("craft", 1.0)) < 0.999:
			parts.append(groups[g]["name"].to_lower() + " low")
	return ", ".join(parts).to_lower()


## Debug (F6): fill every meter and warm the player up.
func debug_refill(pid: int) -> void:
	var v := Survival.new_vitals()
	v["water"] = 100.0
	v["awake"] = 0.0
	players[pid]["vitals"] = v
	_update_time_scale()
