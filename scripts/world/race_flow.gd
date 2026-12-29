class_name RaceFlow
extends RefCounted
## How water shares itself between the ways through a dug channel
## (WaterRaces). The channel's columns are a net of joined points: water comes
## in at some and leaves at others, and what comes into a point leaves it
## again. That is the same sum as current through equal wires, so it is
## solved the same way: each point's level is the mean of those round it, held
## at 1 where water comes in and 0 where it leaves, and the difference between
## two is what runs between them. A dead arm comes out still, a fork shares
## the water by length, and a wide stretch spreads it.
## Points are numbered outward from the inlets, so each is tied only to a few
## numbers near it and the sum is short (a banded Cholesky): a channel of
## width b and n columns takes n x b x b steps, done a row at a time
## (`solve_some`). Static, numbers only: it reads no world.


## Set the sum up. `count` points; `links` [from, to, side, fall in cells
## (above 0: down into the second)]; `from` [point, side, ...] and `to`
## [point, side, top cell of the water it leaves to, the cells it falls there
## (0: out into the open; -1: level with it)]. {} when no water can get from an inlet to an outlet.
static func begin(count: int, links: Array, from: Array, to: Array, high: int) -> Dictionary:
	var ways: Array = []
	ways.resize(count)
	for u in count:
		ways[u] = []
	for l: Array in links:
		if int(l[3]) >= 0:
			ways[l[0]].append(l[1])
		if int(l[3]) <= 0:
			ways[l[1]].append(l[0])
	# Steps from the nearest inlet, and the order they are reached in.
	var far := PackedInt32Array()
	far.resize(count)
	far.fill(-1)
	var order := PackedInt32Array()
	for e: Array in from:
		if far[e[0]] < 0:
			far[e[0]] = 1
			order.append(e[0])
	var i := 0
	while i < order.size():
		var u := order[i]
		i += 1
		for v: int in ways[u]:
			if far[v] < 0:
				far[v] = far[u] + 1
				order.append(v)
	var outs: Array = []   # [the water it leaves to, steps to it]
	var leave: Array = []
	for e: Array in to:
		if far[e[0]] >= 0:
			outs.append([e[2], far[e[0]]])
			leave.append(e)
	if outs.is_empty():
		return {}
	var n := order.size()
	var at := PackedInt32Array()   # point -> its row
	at.resize(count)
	at.fill(-1)
	for k in n:
		at[order[k]] = k
	var band := 0
	var run: Array = []
	for l: Array in links:
		if at[l[0]] >= 0 and at[l[1]] >= 0:
			run.append(l)
			band = maxi(band, absi(at[l[0]] - at[l[1]]))
	# The lower half of the matrix, a row at a time: m[row * (band + 1) + band
	# - (row - column)].
	var w := band + 1
	var m := PackedFloat64Array()
	m.resize(n * w)
	var b := PackedFloat64Array()
	b.resize(n)
	for l: Array in run:
		var p := at[l[0]]
		var q := at[l[1]]
		m[p * w + band] += 1.0
		m[q * w + band] += 1.0
		m[maxi(p, q) * w + band - absi(p - q)] -= 1.0
	for e: Array in from:
		m[at[e[0]] * w + band] += 1.0
		b[at[e[0]]] += 1.0
	for e: Array in leave:
		m[at[e[0]] * w + band] += 1.0
	return {"count": count, "n": n, "band": band, "m": m, "b": b, "row": 0, "at": at, "run": run,
		"from": from, "leave": leave, "outs": outs, "high": high}


## Solve it, a row at a time, until `budget_us` has gone since `t0` (below 0:
## all of it). When true, `f` holds "through" (what runs through each point),
## "way" (which way), "total" (what comes in) and "falls" ([point at the foot,
## cells], and [point, 0] where it runs out into the open).
static func solve_some(f: Dictionary, t0: int, budget_us: int) -> bool:
	var n: int = f["n"]
	var band: int = f["band"]
	var w := band + 1
	var m: PackedFloat64Array = f["m"]
	f["m"] = PackedFloat64Array()   # the only holder while it changes, so it isn't copied
	var i: int = f["row"]
	while i < n:
		var first := maxi(0, i - band)
		for j in range(first, i + 1):
			var sum := m[i * w + band - (i - j)]
			var ri := i * w + band - i
			var rj := j * w + band - j
			for k in range(maxi(first, j - band), j):
				sum -= m[ri + k] * m[rj + k]
			m[ri + j] = sqrt(maxf(sum, 1e-12)) if i == j else sum / m[rj + j]
		i += 1
		if budget_us >= 0 and i < n and Time.get_ticks_usec() - t0 >= budget_us:
			f["row"] = i
			f["m"] = m
			return false
	f["row"] = n
	# Then once down and once up through the rows, and what runs where, each
	# in a frame of its own where frames count.
	var x: PackedFloat64Array = f["b"]
	var part: int = f.get("part", 0)
	while part < 2:
		if part == 0:
			for r in n:
				var s := x[r]
				for k in range(maxi(0, r - band), r):
					s -= m[r * w + band - (r - k)] * x[k]
				x[r] = s / m[r * w + band]
		else:
			for r in range(n - 1, -1, -1):
				var s := x[r]
				for k in range(r + 1, mini(n, r + band + 1)):
					s -= m[k * w + band - (k - r)] * x[k]
				x[r] = s / m[r * w + band]
		part += 1
		f["b"] = x
		f["part"] = part
		if budget_us >= 0 and Time.get_ticks_usec() - t0 >= budget_us:
			f["m"] = m
			return false
	_share(f, x)
	return true


static func _share(f: Dictionary, x: PackedFloat64Array) -> void:
	var at: PackedInt32Array = f["at"]
	var through := PackedFloat64Array()
	through.resize(f["count"])
	var way := PackedVector2Array()
	way.resize(f["count"])
	var falls: Array = []
	var total := 0.0
	for l: Array in f["run"]:
		var run := x[at[l[0]]] - x[at[l[1]]]
		var fall := int(l[3])
		if absf(run) < 1e-9 or run * fall < 0.0:   # never up a fall
			continue
		var d := Vector2(WaterRaces.SIDES[l[2]]) * run
		for u: int in [l[0], l[1]]:
			through[u] += absf(run) * 0.5
			way[u] += d * 0.5
		if absi(fall) >= 2:
			falls.append([l[1] if fall > 0 else l[0], absi(fall)])
	for e: Array in f["from"]:
		var run := 1.0 - x[at[e[0]]]
		total += run
		through[e[0]] += run * 0.5
		way[e[0]] -= Vector2(WaterRaces.SIDES[e[1]]) * run * 0.5
	for e: Array in f["leave"]:
		var run := x[at[e[0]]]
		through[e[0]] += run * 0.5
		way[e[0]] += Vector2(WaterRaces.SIDES[e[1]]) * run * 0.5
		if int(e[3]) >= 0:
			falls.append([e[0], int(e[3])])
	f["through"] = through
	f["way"] = way
	f["total"] = total
	f["falls"] = falls
