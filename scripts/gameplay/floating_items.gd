class_name FloatingItems
extends RefCounted
## Items float and drift (asked for by Block with moving water, first draft).
## An item lying in water rises to the surface if it floats: every part is
## wood or fibre (sticks, raw timber, bark, cordage, grass...). Stone, earth
## and anything without parts (food) sinks and stays on the bed. Floating
## items ride the current of the river and streams, stop against a bank, and
## sit still on ponds. Stepped on game time, so saves and co-op agree.
## Numbers: data/survival.json "water" (float_categories, float_step_minutes).

const SINK := 0.08   # how far a floating item rides below the surface (m)


static func floats(st: Dictionary) -> bool:
	var cats: Array = GameData.survival_cfg("water")["float_categories"]
	var parts: Array = (st.get("state", {}) as Dictionary).get("parts", [])
	if parts.is_empty():
		return false
	for p in parts:
		var m := GameData.material(str(p.get("material", "")))
		if not cats.has(str(m.get("category", ""))):
			return false
	return true


## Water surface over the cell at `p` (any depth), or -INF when it's dry.
static func surface_over(world: VoxelWorld, p: Vector3) -> float:
	var mx := floori(p.x * 2.0)
	var mz := floori(p.z * 2.0)
	var my := floori((p.y + 0.05) * 2.0)
	if world.get_micro(mx, my, mz) != VoxelDefs.WATER:
		return -INF
	while world.get_micro(mx, my + 1, mz) == VoxelDefs.WATER:
		my += 1
	return (my + 1) * 0.5


## Time a frame spends looking through the active area's items for ones in
## water (`step_all`). Looking at every item at each step took 6 to 7 ms in
## Block's F10 runs and up to 65 ms on the cloud machine while sprinting
## (about a thousand items in reach); now a slice is looked at each frame and
## only the items found in water are moved at each step (the spike pass,
## asked for by Block, 2026-12-23).
const SCAN_BUDGET_US := 500
## The look: {"ids": the active area's items being looked through, "i": the
## next one, "wet": id -> true for those found in water and floating}, in
## authority meta (never saved: it is made again from the items).
const SCAN_META := "floating_scan"
const BUDGET_META := "floating_scan_budget_us"


## Set the authority's budget for the look (below 0: every item is looked at
## at each step, as the smoke test's shared world wants).
static func set_budget_us(a: GameAuthority, us: int) -> void:
	a.set_meta(BUDGET_META, us)


## Step every floating item up to the clock's time, in fixed steps. Items
## are found in water by `_scan`, a slice a frame (all at once at each step
## with a budget below 0).
static func step_all(a: GameAuthority, budget_us: int = -2) -> void:
	if budget_us == -2:
		budget_us = int(a.get_meta(BUDGET_META)) if a.has_meta(BUDGET_META) else SCAN_BUDGET_US
	var sc: Dictionary = a.get_meta(SCAN_META) if a.has_meta(SCAN_META) else {"ids": [], "i": 0, "wet": {}}
	a.set_meta(SCAN_META, sc)
	if budget_us >= 0:
		_scan(a, sc, budget_us)
	var wc := GameData.survival_cfg("water")
	var step_h := float(wc["float_step_minutes"]) / 60.0
	if a.floated_until < 0.0 or a.clock.hours < a.floated_until:
		a.floated_until = a.clock.hours
	var steps := int((a.clock.hours - a.floated_until) / step_h)
	if steps <= 0:
		return
	steps = mini(steps, 8)   # after long skips, items just stop where they reach
	a.floated_until = a.clock.hours
	if budget_us < 0:
		sc["ids"] = _active_ids(a)
		sc["i"] = 0
		_scan(a, sc, -1)
	var real_s := step_h * GameClock.REAL_SECONDS_PER_DAY / 24.0
	var wet: Dictionary = sc["wet"]
	for id in wet.keys():
		var e: Dictionary = a.entities.get_entity(id)
		if e.is_empty() or e["type"] != "item":
			wet.erase(id)
			continue
		var p: Vector3 = e["pos"]
		var surf := surface_over(a.world, p)
		if surf == -INF:
			wet.erase(id)   # it came ashore, or was picked up and set down on land
			continue
		var q := Vector3(p.x, surf - SINK, p.z)
		for i in steps:
			var cur := Swimming.current_at(a.world, q)
			if cur == Vector2.ZERO:
				break
			var n := q + Vector3(cur.x, 0.0, cur.y) * real_s
			# Against a bank (no water at the same level) or the map edge, it stops.
			if n.x < a.world.min_blocks.x + 0.5 or n.z < a.world.min_blocks.z + 0.5 or n.x > a.world.size_blocks.x - 0.5 or n.z > a.world.size_blocks.z - 0.5:
				break
			var ns := surface_over(a.world, Vector3(n.x, q.y - 0.3, n.z))
			if ns == -INF:
				break
			q = Vector3(n.x, ns - SINK, n.z)
		if q.distance_to(p) > 0.001:
			e["pos"] = q
			a.entities.changed(id)


## The items in the active area (chunk streaming, ActiveArea): only they
## drift. Scanning every entity of a 1024 m map took about 60 ms a step.
static func _active_ids(a: GameAuthority) -> Array:
	var ids: Array = []
	for cell in ActiveArea.cells(a):
		ids.append_array(a.entities.item_ids_in_square(Vector2(cell) * ActiveArea.CELL, ActiveArea.CELL))
	return ids


## Look through the active area's items for ones lying in water that float,
## until `budget_us` has gone (below 0: to the end of the list); a finished
## list starts again from the items in the active area now.
static func _scan(a: GameAuthority, sc: Dictionary, budget_us: int) -> void:
	var ids: Array = sc["ids"]
	var i := int(sc["i"])
	if i >= ids.size():
		ids = _active_ids(a)
		sc["ids"] = ids
		i = 0
	var wet: Dictionary = sc["wet"]
	var t0 := Time.get_ticks_usec()
	while i < ids.size():
		var id: int = ids[i]
		i += 1
		var e: Dictionary = a.entities.get_entity(id)
		if e.is_empty() or e["type"] != "item":
			wet.erase(id)
		elif _in_water(a, e) and floats(e):
			wet[id] = true
		else:
			wet.erase(id)
		if budget_us >= 0 and (i & 7) == 0 and Time.get_ticks_usec() - t0 >= budget_us:
			break
	sc["i"] = i


## True when item entity `e` lies in water. Asked before what it is made of:
## most items lie on dry ground, and looking up every part's material for
## each of them cost 15-35 ms a step in a full area (the frame hitches pass,
## 2026-12-19).
static func _in_water(a: GameAuthority, e: Dictionary) -> bool:
	var p: Vector3 = e["pos"]
	# A column not filled yet is the generator's: dry there means dry, and
	# reading its cells would fill it on this frame (a hitch).
	if not a.world.filled.has(Vector2i(floori(p.x) >> 4, floori(p.z) >> 4)) \
			and a.world.water_surface(floori(p.x), floori(p.z)) < 0:
		return false
	return surface_over(a.world, p) != -INF
