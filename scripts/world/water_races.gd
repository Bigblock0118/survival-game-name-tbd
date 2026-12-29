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
## there (`_trace`), to the world's own water and to open sides. The highest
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
## The cell columns (x + z * 2) of a block that touch its neighbour on each
## side of SIDES, and the neighbour's cell columns they touch.
const TOUCH := [[1, 3], [0, 2], [2, 3], [0, 1]]
const FACING := [[0, 2], [1, 3], [0, 1], [2, 3]]
## The furthest one channel's water falls into the next, in cells: a pour of
## WaterFlow.POUR_MAX blocks and the depth of what it falls into.
const FALL_MAX := 12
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
		var node := _node(w, c, int(ask[1])) if _dug_wet(w, Vector3i(c.x, int(ask[1]), c.y)) else {}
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
		if not _trace(a.world, job, need, t0, budget_us):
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


# --- Following the water --------------------------------------------------

## The dug water standing in column c round block height y: {"y": its top
## block, "top": top wet cell height of each of the four cell columns, "bot":
## the lowest wet cell joined to it (both -1 where dry), "t": the highest of
## the tops}. {} when there is none.
static func _node(w: VoxelWorld, c: Vector2i, y: int) -> Dictionary:
	if not WaterFlow._wet(w, Vector3i(c.x, y, c.y)):
		return {}
	var hi := y
	while WaterFlow._wet(w, Vector3i(c.x, hi + 1, c.y)):
		hi += 1
	var top := PackedInt32Array([-1, -1, -1, -1])
	var bot := PackedInt32Array([-1, -1, -1, -1])
	var t := -1
	for k in 4:
		var mx := c.x * 2 + (k & 1)
		var mz := c.y * 2 + (k >> 1)
		for my in range(hi * 2 + 1, y * 2 - 1, -1):
			if w.get_micro(mx, my, mz) != VoxelDefs.WATER:
				continue
			top[k] = my
			while w.get_micro(mx, my - 1, mz) == VoxelDefs.WATER:
				my -= 1
			bot[k] = my
			t = maxi(t, top[k])
			break
	return {"y": t >> 1, "top": top, "bot": bot, "t": t}


## How the water of `node` meets column n on its side i: [what, block height
## of n's water, fall in cells (above 0: down into n; below: from n down into
## it)] with what "" (shut), "water" or "open" (a metre or more of open air
## beside it: it runs out there).
static func _meet(w: VoxelWorld, node: Dictionary, c: Vector2i, n: Vector2i, i: int) -> Array:
	var out: Array = ["", 0, 0]
	for k in 2:
		var mine: int = TOUCH[i][k]
		var top: int = node["top"][mine]
		if top < 0:
			continue
		var facing: int = FACING[i][k]
		var nx := n.x * 2 + (facing & 1)
		var nz := n.y * 2 + (facing >> 1)
		var m := w.get_micro(nx, top, nz)
		if m == VoxelDefs.WATER:
			var up := top
			while w.get_micro(nx, up + 1, nz) == VoxelDefs.WATER:
				up += 1
			return ["water", top >> 1, top - up]
		if m == VoxelDefs.AIR:
			# Falling away: to water below, or out into the open.
			for my in range(top - 1, top - FALL_MAX - 1, -1):
				var under := w.get_micro(nx, my, nz)
				if under == VoxelDefs.WATER:
					return ["water", my >> 1, top - my]
				if under != VoxelDefs.AIR:
					break
				if out[0] == "":
					out = ["open", top >> 1, 2]
		else:
			# Or from water standing higher, over its edge into this.
			var mx := c.x * 2 + (mine & 1)
			var mz := c.y * 2 + (mine >> 1)
			for my in range(top + 1, top + FALL_MAX + 1):
				if w.get_micro(mx, my, mz) != VoxelDefs.AIR:
					break
				if w.get_micro(nx, my, nz) == VoxelDefs.WATER:
					var up := my
					while w.get_micro(nx, up + 1, nz) == VoxelDefs.WATER:
						up += 1
					if up - top <= FALL_MAX:
						return ["water", my >> 1, top - up]
					break
	return out


## Follow the joined water: "nodes" (column -> its number), "node" (each
## one's water), "links" ([number, number, side, fall]), "ends" ([number,
## side, the other water's top cell, its column]) and "opens" ([number,
## side]). True when all of it has been followed. More than `max_cols`
## columns is a lake someone dug, not a channel: it stands still ("big").
static func _trace(w: VoxelWorld, job: Dictionary, need: Dictionary, t0: int, budget_us: int) -> bool:
	var nodes: Dictionary = job["nodes"]
	var todo: Array = job["todo"]
	var list: Array = job["node"]
	var most := int(cfg().get("max_cols", 1500))
	while int(job["i"]) < todo.size():
		if budget_us >= 0 and Time.get_ticks_usec() - t0 >= budget_us:
			return false
		var u := int(job["i"])
		var c: Vector2i = todo[u]
		for s in SIDES:   # before anything is noted, so a wait starts this column again
			var q: Vector2i = c + s
			if budget_us >= 0 and w.in_map_xz(q.x, q.y):   # all at once (tests): filled as they are read
				Dams._unfilled(w, q, need)
		if not need.is_empty():
			return false
		job["i"] = u + 1
		var node: Dictionary = list[u]
		for i in 4:
			var n: Vector2i = c + SIDES[i]
			if not w.in_map_xz(n.x, n.y):
				continue
			var met := _meet(w, node, c, n, i)
			if met[0] == "":
				continue
			if met[0] == "open":
				job["opens"].append([u, i])
				continue
			var ws := w.water_surface(n.x, n.y)
			if ws >= 0 and int(met[1]) <= ws:
				job["ends"].append([u, i, int(node["t"]) - int(met[2]), n])
				continue
			if not nodes.has(n):
				var other := _node(w, n, int(met[1]))
				if other.is_empty():
					continue
				nodes[n] = todo.size()
				todo.append(n)
				list.append(other)
			var v: int = nodes[n]
			if v > u:   # each link once, from the first of the two followed
				job["links"].append([u, v, i, int(met[2])])
		if todo.size() > most:
			job["big"] = true
			return true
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
		most = maxf(most, through[u] / _depth(node[u]))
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
		var speed := k * through[u] / _depth(node[u])
		if speed >= still and way[u].length() > 0.0001:
			cols[todo[u]] = [int(node[u]["t"]), way[u].normalized() * snappedf(speed, 0.001)]
	var falls := {}
	for d: Array in f["falls"]:
		var c: Vector2i = todo[d[0]]
		if cols.has(c):
			falls[c] = maxf(float(falls.get(c, 0.0)), float(d[1]) * 0.5)
	return {} if cols.is_empty() else {"cols": cols, "falls": falls}


## How deep a node's water is, in metres, as the mean of its cell columns.
static func _depth(node: Dictionary) -> float:
	var n := 0
	for k in 4:
		if int(node["top"][k]) >= 0:
			n += int(node["top"][k]) - int(node["bot"][k]) + 1
	return maxf(0.25, n * 0.125)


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
	var node := _node(w, Vector2i(x, z), y)
	return Vector2.ZERO if node.is_empty() else Vector2(float(int(node["t"]) + 1) * 0.5, _depth(node))


## Metres to the nearest running channel within `radius` of `pos`, or INF
## (the sound of moving water, Ambience).
static func near(w: VoxelWorld, pos: Vector3, radius: float) -> float:
	var best := INF
	for cx in range(floori(pos.x - radius) >> 4, (floori(pos.x + radius) >> 4) + 1):
		for cz in range(floori(pos.z - radius) >> 4, (floori(pos.z + radius) >> 4) + 1):
			for i: int in w.race_water.get(Vector2i(cx, cz), {}):
				best = minf(best, Vector2(cx * 16 + (i & 15) + 0.5 - pos.x, cz * 16 + (i >> 4) + 0.5 - pos.z).length())
	return best if best <= radius else INF


# --- Saves and co-op ------------------------------------------------------

## The running channels as the save and co-op clients read them: number ->
## {"at": x, z, top cell of each column, "v": its current, "falls": x, z, "h":
## their heights}, all in packed arrays.
static func to_save(a: GameAuthority) -> Dictionary:
	var out := {}
	var list: Dictionary = _state(a)["list"]
	for id in list:
		var rec: Dictionary = list[id]
		if not rec.has("form"):
			var at := PackedInt32Array()
			var v := PackedVector2Array()
			for c: Vector2i in rec["cols"]:
				at.append_array([c.x, c.y, int(rec["cols"][c][0])])
				v.append(rec["cols"][c][1])
			var falls := PackedInt32Array()
			var h := PackedFloat32Array()
			for c: Vector2i in rec["falls"]:
				falls.append_array([c.x, c.y])
				h.append(float(rec["falls"][c]))
			rec["form"] = {"at": at, "v": v, "falls": falls, "h": h}   # a channel laid never changes: a new one takes its place
		out[id] = rec["form"]
	return out


## The columns still to look at (x, block height, z), with those of a look
## under way.
static func checks_to_save(a: GameAuthority) -> PackedInt32Array:
	var st := _state(a)
	var out := PackedInt32Array()
	for c: Vector2i in st["checks"]:
		out.append_array([c.x, int(st["checks"][c][1]), c.y])
	var job: Dictionary = st["job"]
	if not job.is_empty():
		var c: Vector2i = job["todo"][0]
		out.append_array([c.x, int(job["node"][0]["y"]), c.y])
	return out


## Take every channel's current out of the world and read the saved ones, or
## the host's (`checks` left out). Each part is read only as the packed
## numbers `to_save` writes; a channel in another shape is left out.
static func from_save(a: GameAuthority, data: Variant, checks: Variant = null) -> void:
	var st := _state(a)
	for id in (st["list"] as Dictionary).keys():
		_take_out(a, id)
	st["checks"] = {}
	st["job"] = {}
	st["next"] = 1
	if typeof(checks) == TYPE_PACKED_INT32_ARRAY:
		var p: PackedInt32Array = checks
		for i in p.size() / 3:
			_ask(a, Vector2i(p[i * 3], p[i * 3 + 2]), p[i * 3 + 1])
	if typeof(data) != TYPE_DICTIONARY:
		return
	for k in data:
		var s = data[k]
		if typeof(k) != TYPE_INT or typeof(s) != TYPE_DICTIONARY:
			continue
		if typeof(s.get("at")) != TYPE_PACKED_INT32_ARRAY or typeof(s.get("v")) != TYPE_PACKED_VECTOR2_ARRAY \
				or typeof(s.get("falls")) != TYPE_PACKED_INT32_ARRAY or typeof(s.get("h")) != TYPE_PACKED_FLOAT32_ARRAY:
			continue
		var at: PackedInt32Array = s["at"]
		var v: PackedVector2Array = s["v"]
		var falls: PackedInt32Array = s["falls"]
		var h: PackedFloat32Array = s["h"]
		if v.is_empty() or at.size() != v.size() * 3 or falls.size() != h.size() * 2:
			continue
		var rec := {"cols": {}, "falls": {}}
		for i in v.size():
			if v[i].is_finite():
				rec["cols"][Vector2i(at[i * 3], at[i * 3 + 1])] = [at[i * 3 + 2], v[i].limit_length(5.0)]
		for i in h.size():
			if is_finite(h[i]):
				rec["falls"][Vector2i(falls[i * 2], falls[i * 2 + 1])] = clampf(h[i], 0.0, 8.0)
		if not (rec["cols"] as Dictionary).is_empty():
			_lay(a, int(k), rec)
			st["next"] = maxi(int(st["next"]), int(k) + 1)
