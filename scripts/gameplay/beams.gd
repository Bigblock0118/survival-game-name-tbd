class_name Beams
extends RefCounted
## Beams and rafters (M5 PR 3, first draft; design decided by Block, roadmap
## questions 10, 11 and 95 to 98). A run is placed with two clicks: the first
## picks where it starts, a preview follows the cursor, and the second picks
## where it ends. Timbers are pulled from the whole inventory, the held stack
## first, one per `beam_length_m` (a hewn beam is 1 m, a rafter pole 2 m).
##
## - A hewn beam ended at its own height is a level run of `beam` blocks
##   along x or z, low, middle or high in the block.
## - A hewn beam or a rafter pole ended higher up is a rafter: a sloped run
##   of `rafter` blocks at a low (1:2), even (1:1) or steep (2:1) pitch. The pitch is automatic,
##   the one that lines the foot up with the end aimed at (the block its top
##   rests on, or the space its top piece takes); a key cycles a fixed pitch
##   instead, and then the end only sets how far it runs.
##
## A run is one piece: the authority keeps one saved record per run in
## `beams` (keyed by beam id: start, direction, length, span, species,
## condition, quality and the items it was built from), and every block of
## the run keeps that id in its per-block data. A swing at any block takes the
## whole run down and gives the items back.
##
## Spans: a beam rests on bearings, a solid block top or a carrying piece (a
## post, a wall panel, another beam) under one of its blocks, or a solid or
## carrying block just past either end. The longest stretch between bearings
## can't pass the span its weakest timber allows: the "beam" role score of
## its species and condition (data/materials.json), scaled by quality. A
## rafter rests its foot the same way and its top on a ridge, a wall or
## another rafter leaning against it; its whole sloped length is its span. A
## short rafter (up to `free_top` of its span) can stand on its foot alone,
## so the first of a leaning pair can go up. When a bearing goes, the run
## checks itself in Settling's waves and falls whole, as its items, if it no
## longer bears (gravity, decided by Block, question 35).

const DATA_KEY := "beam"
const PITCHES: Array[String] = ["1_1", "1_2", "2_1"]
const RISE := {"1_2": 0.5, "1_1": 1.0, "2_1": 2.0}
## A pitch as the player reads it: which is steep, and its rise to run
## (Block, question 2704).
const PITCH_WORDS := {"1_2": "low (1:2)", "1_1": "even (1:1)", "2_1": "steep (2:1)", "flat": "flat"}
const LEVELS: Array[String] = ["low", "middle", "high"]


static func pitch_words(p: String) -> String:
	return str(PITCH_WORDS.get(p, p.replace("_", ":")))


## Is block state s part of a beam or rafter run?
static func is_run_state(s: int) -> bool:
	var tn := BlockRegistry.type_name(s)
	if tn == "beam" or tn == "rafter" or tn.ends_with("_cap"):
		return true
	# A roof covering laid on a rafter stays part of the rafter's run (Roofs).
	return tn.ends_with("_roof") and BlockRegistry.property(s, "frame") == "rafter"


## Is `item` placed as a run (a hewn beam or a rafter pole)?
static func is_run_item(item: String) -> bool:
	var first := ItemDefs.places_shape(item)
	return first >= 0 and is_run_state(first)


## Can `item` lie level as a beam? (A rafter pole only makes rafters.)
static func can_level(item: String) -> bool:
	var first := ItemDefs.places_shape(item)
	return first >= 0 and BlockRegistry.type_name(first) == "beam"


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


## First click: where the run starts. Reads only; the player keeps the start
## until the second click. Returns {ok, block, level} or {ok: false, why}.
static func pick_start(a: GameAuthority, pid: int, target: Dictionary) -> Dictionary:
	var world := a.world
	if target.get("kind", "") != "voxel":
		return {"ok": false, "why": "Aim at the ground or a block face."}
	var normal: Vector3i = target["normal"]
	var b := GameAuthority.block_of(target["micro"] + normal)
	if not world.in_bounds_block(b.x, b.y, b.z):
		return {"ok": false, "why": "Out of bounds."}
	if world.get_block(b.x, b.y, b.z) != VoxelDefs.AIR:
		return {"ok": false, "why": "It needs a clear space to start in."}
	var center := Vector3(b) + Vector3(0.5, 0.5, 0.5)
	if not a._in_reach(pid, center):
		return {"ok": false, "why": "Too far away."}
	var level := "low"
	if normal.y < 0:
		level = "high"
	elif normal.y == 0:
		var f := (target.get("position", center) as Vector3).y - float(b.y)
		level = "high" if f >= 0.67 else ("low" if f < 0.34 else "middle")
	return {"ok": true, "block": b, "level": level}


## The run `item` would make from `start` to where `target` points, with the
## timbers it would pull from the inventory. Reads only: the preview and the
## placing both use it. pitch: "" for automatic, or a fixed "1_2", "1_1" or
## "2_1". Returns {ok, why, kind, blocks, states, dir, length_m, span_m,
## limit_m, need, have, uses: [[addr, count]]} (and level or pitch);
## `blocks` is filled where it can be even when the run can't be placed, so
## the preview can show it.
static func plan_to(a: GameAuthority, pid: int, item: String, start: Vector3i, level: String, pitch: String, target: Dictionary) -> Dictionary:
	var out := {"ok": false, "why": "", "kind": "beam", "blocks": [], "states": []}
	if target.get("kind", "") != "voxel":
		out["why"] = "Aim at where it should end."
		return out
	var tb := GameAuthority.block_of(target["micro"])
	var e := GameAuthority.block_of(target["micro"] + target["normal"])
	var search := int(GameData.beam_cfg()["search_m"])
	var blocks: Array = []
	var states: Array = []
	var d := Vector3i.ZERO
	var length_m := 0.0
	var n := 0
	if can_level(item) and e.y == start.y:   # a level end is always a beam, whatever pitch C fixed (Block, question 2104)
		d = _axis_dir(Vector3(e - start)) if e != start else _axis_dir(Vector3(start) + Vector3(0.5, 0.5, 0.5) - (a.players[pid]["pos"] as Vector3))
		n = (absi(e.x - start.x) if d.x != 0 else absi(e.z - start.z)) + 1
		var s := BlockRegistry.state_of("beam", {"axis": "x" if d.x != 0 else "z", "level": level})
		for i in mini(n, search):
			blocks.append(start + d * i)
			states.append(s)
		out["level"] = level
		length_m = float(n)
	else:
		out["kind"] = "rafter"
		var flat := Vector3(e.x - start.x, 0.0, e.z - start.z)
		if flat == Vector3.ZERO:
			flat = Vector3(tb.x - start.x, 0.0, tb.z - start.z)
		if flat == Vector3.ZERO:
			out["why"] = "Aim at where its top should go, to one side of its foot (or level with its start for a beam)."
			return out
		d = _axis_dir(flat)
		var found := ""
		var tries: Array[String] = []
		if pitch != "":
			tries.append(pitch)
		else:
			tries.assign(PITCHES)
		# First a pitch whose top rests on the block aimed at, then one whose
		# top piece takes the space in front of the face aimed at.
		for pass_i in 2:
			for p in tries:
				for k in range(1, search * 2 + 1):
					if (pass_i == 0 and piece_block(start, d, p, k) == tb) or (pass_i == 1 and piece_block(start, d, p, k - 1) == e):
						found = p
						n = k
						break
				if found != "":
					break
			if found != "":
				break
		if found == "":
			if pitch == "" or not RISE.has(pitch):
				out["why"] = "That end doesn't line up with the start at a low (1:2), even (1:1) or steep (2:1) pitch. Aim at another block, or press C to fix the pitch."
				return out
			found = pitch
			var run := (absi(e.x - start.x) if d.x != 0 else absi(e.z - start.z)) + 1
			n = run * 2 if pitch == "2_1" else run
		var facing := _facing_of(d)
		for k in n:
			if sloped_m(found, k + 1) > float(search) + 0.001:
				break
			blocks.append(piece_block(start, d, found, k))
			states.append(BlockRegistry.state_of("rafter", {"facing": facing, "pitch": found, "part": piece_part(found, k)}))
		out["pitch"] = found
		length_m = sloped_m(found, n)
	return _finish(a, pid, item, out, blocks, states, d, length_m, n)


## The rest of a plan, shared by both ways of placing a run: the timbers it
## pulls from the inventory, the space it needs and whether it bears.
static func _finish(a: GameAuthority, pid: int, item: String, out: Dictionary, blocks: Array, states: Array, d: Vector3i, length_m: float, n: int) -> Dictionary:
	var world := a.world
	var search := int(GameData.beam_cfg()["search_m"])
	out["blocks"] = blocks
	out["states"] = states
	out["dir"] = d
	out["length_m"] = length_m
	if blocks.size() < n:
		out["why"] = "A run can be at most %s long." % Units.length(float(search), 0)
		return out
	# Timbers: the held stack first, then the rest of the inventory.
	var inv := a.inventory(pid)
	var per := float(GameData.item(item).get("beam_length_m", 1.0))
	var need := maxi(1, ceili(length_m / per - 0.001))
	var addrs: Array = [Inventory.selected_addr(inv)]
	for pair in Inventory.stacks(inv):
		if not addrs.has(pair[0]):
			addrs.append(pair[0])
	var uses: Array = []
	var have := 0
	var limit := INF
	for addr in addrs:
		var st = Inventory.get_slot(inv, addr)
		if st == null or st["item"] != item:
			continue
		var k := mini(int(st["count"]), need - have)
		if k > 0:
			uses.append([addr, k])
			limit = minf(limit, span_limit_m(st))
		have += int(st["count"])
	out["need"] = need
	out["have"] = have
	out["uses"] = uses
	if have < need:
		out["why"] = "That run is %s long: it takes %d × %s, and you carry %d." % [
			Units.length(length_m, 1), need, ItemDefs.item_name(item), have]
		return out
	out["limit_m"] = limit
	for bb in blocks:
		var at: Vector3i = bb
		if not world.in_bounds_block(at.x, at.y, at.z) or world.get_block(at.x, at.y, at.z) != VoxelDefs.AIR:
			out["why"] = "Something is in the way."
			return out
	var rec := {"kind": out["kind"], "dir": d, "blocks": blocks, "limit_m": limit, "pitch": out.get("pitch", ""), "length_m": length_m}
	var why := BeamBrackets.brace(a, pid, out, rec, why_not(world, rec))   # iron brackets in the off hand
	out["span_m"] = span_of(world, rec)
	if why != "":
		out["why"] = why
		return out
	out["ok"] = true
	return out


## One click with a hewn beam and the pitch on automatic: a level beam from
## the clicked spot to the next thing it can rest on (Block, question 2107).
## Clicked on a block's side, it runs out from that side; on a top, along the
## way the player faces. It ends at the first block whose far side is a post,
## wall or block at its height, or, once it has crossed open space, at the
## first block with a carrying piece under it. Started on a wall top with
## the wall going on ahead, it runs along the wall top to the wall's end (a
## wall plate). Returns plan_to's dictionary, with start and level.
static func plan_level(a: GameAuthority, pid: int, item: String, target: Dictionary) -> Dictionary:
	var out := {"ok": false, "why": "", "kind": "beam", "blocks": [], "states": []}
	if not can_level(item):
		out["why"] = "A rafter only makes rafters: right-click its foot, then where it ends."
		return out
	var r := pick_start(a, pid, target)
	if not r["ok"]:
		out["why"] = str(r["why"])
		return out
	var world := a.world
	var start: Vector3i = r["block"]
	var level := str(r["level"])
	var normal: Vector3i = target["normal"]
	var d := Vector3i(normal.x, 0, normal.z)
	if normal.y != 0:
		d = _axis_dir(Vector3(start) + Vector3(0.5, 0.5, 0.5) - (a.players[pid]["pos"] as Vector3))
	out["start"] = start
	out["level"] = level
	var search := int(GameData.beam_cfg()["search_m"])
	var plate := _holds_below(world, start, true) and _holds_below(world, start + d, true) and _clear(world, start + d)
	var n := 0
	var gap := false
	var ended := false
	for k in search:
		var b := start + d * k
		if k > 0 and not _clear(world, b):
			ended = true
			break
		n = k + 1
		if plate:
			if not (_holds_below(world, b + d, true) and _clear(world, b + d)):
				ended = true
				break
			continue
		if _holds(world, b + d, true) or (gap and _holds_below(world, b, true)):
			ended = true
			break
		gap = gap or not _holds_below(world, b, true)
	var s := BlockRegistry.state_of("beam", {"axis": "x" if d.x != 0 else "z", "level": level})
	var blocks: Array = []
	var states: Array = []
	for i in n:
		blocks.append(start + d * i)
		states.append(s)
	if not ended:
		out["blocks"] = blocks
		out["states"] = states
		out["why"] = "Nothing within %s ahead for the beam to rest its far end on." % Units.length(float(search), 0)
		return out
	return _finish(a, pid, item, out, blocks, states, d, float(n), n)


static func _clear(world: VoxelWorld, b: Vector3i) -> bool:
	return world.in_bounds_block(b.x, b.y, b.z) and world.get_block(b.x, b.y, b.z) == VoxelDefs.AIR


## Second click: place the run from target["beam_start"] (with
## target["beam_level"] and target["beam_pitch"]) to the end aimed at.
static func place(a: GameAuthority, pid: int, _addr: String, item: String, target: Dictionary) -> Dictionary:
	if target.get("kind", "") != "voxel":
		return a._fail(pid, "Aim at the ground or a block face.")
	var pitch := str(target.get("beam_pitch", ""))
	if not RISE.has(pitch):
		pitch = ""
	var plan := {}
	var start := Vector3i.ZERO
	if typeof(target.get("beam_start")) != TYPE_VECTOR3I:
		if pitch != "" or not can_level(item):
			return a._fail(pid, "Right-click where it starts, then where it ends.")
		plan = plan_level(a, pid, item, target)   # one click (Block, question 2107)
		start = plan.get("start", Vector3i.ZERO)
	else:
		start = target["beam_start"]
		var level := str(target.get("beam_level", "low"))
		if not LEVELS.has(level):
			level = "low"
		if not a.world.in_bounds_block(start.x, start.y, start.z):
			return a._fail(pid, "Out of bounds.")
		plan = plan_to(a, pid, item, start, level, pitch, target)
	if not plan["ok"]:
		return a._fail(pid, str(plan["why"]))
	var blocks: Array = plan["blocks"]
	var states: Array = plan["states"]
	var near := false
	for bb in blocks:
		near = near or a._in_reach(pid, Vector3(bb) + Vector3(0.5, 0.5, 0.5))
	if not near:
		return a._fail(pid, "Too far away.")
	for i in blocks.size():
		for sb in VoxelDefs.shape_boxes(int(states[i])):
			var why := Digging.blocked_by_bodies(a, AABB(Vector3(blocks[i]) + sb.position, sb.size))
			if why != "":
				return a._fail(pid, why)
	var parts_to_write := []
	for i in blocks.size():
		parts_to_write.append([blocks[i], states[i]])
	if not Shapes.can_write(a.world, parts_to_write):
		return a._fail(pid, Shapes.WRITE_REFUSAL)
	var stacks: Array = []
	for u in plan["uses"]:
		stacks.append(Inventory.remove(a.inventory(pid), str(u[0]), int(u[1])))
	a.inventory_changed.emit(pid)
	# The record's species and condition are those of the weakest timber.
	var weakest := {}
	var low := INF
	var q := 0.0
	var count := 0
	for st in stacks:
		var sl := span_limit_m(st)
		if sl < low:
			low = sl
			var parts: Array = ((st as Dictionary).get("state", {}) as Dictionary).get("parts", [])
			weakest = parts[0] if not parts.is_empty() else {}
		q += float(st.get("q", 0.0)) * int(st["count"])
		count += int(st["count"])
	var id := next_id(a)
	var rec := {"kind": plan["kind"], "start": start, "dir": plan["dir"], "length": blocks.size(),
		"length_m": plan["length_m"], "span_m": plan["span_m"], "limit_m": plan["limit_m"],
		"species": weakest.get("material", ""), "condition": weakest.get("condition", ""), "q": q / maxi(count, 1),
		"blocks": blocks.duplicate(), "stacks": stacks}
	if plan["kind"] == "rafter":
		rec["pitch"] = plan["pitch"]
	else:
		rec["level"] = plan["level"]
	BeamBrackets.take(a, pid, plan, stacks)
	a.beams[id] = rec
	for i in blocks.size():
		var bb: Vector3i = blocks[i]
		a.world.set_block(bb.x, bb.y, bb.z, int(states[i]))
		a.world.set_block_data(bb, DATA_KEY, id, a.clock.hours)
	return {"ok": true, "action": "place", "block": start, "position": Vector3(start) + Vector3(0.5, 0.5, 0.5),
		"shape": states[0], "beam": id, "kind": plan["kind"], "blocks": blocks.size(), "used": int(plan["need"])}


## Why a run (a record, or a plan with kind, dir, blocks, limit_m, pitch and
## length_m) doesn't bear, or "" when it does.
static func why_not(world: VoxelWorld, rec: Dictionary) -> String:
	var blocks: Array = rec["blocks"]
	if blocks.is_empty():
		return "There is nothing to place."
	var d: Vector3i = rec["dir"]
	var start: Vector3i = blocks[0]
	var last: Vector3i = blocks[blocks.size() - 1]
	var limit := float(rec.get("limit_m", 0.0))
	var heavy: bool = rec.get("kind", "beam") != "rafter"
	if not heavy:
		if not (_holds_below(world, start) or _holds(world, start - d)):
			return "A rafter needs its foot on something: a wall top, a beam or the ground."
		var len_m := float(rec.get("length_m", 0.0))
		if len_m > limit + 0.001:
			return "That rafter would be %s long: its weakest timber spans up to %s." % [Units.length(len_m, 1), Units.length(limit, 1)]
		var free := limit * float(GameData.beam_cfg()["free_top"])
		if _holds(world, piece_block(start, d, str(rec["pitch"]), blocks.size())) or _holds(world, last + d) or len_m <= free + 0.001:
			return ""
		return "A rafter that long needs its top on a ridge, a wall or another rafter (up to %s stands on its foot alone)." % Units.length(free, 1)
	var n := blocks.size()
	var bear := _bearings(world, rec)
	if bear.is_empty() or bear[0] > 0.5 or bear[bear.size() - 1] < n - 0.5:
		# A pole upright or brush wall is too slight for a hewn beam (question 1143):
		# say so when the beam would rest on one.
		var with_poles := _bearings(world, rec, false)
		if not with_poles.is_empty() and with_poles[0] <= 0.5 and with_poles[with_poles.size() - 1] >= n - 0.5:
			return "A pole upright or brush wall is too slight to carry a hewn beam: rest it on a wooden post, a stronger wall or a block."
		if bear.is_empty() or bear[0] > 0.5:
			return "The beam needs something to rest its start on: a block, a post or a wall."
		return "The beam needs something to rest its far end on."
	var span := _longest(bear)
	if span > limit + 0.001:
		return "That beam can't span %s: its weakest timber holds up to %s." % [Units.length(span, 1), Units.length(limit, 1)]
	return ""


## Does a placed run still rest on its bearings within its span?
static func bears(world: VoxelWorld, rec: Dictionary) -> bool:
	return why_not(world, rec) == ""


## The longest stretch between a beam's bearings (a rafter: its length).
static func span_of(world: VoxelWorld, rec: Dictionary) -> float:
	if rec.get("kind", "beam") == "rafter":
		return float(rec.get("length_m", 0.0))
	return _longest(_bearings(world, rec))


static func _bearings(world: VoxelWorld, rec: Dictionary, heavy := true) -> Array[float]:
	var blocks: Array = rec["blocks"]
	var d: Vector3i = rec["dir"]
	var bear: Array[float] = []
	if _holds(world, (blocks[0] as Vector3i) - d, heavy):
		bear.append(0.0)
	for i in blocks.size():
		if _holds_below(world, blocks[i], heavy):
			bear.append(i + 0.5)
	if _holds(world, (blocks[blocks.size() - 1] as Vector3i) + d, heavy):
		bear.append(float(blocks.size()))
	return bear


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
	var stacks := _remove_run(a, b, id)
	var res := {"ok": true, "action": "take_down", "block": b, "material": s, "item": stacks[0]["item"], "completed": true, "beam": id}
	for st in stacks:
		var n := a.give_stack(pid, st)
		if n < int(st["count"]):
			var rest: Dictionary = st.duplicate(true)
			Inventory.drop_front(rest, n)
			res["item_entity"] = Shapes._drop(a, b, rest)
	return res


## Settling wave hook for a block of a run: if the run no longer bears, it
## falls whole as its items. Returns true when it fell.
static func settle(a: GameAuthority, b: Vector3i) -> bool:
	var id := id_at(a.world, b)
	if id >= 0 and a.beams.has(id) and bears(a.world, a.beams[id]):
		return false
	if id < 0 and (Shapes.supported(a.world, b) or _lone_held(a.world, b)):
		return false
	var low := b
	if a.beams.has(id):
		low = (a.beams[id]["blocks"] as Array)[0]
	for st in _remove_run(a, b, id):
		Shapes._drop(a, low, st)
	return true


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
	if BeamBrackets.braced(rec):
		line += ", braced with iron"
	return line


## Take a run out of the world; returns the item stacks it was built from.
static func _remove_run(a: GameAuthority, b: Vector3i, id: int) -> Array:
	var world := a.world
	if not a.beams.has(id):
		var lone := lone_stacks(world, b)
		Shapes._remove_one(a, b)
		return lone
	var rec: Dictionary = a.beams[id]
	a.beams.erase(id)
	var out: Array = (rec["stacks"] as Array).duplicate(true)
	for bb in rec["blocks"]:
		var v: Vector3i = bb
		if is_run_state(world.get_block(v.x, v.y, v.z)) and id_at(world, v) == id:
			out.append_array(Roofs.coverings_at(world, v))   # roof laid on it comes down too
			Shapes._remove_one(a, v)
	Mining.after_frame_gone(a, rec)   # the roof it held is checked again (Q604)
	return out


## What a run block with no run record gives back when it comes down (a
## camp's generated lean-to, Camps): its covering, if it has one, and its
## timber (the stack it keeps, or a fresh one of its frame's item).
static func lone_stacks(world: VoxelWorld, b: Vector3i) -> Array:
	var s := world.get_block(b.x, b.y, b.z)
	var tn := BlockRegistry.type_name(s)
	var frame := "beam" if tn == "beam" or tn.ends_with("_cap") else "rafter"
	var frame_item := VoxelDefs.drops(BlockRegistry.state_of(frame))
	if Roofs.is_roof_state(s):
		var out := Roofs.coverings_at(world, b)
		out.append(Quality.make_stack(frame_item, 1))
		return out
	var kept := world.get_block_data(b, Shapes.DATA_KEY)
	if not kept.is_empty() and typeof(kept[0]) == TYPE_DICTIONARY and str((kept[0] as Dictionary).get("item", "")) == frame_item:
		var st: Dictionary = (kept[0] as Dictionary).duplicate(true)
		st["count"] = 1
		return [st]
	return [Quality.make_stack(frame_item, 1)]


## A level beam block with no run record (a camp's lean-to) also holds while
## a beam block beside it along its axis rests on something: a short
## overhang past a post.
static func _lone_held(world: VoxelWorld, b: Vector3i) -> bool:
	var s := world.get_block(b.x, b.y, b.z)
	var tn := BlockRegistry.type_name(s)
	if tn != "beam" and not tn.ends_with("_cap"):
		return false
	var d := Vector3i(1, 0, 0) if BlockRegistry.property(s, "axis") == "x" else Vector3i(0, 0, 1)
	for n in [b + d, b - d]:
		var ntn := BlockRegistry.type_name(world.get_block(n.x, n.y, n.z))
		if (ntn == "beam" or ntn.ends_with("_cap")) and id_at(world, n) < 0 and Shapes.supported(world, n):
			return true
	return false


## Solid or carrying block at b (any solid cell of a subdivided block).
static func _holds(world: VoxelWorld, b: Vector3i, heavy := false) -> bool:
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
	if heavy and VoxelDefs.light_only(m):
		return false
	return VoxelDefs.solid(m) or VoxelDefs.carries(m)


## Something under block b that a run can rest on (`heavy`: a hewn beam, which
## a pole upright can't carry).
static func _holds_below(world: VoxelWorld, b: Vector3i, heavy := false) -> bool:
	return Shapes.supported(world, b, -1, heavy)


## Does a run rest on a pole upright (under any block, or at its foot, end or
## top)? A sod roof is too heavy for one (Roofs; Block, question 1143).
static func on_light_bearing(world: VoxelWorld, rec: Dictionary) -> bool:
	var blocks: Array = rec["blocks"]
	if blocks.is_empty():
		return false
	var d: Vector3i = rec["dir"]
	var first: Vector3i = blocks[0]
	var last: Vector3i = blocks[blocks.size() - 1]
	var spots: Array[Vector3i] = [first - d, last + d]
	if rec.get("kind", "beam") == "rafter":
		spots.append(piece_block(first, d, str(rec.get("pitch", "1_1")), blocks.size()))
	for i in blocks.size():
		var bb: Vector3i = blocks[i]
		spots.append(bb + Vector3i.DOWN)
	for sp in spots:
		if world.in_bounds_block(sp.x, sp.y, sp.z) and VoxelDefs.light_only(world.get_block(sp.x, sp.y, sp.z)):
			return true
	return false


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
