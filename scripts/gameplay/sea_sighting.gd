class_name SeaSighting
extends RefCounted
## Islands and coasts drawn on your map from a boat (Kyle, 2026-12-24:
## finding your way at sea by landmarks, with islands marked on maps). Out on
## the water you see far: a live map in the map slot marks the land and water
## out to its tier's `sea_sight_m` (data/maps.json), not just its `sight_m`,
## every `sea_step_m` paddled (Maps.step_live calls `step`). Past twice the
## tier's sight the far shore is marked in squares `sea_coarse` times as big,
## so it reads rougher than what is close. A square marked better in the last
## `sea_keep_h` hours is left alone.
##
## The marking is spread over frames: each call does rows of squares for
## at most BUDGET_US and carries on from there next time (CLAUDE.md "Keep
## every frame short"; the whole sweep took about 2 ms).
##
## Far land is read from the generator's column data only (VoxelWorld
## gen_height and water_surface: no chunk is filled, CLAUDE.md "Keep every
## frame short"), so a far square is water or open ground, a hill by its
## height; rock and forest show only once you come close.


## Mark the far view from `pos` onto the map `st` in pid's map slot, when
## pid sits in a boat and has paddled far enough since the last time.
## Returns the squares marked (0 when it wasn't time).
const BUDGET_US := 300


static func step(a: GameAuthority, pid: int, st: Dictionary, pos: Vector3) -> int:
	var p: Dictionary = a.players[pid]
	if Canoes.riding(a, pid).is_empty():
		p.erase("map_sea_at")
		p.erase("map_sea_job")
		return 0
	var job: Array = p.get("map_sea_job", [])
	if job.is_empty():
		var cs := Maps.settings()
		if p.has("map_sea_at") and (p["map_sea_at"] as Vector3).distance_to(pos) < float(cs.get("sea_step_m", 24.0)):
			return 0
		p["map_sea_at"] = pos
		job = [pos, 0]
	var r := mark(a, st, job[0], int(job[1]), BUDGET_US)
	if int(r[1]) < 0:
		p.erase("map_sea_job")
	else:
		p["map_sea_job"] = [job[0], int(r[1])]
	return int(r[0])


## Mark what lies between the tier's sight and its sea sight round `pos`,
## from row `from` of the sweep, for at most `budget_us` (below 0: all of it).
## Returns [squares marked, the row to go on from, or -1 when done].
static func mark(a: GameAuthority, st: Dictionary, pos: Vector3, from := 0, budget_us := -1) -> Array:
	var cfg := Maps.tier_cfg(str(st["item"]))
	var far := float(cfg.get("sea_sight_m", 0.0))
	var near := float(cfg.get("sight_m", 32.0))
	if far <= near:
		return [0, -1]
	var pg := Maps.current_page(st)
	if not bool(pg.get("anchored", false)) or Maps.cell_of(pg, pos.x, pos.z).x < 0:
		return [0, -1]
	var cs := Maps.settings()
	var coarse := maxi(1, int(cs.get("sea_coarse", 2)))
	var keep := float(cs.get("sea_keep_h", 24.0))
	var stamp := Maps.mark_time(a.clock.hours, cfg, false)
	var n := int(pg["n"])
	var side := float(pg["side"])
	var cell := side / n
	var c: Array = pg["c"]
	var x0 := float(c[0]) - side * 0.5
	var z0 := float(c[1]) - side * 0.5
	var g: PackedByteArray = pg["grid"]
	var h: PackedByteArray = pg["h"]
	var t: PackedFloat32Array = pg["t"]
	var pc := Maps.cell_of(pg, pos.x, pos.z)
	var r := ceili(far / cell)
	var p2 := Vector2(pos.x, pos.z)
	var marked := 0
	var w := a.world
	var t0 := Time.get_ticks_usec()
	var next := -1
	for row in range(from, 2 * r + 1):
		if budget_us >= 0 and row > from and Time.get_ticks_usec() - t0 > budget_us:
			next = row
			break
		var dz := row - r
		for dx in range(-r, r + 1):
			var d := Vector2(dx, dz).length() * cell
			if d <= near or d > far:
				continue
			var step_c := coarse if d > near * 2.0 else 1
			# Coarse squares: one sample for each block of step_c x step_c.
			var cx := pc.x + dx
			var cz := pc.y + dz
			if cx < 0 or cz < 0 or cx >= n or cz >= n:
				continue
			if step_c > 1 and (posmod(cx, step_c) != 0 or posmod(cz, step_c) != 0):
				continue
			var wx := x0 + (cx + 0.5 * step_c) * cell
			var wz := z0 + (cz + 0.5 * step_c) * cell
			if Vector2(wx, wz).distance_to(p2) > far:
				continue
			var bx := floori(wx)
			var bz := floori(wz)
			if not w.in_map_xz(bx, bz):
				continue
			var gh := w.gen_height(bx, bz)
			if gh < 0:
				continue   # land not made yet: nothing to see there
			var k := Maps.WATER if w.water_surface(bx, bz) >= 0 else Maps.OPEN
			for oz in step_c:
				for ox in step_c:
					var ix := cx + ox
					var iz := cz + oz
					if ix >= n or iz >= n:
						continue
					var i := iz * n + ix
					if g[i] != Maps.UNKNOWN and t[i] > stamp - keep:
						continue
					g[i] = k
					h[i] = clampi(gh, 0, 255)
					t[i] = maxf(t[i], stamp)
					marked += 1
	pg["grid"] = g
	pg["h"] = h
	pg["t"] = t
	return [marked, next]
