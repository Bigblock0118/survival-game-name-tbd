class_name Dams
extends RefCounted
## Dams (asked for by Block; he chose real pools behind a closed dam, first
## draft). Anything solid or sealing the player builds across running water
## (dirt, sod, stones, clay, logs laid as blocks) is a dam once it closes the
## channel from bank to bank: the water behind it rises a block at a time to
## the dam's lowest point (or a low bank), stands still as a pool, and spills
## over there, unless a channel cut into its edge below that takes the water
## first (DamMouths). The spill is white water (`VoxelWorld.spill_at`) and gives a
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
## looked at. So does a block anywhere the water's last look reached: the
## block that closes a dam is most often set on the dry bank, or in a gap
## high in the wall, with no water beside it (looked at only beside water,
## a dam built from the stream outward never filled).
static func note(a: GameAuthority, edits: Array) -> void:
	var w := a.world
	var due := a.clock.hours + float(cfg().get("check_minutes", 2)) / 60.0
	var tries := _tries(a)
	for b in edits:
		var v: Vector3i = b
		if w.get_block(v.x, v.y, v.z) == VoxelDefs.WATER:
			continue
		for c: Vector2i in tries:
			if _touches(tries[c], v):
				a.dam_checks[c] = minf(float(a.dam_checks.get(c, due)), due)
				for o: Vector2i in tries[c]["with"]:
					a.dam_checks[o] = minf(float(a.dam_checks.get(o, due)), due)
		for id in a.dams:
			var d: Dictionary = a.dams[id]
			if not d.has("held"):
				# Not looked at since the load: anything near may matter.
				var off := Vector2i(v.x, v.z) - (d["seed"] as Vector2i)
				if maxi(absi(off.x), absi(off.y)) > UNSEEN_REACH:
					continue
				d["look"] = true
			elif _touches(d["held"], v):
				d["look"] = true
			elif not _touches(d["near"], v):
				continue
			d["due"] = minf(float(d.get("due", due)), due)
		for d: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var c := Vector2i(v.x, v.z) + d
			if w.water_surface(c.x, c.y) < 0:
				continue
			var id := _pool_at(a, c)
			if id >= 0:
				a.dams[id]["due"] = minf(float(a.dams[id].get("due", due)), due)
				a.dams[id]["look"] = true   # does it still hold?
			elif w.flow_at(c.x, c.y).length() > 0.01:
				a.dam_checks[c] = due


## Where a look's water reached, for `note`: the columns (`wet` of its flood)
## and the box round them grown by one, so most edits are ruled out at once.
static func _reach(wet: Dictionary, top: int) -> Dictionary:
	var r := Rect2i()
	for c: Vector2i in wet:
		r = Rect2i(c, Vector2i.ONE) if r.size == Vector2i.ZERO else r.expand(c).expand(c + Vector2i.ONE)
	return {"wet": wet, "box": r.grow(1), "top": top}


## Was block `v` in or beside the water of `reach` (`_reach`), at its height
## or under it?
static func _touches(reach: Dictionary, v: Vector3i) -> bool:
	if v.y > int(reach["top"]) or not (reach["box"] as Rect2i).has_point(Vector2i(v.x, v.z)):
		return false
	var wet: Dictionary = reach["wet"]
	var c := Vector2i(v.x, v.z)
	if wet.has(c):
		return true
	for s in SIDES:
		if wet.has(c + s):
			return true
	return false


## The looks that found a way out: water column -> where its water reached
## (`_reach`), looked at again when a block there changes. In authority meta;
## the save keeps their columns with the checks (`checks_to_save`).
const TRIES_META := "dam_tries"
## Most of them kept, the oldest dropped first.
const TRIES_MAX := 64
## A pool not looked at since a load is looked at when a block this near its
## seed changes.
const UNSEEN_REACH := 64


static func _tries(a: GameAuthority) -> Dictionary:
	if not a.has_meta(TRIES_META):
		a.set_meta(TRIES_META, {})
	return a.get_meta(TRIES_META)


## Water at column c can't rise yet (`f`, its flood, leaks): kept until a
## block it reached changes. Other water at the same height the flood ran
## over has the same way out, so it isn't looked at on its own now, only
## kept with this one (`with`): the block that closes a dam parts the water
## above it from the water below, and each side is looked at again.
static func _keep_try(a: GameAuthority, c: Vector2i, level: int, f: Dictionary) -> void:
	var tries := _tries(a)
	var wet: Dictionary = f["wet"]
	var same := {}
	for list: Dictionary in [tries, a.dam_checks]:
		for o: Vector2i in list.keys():
			if o != c and wet.has(o) and a.world.water_surface(o.x, o.y) == level:
				if list == tries:
					same.merge(tries[o]["with"])
				same[o] = true
				list.erase(o)
	same.erase(c)
	tries[c] = _reach(wet, level + 1)
	tries[c]["with"] = same
	while tries.size() > TRIES_MAX:
		tries.erase(tries.keys()[0])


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
		if float(a.dam_checks.get(c, INF)) > now:   # or dropped by a look before it (`_keep_try`)
			continue
		_tries(a).erase(c)
		if _pool_at(a, c) < 0:
			var wait: Variant = {} if need != null else null
			_try_new(a, c, wait, true)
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
## adds it there instead, leaving everything as it was. With `keep`, water
## that finds a way out is looked at again when that changes (`_keep_try`).
static func _try_new(a: GameAuthority, c: Vector2i, need: Variant = null, keep := false) -> void:
	var w := a.world
	var level := w.water_surface(c.x, c.y)
	if level < 0:
		return
	if need != null and _unfilled(w, c, need):
		return
	if w.get_block(c.x, level, c.y) != VoxelDefs.WATER:
		return
	var f := DamMouths.flood(a, c, level + 1, {}, need)
	if f.has("need"):
		return
	if not f["ok"]:
		if keep and not (f["wet"] as Dictionary).is_empty():
			_keep_try(a, c, level, f)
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
			var done := _step_pool(a, id, need)
			if need != null and not (need as Dictionary).is_empty():
				break
			if done:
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
## otherwise settle and spill; drain a block if it leaks at its own height
## (looked at only when something beside it changed, `note`, or after a load).
## With `need` (a Dictionary), a step whose flood reaches a chunk column
## not filled yet adds it there and changes nothing (the pool stays due),
## and a new layer's water is laid over some frames, FILL_BUDGET_US in each
## (a pond of 2,400 columns took 60 ms in one). True when the step is done.
static func _step_pool(a: GameAuthority, id: int, need: Variant = null) -> bool:
	var d: Dictionary = a.dams[id]
	var rise_h := float(cfg().get("rise_minutes", 20)) / 60.0
	if d.has("laying"):
		if not _fill(a, id, FILL_BUDGET_US if need != null else -1):
			return false
		d["due"] = a.clock.hours + (float(cfg().get("check_minutes", 2)) / 60.0 if d.get("look", true) else rise_h)
		return true
	if d.has("draining"):
		if not _drain_top(a, id, FILL_BUDGET_US if need != null else -1):
			return false
		if a.dams.has(id):
			d["due"] = a.clock.hours + float(cfg().get("check_minutes", 2)) / 60.0
		return true
	var cols: Dictionary = d["cols"]
	var level := int(d["level"])
	var seed: Vector2i = d["seed"]
	var was: float = float(d.get("due", INF))
	d["due"] = INF
	if level > int(d["base"]) and d.get("look", true):
		var hold := DamMouths.flood(a, seed, level, cols, need)
		if hold.has("need"):
			d["due"] = was
			return false
		if not hold["ok"]:
			d["draining"] = [cols.keys(), 0]
			_filling(a.world, id, seed, false)
			_clear_spill(a, id)
			d["due"] = was
			return _step_pool(a, id, need)
		d["held"] = _reach(hold.get("reach", hold["wet"]), level)
		d["race"] = hold.has("race")
		d["look"] = false
		if need != null:
			d["due"] = was   # the second look, for the next rise, next frame
			return false
	var up := DamMouths.flood(a, seed, level + 1, cols, need)
	if up.has("need"):
		d["due"] = was
		return false
	d["look"] = false
	if not d.has("held"):
		d["held"] = _reach(cols.duplicate(), level)
	d["near"] = _reach(up["wet"], level + 1)
	if up["ok"]:
		d["laying"] = [level + 1, up, 0]
		_filling(a.world, id, seed, true)
		d["due"] = was
		return _step_pool(a, id, need)
	if level <= int(d["base"]):
		# Opened again before the first rise: no pool, only water to watch.
		_filling(a.world, id, seed, false)
		_clear_spill(a, id)
		a.dams.erase(id)
		_keep_try(a, seed, level, up)
		return true
	_set_spill(a, id, [] if d.get("race", false) else up["leaks"])   # its water leaves down the channel
	return true


## Time a frame spends laying a rising pool's new layer (`_fill`).
const FILL_BUDGET_US := 1500


## Lay the pool's new top layer (`laying`: [its height, the flood that found
## it, columns done]) and still its current, until `budget_us` has gone
## (below 0: all of it). The hollows under it fill first and stay full if
## the pool drains again, as a pit dug beside a pond does. True when laid.
## Not saved: a pool cut short by a save is still at its old level, and the
## next step finds the water already laid and goes on.
static func _fill(a: GameAuthority, id: int, budget_us: int) -> bool:
	var w := a.world
	var d: Dictionary = a.dams[id]
	var cols: Dictionary = d["cols"]
	var job: Array = d["laying"]
	var y: int = job[0]
	var up: Dictionary = job[1]
	var wet: Dictionary = up["wet"]
	var hollows: Array = up["hollows"]
	var blocks: Array = up["blocks"]
	var t0 := Time.get_ticks_usec()
	var k: int = job[2]
	while k < hollows.size() + blocks.size():
		if budget_us >= 0 and (k & 15) == 15 and Time.get_ticks_usec() - t0 >= budget_us:
			job[2] = k
			return false
		if k < hollows.size():
			var b: Vector3i = hollows[k]
			k += 1
			if w.get_block(b.x, b.y, b.z) == VoxelDefs.AIR:
				w.set_block(b.x, b.y, b.z, VoxelDefs.WATER)
			elif w.get_block(b.x, b.y, b.z) == VoxelDefs.SUBDIV:
				_wet_cells(w, b, 0xFF)
			continue
		var c: Vector2i = blocks[k - hollows.size()]
		k += 1
		var m := w.get_block(c.x, y, c.y)
		if m == VoxelDefs.SUBDIV:
			# A half block's open upper half, a dug-down block's open cells,
			# the pond's side of a thin wall: only the cells the flood reached.
			if not _wet_cells(w, Vector3i(c.x, y, c.y), int(wet[c])):
				continue
		elif m == VoxelDefs.AIR:
			w.set_block(c.x, y, c.y, VoxelDefs.WATER)
		elif m != VoxelDefs.WATER:
			continue
		if not cols.has(c):
			# The generator's own water here, to give back when it drains.
			cols[c] = [w.water_surface(c.x, c.y), w.column_flow(c.x, c.y), y]
		w.set_water_over(c.x, c.y, y, Vector2.ZERO)
	d.erase("laying")
	d["level"] = y
	# The water it stands in now, and any trench that joined it before.
	var held: Dictionary = (d["held"]["wet"] as Dictionary).duplicate()
	held.merge(up.get("reach", wet))
	d["held"] = _reach(held, y)
	d["race"] = up.has("race")
	_clear_spill(a, id)
	if not blocks.is_empty():
		var r := Rect2i(blocks[0], Vector2i.ONE)
		for c in blocks:
			r = r.expand(c).expand(c + Vector2i.ONE)
		w.mark_flow_changed(r)
	return true


## Let water into the open cells of `m` in part block `b`. True when any of
## them holds water after.
static func _wet_cells(w: VoxelWorld, b: Vector3i, m: int) -> bool:
	var any := false
	for ci in 8:
		if (m & (1 << ci)) == 0:
			continue
		var mx := b.x * 2 + (ci & 1)
		var my := b.y * 2 + (ci >> 2)
		var mz := b.z * 2 + ((ci >> 1) & 1)
		var cm := w.get_micro(mx, my, mz)
		if cm == VoxelDefs.AIR:
			w.set_micro(mx, my, mz, VoxelDefs.WATER)
			any = true
		elif cm == VoxelDefs.WATER:
			any = true
	return any


## Take the top layer of the pool away (the dam leaks at its height):
## `draining` ([the pool's columns, how many are done]), until
## `budget_us` has gone (below 0: all of it; a pond of 4,000 columns took
## 150 ms in one frame). True when it is gone. Not saved: a pool cut short
## by a save finds its dam open again and takes the rest.
static func _drain_top(a: GameAuthority, id: int, budget_us: int) -> bool:
	var w := a.world
	var d: Dictionary = a.dams[id]
	var cols: Dictionary = d["cols"]
	var level := int(d["level"])
	var job: Array = d["draining"]
	var before: Array = job[0]
	var t0 := Time.get_ticks_usec()
	# The pool's own water going isn't a block changed beside it: looked at
	# as one (`WaterFlow.note_edits`), a big pond's took 1.7 s of frames'
	# budget, and trenches dug meanwhile waited behind it.
	var logged := w.edit_log.size()
	var k: int = job[1]
	while k < before.size():
		if budget_us >= 0 and (k & 15) == 15 and Time.get_ticks_usec() - t0 >= budget_us:
			break
		var c: Vector2i = before[k]
		k += 1
		if not cols.has(c):
			continue
		var rec: Array = cols[c]
		if w.get_block(c.x, level, c.y) == VoxelDefs.WATER and level >= int(rec[2]):
			w.set_block(c.x, level, c.y, VoxelDefs.AIR)
		if level - 1 >= int(rec[2]):
			w.set_water_over(c.x, c.y, level - 1, Vector2.ZERO)
		else:
			w.clear_water_over(c.x, c.y, int(rec[0]), rec[1])
			cols.erase(c)
	job[1] = k
	w.edit_log.resize(logged)
	if k < before.size():
		return false
	d.erase("draining")
	d["level"] = level - 1
	d["look"] = true
	d.erase("held")
	var r := Rect2i()
	for c in before:
		r = Rect2i(c, Vector2i.ONE) if r.size == Vector2i.ZERO else r.expand(c).expand(c + Vector2i.ONE)
	r = _drain_fed(w, before, level, r)
	w.edit_log.resize(logged)
	if r.size != Vector2i.ZERO:
		w.mark_flow_changed(r)
		WaterRaces.note_rect(a, r)   # channels fed by it
	if int(d["level"]) <= int(d["base"]):
		for c in cols.keys():
			var rec: Array = cols[c]
			w.clear_water_over(c.x, c.y, int(rec[0]), rec[1])
		a.dams.erase(id)
		# Looked at once more, to know what to watch should the gap be shut.
		a.dam_checks[d["seed"]] = a.clock.hours
	return true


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
## columns flooded, "wet": column -> the cells of its block at y the water
## reaches (bit = cell index x + z * 2 + y * 4), "hollows": blocks below y
## that fill first, "leaks": columns where the water would pour down}.
## Cell by cell: a wall one clod (half a metre) thick holds water back as a
## whole block does (Block's playtest, 2026-12-26: "water doesnt seem to
## function for proper dam mechanics yet"). A drop into a closed hollow (a
## dip in the bank, the pit the dam's dirt was dug from) isn't a leak: the
## hollow fills first (`_hollow`); counted as one, it kept the pond from ever
## rising past it.
## It spreads from the pool outward, so a pool that can't rise stops at the
## leaks nearest it and spills there, over the dam or the low bank, not at
## places far down the valley the same water would reach later.
## With `need` (a Dictionary), the flood stops where it reaches a chunk
## column not filled yet: it adds every such column there and returns
## {"need": true}, reading none of them (filling one on this thread takes
## 5 to 20 ms, far longer where its region's workers are busy).
## `walls` (a Dictionary: column -> true) are columns it doesn't enter; with
## `mouths` (a Dictionary), nor does it enter ground the player dug: those
## columns are added there instead (DamMouths).
static func flood(a: GameAuthority, seed: Vector2i, y: int, cols: Dictionary, need: Variant = null,
		walls: Variant = null, mouths: Variant = null) -> Dictionary:
	var w := a.world
	var cap := int(cfg().get("max_pool_blocks", 20000))
	var out := {"ok": false, "blocks": [], "wet": {}, "hollows": [], "leaks": []}
	if y >= w.size_blocks.y - 1:
		return out
	if need != null and _unfilled(w, seed, need):
		return {"need": true}
	var first := _open_cells(w, seed, y, cols)
	if first == 0:
		return out
	var waiting := false
	var wet := {seed: first}    # column -> cells reached; 0 where it is shut
	var part := {}              # column -> its open cells, where only some are
	if first != 0xFF:
		part[seed] = first
	var shut := 0               # columns in `wet` that are shut
	var looked := {}            # columns whose drop has been looked at
	var hollows := {}           # blocks below y that fill first
	var drains := {}            # blocks below y water runs away from
	var leaks: Array = []
	var chunk := Vector2i(seed.x >> 4, seed.y >> 4)   # the last chunk column found loaded and filled
	# Steps outside the pool so far: this ring, then the next.
	var ring: Array[Vector2i] = [seed]
	var next: Array[Vector2i] = []
	var steps := 0
	var last := -1              # the furthest ring looked at once a leak is found
	while not ring.is_empty() or not next.is_empty():
		if ring.is_empty():
			steps += 1
			if last >= 0 and steps > last:
				break
			ring = next
			next = []
			continue
		var c: Vector2i = ring.pop_back()
		var m: int = wet[c]
		if (m & 0x0F) != 0 and w.get_block(c.x, y - 1, c.y) == VoxelDefs.AIR and not looked.has(c):
			looked[c] = true
			var under := Vector3i(c.x, y - 1, c.y)
			if not hollows.has(under):
				var way := _hollow(w, under, cols, hollows, drains, need)
				if way < 0:
					waiting = true
					continue
				if way == 0:
					leaks.append(c)
					if last < 0:
						last = steps + SPILL_RINGS
					if leaks.size() >= 64:
						break
					continue
		elif looked.has(c) and drains.has(Vector3i(c.x, y - 1, c.y)):
			continue   # a leak already
		if wet.size() - shut > cap:
			leaks.append(c)
			break
		for i in 4:
			var n: Vector2i = c + SIDES[i]
			var had := 0
			var room := 0xFF
			if wet.has(n):
				had = wet[n]
				if had == 0 or had == 0xFF:
					continue
				room = part[n]
			else:
				var cc := Vector2i(n.x >> 4, n.y >> 4)
				if cc != chunk:
					if not w.in_map_xz(n.x, n.y) or not w.columns.has(cc):
						wet[n] = 0
						shut += 1
						leaks.append(c)
						continue
					if need != null and _unfilled(w, n, need):
						waiting = true
						wet[n] = 0
						shut += 1
						continue
					chunk = cc
				if (walls != null and walls.has(n)) or (mouths != null and DamMouths.dug(w, n, y)):
					if mouths != null and not (walls != null and walls.has(n)):
						mouths[n] = true
					wet[n] = 0
					shut += 1
					continue
				var b := w.get_block(n.x, y, n.y)
				if b != VoxelDefs.AIR and not (b == VoxelDefs.WATER and cols.has(n)):
					room = _open_cells(w, n, y, cols) if b == VoxelDefs.WATER or b == VoxelDefs.SUBDIV else 0
					if room == 0:
						wet[n] = 0
						shut += 1
						continue
					if room != 0xFF:
						part[n] = room
			var into := _across(m, i) & room if m != 0xFF or room != 0xFF else 0xFF
			if (into & ~had) == 0:
				continue
			wet[n] = 0xFF if room == 0xFF else _spread(into | had, room)
			# Over the pool itself costs no step.
			if cols.has(n):
				ring.append(n)
			else:
				next.append(n)
	if waiting:
		return {"need": true}
	for c in wet.keys():
		if wet[c] == 0:
			wet.erase(c)
	out["blocks"] = wet.keys()
	out["wet"] = wet
	out["hollows"] = hollows.keys()
	out["leaks"] = leaks
	out["ok"] = leaks.is_empty()
	return out


## How many columns past the nearest leak the pool still spills over: the
## whole crest of a dam, whichever way the flood reached it.
const SPILL_RINGS := 2


## The cells of a neighbour (its side `i` of SIDES) touching the cells `m`.
static func _across(m: int, i: int) -> int:
	if m == 0xFF:
		return [0x55, 0xAA, 0x33, 0xCC][i]
	match i:
		0: return (m & 0xAA) >> 1
		1: return (m & 0x55) << 1
		2: return (m & 0xCC) >> 2
		_: return (m & 0x33) << 2


## `m` spread through the touching cells of `room`.
static func _spread(m: int, room: int) -> int:
	m &= room
	while true:
		var g := (m | ((m & 0xAA) >> 1) | ((m & 0x55) << 1) | ((m & 0xCC) >> 2) | ((m & 0x33) << 2) \
			| (m >> 4) | ((m & 0x0F) << 4)) & room
		if g == m:
			return m
		m = g
	return m


## Would water falling into open block `b` stay there? 1: the hollow it
## falls into is closed all round below the pool, and its open blocks go into
## `hollows`; 0: it runs away (it reaches lower water: the stream below the
## dam; or a drop bigger than `max_hollow_blocks`), noted in `drains`; -1:
## it reaches a chunk column not filled yet (in `need`).
static func _hollow(w: VoxelWorld, b: Vector3i, cols: Dictionary, hollows: Dictionary, drains: Dictionary, need: Variant) -> int:
	if drains.has(b):
		return 0
	var most := int(cfg().get("max_hollow_blocks", 600))
	var seen := {b: true}
	var todo: Array[Vector3i] = [b]
	var runs := false
	while not todo.is_empty() and not runs:
		var p: Vector3i = todo.pop_back()
		for k in 5:
			# Down last, so it is looked at first: lower water is soon found.
			var q := p + (Vector3i(0, -1, 0) if k == 4 else Vector3i(SIDES[k].x, 0, SIDES[k].y))
			if seen.has(q) or hollows.has(q):
				continue
			if q.y < 1 or not w.in_map_xz(q.x, q.z) or not w.columns.has(Vector2i(q.x >> 4, q.z >> 4)):
				runs = true
				break
			if need != null and _unfilled(w, Vector2i(q.x, q.z), need):
				return -1
			var qc := Vector2i(q.x, q.z)
			var m := w.get_block(q.x, q.y, q.z)
			if m == VoxelDefs.WATER:
				if cols.has(qc):
					continue   # this pool
				var top := w.water_surface(q.x, q.z)
				if q.y <= top and top < b.y:   # lower water: the stream below, another pond
					runs = true
					break
				if q.y <= top:
					continue   # water as high as the pool is now
			elif _open_cells(w, qc, q.y, cols) == 0:
				continue
			if drains.has(q) or seen.size() >= most:
				runs = true
				break
			seen[q] = true
			todo.append(q)
	if runs:
		drains.merge(seen)
		return 0
	hollows.merge(seen)
	return 1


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


## The cells of block (c, y) water can stand in (bit = cell index), 0 for
## none: open air, or this pool's own water; or the open cells of a part
## block (a bank's half-height top, a block dug down to half height, the
## free side of a thin wall), which water beside them fills (WaterFlow).
## Counting those as walls let a beaver pond stand a layer over a bank of
## half blocks while its water ran along them, round the end of the dam and
## past it, standing as raised slabs beside the stream below (Block's
## report, 2026-12-28).
static func _open_cells(w: VoxelWorld, c: Vector2i, y: int, cols: Dictionary) -> int:
	var m := w.get_block(c.x, y, c.y)
	if m == VoxelDefs.AIR:
		return 0xFF
	# WaterFlow can fill a dug bypass before the dam check is due.
	# Above the standing surface this is runoff, not another pool.
	if m == VoxelDefs.WATER:
		return 0xFF if cols.has(c) or y > w.water_surface(c.x, c.y) else 0
	if m != VoxelDefs.SUBDIV:
		return 0
	var runoff := cols.has(c) or y > w.water_surface(c.x, c.y)
	var open := 0
	for ci in 8:
		var cm := w.get_micro(c.x * 2 + (ci & 1), y * 2 + (ci >> 2), c.y * 2 + ((ci >> 1) & 1))
		if cm == VoxelDefs.AIR or (cm == VoxelDefs.WATER and runoff):
			open |= 1 << ci
	return open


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
## as the save keeps them: {"Vector2i(x, z)": game hour}. Those that found a
## way out (`_keep_try`) are saved as due at once, so the load looks again
## and knows what to watch.
static func checks_to_save(a: GameAuthority) -> Dictionary:
	var out := {}
	for c in _tries(a):
		out[var_to_str(c)] = 0.0
		for o in _tries(a)[c]["with"]:
			out[var_to_str(o)] = 0.0
	for c in a.dam_checks:
		out[var_to_str(c)] = float(a.dam_checks[c])
	return out


## Read the saved dam checks (after `from_save`, which empties them), with
## the same strict column parse as the pools. The ponds being filled
## before a load (SETTLE_META, pool ids of the world left behind) are
## dropped: the loaded pools rise over game time from their own `due`.
static func checks_from_save(a: GameAuthority, data: Variant) -> void:
	a.dam_checks = {}
	if a.has_meta(SETTLE_META):
		a.remove_meta(SETTLE_META)
	_tries(a).clear()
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
