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


## Step every floating item up to the clock's time, in fixed steps.
static func step_all(a: GameAuthority) -> void:
	var wc := GameData.survival_cfg("water")
	var step_h := float(wc["float_step_minutes"]) / 60.0
	if a.floated_until < 0.0 or a.clock.hours < a.floated_until:
		a.floated_until = a.clock.hours
	var steps := int((a.clock.hours - a.floated_until) / step_h)
	if steps <= 0:
		return
	steps = mini(steps, 8)   # after long skips, items just stop where they reach
	a.floated_until = a.clock.hours
	var real_s := step_h * GameClock.REAL_SECONDS_PER_DAY / 24.0
	# Only items in the active area drift (chunk streaming, ActiveArea);
	# scanning every entity of a 1024 m map took about 60 ms a step.
	var ids: Array = []
	for cell in ActiveArea.cells(a):
		ids.append_array(a.entities.item_ids_in_square(Vector2(cell) * ActiveArea.CELL, ActiveArea.CELL))
	for id in ids:
		var e: Dictionary = a.entities.get_entity(id)
		if e.is_empty() or e["type"] != "item":
			continue
		var p: Vector3 = e["pos"]
		# A column not filled yet is the generator's: dry there means dry,
		# and reading its cells would fill it on this frame (a hitch).
		if not a.world.filled.has(Vector2i(floori(p.x) >> 4, floori(p.z) >> 4)) \
				and a.world.water_surface(floori(p.x), floori(p.z)) < 0:
			continue
		# Is it in water, before what it is made of: most items lie on dry
		# ground, and looking up every part's material for each of them cost
		# 15-35 ms a step in a full area (the frame hitches pass, 2026-12-19).
		var surf := surface_over(a.world, p)
		if surf == -INF or not floats(e):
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
