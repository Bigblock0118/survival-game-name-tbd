extends RefCounted
## Smoke checks that water runs along a channel the player digs (Block,
## question 116203, 2026-12-29; WaterRaces): when it runs and when it stands,
## how fast, its falls, shutting it, a dam's pool feeding it, a save, a load
## and a friend's copy. A world of its own, so no other step's water is in it.
const Stream = preload("res://tests/smoke_dams.gd")
const Play = preload("res://tests/smoke_dam_play.gd")
const Reliable = preload("res://tests/smoke_dam_reliability.gd")


static func run(t) -> void:
	print("-- water runs along a dug channel")
	var a := GameAuthority.new()
	var w := VoxelWorld.new()
	w.generate(t.SEED, true)
	a.setup(w, EntityManager.new(), GameClock.new())
	a.add_player(1, Vector3.ZERO)
	WaterFlow.set_budget_us(a, -1)
	_sums(t)
	var spot := Stream._find_stream(w)
	t.check(not spot.is_empty(), "a narrow stream runs near the test site")
	if not spot.is_empty():
		var c: Vector2i = spot["c"]
		w.prefill(w.columns_near(Vector3(c.x, 0, c.y), 80.0))
		Play._wait(a, 0.1)
		_off_stream(t, a, spot)
		_falls(t, a)
	w.prefill_poll(true)
	w.free()
	a.entities.free()
	a.clock.free()
	a.free()


## The sharing of water alone: a straight run, a dead arm and a fork.
static func _sums(t) -> void:
	# 0-1-2-3 straight, 4-5 a dead arm off 1.
	var links := [[0, 1, 0, 0], [1, 2, 0, 0], [2, 3, 0, 0], [1, 4, 2, 0], [4, 5, 2, 0]]
	var f := RaceFlow.begin(6, links, [[0, 1, Vector2i.ZERO]], [[3, 0, 10, -1]], 20)
	t.check(RaceFlow.solve_some(f, 0, -1), "the sum is done in one go without a budget")
	var q: PackedFloat64Array = f["through"]
	t.check(absf(q[0] - 0.2) < 1e-6 and absf(q[3] - 0.2) < 1e-6, "what comes in goes out along a straight channel (%.4f, %.4f)" % [q[0], q[3]])
	t.check(q[4] < 1e-6 and q[5] < 1e-6, "a dead arm stands still")
	t.check((f["way"][2] as Vector2).x > 0.0, "and it runs from the inlet to the outlet")
	# A fork: 0 to 1 and 2, both to 3: half each.
	f = RaceFlow.begin(4, [[0, 1, 0, 0], [0, 2, 2, 0], [1, 3, 2, 0], [2, 3, 0, 0]], [[0, 1, Vector2i.ZERO]], [[3, 0, 10, -1]], 20)
	RaceFlow.solve_some(f, 0, -1)
	q = f["through"]
	t.check(absf(q[1] - q[2]) < 1e-6 and absf(q[1] * 2.0 - q[0]) < 1e-6, "a fork shares the water")
	# Uphill only: nothing runs.
	t.check(RaceFlow.begin(2, [[0, 1, 0, -4]], [[0, 1, Vector2i.ZERO]], [[1, 0, 10, -1]], 20).is_empty(), "water never climbs a fall")
	# In slices it comes out the same.
	var big: Array = []
	for i in 199:
		big.append([i, i + 1, 0, 0])
	var one := RaceFlow.begin(200, big, [[0, 1, Vector2i.ZERO]], [[199, 0, 10, -1]], 20)
	var two := RaceFlow.begin(200, big, [[0, 1, Vector2i.ZERO]], [[199, 0, 10, -1]], 20)
	RaceFlow.solve_some(one, 0, -1)
	var turns := 0
	while not RaceFlow.solve_some(two, Time.get_ticks_usec(), 0):
		turns += 1
	t.check(turns > 10 and one["through"] == two["through"], "worked out over many frames it comes out the same (%d turns)" % turns)


## The shortest way for a channel from water standing at `level` (from column
## `near`'s reach) over dry ground at least as high, touching no water between
## its ends: to water standing at `to`, or with `to` below 0 to a column with
## lower ground beside it. [columns..., the column it leaves to].
static func _way(w: VoxelWorld, near: Vector2i, level: int, to: int, least := 6, starts: Array[Vector2i] = []) -> Array[Vector2i]:
	var from := {}
	var todo: Array[Vector2i] = starts.duplicate()
	for p in starts:
		from[p] = [Vector2i.MAX, 1]
	for dz in range(-30, 31 if starts.is_empty() else -30):
		for dx in range(-30, 31):
			var p := near + Vector2i(dx, dz)
			if w.water_surface(p.x, p.y) == level:
				for s in Dams.SIDES:
					var q: Vector2i = p + s
					if not from.has(q) and _dry(w, q, level) and _waters(w, q) == [level]:
						from[q] = [Vector2i.MAX, 1]
						todo.append(q)
	var i := 0
	while i < todo.size():
		var p := todo[i]
		i += 1
		if int(from[p][1]) >= least:
			for s in Dams.SIDES:
				var q: Vector2i = p + s
				if (to >= 0 and w.water_surface(q.x, q.y) == to) or (to < 0 and w.water_surface(q.x, q.y) < 0 and w.gen_height(q.x, q.y) < level):
					var out: Array[Vector2i] = [q]
					while p != Vector2i.MAX:
						out.push_front(p)
						p = from[p][0]
					return out
		if int(from[p][1]) > 1 and not _banked(w, p, level):
			continue
		for s in Dams.SIDES:
			var q: Vector2i = p + s
			if from.has(q) or not _dry(w, q, level) or (q - near).length() > 50.0:
				continue
			var by := _waters(w, q)
			if (by.is_empty() or by == [to]) and int(from[p][1]) < 45:
				from[q] = [p, int(from[p][1]) + 1]
				todo.append(q)
	return []


## The ground round column p stands over the channel's water.
static func _banked(w: VoxelWorld, p: Vector2i, level: int) -> bool:
	for s in Dams.SIDES:
		if w.water_surface(p.x + s.x, p.y + s.y) >= 0 or w.gen_height(p.x + s.x, p.y + s.y) < level:
			return false
	return true


static func _dry(w: VoxelWorld, p: Vector2i, level: int) -> bool:
	return w.water_surface(p.x, p.y) < 0 and w.gen_height(p.x, p.y) >= level and w.gen_height(p.x, p.y) <= level + 6


## The levels of the water beside column p.
static func _waters(w: VoxelWorld, p: Vector2i) -> Array:
	var out: Array = []
	for s in Dams.SIDES:
		var ws := w.water_surface(p.x + s.x, p.y + s.y)
		if ws >= 0 and not out.has(ws):
			out.append(ws)
	return out


## Dig column p down to `floor_y`, its top block of water.
static func _dig(w: VoxelWorld, p: Vector2i, floor_y: int) -> void:
	for y in range(w.gen_height(p.x, p.y) + 2, floor_y - 1, -1):
		if w.get_block(p.x, y, p.y) != VoxelDefs.WATER:
			w.set_block(p.x, y, p.y, VoxelDefs.AIR)


## The ground of columns `way` before it is dug, for `Reliable._put_back`.
## Half-height ground beside it is filled up to its water's top (`level`), as
## a player banks a channel over low ground.
static func _ground(w: VoxelWorld, way: Array[Vector2i], from_y: int, level: int) -> Dictionary:
	var all: Array = []
	var banks: Array[Vector3i] = []
	for p in way:
		for y in range(from_y, w.gen_height(p.x, p.y) + 3):
			all.append(Vector3i(p.x, y, p.y))
		for s in Dams.SIDES:
			var q := Vector3i(p.x + s.x, level, p.y + s.y)
			if not way.has(p + s) and w.water_surface(q.x, q.z) < 0 and w.gen_height(q.x, q.z) == level and w.get_block(q.x, level, q.z) == VoxelDefs.SUBDIV:
				banks.append(q)
	var kept := Reliable._keep(w, all + banks)
	for q in banks:
		w.set_block(q.x, q.y, q.z, VoxelDefs.DIRT)
	return kept


## Off a stream to its next reach a block lower, and out onto low ground.
static func _off_stream(t, a: GameAuthority, spot: Dictionary) -> void:
	var w := a.world
	var c: Vector2i = spot["c"]
	var level := int(spot["level"])
	var way := _way(w, c, level, level - 1)
	t.check(way.size() > 6, "there is room for a channel round to the next reach (%d)" % way.size())
	if way.size() <= 6:
		return
	way.pop_back()
	var stream := WaterPower.discharge_m3s(w, c.x, c.y)
	var kept := _ground(w, way, level, level)
	for p in way.slice(0, -2):
		_dig(w, p, level)
	Play._wait(a, 0.5)
	var end := way[-3]
	t.check(w.get_block(end.x, level, end.y) == VoxelDefs.WATER and w.race_water.is_empty(), "a channel shut at its end fills and stands still")
	t.check(WaterPower.sample(w, end.x, end.y)["kind"] == "still" and ChannelHints.line(w, end.x, level, end.y).begins_with("Still"), "and reads as still water")
	for p in way.slice(-2):
		_dig(w, p, level)
	Play._wait(a, 0.2)
	var mid := way[way.size() / 2]
	var v := w.flow_at(mid.x, mid.y)
	t.check(v.length() > 0.3 and v.length() <= 0.9, "opened to the lower reach it runs (%.2f m/s over %d m)" % [v.length(), way.size()])
	var on := way[way.size() / 2 + 1] - mid
	t.check(v.normalized().dot(Vector2(on)) > 0.5, "towards the lower water")
	var s := WaterPower.sample(w, mid.x, mid.y)
	t.check(s["kind"] == "running" and float(s["depth_m"]) == 1.0 and int(s["surface_y"]) == level, "and reads as running water a metre deep (%s)" % s)
	t.check(WaterPower.wheel_power_w(w, mid.x, mid.y, "undershot") >= 10.0, "enough to turn an undershot wheel (%.0f W)" % WaterPower.wheel_power_w(w, mid.x, mid.y, "undershot"))
	t.check(absf(WaterPower.discharge_m3s(w, c.x, c.y) - stream) < 0.001, "the stream it is taken from runs as before")
	t.check(w.race_water.size() > 0 and w.water_surface(mid.x, mid.y) < 0, "and the world's own water is where it was")
	t.check(is_equal_approx(w.spill_info(way[-1].x, way[-1].y).y, 1.0), "over its end it falls a metre into the lower reach")
	_copies(t, a, mid, v)
	_beside(t, a, way, level)
	# Shut at the mouth, then dug open again.
	w.set_block(way[0].x, level, way[0].y, VoxelDefs.DIRT)
	Play._wait(a, 0.1)
	t.check(w.race_water.is_empty() and w.get_block(mid.x, level, mid.y) == VoxelDefs.WATER, "a block in its mouth stops it")
	w.set_block(way[0].x, level, way[0].y, VoxelDefs.AIR)
	Play._wait(a, 0.2)
	t.check(w.flow_at(mid.x, mid.y).is_equal_approx(v), "and dug open it runs again")
	Reliable._put_back(w, kept)
	Play._wait(a, 0.2)
	t.check(w.race_water.is_empty() and w.spills.is_empty(), "filled in, nothing of it is left")
	Reliable._fresh(a)
	# Out onto lower ground.
	way = _way(w, c, level, -1)
	t.check(way.size() > 6, "there is low ground to lead water out to (%d)" % way.size())
	if way.size() <= 6:
		return
	way.pop_back()
	kept = _ground(w, way, level, level)
	for p in way:
		_dig(w, p, level)
	Play._wait(a, 0.5)
	t.check(w.flow_at(way[-1].x, way[-1].y).length() > 0.3, "led out onto lower ground it runs")
	t.check(w.spill_at(way[-1].x, way[-1].y) > 0.0, "white where it runs out")
	Reliable._put_back(w, kept)
	Play._wait(a, 0.2)
	Reliable._fresh(a)


## A step of two blocks in a channel's bed: white water, and the power of the
## fall for a wheel beside it.
static func _falls(t, a: GameAuthority) -> void:
	var w := a.world
	var way: Array[Vector2i] = []
	var step := 0
	var level := 0
	for z in range(20, 490, 16):
		for x in range(20, 490, 16):
			level = w.water_surface(x, z)
			if level < 0 or w.flow_at(x, z).length() < 0.05:
				continue
			way = _way(w, Vector2i(x, z), level, -1)
			if way.is_empty():
				continue
			step = way.size() - 1
			var on := _way(w, way[step], level - 2, -1, 4, [way[step]])
			way.resize(step if not on.is_empty() else 0)
			way.append_array(on)
			if not way.is_empty():
				break
		if not way.is_empty():
			break
	t.check(not way.is_empty(), "there is room for a channel with a step (%d, %d)" % [step, way.size()])
	if way.is_empty():
		return
	var low := level - 2
	var foot := way[step]
	w.prefill(w.columns_near(Vector3(foot.x, 0, foot.y), 60.0))
	way.pop_back()
	var kept := _ground(w, way.slice(0, step), low, level)
	kept.merge(_ground(w, way.slice(step), low, low))
	for i in way.size():
		_dig(w, way[i], level if i < step else low)
	Play._wait(a, 0.7)
	var fell := 0.0
	for p: Vector2i in w.spills:
		fell += (w.spills[p] as Vector3).y
	t.check(w.spill_info(foot.x, foot.y).y >= 1.0 and is_equal_approx(fell, 2.0), "water falls two metres at the step (%.1f)" % fell)
	t.check(w.spill_at(foot.x, foot.y) > 0.0, "in white water")
	var watts := WaterPower.wheel_power_w(w, foot.x, foot.y, "breastshot")
	var q := WaterPower.discharge_m3s(w, foot.x, foot.y)
	t.check(q > 0.1 and watts > 1000.0 * 9.81 * q * 0.3, "and gives a wheel its power (%.0f W on %.2f m3/s)" % [watts, q])
	Reliable._put_back(w, kept)
	Play._wait(a, 0.2)
	Reliable._fresh(a)


## A running channel saved and read back, and as a friend's game gets it.
static func _copies(t, a: GameAuthority, mid: Vector2i, v: Vector2) -> void:
	var w := a.world
	var saved: Dictionary = bytes_to_var(var_to_bytes(RaceCopies.to_save(a)))
	var falls := w.spills.duplicate()
	RaceCopies.from_save(a, {"no": 1, 3: {"at": [1, 2]}, 4: {"at": PackedInt32Array([1]), "v": PackedVector2Array([Vector2.ONE]), "falls": PackedInt32Array(), "h": PackedFloat32Array()}}, "bad")
	t.check(w.race_water.is_empty() and w.spills.is_empty(), "a save without channels, or with broken ones, reads as none")
	RaceCopies.from_save(a, saved, PackedInt32Array())
	t.check(w.flow_at(mid.x, mid.y).is_equal_approx(v) and w.spills == falls, "a loaded channel runs as it did, falls and all")
	Play._wait(a, 0.2)
	t.check(w.flow_at(mid.x, mid.y).is_equal_approx(v), "and goes on running")
	# One shut just before the save is still looked at after it.
	WaterRaces._ask(a, mid, w.water_top(mid.x, mid.y))
	t.check(RaceCopies.checks_to_save(a) == PackedInt32Array([mid.x, w.water_top(mid.x, mid.y), mid.y]), "what is still to be looked at is saved too")
	var ns := NetSync.new(w, a.entities, a, a.clock)
	var shared: Variant = bytes_to_var(var_to_bytes(ns.shared_state()["races"]))
	NetSync.apply({"state": {"races": {}}}, w, a.entities, a, 1)
	t.check(w.flow_at(mid.x, mid.y) == Vector2.ZERO, "a friend's game drops a channel the host's lost")
	NetSync.apply({"state": {"races": shared}}, w, a.entities, a, 1)
	t.check(w.flow_at(mid.x, mid.y).is_equal_approx(v) and w.spills == falls, "and runs one the host's has")


## A mill's wheel, a sluice, the box under the crosshair and the first tip at
## the running channel `way`.
static func _beside(t, a: GameAuthority, way: Array[Vector2i], level: int) -> void:
	var w := a.world
	var hung := ""
	var why := ""
	for p in way:
		for s in Dams.SIDES:
			var b: Vector2i = p - s
			if hung != "" or way.has(b) or w.water_surface(b.x, b.y) >= 0:
				continue
			a.players[1]["pos"] = Vector3(b.x + 0.5 - s.x, level + 1, b.y + 0.5 - s.y)
			var e := {}
			why = Mills._place_water(a, 1, e, b.x, b.y, float(level + 1))
			if why == "" and way.has(Vector2i(e["col"][0], e["col"][1])):
				hung = str(e["wheel"])
	t.check(hung != "", "a waterwheel mill stands beside it (%s%s)" % [hung, why if hung == "" else ""])
	var mid := way[way.size() / 2]
	var aim := {"kind": "water", "micro": Vector3i(mid.x * 2, level * 2 + 1, mid.y * 2)}
	a.players[1]["pos"] = Vector3(mid.x + 0.5, level + 1, mid.y + 0.5)
	a.give_stack(1, Quality.make_stack("plank_sluice", 1))
	var r := Sluices.set_in_stream(a, 1, "hotbar:0", aim)
	t.check(r.get("ok", false), "and a sluice sits in it (%s)" % r.get("reason", ""))
	if r.get("ok", false):
		a.entities.remove(int(r["id"]))
	t.check(ChannelHints.line(w, mid.x, level, mid.y).begins_with("Runs"), "the crosshair says it runs (%s)" % ChannelHints.line(w, mid.x, level, mid.y))
	var facts := ProgressHints.facts(a, 1, aim, {})
	t.check(bool(facts.get("channel", false)), "and looking at it brings up its tip")
	t.check(ChannelHints.line(w, 0, 200, 0) == "", "other water keeps its own words")
