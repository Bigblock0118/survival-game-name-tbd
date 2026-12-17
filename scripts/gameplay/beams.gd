class_name Beams
extends RefCounted
## Beams and rafters (M5 PR 3, first draft; design decided by Block, roadmap
## questions 10 and 11). A hewn beam is placed as a level run of `beam`
## blocks along x or z, low, middle or high in the block; a rafter pole as a
## sloped run of `rafter` blocks climbing away from the player at a 1:2, 1:1
## or 2:1 pitch. A run is one piece: the authority keeps one saved record per
## run in `beams` (keyed by beam id: start, direction, length, span, species,
## condition, quality and the items it was built from), and every block of
## the run keeps that id in its per-block data. A swing at any block takes the
## whole run down and gives the items back.
##
## Spans: a run rests on bearings, a solid block top or a carrying piece (a
## post, a wall panel, another beam) under one of its blocks, or a solid or
## carrying block just past either end. The longest stretch between bearings
## (a rafter: its whole sloped length) can't pass the span its wood allows:
## the "beam" role score of its species and condition (data/materials.json),
## scaled by quality. When a bearing goes, the run checks itself in Settling's
## waves and falls whole, as its items, if it no longer bears at both ends or
## a stretch grew too long (gravity, decided by Block, question 35).
##
## Rafters choose their pitch from what their top rests on: placing tries
## 1:1, then 1:2, then 2:1, and takes the first slope whose top meets a ridge
## beam, a wall or another carrying piece within its span. So the roof's
## angle and peak are set by where the ridge goes.

const DATA_KEY := "beam"
const PITCHES: Array[String] = ["1_1", "1_2", "2_1"]
const RISE := {"1_2": 0.5, "1_1": 1.0, "2_1": 2.0}


## Is block state s part of a beam or rafter run?
static func is_run_state(s: int) -> bool:
	var tn := BlockRegistry.type_name(s)
	return tn == "beam" or tn == "rafter"


## How far a beam or rafter made from stack st may span, in metres.
static func span_limit_m(st: Dictionary) -> float:
	var cfg := GameData.beam_cfg()
	var score := 50.0
	var parts: Array = (st.get("state", {}) as Dictionary).get("parts", [])
	if not parts.is_empty():
		var p: Dictionary = parts[0]
		score = Quality.suitability(str(p["material"]), str(p["condition"]), "beam")
	var q := clampf(float(st.get("q", 50.0)), 0.0, 100.0)
	var qm := lerpf(float(cfg["quality_mult_min"]), float(cfg["quality_mult_max"]), q / 100.0)
	return lerpf(float(cfg["span_min_m"]), float(cfg["span_max_m"]), score / 100.0) * qm


## Place a run from the selected beam or rafter item. Beams aimed at a side
## face run out from that face; aimed at a top face they run the way the
## player looks. Rafters climb the way the player looks.
static func place(a: GameAuthority, pid: int, addr: String, item: String, target: Dictionary) -> Dictionary:
	var world := a.world
	if target.get("kind", "") != "voxel":
		return a._fail(pid, "Aim at the ground or a block face.")
	var normal: Vector3i = target["normal"]
	var b := GameAuthority.block_of(target["micro"] + normal)
	if not world.in_bounds_block(b.x, b.y, b.z):
		return a._fail(pid, "Out of bounds.")
	var cur := world.get_block(b.x, b.y, b.z)
	if cur == VoxelDefs.WATER:
		return a._fail(pid, "Can't place that in water yet.")
	if cur != VoxelDefs.AIR:
		return a._fail(pid, "%s needs a clear space to start in." % ItemDefs.item_name(item))
	var center := Vector3(b) + Vector3(0.5, 0.5, 0.5)
	if not a._in_reach(pid, center):
		return a._fail(pid, "Too far away.")
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null:
		return a._fail(pid, "")
	var stack: Dictionary = st
	var first := ItemDefs.places_shape(item)
	var rafter := BlockRegistry.type_name(first) == "rafter"
	var d := _axis_dir(center - (a.players[pid]["pos"] as Vector3))
	if not rafter and normal.y == 0:
		d = normal
	var limit := span_limit_m(stack)
	var per := float(GameData.item(item).get("beam_length_m", 1.0))
	var held := int(stack.get("count", 1))
	var plan := {}
	if rafter:
		plan = plan_rafter(world, b, d, limit)
	else:
		var level := "low"
		if normal.y < 0:
			level = "high"
		elif normal.y == 0:
			var f := (target.get("position", center) as Vector3).y - float(b.y)
			level = "high" if f >= 0.67 else ("low" if f < 0.34 else "middle")
		plan = plan_beam(world, b, d, level, limit, maxi(1, floori(held * per + 0.001)))
	if not plan.get("ok", false):
		return a._fail(pid, "%s %s" % [ItemDefs.item_name(item), plan.get("why", "can't go there.")])
	var need := maxi(1, ceili(float(plan["length_m"]) / per - 0.001))
	if held < need:
		return a._fail(pid, "That run is %s long: it takes %d × %s, and you hold %d." % [
			Units.length(float(plan["length_m"]), 1), need, ItemDefs.item_name(item), held])
	var blocks: Array = plan["blocks"]
	var states: Array = plan["states"]
	for i in blocks.size():
		for sb in VoxelDefs.shape_boxes(int(states[i])):
			var why := Digging.blocked_by_bodies(a, AABB(Vector3(blocks[i]) + sb.position, sb.size))
			if why != "":
				return a._fail(pid, why)
	var used: Dictionary = stack.duplicate(true)
	used["count"] = need
	Inventory.remove(a.inventory(pid), addr, need)
	a.inventory_changed.emit(pid)
	var id := next_id(a)
	var parts: Array = (used.get("state", {}) as Dictionary).get("parts", [])
	var p0: Dictionary = parts[0] if not parts.is_empty() else {}
	var rec := {"kind": "rafter" if rafter else "beam", "start": b, "dir": d, "length": blocks.size(),
		"length_m": plan["length_m"], "span_m": plan["span_m"], "limit_m": limit,
		"species": p0.get("material", ""), "condition": p0.get("condition", ""), "q": used.get("q", -1.0),
		"blocks": blocks.duplicate(), "stack": used}
	if rafter:
		rec["pitch"] = plan["pitch"]
	else:
		rec["level"] = plan["level"]
	a.beams[id] = rec
	for i in blocks.size():
		var bb: Vector3i = blocks[i]
		world.set_block(bb.x, bb.y, bb.z, int(states[i]))
		world.set_block_data(bb, DATA_KEY, id, a.clock.hours)
	return {"ok": true, "action": "place", "block": b, "position": center, "shape": states[0], "beam": id,
		"blocks": blocks.size(), "used": need}


## A level beam from block b along d. Returns {ok, blocks, states, level,
## length_m, span_m} or {ok: false, why}. `cap`: most blocks a run lying on
## support the whole way may take (the items held).
static func plan_beam(world: VoxelWorld, b: Vector3i, d: Vector3i, level: String, limit: float, cap: int) -> Dictionary:
	var search := int(GameData.beam_cfg()["search_m"])
	var blocks: Array = []
	var bear: Array[float] = []
	if _holds(world, b - d):
		bear.append(0.0)
	var gap := false
	var ended := false
	var at := b
	for i in search:
		if not world.in_bounds_block(at.x, at.y, at.z) or world.get_block(at.x, at.y, at.z) != VoxelDefs.AIR:
			if _holds(world, at):
				bear.append(float(i))
				ended = true
				break
			return {"ok": false, "why": "runs into something that can't carry its end."}
		blocks.append(at)
		if _holds_below(world, at):
			bear.append(i + 0.5)
			if gap:
				ended = true
				break
		else:
			gap = true
		if bear.is_empty():
			return {"ok": false, "why": "needs something to rest its start on: a block, a post or a wall."}
		if not gap and blocks.size() >= cap:
			ended = true
			break
		at += d
	if not ended:
		if gap:
			return {"ok": false, "why": "has nothing to rest its far end on within %s." % Units.length(float(search), 0)}
	var span := _longest(bear)
	if span > limit + 0.001:
		return {"ok": false, "why": "can't span %s: this one holds up to %s." % [Units.length(span, 1), Units.length(limit, 1)]}
	var s := BlockRegistry.state_of("beam", {"axis": "x" if d.x != 0 else "z", "level": level})
	var states: Array = []
	for i in blocks.size():
		states.append(s)
	return {"ok": true, "blocks": blocks, "states": states, "level": level, "length_m": float(blocks.size()), "span_m": span}


## A rafter climbing from block b along d. Tries each pitch in turn.
static func plan_rafter(world: VoxelWorld, b: Vector3i, d: Vector3i, limit: float) -> Dictionary:
	if not (_holds_below(world, b) or _holds(world, b - d)):
		return {"ok": false, "why": "needs its foot on something: a wall top, a beam or the ground."}
	var why := ""
	for pitch in PITCHES:
		var r := _plan_slope(world, b, d, pitch, limit)
		if r.get("ok", false):
			return r
		if why == "" or r.get("best", false):
			why = r["why"]
	return {"ok": false, "why": why}


static func _plan_slope(world: VoxelWorld, b: Vector3i, d: Vector3i, pitch: String, limit: float) -> Dictionary:
	var facing := _facing_of(d)
	var blocks: Array = []
	var states: Array = []
	var k := 0
	while true:
		var at := piece_block(b, d, pitch, k)
		var len_m := sloped_m(pitch, k)
		var long_why := "would be longer than the %s it can span before it meets a ridge." % Units.length(limit, 1)
		if not world.in_bounds_block(at.x, at.y, at.z) or world.get_block(at.x, at.y, at.z) != VoxelDefs.AIR:
			if k == 0 or not _holds(world, at):
				return {"ok": false, "why": "has nothing to rest its top on at a 1:2, 1:1 or 2:1 pitch: set a ridge beam where the slope should end.", "best": true}
			if len_m > limit + 0.001:
				return {"ok": false, "why": long_why}
			return {"ok": true, "blocks": blocks, "states": states, "pitch": pitch, "length_m": len_m, "span_m": len_m}
		if len_m >= limit + 0.001:
			return {"ok": false, "why": long_why}
		blocks.append(at)
		states.append(BlockRegistry.state_of("rafter", {"facing": facing, "pitch": pitch, "part": piece_part(pitch, k)}))
		k += 1
	return {}


## Block of rafter piece k climbing from b along d.
static func piece_block(b: Vector3i, d: Vector3i, pitch: String, k: int) -> Vector3i:
	match pitch:
		"1_1":
			return b + d * k + Vector3i.UP * k
		"1_2":
			return b + d * k + Vector3i.UP * (k >> 1)
	return b + d * (k >> 1) + Vector3i.UP * k


static func piece_part(pitch: String, k: int) -> String:
	if pitch == "1_1":
		return "low"
	return "low" if k % 2 == 0 else "high"


## Sloped length of the first k pieces of a rafter, in metres.
static func sloped_m(pitch: String, k: int) -> float:
	var rise: float = RISE[pitch]
	var run := float(k) / 2.0 if pitch == "2_1" else float(k)
	return run * sqrt(1.0 + rise * rise)


## Beam id stored on block b, or -1.
static func id_at(world: VoxelWorld, b: Vector3i) -> int:
	var v := world.get_block_data(b, DATA_KEY)
	return int(v[0]) if not v.is_empty() else -1


static func next_id(a: GameAuthority) -> int:
	var top := 0
	for id in a.beams:
		top = maxi(top, int(id))
	return top + 1


## A swing at any block of a run takes the whole run down.
static func take_down(a: GameAuthority, pid: int, mc: Vector3i) -> Dictionary:
	var b := GameAuthority.block_of(mc)
	var s := a.world.get_block(b.x, b.y, b.z)
	var center := Vector3(b) + Vector3(0.5, 0.5, 0.5)
	if not a._in_reach(pid, center):
		return a._fail(pid, "Too far away.")
	if not a._rate_ok(pid, 0.5):
		return {"ok": false, "reason": "rate"}
	var id := id_at(a.world, b)
	var st := _remove_run(a, b, id)
	var res := {"ok": true, "action": "take_down", "block": b, "material": s, "item": st["item"], "completed": true, "beam": id}
	if a.give_stack(pid, st) == 0:
		res["item_entity"] = Shapes._drop(a, b, st)
	return res


## Settling wave hook for a block of a run: if the run no longer bears, it
## falls whole as its items. Returns true when it fell.
static func settle(a: GameAuthority, b: Vector3i) -> bool:
	var id := id_at(a.world, b)
	if id >= 0 and a.beams.has(id) and bears(a.world, a.beams[id]):
		return false
	if id < 0 and Shapes.supported(a.world, b):
		return false
	var low := b
	if a.beams.has(id):
		low = (a.beams[id]["blocks"] as Array)[0]
	var st := _remove_run(a, b, id)
	Shapes._drop(a, low, st)
	return true


## Does a placed run still rest on its bearings within its span?
static func bears(world: VoxelWorld, rec: Dictionary) -> bool:
	var blocks: Array = rec["blocks"]
	if blocks.is_empty():
		return false
	var d: Vector3i = rec["dir"]
	var start: Vector3i = blocks[0]
	var limit := float(rec.get("limit_m", 0.0))
	if rec.get("kind", "beam") == "rafter":
		if not (_holds_below(world, start) or _holds(world, start - d)):
			return false
		return _holds(world, piece_block(start, d, str(rec["pitch"]), blocks.size()))
	var bear: Array[float] = []
	if _holds(world, start - d):
		bear.append(0.0)
	for i in blocks.size():
		if _holds_below(world, blocks[i]):
			bear.append(i + 0.5)
	if _holds(world, (blocks[blocks.size() - 1] as Vector3i) + d):
		bear.append(float(blocks.size()))
	if bear.is_empty() or bear[0] > 0.5 or bear[bear.size() - 1] < blocks.size() - 0.5:
		return false
	return _longest(bear) <= limit + 0.001


## Player-facing lines for a run (what it is made of, its span).
static func describe(a: GameAuthority, b: Vector3i) -> String:
	var id := id_at(a.world, b)
	if not a.beams.has(id):
		return ""
	var rec: Dictionary = a.beams[id]
	var wood := str(GameData.material(str(rec["species"])).get("name", rec["species"]))
	var line := "%s, %s: spans %s of %s" % [wood, str(GameData.condition("wood", str(rec["condition"])).get("name", rec["condition"])).to_lower(),
		Units.length(float(rec["span_m"]), 1), Units.length(float(rec["limit_m"]), 1)]
	if rec.get("kind", "") == "rafter":
		line += ", pitch %s" % str(rec["pitch"]).replace("_", ":")
	return line


static func _remove_run(a: GameAuthority, b: Vector3i, id: int) -> Dictionary:
	var world := a.world
	if not a.beams.has(id):
		var s := world.get_block(b.x, b.y, b.z)
		Shapes._remove_one(a, b)
		return Quality.make_stack(VoxelDefs.drops(s), 1)
	var rec: Dictionary = a.beams[id]
	a.beams.erase(id)
	for bb in rec["blocks"]:
		var v: Vector3i = bb
		if is_run_state(world.get_block(v.x, v.y, v.z)) and id_at(world, v) == id:
			Shapes._remove_one(a, v)
	return (rec["stack"] as Dictionary).duplicate(true)


## Solid or carrying block at b (any solid cell of a subdivided block).
static func _holds(world: VoxelWorld, b: Vector3i) -> bool:
	if b.y < 0:
		return true
	if not world.in_bounds_block(b.x, b.y, b.z):
		return false
	var m := world.get_block(b.x, b.y, b.z)
	if m == VoxelDefs.SUBDIV:
		for c in world.get_cells(b.x, b.y, b.z):
			if VoxelDefs.solid(c):
				return true
		return false
	return VoxelDefs.solid(m) or VoxelDefs.carries(m)


## Something under block b that a run can rest on.
static func _holds_below(world: VoxelWorld, b: Vector3i) -> bool:
	return Shapes.supported(world, b)


static func _longest(bear: Array[float]) -> float:
	var out := 0.0
	for i in range(1, bear.size()):
		out = maxf(out, bear[i] - bear[i - 1])
	return out


## The horizontal axis direction closest to v.
static func _axis_dir(v: Vector3) -> Vector3i:
	if absf(v.x) > absf(v.z):
		return Vector3i(1 if v.x > 0.0 else -1, 0, 0)
	return Vector3i(0, 0, 1 if v.z > 0.0 else -1)


static func _facing_of(d: Vector3i) -> String:
	if d.x > 0:
		return "east"
	if d.x < 0:
		return "west"
	return "south" if d.z > 0 else "north"
