class_name WaterRaces
extends RefCounted
## Channels with a current (Block, question 116203, 2026-12-29): water in a
## channel the player dug off a stream, a pond or a dam's pool runs when the
## channel's other end is lower: it joins lower water, or opens onto lower
## ground, where the water runs out and soaks away. A closed channel, or one
## level from end to end, stands still. The stream it is taken from keeps its
## level and its current.
##
## How: an edit in or beside dug water has that water looked at a little later
## (`note`, `step`). The look follows the joined water column by column from
## there (`RaceTrace`), to the world's own water and to open sides. The highest
## water it joins feeds it; it leaves at lower water, else at its lowest open
## side. What runs where between them is worked out as water shared between
## ways through (`RaceFlow`), so a dead arm stays still, a fork shares the
## water and a narrow place runs faster than a wide one. The more it falls for
## its length, the faster it runs (`speed_for`).
## The current is kept in `VoxelWorld.race_water` (read through `flow_at` and
## `WaterPower.sample`), its falls in `VoxelWorld.spills`, so everything that
## reads a stream's current or a dam's spill reads a channel's too.
## State: authority meta (`_state`), saved with the world and sent to co-op
## clients, which only mirror it. Numbers: data/survival.json "water" "races".

const META := "water_races"
const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
## Time a frame spends on a look (of the frame's shared background budget).
const BUDGET_US := 1000


static func cfg() -> Dictionary:
	return GameData.survival_cfg("water").get("races", {})


## {"list": id -> channel (`_lay`), "next": the next id, "checks": column ->
## [game hour it is looked at, block height, order asked], "asked": the last
## order, "job": the look under way}.
static func _state(a: GameAuthority) -> Dictionary:
	if not a.has_meta(META):
		a.set_meta(META, {"list": {}, "next": 1, "checks": {}, "asked": 0, "job": {}})
	return a.get_meta(META)


# --- When to look ---------------------------------------------------------

## Edited blocks (from WaterFlow.note_edits): dug water in or beside one is
## looked at, and so is a running channel one of them was dug from or shut.
static func note(a: GameAuthority, edits: Array) -> void:
	var w := a.world
	if not w.has_column_data():
		return
	for b in edits:
		var v: Vector3i = b
		var c := Vector2i(v.x, v.z)
		if not w.race_at(v.x, v.z).is_empty():
			_ask(a, c, v.y)
		if _dug_wet(w, v):
			_ask(a, c, v.y)
		for s in SIDES:
			if _dug_wet(w, Vector3i(v.x + s.x, v.y, v.z + s.y)):
				_ask(a, c + s, v.y)


## The world's own water changed over `r` (a pool drained or spilled another
## way): the channels touching it are looked at again.
static func note_rect(a: GameAuthority, r: Rect2i) -> void:
	var st := _state(a)
	for id in st["list"]:
		var rec: Dictionary = st["list"][id]
		if (rec["box"] as Rect2i).grow(1).intersects(r):
			_ask_all(a, rec)


static func _ask(a: GameAuthority, c: Vector2i, y: int) -> void:
	var st := _state(a)
	var due := a.clock.hours + float(cfg().get("check_minutes", 1.0)) / 60.0
	var was = st["checks"].get(c)
	if was != null:
		due = minf(due, float(was[0]))
	st["asked"] = int(st["asked"]) + 1
	st["checks"][c] = [due, y, st["asked"]]


static func _ask_all(a: GameAuthority, rec: Dictionary) -> void:
	for c: Vector2i in rec["cols"]:
		_ask(a, c, int(rec["cols"][c][0]) >> 1)


## Block `b` holds water in ground dug out by the player: not the world's own
## river, pond or pool. Never fills a chunk column to find out.
static func _dug_wet(w: VoxelWorld, b: Vector3i) -> bool:
	if not w.in_map_xz(b.x, b.z) or not w.filled.has(Vector2i(b.x >> 4, b.z >> 4)):
		return false
	return b.y <= w.gen_height(b.x, b.z) and w.water_surface(b.x, b.z) < 0 and WaterFlow._wet(w, b)


## Look at the water whose time has come, until `budget_us` has gone (below
## 0: all of it; left out, WaterFlow's budget, else the frame's shared one).
static func step(a: GameAuthority, budget_us: int = -2) -> void:
	var st := _state(a)
	if (st["checks"] as Dictionary).is_empty() and (st["job"] as Dictionary).is_empty():
		return
	var t0 := Time.get_ticks_usec()
	var shared := false
	if budget_us == -2:
		shared = not a.has_meta(WaterFlow.BUDGET_META)
		budget_us = FrameBudget.take(BUDGET_US) if shared else int(a.get_meta(WaterFlow.BUDGET_META))
	while true:
		if (st["job"] as Dictionary).is_empty() and not _begin(a, st):
			break
		if not _work(a, st, t0, budget_us):
			break
		if budget_us >= 0 and Time.get_ticks_usec() - t0 >= budget_us:
			break
	if shared:
		FrameBudget.spend(t0)


## Start on the next column due. False when there is none.
static func _begin(a: GameAuthority, st: Dictionary) -> bool:
	var w := a.world
	var checks: Dictionary = st["checks"]
	for c: Vector2i in checks.keys():
		var ask: Array = checks[c]
		if float(ask[0]) > a.clock.hours or not w.filled.has(Vector2i(c.x >> 4, c.y >> 4)):
			continue   # far land not filled yet: looked at when a player brings it
		checks.erase(c)
		var node := RaceTrace.node_at(w, c, int(ask[1])) if _dug_wet(w, Vector3i(c.x, int(ask[1]), c.y)) else {}
		if node.is_empty():
			# Shut or dry here: what is left of its channel is looked at.
			var id := _race_with(st, c)
			if id >= 0:
				var rec: Dictionary = st["list"][id]
				_take_out(a, id)
				_ask_all(a, rec)
				checks.erase(c)
			continue
		st["job"] = {"at": int(st["asked"]), "nodes": {c: 0}, "todo": [c], "i": 0, "node": [node],
			"links": [], "ends": [], "opens": [], "phase": "trace"}
		return true
	return false


## Go on with the look under way. True when it is done.
static func _work(a: GameAuthority, st: Dictionary, t0: int, budget_us: int) -> bool:
	var job: Dictionary = st["job"]
	if job["phase"] == "trace":
		var need := {}
		if not RaceTrace.follow(a.world, job, need, t0, budget_us):
			if not need.is_empty():
				Dams._fill_later(a, need)
			return false
		job["phase"] = "flow"
		job["flow"] = {} if job.has("big") else _ways(job)
	if not (job["flow"] as Dictionary).is_empty() and not RaceFlow.solve_some(job["flow"], t0, budget_us):
		return false
	st["job"] = {}
	_settle(a, st, job)
	return true


# --- What runs ------------------------------------------------------------

## Where the water followed comes in and goes out: the problem `RaceFlow`
## solves ({} when nothing runs). The highest water it joins feeds it. It
## leaves at any lower water; with none, at its lowest open side.
static func _ways(job: Dictionary) -> Dictionary:
	var high := -1
	for e: Array in job["ends"]:
		high = maxi(high, int(e[2]))
	if high < 0:
		return {}
	var node: Array = job["node"]
	var from: Array = []
	var to: Array = []
	for e: Array in job["ends"]:
		if int(e[2]) == high:
			from.append([e[0], e[1], e[3]])
		else:
			var fall := int(node[e[0]]["t"]) - int(e[2])   # over its end into the lower water
			to.append([e[0], e[1], int(e[2]), fall if fall >= 2 else -1])
	if to.is_empty():
		var low := high
		for o: Array in job["opens"]:
			low = mini(low, int(node[o[0]]["t"]))
		for o: Array in job["opens"]:
			if int(node[o[0]]["t"]) == low:
				to.append([o[0], o[1], low - 2, 0])
	if to.is_empty():
		return {}
	return RaceFlow.begin(node.size(), job["links"], from, to, high)


## How fast a channel runs that falls `fall_m` over `len_m`.
static func speed_for(fall_m: float, len_m: float) -> float:
	var c := cfg()
	var k := sqrt(clampf(fall_m / maxf(1.0, len_m) / float(c.get("full_slope", 0.1)), 0.0, 1.0))
	return lerpf(float(c.get("min_mps", 0.25)), float(c.get("max_mps", 0.9)), k)


## The look is done: lay the current it found in place of what ran there.
static func _settle(a: GameAuthority, st: Dictionary, job: Dictionary) -> void:
	var nodes: Dictionary = job["nodes"]
	var checks: Dictionary = st["checks"]
	for c in checks.keys():
		if nodes.has(c) and int(checks[c][2]) <= int(job["at"]):
			checks.erase(c)
	var rec := _current(a, job)
	var old := {}
	for c in nodes:
		var id := _race_with(st, c)
		if id >= 0:
			old[id] = st["list"][id]
	if old.size() == 1 and not rec.is_empty():
		var was: Dictionary = old.values()[0]
		if was["cols"] == rec["cols"] and was["falls"] == rec["falls"]:
			return
	for id in old:
		_take_out(a, id)
	if not rec.is_empty():
		_lay(a, int(st["next"]), rec)
		st["next"] = int(st["next"]) + 1
	# Parts of a channel cut off from this water are looked at on their own.
	for id in old:
		for c: Vector2i in old[id]["cols"]:
			if not nodes.has(c):
				_ask(a, c, int(old[id]["cols"][c][0]) >> 1)


## The current of the water followed: {"cols": column -> [top cell, current],
## "falls": column at the foot of a fall -> its height in metres (0 where the
## water runs out over open ground)}, {} when it stands still.
static func _current(a: GameAuthority, job: Dictionary) -> Dictionary:
	var f: Dictionary = job["flow"]
	if f.is_empty() or not f.has("through"):
		return {}
	var node: Array = job["node"]
	var todo: Array = job["todo"]
	var through: PackedFloat64Array = f["through"]
	var way: PackedVector2Array = f["way"]
	# Its speed is that of its narrowest place; wider and deeper ones run slower.
	var most := 0.0
	for u in node.size():
		most = maxf(most, through[u] / RaceTrace.depth(node[u]))
	if most <= 0.0:
		return {}
	var v := 0.0
	for o: Array in f["outs"]:
		v = maxf(v, speed_for(float(int(f["high"]) - int(o[0])) * 0.5, float(o[1])))
	var k := v / most
	var gives := _supply(a, f["from"])
	if gives < INF:
		k = minf(k, gives / maxf(0.0001, float(f["total"])))
	var still := float(cfg().get("still_mps", 0.05))
	var cols := {}
	for u in node.size():
		var speed := k * through[u] / RaceTrace.depth(node[u])
		if speed >= still and way[u].length() > 0.0001:
			cols[todo[u]] = [int(node[u]["t"]), way[u].normalized() * snappedf(speed, 0.001)]
	var falls := {}
	for d: Array in f["falls"]:
		var c: Vector2i = todo[d[0]]
		if cols.has(c):
			falls[c] = maxf(float(falls.get(c, 0.0)), float(d[1]) * 0.5)
	return {} if cols.is_empty() else {"cols": cols, "falls": falls}


## The water (m^3/s, before the season's share) the streams and dams' pools at
## the inlets carry, all a channel can take; INF off a pond.
static func _supply(a: GameAuthority, from: Array) -> float:
	var w := a.world
	var best := 0.0
	for e: Array in from:
		var c: Vector2i = e[2]
		var id := Dams._pool_at(a, c)
		if id >= 0:
			best = maxf(best, float(a.dams[id].get("q", 0.0)))
		elif w.flow_at(c.x, c.y).length() > 0.01:
			var hours := a.clock.hours
			for k in 3:   # a step or two out from the bank, whose own water may be only part of a block
				var q := c + SIDES[e[1]] * k
				best = maxf(best, WaterPower.discharge_m3s(w, q.x, q.y, hours) / WaterPower.flow_mult(hours))
		else:
			return INF
	return best if best > 0.0 else INF


# --- Laying it ------------------------------------------------------------

static func _race_with(st: Dictionary, c: Vector2i) -> int:
	for id in st["list"]:
		if (st["list"][id]["cols"] as Dictionary).has(c):
			return int(id)
	return -1


## Write channel `rec`'s current and falls into the world, as number `id`.
static func _lay(a: GameAuthority, id: int, rec: Dictionary) -> void:
	var w := a.world
	var box := Rect2i()
	for c: Vector2i in rec["cols"]:
		w.set_race(c, int(rec["cols"][c][0]), rec["cols"][c][1])
		box = Dams._grow(box, c)
	for c: Vector2i in (rec["falls"] as Dictionary).keys():
		if w.spills.has(c):
			rec["falls"].erase(c)   # a dam spills here already
		else:
			w.spills[c] = Vector3(1.0, float(rec["falls"][c]), -1.0)   # the channel's own water
	rec["box"] = box
	_state(a)["list"][id] = rec
	w.mark_flow_changed(box)


static func _take_out(a: GameAuthority, id: int) -> void:
	var w := a.world
	var rec: Dictionary = _state(a)["list"][id]
	for c: Vector2i in rec["cols"]:
		w.clear_race(c)
	for c: Vector2i in rec["falls"]:
		if (w.spills.get(c, Vector3.ZERO) as Vector3).z == -1.0:   # not a dam's, laid here since
			w.spills.erase(c)
	_state(a)["list"].erase(id)
	w.mark_flow_changed(rec["box"])


# --- Reading it -----------------------------------------------------------

## The top block of dug water at column (x, z), running or still, or -1: down
## from the ground the world made there.
static func dug_top(w: VoxelWorld, x: int, z: int) -> int:
	var r := w.race_at(x, z)
	if not r.is_empty():
		return int(r[0]) >> 1
	if not w.in_map_xz(x, z) or not w.has_column_data() or not w.filled.has(Vector2i(x >> 4, z >> 4)):
		return -1
	var y := w.gen_height(x, z)
	for k in 9:
		if y - k < 0:
			return -1
		if WaterFlow._wet(w, Vector3i(x, y - k, z)):
			return y - k
		if w.get_block(x, y - k, z) not in [VoxelDefs.AIR, VoxelDefs.SUBDIV]:
			return -1
	return -1


## [height of the surface, depth] in metres of the dug water whose top block
## is `y` at column (x, z).
static func surface_depth(w: VoxelWorld, x: int, y: int, z: int) -> Vector2:
	var node := RaceTrace.node_at(w, Vector2i(x, z), y)
	return Vector2.ZERO if node.is_empty() else Vector2(float(int(node["t"]) + 1) * 0.5, RaceTrace.depth(node))


## Metres to the nearest running channel within `radius` of `pos`, or INF
## (the sound of moving water, Ambience).
static func near(w: VoxelWorld, pos: Vector3, radius: float) -> float:
	var best := INF
	for cx in range(floori(pos.x - radius) >> 4, (floori(pos.x + radius) >> 4) + 1):
		for cz in range(floori(pos.z - radius) >> 4, (floori(pos.z + radius) >> 4) + 1):
			for i: int in w.race_water.get(Vector2i(cx, cz), {}):
				best = minf(best, Vector2(cx * 16 + (i & 15) + 0.5 - pos.x, cz * 16 + (i >> 4) + 0.5 - pos.z).length())
	return best if best <= radius else INF
