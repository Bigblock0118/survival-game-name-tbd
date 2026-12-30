class_name RaceTrace
extends RefCounted
## Following the water of a dug channel from column to column (WaterRaces):
## what stands in each, how it meets the next, and where it joins the world's
## own water or opens onto lower ground. Reads the world, changes nothing.

## The cell columns (x + z * 2) of a block that touch its neighbour on each
## side of SIDES, and the neighbour's cell columns they touch.
const TOUCH := [[1, 3], [0, 2], [2, 3], [0, 1]]
const FACING := [[0, 2], [1, 3], [0, 1], [2, 3]]
## The furthest one channel's water falls into the next, in cells: a pour of
## WaterFlow.POUR_MAX blocks and the depth of what it falls into.
const FALL_MAX := 12


## The dug water standing in column c round block height y: {"y": its top
## block, "top": top wet cell height of each of the four cell columns, "bot":
## the lowest wet cell joined to it (both -1 where dry), "t": the highest of
## the tops}. {} when there is none.
static func node_at(w: VoxelWorld, c: Vector2i, y: int) -> Dictionary:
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
static func follow(w: VoxelWorld, job: Dictionary, need: Dictionary, t0: int, budget_us: int) -> bool:
	var nodes: Dictionary = job["nodes"]
	var todo: Array = job["todo"]
	var list: Array = job["node"]
	var most := int(WaterRaces.cfg().get("max_cols", 1500))
	while int(job["i"]) < todo.size():
		if budget_us >= 0 and Time.get_ticks_usec() - t0 >= budget_us:
			return false
		var u := int(job["i"])
		var c: Vector2i = todo[u]
		for s in WaterRaces.SIDES:   # before anything is noted, so a wait starts this column again
			var q: Vector2i = c + s
			if budget_us >= 0 and w.in_map_xz(q.x, q.y):   # all at once (tests): filled as they are read
				Dams._unfilled(w, q, need)
		if not need.is_empty():
			return false
		job["i"] = u + 1
		var node: Dictionary = list[u]
		for i in 4:
			var n: Vector2i = c + WaterRaces.SIDES[i]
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
				var other := node_at(w, n, int(met[1]))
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


## How deep a node's water is, in metres, as the mean of its cell columns.
static func depth(node: Dictionary) -> float:
	var n := 0
	for k in 4:
		if int(node["top"][k]) >= 0:
			n += int(node["top"][k]) - int(node["bot"][k]) + 1
	return maxf(0.25, n * 0.125)
