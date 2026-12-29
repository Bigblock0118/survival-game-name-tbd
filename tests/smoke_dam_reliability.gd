extends RefCounted
## Smoke checks that dams and trenches a player builds do what they look
## like they should, however they are built (asked for by Block, 2026-12-28,
## after the playtest of 2026-12-26: "water doesnt seem to function for
## proper dam mechanics yet"; Dams, WaterFlow). A world of its own, so no
## other step's water is in it.
const Stream = preload("res://tests/smoke_dams.gd")
const Play = preload("res://tests/smoke_dam_play.gd")


static func run(t) -> void:
	print("-- dams and trenches hold however they are built")
	var a := GameAuthority.new()
	var w := VoxelWorld.new()
	w.generate(t.SEED, true)
	a.setup(w, EntityManager.new(), GameClock.new())
	a.add_player(1, Vector3.ZERO)
	WaterFlow.set_budget_us(a, -1)
	var spot := Stream._find_stream(w)
	t.check(not spot.is_empty(), "a narrow stream runs near the test site")
	if not spot.is_empty():
		var c: Vector2i = spot["c"]
		w.prefill(w.columns_near(Vector3(c.x, 0, c.y), 80.0))
		Play._wait(a, 0.1)
		_orders(t, a, spot)
		_gap_and_save(t, a, spot)
		_spill(t, a, spot)
		_thin(t, a, spot)
		_hollow(t, a, spot)
		_spread(t, a, spot)
		_bypass(t, a, spot)
	_slope(t, a)
	w.prefill_poll(true)
	w.free()
	a.entities.free()
	a.clock.free()
	a.free()


## The wall across the stream at `spot`, `up` blocks over its water, and
## what stood there before.
static func _wall(w: VoxelWorld, spot: Dictionary, up: int) -> Array[Vector3i]:
	var along: Vector2i = spot["along"]
	var top := int(spot["level"]) + up
	var out: Array[Vector3i] = []
	for way in [1, -1]:
		for i in range(0 if way == 1 else 1, 40):
			var p: Vector2i = (spot["c"] as Vector2i) + Vector2i(along.y, along.x) * way * i
			var bed := w.gen_height(p.x, p.y)
			if bed > top:
				break
			# A half-height top is filled up, however it was put back before.
			for y in range(bed if w.get_block(p.x, bed, p.y) == VoxelDefs.SUBDIV else bed + 1, top + 1):
				out.append(Vector3i(p.x, y, p.y))
	return out


## Every cell of the blocks round the site, to compare and to put back.
static func _shot(w: VoxelWorld, spot: Dictionary, r: int) -> Dictionary:
	var c: Vector2i = spot["c"]
	var out := {}
	for z in range(c.y - r, c.y + r + 1):
		for x in range(c.x - r, c.x + r + 1):
			for y in range(int(spot["level"]) - 3, int(spot["level"]) + 7):
				out[Vector3i(x, y, z)] = _cells(w, Vector3i(x, y, z))
	return out


static func _cells(w: VoxelWorld, b: Vector3i) -> Variant:
	var m := w.get_block(b.x, b.y, b.z)
	if m != VoxelDefs.SUBDIV:
		return m
	var out: Array[int] = []
	for ci in 8:
		out.append(w.get_micro(b.x * 2 + (ci & 1), b.y * 2 + (ci >> 2), b.z * 2 + ((ci >> 1) & 1)))
	return out


static func _keep(w: VoxelWorld, blocks: Array) -> Dictionary:
	var out := {}
	for b: Vector3i in blocks:
		out[b] = _cells(w, b)
	return out


static func _put_back(w: VoxelWorld, kept: Dictionary) -> void:
	for b: Vector3i in kept:
		if typeof(kept[b]) == TYPE_ARRAY:
			for ci in 8:
				w.set_micro(b.x * 2 + (ci & 1), b.y * 2 + (ci >> 2), b.z * 2 + ((ci >> 1) & 1), int(kept[b][ci]))
		else:
			w.set_block(b.x, b.y, b.z, int(kept[b]))


## Blocks holding water now that held less of it in `before`.
static func _left_over(w: VoxelWorld, before: Dictionary) -> int:
	var n := 0
	for b: Vector3i in before:
		var now: Variant = _cells(w, b)
		if str(now) != str(before[b]) and str(now).contains(str(VoxelDefs.WATER)):
			n += 1
	return n


static func _above(w: VoxelWorld, spot: Dictionary) -> int:
	var p: Vector2i = (spot["c"] as Vector2i) - (spot["along"] as Vector2i)
	return w.water_surface(p.x, p.y)


static func _fresh(a: GameAuthority) -> void:
	Play._wait(a, 3.0)
	a.dams.clear()
	a.dam_checks.clear()
	Dams._tries(a).clear()


## A dam laid a block at a time, in the orders players lay them. The block
## that closes it goes on the dry bank, with no water beside it.
static func _orders(t, a: GameAuthority, spot: Dictionary) -> void:
	var w := a.world
	var c: Vector2i = spot["c"]
	var level := int(spot["level"])
	var before := _shot(w, spot, 20)
	for order in ["from one bank to the other", "from the stream out to both banks", "a course at a time"]:
		var wall := _wall(w, spot, 1)
		var off := func(b: Vector3i) -> int: return absi(b.x - c.x) + absi(b.z - c.y)
		match order:
			"from one bank to the other":
				wall.sort_custom(func(p: Vector3i, q: Vector3i) -> bool:
					return p.x + p.z < q.x + q.z if p.x + p.z != q.x + q.z else p.y < q.y)
			"from the stream out to both banks":
				wall.sort_custom(func(p: Vector3i, q: Vector3i) -> bool:
					return off.call(p) < off.call(q) if off.call(p) != off.call(q) else p.y < q.y)
			_:
				wall.sort_custom(func(p: Vector3i, q: Vector3i) -> bool:
					return p.y < q.y if p.y != q.y else off.call(p) < off.call(q))
		var kept := _keep(w, wall)
		for b in wall:
			w.set_block(b.x, b.y, b.z, VoxelDefs.DIRT)
			Play._wait(a, 1.0 / 60.0)
		Play._wait(a, 1.5)
		t.check(_above(w, spot) == level + 1, "a dam laid %s fills to its top (%d of %d)" % [order, _above(w, spot), level + 1])
		_put_back(w, kept)
		Play._wait(a, 3.0)
		t.check(_above(w, spot) == level and a.dams.is_empty(), "and drains when it is taken down (%s)" % order)
		_fresh(a)
	var left := _left_over(w, before)
	t.check(left == 0, "no water is left standing on the banks after the ponds drained (%d blocks)" % left)


## A gap high in the wall's dry end, shut later, also after a load.
static func _gap_and_save(t, a: GameAuthority, spot: Dictionary) -> void:
	var w := a.world
	var c: Vector2i = spot["c"]
	var level := int(spot["level"])
	var wall := _wall(w, spot, 2)
	var kept := _keep(w, wall)
	var gap := wall[0]
	for b in wall:
		if b.y == level + 2 and absi(b.x - c.x) + absi(b.z - c.y) > absi(gap.x - c.x) + absi(gap.z - c.y):
			gap = b
	for b in wall:
		if b != gap:
			w.set_block(b.x, b.y, b.z, VoxelDefs.DIRT)
	Play._wait(a, 2.0)
	t.check(_above(w, spot) == level + 1, "a dam with a gap in its top course fills to the gap (%d)" % _above(w, spot))
	w.set_block(gap.x, gap.y, gap.z, VoxelDefs.DIRT)
	Play._wait(a, 2.0)
	t.check(_above(w, spot) == level + 2, "shutting the gap fills it to the top (%d)" % _above(w, spot))
	_put_back(w, kept)
	_fresh(a)
	# The same wall left open right down to the stream when the game is saved.
	var last: Array[Vector3i] = []
	for b in wall:
		if b.x == gap.x and b.z == gap.z:
			last.append(b)
		else:
			w.set_block(b.x, b.y, b.z, VoxelDefs.DIRT)
	w.set_block(gap.x, gap.y, gap.z, VoxelDefs.AIR)
	Play._wait(a, 2.0)
	var pools := Dams.to_save(a.dams)
	var checks := Dams.checks_to_save(a)
	Dams.from_save(a, pools)
	Dams.checks_from_save(a, checks)
	for b in last:
		w.set_block(b.x, b.y, b.z, VoxelDefs.DIRT)
	Play._wait(a, 2.0)
	t.check(_above(w, spot) == level + 2, "a dam half built when the game was saved fills once it is shut after the load (%d)" % _above(w, spot))
	_put_back(w, kept)
	_fresh(a)


## The pond spills at its dam, not in places all down the valley.
static func _spill(t, a: GameAuthority, spot: Dictionary) -> void:
	var w := a.world
	var wall := _wall(w, spot, 2)
	var kept := _keep(w, wall)
	for b in wall:
		w.set_block(b.x, b.y, b.z, VoxelDefs.DIRT)
	Play._wait(a, 2.0)
	var far := 0
	var watts := 0.0
	var share := 0.0
	var spots := 0
	for id in a.dams:
		var pool: Dictionary = a.dams[id]["cols"]
		for s: Vector2i in a.dams[id]["spill"]:
			spots += 1
			var near := 999
			for p: Vector2i in pool:
				near = mini(near, maxi(absi(p.x - s.x), absi(p.y - s.y)))
			far = maxi(far, near)
			watts = maxf(watts, WaterPower.wheel_power_w(w, s.x, s.y, "overshot", 1.0, 0.5))
			share = maxf(share, w.spill_info(s.x, s.y).z / maxf(float(a.dams[id]["q"]), 0.0001))
	t.check(spots > 0 and far <= 8, "a full pond spills beside itself (%d spots, the furthest %d blocks off)" % [spots, far])
	t.check(watts > 0.0 and share >= 1.0 / 32.0, "and a wheel under the spill gets a real share of the stream (1/%d, %.0f W)" % [roundi(1.0 / maxf(share, 0.001)), watts])
	_put_back(w, kept)
	_fresh(a)


## A wall one clod (half a metre) thick.
static func _thin(t, a: GameAuthority, spot: Dictionary) -> void:
	var w := a.world
	var along: Vector2i = spot["along"]
	var wall := _wall(w, spot, 1)
	var kept := _keep(w, wall)
	for b in wall:
		var old: Variant = kept[b]
		for ci in 8:
			var side := (ci & 1) if along.x != 0 else ((ci >> 1) & 1)
			var is_open: bool = old == VoxelDefs.AIR if typeof(old) == TYPE_INT else int(old[ci]) == VoxelDefs.AIR
			if side == 0:
				w.set_micro(b.x * 2 + (ci & 1), b.y * 2 + (ci >> 2), b.z * 2 + ((ci >> 1) & 1), VoxelDefs.DIRT)
			elif is_open:
				w.set_micro(b.x * 2 + (ci & 1), b.y * 2 + (ci >> 2), b.z * 2 + ((ci >> 1) & 1), VoxelDefs.AIR)
	Play._wait(a, 1.5)
	t.check(_above(w, spot) == int(spot["level"]) + 1, "a wall one clod thick holds a pond back (%d)" % _above(w, spot))
	_put_back(w, kept)
	_fresh(a)


## A pit dug in ground the pond will cover (where the dam's dirt came from).
static func _hollow(t, a: GameAuthority, spot: Dictionary) -> void:
	var w := a.world
	var level := int(spot["level"])
	var wall := _wall(w, spot, 2)
	var kept := _keep(w, wall)
	for b in wall:
		w.set_block(b.x, b.y, b.z, VoxelDefs.DIRT)
	Play._wait(a, 2.0)
	var pit := Vector3i(-1, 0, 0)
	for id in a.dams:
		for p: Vector2i in a.dams[id]["cols"]:
			var h := w.gen_height(p.x, p.y)
			if h != level + 1 or w.is_half_block(p.x, h, p.y):
				continue
			var shut := true
			for s in Dams.SIDES:
				shut = shut and w.gen_height(p.x + s.x, p.y + s.y) >= h and not wall.has(Vector3i(p.x + s.x, level + 2, p.y + s.y))
			if shut:
				pit = Vector3i(p.x, h, p.y)
	_put_back(w, kept)
	_fresh(a)
	t.check(pit.x >= 0, "the pond covers a spot of flat bank to dig")
	if pit.x < 0:
		return
	var dug := _keep(w, [pit, pit + Vector3i.DOWN, pit + Vector3i.DOWN * 2])
	for b: Vector3i in dug:
		w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	for b in wall:
		w.set_block(b.x, b.y, b.z, VoxelDefs.DIRT)
	Play._wait(a, 2.0)
	t.check(_above(w, spot) == level + 2, "a pit in the bank doesn't stop the pond rising (%d of %d)" % [_above(w, spot), level + 2])
	var full := true
	for b: Vector3i in dug:
		full = full and w.get_block(b.x, b.y, b.z) == VoxelDefs.WATER
	t.check(full, "and the pit under it is full of water")
	_put_back(w, kept)
	_fresh(a)
	_put_back(w, dug)


## Filled and drained a little each frame, as the game does it, the pond
## ends the same as all at once.
static func _spread(t, a: GameAuthority, spot: Dictionary) -> void:
	var w := a.world
	var before := _shot(w, spot, 20)
	var wall := _wall(w, spot, 2)
	var kept := _keep(w, wall)
	var ends: Array = []
	for budget: int in [-1, 0]:
		for b in wall:
			w.set_block(b.x, b.y, b.z, VoxelDefs.DIRT)
		_wait_budget(a, 2.0, budget)
		for id in a.dams:
			var cols: Array = (a.dams[id]["cols"] as Dictionary).keys()
			var spill: Array = (a.dams[id]["spill"] as Array).duplicate()
			cols.sort()
			spill.sort()
			ends.append([int(a.dams[id]["level"]), cols, spill])
		_put_back(w, kept)
		_wait_budget(a, 3.0, budget)
		t.check(a.dams.is_empty() and _above(w, spot) == int(spot["level"]) and _left_over(w, before) == 0,
			"the pond drains clean with budget %d" % budget)
		_fresh(a)
	t.check(ends.size() == 2 and ends[0] == ends[1], "a pond laid over many frames is the pond laid at once (%d ponds)" % ends.size())


static func _wait_budget(a: GameAuthority, hours: float, budget: int) -> void:
	for i in ceili(hours * 240):
		a.clock.hours += 0.25 / 60.0
		WaterFlow.step(a)
		a.world.dam_seeds.clear()
		Dams.step(a, budget)


## A trench off the full pond, round the end of the dam: nothing until it is
## opened to the stream below, then the pond drops to its floor, and it
## fills again when the trench is shut with no pond water beside the plug.
static func _bypass(t, a: GameAuthority, spot: Dictionary) -> void:
	var w := a.world
	var c: Vector2i = spot["c"]
	var along: Vector2i = spot["along"]
	var across := Vector2i(along.y, along.x)
	var level := int(spot["level"])
	var top := level + 2
	var wall := _wall(w, spot, 2)
	var way := 0
	var out := 0
	for s in [1, -1]:
		for j in range(2, 24):
			var high := true
			for i in range(-3, 2):
				for k in 2:
					var p: Vector2i = c + across * s * (j + k) + along * i
					high = high and w.gen_height(p.x, p.y) > top
			if high and (out == 0 or j < out):
				way = s
				out = j
				break
	t.check(out > 0, "the bank by the dam stands higher than the pond somewhere")
	if out == 0:
		return
	var leg: Array[Vector2i] = []
	for j in range(1, out + 1):
		leg.append(c - along * 2 + across * way * j)
	for i in range(-1, 1):
		leg.append(c + along * i + across * way * out)
	var mouth: Array[Vector2i] = []
	for i in range(1, 3):
		mouth.append(c + along * i + across * way * out)
	for j in range(out - 1, 0, -1):
		mouth.append(c + along * 2 + across * way * j)
	var all: Array = wall.duplicate()
	for p: Vector2i in leg + mouth:
		for y in range(top - 1, top + 8):
			all.append(Vector3i(p.x, y, p.y))
	var kept := _keep(w, all)
	for b in wall:
		w.set_block(b.x, b.y, b.z, VoxelDefs.DIRT)
	Play._wait(a, 2.0)
	for p in leg:
		for y in range(top + 7, top - 1, -1):
			w.set_block(p.x, y, p.y, VoxelDefs.AIR)
	Play._wait(a, 1.0)
	var end := leg[-1]
	t.check(_above(w, spot) == top and w.get_block(end.x, top, end.y) == VoxelDefs.WATER,
		"a trench dug off the pond fills to its shut end and the pond stands (%d)" % _above(w, spot))
	for p in mouth:
		for y in range(top + 7, top - 1, -1):
			w.set_block(p.x, y, p.y, VoxelDefs.AIR)
	Play._wait(a, 2.0)
	t.check(_above(w, spot) == top, "opened to the stream below, the pond stands at the trench's floor (%d)" % _above(w, spot))
	t.check(w.flow_at(end.x, end.y).length() > 0.2, "and its water runs down the trench (%.2f m/s)" % w.flow_at(end.x, end.y).length())
	var over := 0
	for sp: Vector2i in w.spills:
		over += 1 if w.race_at(sp.x, sp.y).is_empty() else 0
	t.check(over == 0, "and no longer over the dam")
	for p in leg + mouth:
		w.set_block(p.x, top - 1, p.y, VoxelDefs.AIR)
	Play._wait(a, 2.0)
	t.check(_above(w, spot) == top - 1 and w.flow_at(end.x, end.y).length() > 0.2, "dug a block deeper, it draws the pond down a block and runs on (%d)" % _above(w, spot))
	for y in [top - 1, top]:
		w.set_block(end.x, y, end.y, VoxelDefs.DIRT)
	Play._wait(a, 2.0)
	t.check(_above(w, spot) == top, "and the pond fills again when the trench is shut half way along (%d)" % _above(w, spot))
	t.check(w.race_water.is_empty() and not w.spills.is_empty(), "the trench stands still and the pond spills over the dam again")
	_put_back(w, kept)
	_fresh(a)


## A trench one block deep down a natural slope: water let in at its top
## runs down it step by step.
static func _slope(t, a: GameAuthority) -> void:
	var w := a.world
	var run_cols: Array[Vector2i] = []
	for z in range(60, 440, 5):
		for x in range(60, 440, 3):
			var line: Array[Vector2i] = []
			var drops := 0
			for i in 7:
				var p := Vector2i(x + i, z)
				var h := w.gen_height(p.x, p.y)
				if w.water_surface(p.x, p.y) >= 0:
					break
				if i > 0:
					var fall := w.gen_height(p.x - 1, p.y) - h
					if fall < 0 or fall > 2:
						break
					drops += 1 if fall > 0 else 0
				line.append(p)
			if line.size() == 7 and drops >= 3 and _step_over_low(w, line)[0].x >= 0:
				run_cols = line
				break
		if not run_cols.is_empty():
			break
	t.check(not run_cols.is_empty(), "the land has a slope to dig a trench down")
	if run_cols.is_empty():
		return
	var first := run_cols[0]
	w.prefill(w.columns_near(Vector3(first.x, 0, first.y), 32.0))
	Play._wait(a, 0.1)
	for p in run_cols:
		w.set_block(p.x, w.gen_height(p.x, p.y), p.y, VoxelDefs.AIR)
	w.set_block(first.x, w.gen_height(first.x, first.y), first.y, VoxelDefs.WATER)
	Play._wait(a, 1.5)
	var wet := 0
	for p in run_cols:
		wet += 1 if w.get_block(p.x, w.gen_height(p.x, p.y), p.y) == VoxelDefs.WATER else 0
	var bottom := run_cols[-1]
	t.check(wet == run_cols.size(), "water runs down a trench step by step (%d of %d blocks, %d down)" % [wet, run_cols.size(),
		w.gen_height(first.x, first.y) - w.gen_height(bottom.x, bottom.y)])
	var beside := 0
	for p in run_cols:
		for s in Dams.SIDES:
			var q: Vector2i = p + s
			if not run_cols.has(q) and w.get_block(q.x, w.gen_height(q.x, q.y) + 1, q.y) == VoxelDefs.WATER:
				beside += 1
	t.check(beside == 0, "and none of it runs out over the ground beside")
	# A load clears water stranded on a bank (WaterFlow.drain_stranded), but
	# not a trench's lower step, fed from the step above it.
	var step := _step_over_low(w, run_cols)
	var low: Vector3i = step[0]
	var side: Vector2i = step[1]
	t.check(low.x >= 0, "the trench has a step above lower ground")
	if low.x < 0:
		return
	for ci in 8:
		w.set_micro(low.x * 2 + (ci & 1), low.y * 2 + (ci >> 2), low.z * 2 + ((ci >> 1) & 1),
			VoxelDefs.DIRT if ci < 4 else VoxelDefs.WATER)
	w.set_water_over(side.x, side.y, low.y - 1, Vector2.ZERO)   # lower water beside it
	for p in run_cols:
		if p.x > low.x:
			w.set_block(p.x, w.gen_height(p.x, p.y), p.y, VoxelDefs.AIR)
	var top := Vector3i(first.x, w.gen_height(first.x, first.y), first.y)
	w.set_water_over(top.x, top.z, top.y + 1, Vector2.ZERO)     # the stream the trench is dug from
	var chunk: Array = [Vector3i(low.x >> 4, low.y >> 4, low.z >> 4)]
	WaterFlow.drain_stranded(w, chunk)
	t.check(WaterFlow._wet(w, low), "a load leaves the water in a trench's lower steps")
	w.clear_water_over(top.x, top.z, -1, Vector2.ZERO)
	WaterFlow.drain_stranded(w, chunk)
	t.check(not WaterFlow._wet(w, low), "and clears it where nothing feeds the trench")
	w.clear_water_over(side.x, side.y, -1, Vector2.ZERO)


## [a block of the trench `line` one step down from the last with ground two
## or more lower beside it, that ground's column]; x is -1 when it has none.
static func _step_over_low(w: VoxelWorld, line: Array[Vector2i]) -> Array:
	for i in range(1, line.size()):
		var p := line[i]
		var h := w.gen_height(p.x, p.y)
		if w.gen_height(p.x - 1, p.y) <= h or w.gen.gen_is_half(p.x, h, p.y):
			continue
		for s: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if w.gen_height(p.x + s.x, p.y + s.y) < h - 1:
				return [Vector3i(p.x, h, p.y), p + s]
	return [Vector3i(-1, 0, 0), Vector2i.ZERO]
