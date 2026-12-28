class_name Dams
extends RefCounted
## Dams (asked for by Block; he chose real pools behind a closed dam, first
## draft). Anything solid or sealing the player builds across running water
## (dirt, sod, stones, clay, logs laid as blocks) is a dam once it closes the
## channel from bank to bank: the water behind it rises a block at a time to
## the dam's lowest point (or a low bank), stands still as a pool, and spills
## over there. The spill is white water (`VoxelWorld.spill_at`) and gives a
## waterwheel its head of fall (`VoxelWorld.spill_info`, read by
## `WaterPower.wheel_power_w`). Take a block out of the dam and the pool
## drains back a block at a time. Beaver dams will use the same pools.
##
## How: a pool is a flood at one height through open air (and its own pool
## water), starting just above the water next to where the player built. If
## that flood meets a drop (open air under open air, the water would pour
## down) it leaks: the water can't rise to that height, and the leak spots
## are where it spills. Natural river water standing at that height
## upstream is where the pool meets the river. Rising only ever fills air;
## draining only ever takes away the water a pool added.
## State: `GameAuthority.dams` (by id), saved; the pools' surface and still
## current are kept in `VoxelWorld.water_over`. Numbers: data/survival.json
## "water" "dams".

const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


static func cfg() -> Dictionary:
	return GameData.survival_cfg("water").get("dams", {})


## Edited blocks (from WaterFlow.note_edits): a non-water block set next to
## running water, or a block of a dam or its pool taken out, gets its water
## looked at.
static func note(a: GameAuthority, edits: Array) -> void:
	var w := a.world
	var due := a.clock.hours + float(cfg().get("check_minutes", 2)) / 60.0
	for b in edits:
		var v: Vector3i = b
		if w.get_block(v.x, v.y, v.z) == VoxelDefs.WATER:
			continue
		for d: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var c := Vector2i(v.x, v.z) + d
			if w.water_surface(c.x, c.y) < 0:
				continue
			var id := _pool_at(a, c)
			if id >= 0:
				a.dams[id]["due"] = minf(float(a.dams[id].get("due", due)), due)
			elif w.flow_at(c.x, c.y).length() > 0.01:
				a.dam_checks[c] = due


## Rise, hold or drain the pools whose time has come, and try new ones.
## Time a frame spends filling the ponds of beaver dams a new region laid
## (`settle_some`): a region with several dams filled them all in one frame,
## once 3.3 s on High (Block's F10 run, 2026-12-20).
const SEED_BUDGET_US := 2000
## The ponds being filled: [[pool id, pool steps left], ...] in authority
## meta (never saved: a pond cut short by a save rises over game time).
const SETTLE_META := "dam_settling"


const BUDGET_META := "dam_seed_budget_us"


## Set the authority's frame budget for filling new beaver ponds (below 0:
## all at once, as the smoke test's shared world wants).
static func set_budget_us(a: GameAuthority, us: int) -> void:
	a.set_meta(BUDGET_META, us)


## `budget_us` below 0 fills every new beaver pond at once (tests); left out,
## the authority's budget (`set_budget_us`, else up to SEED_BUDGET_US of the
## frame's shared background budget, FrameBudget).
static func step(a: GameAuthority, budget_us: int = -2) -> void:
	var t0 := Time.get_ticks_usec()
	var shared := false
	if budget_us == -2:
		shared = not a.has_meta(BUDGET_META)
		budget_us = int(a.get_meta(BUDGET_META)) if a.has_meta(BUDGET_META) else FrameBudget.take(SEED_BUDGET_US)
	settle_some(a, budget_us)
	if shared:
		FrameBudget.spend(t0)
	var now := a.clock.hours
	# Spread (budget 0 or more): a check or pool step that would read a chunk
	# column not filled yet waits for it to be filled on the worker threads.
	var need: Variant = {} if budget_us >= 0 else null
	for c in a.dam_checks.keys():
		if float(a.dam_checks[c]) > now:
			continue
		if _pool_at(a, c) < 0:
			var wait: Variant = {} if need != null else null
			_try_new(a, c, wait)
			if wait != null and not (wait as Dictionary).is_empty():
				(need as Dictionary).merge(wait)
				continue   # looked at again once its columns are filled
		a.dam_checks.erase(c)
	for id in a.dams.keys():
		var d: Dictionary = a.dams[id]
		if float(d.get("due", INF)) <= now:
			_step_pool(a, int(id), need)
	if need != null:
		_fill_later(a, need)


## Water at column c could rise a block: start a pool there. With `need` (a
## Dictionary), a look that reaches a chunk column not filled yet stops and
## adds it there instead, leaving everything as it was.
static func _try_new(a: GameAuthority, c: Vector2i, need: Variant = null) -> void:
	var w := a.world
	var level := w.water_surface(c.x, c.y)
	if level < 0:
		return
	if need != null and _unfilled(w, c, need):
		return
	if w.get_block(c.x, level, c.y) != VoxelDefs.WATER:
		return
	var f := flood(a, c, level + 1, {}, need)
	if f.has("need") or not f["ok"]:
		return
	# One pool a stretch: water already in a pool's flood joins that pool.
	for p in f["blocks"]:
		if _pool_at(a, p) >= 0:
			return
	var id := int(a.dam_next)
	a.dam_next = id + 1
	var q := WaterPower.discharge_m3s(w, c.x, c.y, a.clock.hours)
	a.dams[id] = {"seed": c, "base": level, "level": level, "cols": {}, "spill": [], "q": q,
		"due": a.clock.hours + float(cfg().get("rise_minutes", 20)) / 60.0}
	_filling(w, id, c, true)


## Index only nearby chunks, including ones that have not streamed in.
## Keep generated flow and the still pool overlay untouched.
static func _filling(w: VoxelWorld, id: int, seed: Vector2i, active: bool) -> void:
	var reach := int(cfg()["downstream_m"])
	var area := Rect2i(seed - Vector2i.ONE * reach, Vector2i.ONE * (reach * 2 + 1))
	var changed := false
	for x in range(area.position.x >> 4, ((area.end.x - 1) >> 4) + 1):
		for z in range(area.position.y >> 4, ((area.end.y - 1) >> 4) + 1):
			var cc := Vector2i(x, z)
			var seeds: Dictionary = w.filling_dams.get(cc, {})
			if active and not seeds.has(id):
				seeds[id] = seed
				w.filling_dams[cc] = seeds
				changed = true
			elif not active and seeds.erase(id):
				if seeds.is_empty():
					w.filling_dams.erase(cc)
				changed = true
	if changed:
		w.mark_flow_changed(area)


## A current must point away from the upstream seed and be connected
## to it by running water. Overlapping reaches only reduce it once.
static func downstream_flow(w: VoxelWorld, c: Vector2i, v: Vector2, seeds: Dictionary) -> Vector2:
	var reach := int(cfg()["downstream_m"])
	for seed: Vector2i in seeds.values():
		var offset := Vector2(c - seed)
		if offset.length_squared() > reach * reach or offset.dot(v) <= 0.0:
			continue
		var steps := maxi(absi(c.x - seed.x), absi(c.y - seed.y))
		var connected := true
		for i in range(1, steps):
			var p := c - Vector2i((offset * (float(i) / steps)).round())
			if w.base_flow_at(p.x, p.y) == Vector2.ZERO:
				connected = false
				break
		if connected:
			return v * float(cfg()["current_share"])
	return v


## Fill the ponds of beaver dams just laid (`VoxelWorld.dam_seeds`), one
## pool step at a time until `budget_us` has gone; it carries on next frame.
## The ponds come out as `settle_new` makes them, in the same order.
static func settle_some(a: GameAuthority, budget_us: int) -> void:
	var q: Array = a.get_meta(SETTLE_META) if a.has_meta(SETTLE_META) else []
	if q.is_empty() and a.world.dam_seeds.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	# Spread: a pond whose next step reaches a chunk column not filled yet
	# waits (in its place, so the ponds come out in the same order) while the
	# worker threads fill it. Filling those here, on this thread, held a frame
	# for a third of a second on CI's slow two-thread walk (new land ahead).
	var need: Variant = {} if budget_us >= 0 else null
	while true:
		if not q.is_empty():
			var it: Array = q[0]
			var id := int(it[0])
			if not a.dams.has(id) or float(a.dams[id].get("due", INF)) == INF or int(it[1]) <= 0:
				q.remove_at(0)
				continue
			_step_pool(a, id, need)
			if need != null and not (need as Dictionary).is_empty():
				break
			it[1] = int(it[1]) - 1
		elif not a.world.dam_seeds.is_empty():
			var c: Vector2i = a.world.dam_seeds[0]
			if _pool_at(a, c) >= 0:
				a.world.dam_seeds.pop_front()
				continue
			var before := a.dam_next
			_try_new(a, c, need)
			if need != null and not (need as Dictionary).is_empty():
				break
			a.world.dam_seeds.pop_front()
			if a.dam_next != before:
				q.append([before, 16])
		else:
			break
		if budget_us >= 0 and Time.get_ticks_usec() - t0 >= budget_us:
			break
	a.set_meta(SETTLE_META, q)
	if need != null:
		_fill_later(a, need)


## A dam found already standing (beaver dams, laid with the world): its
## pool fills to where it spills at once instead of over game time.
static func settle_new(a: GameAuthority, c: Vector2i) -> void:
	if _pool_at(a, c) >= 0:
		return
	var before := a.dam_next
	_try_new(a, c)
	if a.dam_next == before:
		return
	var id := before
	for i in 16:
		if not a.dams.has(id) or float(a.dams[id].get("due", INF)) == INF:
			break
		_step_pool(a, id)


## The pool's next step: rise a block if the dam holds the next height,
## otherwise settle and spill; drain a block if it leaks at its own height.
## With `need` (a Dictionary), a step whose flood reaches a chunk column
## not filled yet adds it there and changes nothing (the pool stays due).
static func _step_pool(a: GameAuthority, id: int, need: Variant = null) -> void:
	var d: Dictionary = a.dams[id]
	var cols: Dictionary = d["cols"]
	var level := int(d["level"])
	var seed: Vector2i = d["seed"]
	var was: float = float(d.get("due", INF))
	d["due"] = INF
	var rise_h := float(cfg().get("rise_minutes", 20)) / 60.0
	if level > int(d["base"]):
		var hold := flood(a, seed, level, cols, need)
		if hold.has("need"):
			d["due"] = was
			return
		if not hold["ok"]:
			_drain_top(a, id)
			if a.dams.has(id):
				a.dams[id]["due"] = a.clock.hours + rise_h
			return
	var up := flood(a, seed, level + 1, cols, need)
	if up.has("need"):
		d["due"] = was
		return
	if up["ok"]:
		_fill(a, id, level + 1, up["blocks"])
		_filling(a.world, id, seed, true)
		d["due"] = a.clock.hours + rise_h
		return
	_set_spill(a, id, up["leaks"])


## Fill a new top layer of the pool and still its current.
static func _fill(a: GameAuthority, id: int, y: int, blocks: Array) -> void:
	var w := a.world
	var d: Dictionary = a.dams[id]
	var cols: Dictionary = d["cols"]
	var r := Rect2i()
	for p in blocks:
		var c: Vector2i = p
		var m := w.get_block(c.x, y, c.y)
		if m == VoxelDefs.SUBDIV:
			# A half block's open upper half (or a dug-down block's open cells).
			var any := false
			for ci in 8:
				var mx := c.x * 2 + (ci & 1)
				var my := y * 2 + (ci >> 2)
				var mz := c.y * 2 + ((ci >> 1) & 1)
				var cm := w.get_micro(mx, my, mz)
				if cm == VoxelDefs.AIR:
					w.set_micro(mx, my, mz, VoxelDefs.WATER)
					any = true
				elif cm == VoxelDefs.WATER:
					any = true
			if not any:
				continue
		elif m != VoxelDefs.AIR:
			continue
		else:
			w.set_block(c.x, y, c.y, VoxelDefs.WATER)
		if not cols.has(c):
			# The generator's own water here, to give back when it drains.
			cols[c] = [w.water_surface(c.x, c.y), w.column_flow(c.x, c.y), y]
		w.set_water_over(c.x, c.y, y, Vector2.ZERO)
		r = Rect2i(c, Vector2i.ONE) if r.size == Vector2i.ZERO else r.expand(c).expand(c + Vector2i.ONE)
	d["level"] = y
	_clear_spill(a, id)
	if r.size != Vector2i.ZERO:
		w.mark_flow_changed(r)


## Take the top layer of the pool away (the dam leaks at its height).
static func _drain_top(a: GameAuthority, id: int) -> void:
	var w := a.world
	var d: Dictionary = a.dams[id]
	var cols: Dictionary = d["cols"]
	var level := int(d["level"])
	var r := Rect2i()
	_filling(w, id, d["seed"], false)
	var before: Array = cols.keys()
	for c in before:
		var rec: Array = cols[c]
		if w.get_block(c.x, level, c.y) == VoxelDefs.WATER and level >= int(rec[2]):
			w.set_block(c.x, level, c.y, VoxelDefs.AIR)
		if level - 1 >= int(rec[2]):
			w.set_water_over(c.x, c.y, level - 1, Vector2.ZERO)
		else:
			w.clear_water_over(c.x, c.y, int(rec[0]), rec[1])
			cols.erase(c)
		r = Rect2i(c, Vector2i.ONE) if r.size == Vector2i.ZERO else r.expand(c).expand(c + Vector2i.ONE)
	d["level"] = level - 1
	_clear_spill(a, id)
	r = _drain_fed(w, before, level, r)
	if r.size != Vector2i.ZERO:
		w.mark_flow_changed(r)
	if int(d["level"]) <= int(d["base"]):
		for c in cols.keys():
			var rec: Array = cols[c]
			w.clear_water_over(c.x, c.y, int(rec[0]), rec[1])
		a.dams.erase(id)


## Most columns a draining layer takes its fed water from (one pool's edge).
const FED_MAX_COLS := 4096


## Take away the water the pool's layer at `y` let in beside it (WaterFlow
## fills the open upper half of a half block on the bank, or a dug hole,
## from water standing beside it): above its column's water surface, with
## the pool gone from that height it would run off. Left, it stood as raised
## slabs of water along both banks of a drained beaver pond (Block's report,
## 2026-12-23). Spreads from the pool's columns (`cols`) through the water it
## takes; returns `r` grown by the columns changed.
static func _drain_fed(w: VoxelWorld, cols: Array, y: int, r: Rect2i) -> Rect2i:
	var seen := {}
	var pool := {}
	var todo: Array[Vector2i] = []
	for c in cols:
		seen[c] = true
		pool[c] = true
		todo.append(c)
	var n := 0
	while not todo.is_empty() and n < FED_MAX_COLS:
		var c: Vector2i = todo.pop_back()
		n += 1
		var took := false
		if y > w.water_surface(c.x, c.y):
			var m := w.get_block(c.x, y, c.y)
			if m == VoxelDefs.WATER:
				took = w.set_block(c.x, y, c.y, VoxelDefs.AIR)
			elif m == VoxelDefs.SUBDIV:
				for ci in 8:
					var mx := c.x * 2 + (ci & 1)
					var my := y * 2 + (ci >> 2)
					var mz := c.y * 2 + ((ci >> 1) & 1)
					if w.get_micro(mx, my, mz) == VoxelDefs.WATER:
						took = w.set_micro(mx, my, mz, VoxelDefs.AIR) or took
		if took:
			r = Rect2i(c, Vector2i.ONE) if r.size == Vector2i.ZERO else r.expand(c).expand(c + Vector2i.ONE)
		# Spread from the pool's own columns, and from any column water was taken from.
		if took or pool.has(c):
			for s in SIDES:
				var q: Vector2i = c + s
				if not seen.has(q) and w.in_map_xz(q.x, q.y) and w.filled.has(Vector2i(q.x >> 4, q.y >> 4)):
					seen[q] = true
					todo.append(q)
	return r


## The pool is full: it spills where the flood at the next height leaked.
static func _set_spill(a: GameAuthority, id: int, leaks: Array) -> void:
	var w := a.world
	var d: Dictionary = a.dams[id]
	_filling(w, id, d["seed"], false)
	_clear_spill(a, id)
	var level := int(d["level"])
	var out: Array = []
	var share := float(d.get("q", 0.0)) / maxf(1.0, float(leaks.size()))
	for p in leaks:
		var c: Vector2i = p
		# How far the water falls is read from the blocks under the spill,
		# but only where that land is filled now: reading it anywhere else
		# made the land there on the spot, its region and all, 4 to 7 s a
		# pool, for every far pool a loaded save or a co-op client's mirror
		# restored (Block's world: 24 s of a join, 2026-12-28). There it is
		# read when something first asks (`VoxelWorld.spill_info`), kept
		# until then as -(level + 1).
		var head := head_at(w, c, level) if w.filled.has(Vector2i(c.x >> 4, c.y >> 4)) else -float(level + 1)
		w.spills[c] = Vector3(1.0, head, share)
		out.append(c)
	d["spill"] = out
	if not out.is_empty():
		var r := Rect2i(out[0], Vector2i.ONE)
		for c in out:
			r = r.expand(c).expand(c + Vector2i.ONE)
		w.mark_flow_changed(r)


## How far water spilling at block column c from a pool standing at `level`
## falls: down to the water (or ground) below.
static func head_at(w: VoxelWorld, c: Vector2i, level: int) -> float:
	var y := level
	while y > 0 and w.get_block(c.x, y, c.y) == VoxelDefs.AIR:
		y -= 1
	return float(level - y)


static func _clear_spill(a: GameAuthority, id: int) -> void:
	var d: Dictionary = a.dams[id]
	for c in d.get("spill", []):
		a.world.spills.erase(c)
	d["spill"] = []


## The pool holding column c, or -1.
static func _pool_at(a: GameAuthority, c: Vector2i) -> int:
	for id in a.dams:
		var d: Dictionary = a.dams[id]
		if (d["cols"] as Dictionary).has(c) or d["seed"] == c:
			return int(id)
	return -1


## Flood at height y from above column `seed` through open air and the
## pool's own water (`cols`). {"ok": no leak and not too big, "blocks":
## columns flooded, "leaks": columns where the water would pour down}.
## With `need` (a Dictionary), the flood stops where it reaches a chunk
## column not filled yet: it adds every such column there and returns
## {"need": true}, reading none of them (filling one on this thread takes
## 5 to 20 ms, far longer where its region's workers are busy).
static func flood(a: GameAuthority, seed: Vector2i, y: int, cols: Dictionary, need: Variant = null) -> Dictionary:
	var w := a.world
	var cap := int(cfg().get("max_pool_blocks", 20000))
	var out := {"ok": false, "blocks": [], "leaks": []}
	if y >= w.size_blocks.y - 1:
		return out
	if need != null and _unfilled(w, seed, need):
		return {"need": true}
	if not _open(w, seed, y, cols):
		return out
	var waiting := false
	var seen := {seed: true}
	var todo: Array[Vector2i] = [seed]
	var blocks: Array = []
	var leaks: Array = []
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		var below := w.get_block(c.x, y - 1, c.y)
		if below == VoxelDefs.AIR and not _floored(w, c, y):
			leaks.append(c)
			if leaks.size() >= 64:
				break
			continue
		blocks.append(c)
		if blocks.size() > cap:
			leaks.append(c)
			break
		for s in SIDES:
			var n := c + s
			if seen.has(n):
				continue
			seen[n] = true
			if not w.in_map_xz(n.x, n.y) or not w.columns.has(Vector2i(n.x >> 4, n.y >> 4)):
				leaks.append(c)
				continue
			if need != null and _unfilled(w, n, need):
				waiting = true
				continue
			if _open(w, n, y, cols):
				todo.append(n)
	if waiting:
		return {"need": true}
	out["blocks"] = blocks
	out["leaks"] = leaks
	out["ok"] = leaks.is_empty()
	return out


## Column c's chunk column isn't filled yet: noted in `need`. True then.
static func _unfilled(w: VoxelWorld, c: Vector2i, need: Dictionary) -> bool:
	var cc := Vector2i(c.x >> 4, c.y >> 4)
	if w.filled.has(cc):
		return false
	need[cc] = true
	return true


## Fill the chunk columns a look waited for (`need`) on the worker threads,
## those whose region is made, when no other fill is in flight (making a
## chunk while fill workers run waits for them, `VoxelWorld._chunk_raw`).
static func _fill_later(a: GameAuthority, need: Dictionary) -> void:
	if need.is_empty() or not a.world.prefill_poll():
		return
	var cols: Array = []
	for cc in need:
		if a.world.region_ready(cc):
			cols.append(cc)
	if not cols.is_empty():
		a.world.prefill_start(cols)


## Can water stand at (c, y)? Open air, or this pool's own water; or the
## open upper half of a half block (a bank's half-height top, a block dug
## down to half height), which water beside it fills (WaterFlow). Counting
## those as walls let a beaver pond stand a layer over a bank of half
## blocks while its water ran along them, round the end of the dam and
## past it, standing as raised slabs beside the stream below (Block's
## report, 2026-12-28).
static func _open(w: VoxelWorld, c: Vector2i, y: int, cols: Dictionary) -> bool:
	var m := w.get_block(c.x, y, c.y)
	if m == VoxelDefs.AIR:
		return true
	if m == VoxelDefs.SUBDIV:
		var runoff := cols.has(c) or y > w.water_surface(c.x, c.y)
		for ci in range(4, 8):
			var cm := w.get_micro(c.x * 2 + (ci & 1), y * 2 + 1, c.y * 2 + ((ci >> 1) & 1))
			if cm == VoxelDefs.AIR or (cm == VoxelDefs.WATER and runoff):
				return true
		return false
	# WaterFlow can fill a dug bypass before the dam check is due.
	# Above the standing surface this is runoff, not another pool.
	return m == VoxelDefs.WATER and (cols.has(c) or y > w.water_surface(c.x, c.y))


## Block (c, y) holds water up off the block below it: its own lower half
## is solid (a half-height block, or one dug down to half height).
static func _floored(w: VoxelWorld, c: Vector2i, y: int) -> bool:
	if w.get_block(c.x, y, c.y) != VoxelDefs.SUBDIV:
		return false
	for ci in 4:
		var cm := w.get_micro(c.x * 2 + (ci & 1), y * 2, c.y * 2 + ((ci >> 1) & 1))
		if cm == VoxelDefs.AIR or cm == VoxelDefs.WATER:
			return false
	return true


## The head of fall at a spill next to (x, z) within `reach` blocks (for
## a wheel set beside a dam), or 0.
static func head_near(w: VoxelWorld, x: int, z: int, reach := 2) -> Vector3:
	var best := Vector3.ZERO
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var s := w.spill_info(x + dx, z + dz)
			if s.y > best.y:
				best = s
	return best


## A draining pool and a rising one both have a due time and no spill.
## Send the actual overlay membership with live updates only.
static func for_clients(a: GameAuthority) -> Dictionary:
	var out := to_save(a.dams)
	for id: int in a.dams:
		var seed: Vector2i = a.dams[id]["seed"]
		var seeds: Dictionary = a.world.filling_dams.get(Vector2i(seed.x >> 4, seed.y >> 4), {})
		out[str(id)]["filling"] = seeds.has(id)
	return out


static func to_save(dams: Dictionary) -> Dictionary:
	var out := {}
	for id in dams:
		var d: Dictionary = dams[id]
		var cols := {}
		for c in d["cols"]:
			var rec: Array = d["cols"][c]
			cols[var_to_str(c)] = [int(rec[0]), var_to_str(rec[1]), int(rec[2])]
		var sp: Array = []
		for c in d.get("spill", []):
			sp.append(var_to_str(c))
		out[str(id)] = {"seed": var_to_str(d["seed"]), "base": int(d["base"]), "level": int(d["level"]),
			"q": float(d.get("q", 0.0)), "due": float(d.get("due", INF)) if float(d.get("due", INF)) < INF else -1.0,
			"cols": cols, "spill": sp}
	return out


## Co-op client (NetSync): replace the mirrored pools with the host's
## (`to_save` form). The old pools' water goes back to the generator's
## first, so a pool that drained or shrank on the host clears here too, and
## the water look re-reads every column either touched.
static func mirror(a: GameAuthority, data: Variant) -> void:
	var r := clear_pools(a)
	from_save(a, data)
	r = pools_rect(a, r)
	# The host fills beaver ponds; the client only mirrors them.
	a.world.dam_seeds.clear()
	if r.size != Vector2i.ZERO:
		a.world.mark_flow_changed(r)


## Take every pool's water out of the world's column data and spills (back
## to the generator's) and forget the pools: before a save or the host's
## pools are read, so a pool made since the save (F9) leaves no water
## surface behind. Returns the block columns touched.
static func clear_pools(a: GameAuthority) -> Rect2i:
	var w := a.world
	var r := Rect2i()
	for id in a.dams:
		var d: Dictionary = a.dams[id]
		_filling(w, int(id), d["seed"], false)
		for c in d.get("spill", []):
			w.spills.erase(c)
			r = _grow(r, c)
		var cols: Dictionary = d["cols"]
		for c in cols:
			var rec: Array = cols[c]
			w.clear_water_over(c.x, c.y, int(rec[0]), rec[1])
			r = _grow(r, c)
	a.dams = {}
	return r


## `r` grown by every pool's columns and spills.
static func pools_rect(a: GameAuthority, r: Rect2i) -> Rect2i:
	for id in a.dams:
		var d: Dictionary = a.dams[id]
		for c in d["cols"]:
			r = _grow(r, c)
		for c in d.get("spill", []):
			r = _grow(r, c)
	return r


## The columns waiting to be looked at for a new dam (`GameAuthority.dam_checks`)
## as the save keeps them: {"Vector2i(x, z)": game hour}.
static func checks_to_save(checks: Dictionary) -> Dictionary:
	var out := {}
	for c in checks:
		out[var_to_str(c)] = float(checks[c])
	return out


## Read the saved dam checks (after `from_save`, which empties them), with
## the same strict column parse as the pools. The ponds being filled
## before a load (SETTLE_META, pool ids of the world left behind) are
## dropped: the loaded pools rise over game time from their own `due`.
static func checks_from_save(a: GameAuthority, data: Variant) -> void:
	a.dam_checks = {}
	if a.has_meta(SETTLE_META):
		a.remove_meta(SETTLE_META)
	if typeof(data) != TYPE_DICTIONARY:
		return
	for k in data:
		var c = parse_cell(str(k))
		var due := float(data[k]) if typeof(data[k]) in [TYPE_FLOAT, TYPE_INT] else NAN
		if c != null and is_finite(due):
			a.dam_checks[c] = due


## A column as `to_save` writes it ("Vector2i(12, -40)"), or null when the
## text isn't exactly that. Saves and the host's pools are read with these
## instead of str_to_var, so a pool takes only the two shapes it saves.
static func parse_cell(t: String) -> Variant:
	var p := _pair(t, "Vector2i")
	if p.is_empty() or not p[0].is_valid_int() or not p[1].is_valid_int():
		return null
	return Vector2i(p[0].to_int(), p[1].to_int())


## A flow as `to_save` writes it ("Vector2(0.5, -1)"), or null.
static func parse_flow(t: String) -> Variant:
	var p := _pair(t, "Vector2")
	if p.is_empty() or not p[0].is_valid_float() or not p[1].is_valid_float():
		return null
	var v := Vector2(p[0].to_float(), p[1].to_float())
	return v if v.is_finite() else null


## The two numbers of "<type>(a, b)" as text, or [] when it isn't that.
static func _pair(t: String, type: String) -> PackedStringArray:
	var s := t.strip_edges()
	if not s.begins_with(type + "(") or not s.ends_with(")"):
		return PackedStringArray()
	var parts := s.substr(type.length() + 1, s.length() - type.length() - 2).split(",")
	if parts.size() != 2:
		return PackedStringArray()
	return PackedStringArray([parts[0].strip_edges(), parts[1].strip_edges()])


static func _grow(r: Rect2i, c: Vector2i) -> Rect2i:
	if r.size == Vector2i.ZERO:
		return Rect2i(c, Vector2i.ONE)
	return r.expand(c).expand(c + Vector2i.ONE)


## Rebuild the pools from a save and put their water back into the world's
## column data (the blocks themselves are in the saved chunks).
static func from_save(a: GameAuthority, data: Variant) -> void:
	a.world.filling_dams.clear()
	a.dams = {}
	a.dam_checks = {}
	a.dam_next = 1
	if typeof(data) != TYPE_DICTIONARY:
		return
	for k in data:
		if typeof(data[k]) != TYPE_DICTIONARY:
			continue
		var s: Dictionary = data[k]
		var seed_c = parse_cell(str(s.get("seed", "")))
		if seed_c == null:
			continue
		var cols := {}
		var raw_cols = s.get("cols", {})
		if typeof(raw_cols) == TYPE_DICTIONARY:
			for ck in raw_cols:
				var rec = raw_cols[ck]
				var c = parse_cell(str(ck))
				if c == null or typeof(rec) != TYPE_ARRAY or (rec as Array).size() < 3:
					continue
				var flow = parse_flow(str(rec[1]))
				cols[c] = [int(rec[0]), flow if flow != null else Vector2.ZERO, int(rec[2])]
		var due := float(s.get("due", -1.0))
		var d := {"seed": seed_c, "base": int(s.get("base", 0)), "level": int(s.get("level", 0)),
			"q": float(s.get("q", 0.0)), "due": INF if due < 0.0 else due, "cols": cols, "spill": []}
		var id := int(k)
		a.dams[id] = d
		a.dam_next = maxi(a.dam_next, id + 1)
		for c in cols:
			a.world.set_water_over(c.x, c.y, int(d["level"]), Vector2.ZERO)
		var leaks: Array = []
		var raw_spill = s.get("spill", [])
		if typeof(raw_spill) == TYPE_ARRAY:
			for sk in raw_spill:
				var c = parse_cell(str(sk))
				if c != null:
					leaks.append(c)
		if not leaks.is_empty():
			_set_spill(a, id, leaks)
		elif due >= 0.0 and s.get("filling", true) == true:
			_filling(a.world, id, seed_c, true)
