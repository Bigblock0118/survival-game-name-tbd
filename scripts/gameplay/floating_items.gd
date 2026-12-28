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
## Water this deep over the bed (as the tide leaves it) lets an item float; any
## less and it lies on the bed (see `bared`).
const MIN_DEPTH := 0.1


## Only a buoyant item already settled at the waterline rides the sea.
## Keep its centre for every piece of a pile and both levels of detail.
static func wave_anchor(world: VoxelWorld, e: Dictionary) -> Vector3:
	var p: Vector3 = e["pos"]
	if world == null or absf(p.y + SINK - (Basins.SEA_LEVEL + 1.0)) > 0.001:
		return Vector3.INF
	if floats(e) and absf(surface_over(world, p) - p.y - SINK) < 0.001 and not bared(world, p, p.y + SINK):
		return p
	return Vector3.INF


## Record indices at batch creation. Never scan the scatter each frame.
static func slots(entries: Array) -> Array:
	var moving := []
	for i in entries.size():
		var entry: Array = entries[i]
		if entry.size() > 3 and entry[3] != Vector3.INF:
			moving.append([i, entry[0], entry[3]])
	return moving


static func draw_lift(world: VoxelWorld, p: Vector3) -> float:
	return Sea.surface_shift(world, p.x, p.z) + SeaWaves.height(world, p.x, p.z)


static func draw_waves(world: VoxelWorld, batches: Dictionary) -> void:
	if world == null or batches.is_empty():
		return
	var lifts := {}
	for mm: MultiMesh in batches:
		for slot: Array in batches[mm]:
			var p: Vector3 = slot[2]
			if not lifts.has(p):
				lifts[p] = draw_lift(world, p)
			var xf: Transform3D = slot[1]
			xf.origin.y += float(lifts[p])
			mm.set_instance_transform(slot[0], xf)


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


## True when the sea's water over `p` (its cells' top at `surf`) has been taken
## off the bed by the tide: the cells there are still water in the world, but the
## sea's surface as it is drawn now (Sea.surface_shift) stands at or under the
## bed, so the bed is dry. An item there lies on the bed, it doesn't float: it
## was lifted to the cells' top, drawn at the lowered sea, which is under the
## bed (the bundle of thatch Block set down on a dry flat at low tide was
## invisible and its box hung in the air, 2026-12-28). Cheap when there is no
## tide shift here (fresh water, high water).
static func bared(world: VoxelWorld, p: Vector3, surf: float) -> bool:
	var shift := Sea.surface_shift(world, p.x, p.z)
	if shift > -0.001:
		return false
	return surf + shift - world.ground_height_at(p.x, p.z, surf - 0.01) < MIN_DEPTH


## Let item entity `id` (`e`) come down to the bed under it, if it rides above it.
static func settle(a: GameAuthority, id: int, e: Dictionary) -> void:
	var p: Vector3 = e["pos"]
	if not filled_at(a.world, p):
		return   # reading unfilled land would fill it on this frame
	var bed := a.world.ground_height_at(p.x, p.z, p.y)
	if p.y > bed + 0.01:
		e["pos"] = Vector3(p.x, bed, p.z)
		a.entities.changed(id)


## The look through the active area's items for ones in water (`step_all`).
## Looking at every item at each step held single frames 6 to 7 ms in
## Block's F10 runs and up to 65 ms on the cloud machine while sprinting
## (about a thousand items in reach). Now the look goes a cell of the active
## area at a time, paced to go round every item about once in SCAN_PERIOD_S
## (no more work than before, when every item was looked at each half-second
## step), at most SCAN_BUDGET_US a frame; each step moves only the items
## found in water (the spike pass, asked for by Block, 2026-12-23).
const SCAN_PERIOD_S := 1.0
const SCAN_BUDGET_US := 1000
const SCAN_MIN := 8   # items looked at a call at least, when any are due
## The look: {"cells", "ci": the active area's cells and the next one; "ids",
## "i": the items of the cell being looked through and the next one; "wet":
## id -> true for those found in water and floating; "seen": ids looked at
## this time round; "n": items looked at last time round; "t": when the look
## last ran (usec)}, in authority meta (never saved: made again from the items).
const SCAN_META := "floating_scan"
const BUDGET_META := "floating_scan_budget_us"


## Set the authority's budget for the look (below 0: every item is looked at
## at each step, as the smoke test's shared world wants).
static func set_budget_us(a: GameAuthority, us: int) -> void:
	a.set_meta(BUDGET_META, us)


## Step every floating item up to the clock's time, in fixed steps. Items
## are found in water by `_scan`, a little each frame (all at once at each
## step with a budget below 0).
static func step_all(a: GameAuthority, budget_us: int = -2) -> void:
	if budget_us == -2:
		budget_us = int(a.get_meta(BUDGET_META)) if a.has_meta(BUDGET_META) else SCAN_BUDGET_US
	var sc: Dictionary = a.get_meta(SCAN_META) if a.has_meta(SCAN_META) else _new_scan()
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
		_scan(a, sc, -1)
	var real_s := step_h * GameClock.REAL_SECONDS_PER_DAY / 24.0
	var wet: Dictionary = sc["wet"]
	for id in wet.keys():
		var e: Dictionary = a.entities.get_entity(id)
		if e.is_empty() or e["type"] != "item":
			wet.erase(id)
			continue
		var p: Vector3 = e["pos"]
		if not filled_at(a.world, p):
			wet.erase(id)   # its land was let go since the look found it
			continue
		var surf := surface_over(a.world, p)
		if surf == -INF:
			wet.erase(id)   # it came ashore, or was picked up and set down on land
			continue
		if bared(a.world, p, surf):
			settle(a, id, e)   # the tide left it: it lies on the bed
			wet.erase(id)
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
			if not filled_at(a.world, n):
				break   # it waits at the edge of unfilled land rather than fill it now
			var ns := surface_over(a.world, Vector3(n.x, q.y - 0.3, n.z))
			if ns == -INF or bared(a.world, Vector3(n.x, ns - SINK, n.z), ns):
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


static func _new_scan() -> Dictionary:
	return {"cells": [], "ci": 0, "ids": [], "i": 0, "wet": {}, "seen": {}, "n": 0, "t": -1}


## Look through the active area's items for ones lying in water that float,
## cell by cell: with `budget_us` below 0, every item now (the cells, then
## the items, made again); otherwise as many as keep the round to
## SCAN_PERIOD_S, until `budget_us` has gone. A round ends by dropping the
## items it didn't see (out of the active area now) from the wet list.
static func _scan(a: GameAuthority, sc: Dictionary, budget_us: int) -> void:
	var wet: Dictionary = sc["wet"]
	var now := Time.get_ticks_usec()
	var quota := 1 << 30
	if budget_us < 0:
		sc["cells"] = []
		sc["ci"] = 0
		sc["ids"] = _active_ids(a)
		sc["i"] = 0
		sc["seen"] = {}
	else:
		var last := int(sc["t"])
		var dt_s := 0.0 if last < 0 else float(now - last) / 1000000.0
		quota = maxi(SCAN_MIN, ceili(float(maxi(int(sc["n"]), 1)) * minf(dt_s, 0.25) / SCAN_PERIOD_S))
	sc["t"] = now
	var seen: Dictionary = sc["seen"]
	var done := 0
	var opened := 0   # cells opened in this call
	while done < quota:
		var ids: Array = sc["ids"]
		var i := int(sc["i"])
		if i >= ids.size():
			if budget_us < 0:
				break
			var cells: Array = sc["cells"]
			var ci := int(sc["ci"])
			# Cells with no items in them count for nothing in `done`: with
			# no item anywhere in the active area (far out at sea) this went
			# round its empty cells for ever and the game hung (the bug hunt,
			# 2026-12-24). At most one round of cells a call, and the clock
			# is checked between cells too.
			if opened > cells.size() or (opened > 0 and Time.get_ticks_usec() - now >= budget_us):
				break
			opened += 1
			if ci >= cells.size():
				# The next round starts SCAN_PERIOD_S after this one did, not
				# at once: with few or no items in the active area (out at
				# sea) the look went round its empty cells over and over, the
				# whole budget of every frame (Kyle's F10 at sea, 2026-12-28:
				# 0.9 ms a frame).
				if not cells.is_empty() and now - int(sc.get("round_t", 0)) < int(SCAN_PERIOD_S * 1000000.0):
					break
				sc["round_t"] = now
				# A round ends: what it didn't see has left the active area.
				for id in wet.keys():
					if not seen.has(id):
						wet.erase(id)
				sc["n"] = seen.size()
				seen.clear()
				cells = ActiveArea.cells(a)
				sc["cells"] = cells
				ci = 0
				if cells.is_empty():
					break
			var cell: Vector2i = cells[ci]
			sc["ci"] = ci + 1
			sc["ids"] = a.entities.item_ids_in_square(Vector2(cell) * ActiveArea.CELL, ActiveArea.CELL)
			sc["i"] = 0
			continue
		var id: int = ids[i]
		sc["i"] = i + 1
		done += 1
		seen[id] = true
		var e: Dictionary = a.entities.get_entity(id)
		if e.is_empty() or e["type"] != "item":
			wet.erase(id)
		elif _in_water(a, e) and floats(e):
			wet[id] = true
		else:
			if wet.has(id):
				settle(a, id, e)   # it was afloat and isn't now (the tide left it)
			wet.erase(id)
		if budget_us >= 0 and (done & 7) == 0 and Time.get_ticks_usec() - now >= budget_us:
			break
	if budget_us < 0:
		for id in wet.keys():
			if not seen.has(id):
				wet.erase(id)
		seen.clear()


## True when item entity `e` lies in water. Asked before what it is made of:
## most items lie on dry ground, and looking up every part's material for
## each of them cost 15-35 ms a step in a full area (the frame hitches pass,
## 2026-12-19).
static func _in_water(a: GameAuthority, e: Dictionary) -> bool:
	var p: Vector3 = e["pos"]
	# A column not filled yet is left alone, wet or dry: reading its cells
	# fills it on this frame. Items lying in a stream's unfilled columns took
	# 12 to 400 ms a frame early in the Low walk (2026-12-28). It is looked at
	# again once a player comes near enough to fill it.
	if not filled_at(a.world, p):
		return false
	var surf := surface_over(a.world, p)
	return surf != -INF and not bared(a.world, p, surf)


## True when the land under p has been filled, so its cells can be read
## without filling it on this frame.
static func filled_at(world: VoxelWorld, p: Vector3) -> bool:
	return world.filled.has(Vector2i(floori(p.x) >> 4, floori(p.z) >> 4))
