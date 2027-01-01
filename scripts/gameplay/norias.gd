class_name Norias
extends RefCounted
## The water lifter, a noria (automation slice 7; Block, questions 100807,
## 101906, 101907 and 101914, and the card of 2027-01-01: "Build it as
## planned"; docs/roadmap/automation.md, docs/design/noria.md): a wheel of
## clay pots stands in a channel or stream one block wide, its axle on an
## A-frame on each bank at a drive shaft's height, turned from a shaft
## joined to its axle's end like any machine's. The pots dip at the bottom,
## rise full and tip into a trough that carries the water over one bank to a
## spout two blocks above the water it lifts from. A Machines kind ("noria")
## the shared machine code powers and draws; it takes no work in, and this
## helper steps it (`step`, from Machines.step at the curing pass's pace).
##
## The water is the world's own, a layer of cells at a time, so it agrees
## with WaterFlow (water spreads sideways at its own level through dug
## ground, and falls into gaps below, with no end to it):
## - At the spout a whole layer of the dug ground under it fills at once when
##   enough has been lifted for every cell of it (`spout_layer`: the open
##   cells at the lowest level the spout's water reaches, joined side by
##   side). A cell left dry beside a wet one at its height would fill from it
##   for nothing.
## - At the intake, water joined to the world's own (a stream, a pond, a dam
##   pool, a channel that runs, or more than drain_cells of it) never runs
##   dry (`intake`). Water the player's digging holds, with nothing behind it
##   (a flooded pit), loses its top layer once as much has been lifted as it
##   holds: the pit drains as it works.
## Water it has lifted is dug water, which never makes a channel run
## (WaterRaces takes only the world's own water as a channel's source), so no
## loop of lifter and wheel runs by itself; drain_stranded leaves a patch fed
## by a lifter's spout (`spout_cols`).
## Entity fields besides the machine's: "out" (the block step from the wheel
## to its spout, along its axle), "lift_l" (litres lifted so far), "up_l"
## (litres waiting at the spout for the next layer), "dn_l" (litres taken
## from a draining pit's top layer), "why" (what it waits for: WAITS), "src"
## ("stream" or "pit"). Numbers in data/survival.json "machines" "noria".
## Host only.

const KIND := "noria"
const ITEM := "noria"
const CELL_L := 125.0   ## litres in one cell of water (half a metre each way)
const CACHE_META := "survival_noria_cache"
## What it waits for, and the words for it.
const WAITS := {
	"intake": "still: no water under its pots",
	"nowhere": "still: nowhere for the water at its spout: dig a channel or pit under it",
	"high": "still: the ground under its spout stands higher than it can lift",
	"full": "still: the water at its spout stands as high as it can lift",
	"wide": "still: the ground under its spout opens too wide to fill",
	"power": "still: too little power to lift",
}
## Waits no power mends: it doesn't ask its drive for any while it has one.
const STOPS := ["intake", "nowhere", "high", "full", "wide"]


static func cfg() -> Dictionary:
	return Machines.cfg(KIND)


static func is_noria(e: Dictionary) -> bool:
	return str(e.get("type", "")) == Machines.TYPE and str(e.get("kind", "")) == KIND


## Its block column: the channel it stands in.
static func col(e: Dictionary) -> Vector2i:
	var p: Vector3 = e["pos"]
	return Vector2i(floori(p.x), floori(p.z))


## The block step from the wheel toward its spout.
static func out_dir(e: Dictionary) -> Vector2i:
	var o: Array = e.get("out", [1, 0])
	return Vector2i(int(o[0]), int(o[1]))


## The block column its spout pours into.
static func spout_col(e: Dictionary) -> Vector2i:
	return col(e) + out_dir(e) * int(cfg().get("spout_blocks", 2))


## Metres it lifts: from the intake's water to the highest water at its spout.
static func lift_m() -> float:
	return float(cfg().get("lift_m", 2.0))


## Litres a kilojoule lifts (kj_per_m3 of turning a cubic metre).
static func litres_per_j() -> float:
	return 1.0 / maxf(1.0, float(cfg().get("kj_per_m3", 1080.0)))


static func lifting(e: Dictionary) -> bool:
	return str(e.get("why", "")) == "" and float(e.get("w", 0.0)) > 0.0


## [min_w, max_w] it asks of its drive: nothing while it waits for water or room.
static func demand(e: Dictionary) -> Array:
	if str(e.get("why", "")) in STOPS:
		return [0.0, 0.0]
	var c := cfg()
	return [float(c.get("min_w", 80.0)), float(c.get("max_w", 300.0))]


# --- the water --------------------------------------------------------------

## True when block (bx, by, bz) is ground water can flow into (WaterFlow's
## rule: dug at or below the generated surface, or where the world's own
## water stood), and its column is filled (nothing here fills one).
static func _open(w: VoxelWorld, bx: int, by: int, bz: int) -> bool:
	if not w.in_map_xz(bx, bz) or not w.has_column_data() or not w.filled.has(Vector2i(bx >> 4, bz >> 4)):
		return false
	return by <= w.gen_height(bx, bz) or by <= w.water_surface(bx, bz)


## The top water cell (micro y) in block column `c` no deeper than dip_m
## under `g` and no higher than half a block under it, or -1.
static func water_top(w: VoxelWorld, c: Vector2i, g: float) -> int:
	if not w.filled.has(Vector2i(c.x >> 4, c.y >> 4)):
		return -1
	var hi := roundi(g * 2.0) - 2
	var lo := floori((g - float(cfg().get("dip_m", 1.25))) * 2.0)
	for my in range(hi, lo - 1, -1):
		for k in 4:
			if w.get_micro(c.x * 2 + (k & 1), my, c.y * 2 + (k >> 1)) == VoxelDefs.WATER:
				return my
	return -1


## Where it draws from: {"top": the intake's top water cell (micro y), or
## -1; "endless": joined to water that never runs dry; "cells": the top
## layer's cells (x, z pairs) of a pit that drains}.
static func intake(a: GameAuthority, e: Dictionary) -> Dictionary:
	var w := a.world
	var c := col(e)
	var top := water_top(w, c, float((e["pos"] as Vector3).y))
	var out := {"top": top, "endless": true, "cells": PackedInt32Array()}
	if top < 0:
		return out
	var by := top >> 1
	var cap := int(cfg().get("drain_cells", 512))
	var seen := {}
	var todo: Array[Vector2i] = []
	for k in 4:
		var m := Vector2i(c.x * 2 + (k & 1), c.y * 2 + (k >> 1))
		if w.get_micro(m.x, top, m.y) == VoxelDefs.WATER:
			seen[m] = true
			todo.append(m)
	var cells := PackedInt32Array()
	while not todo.is_empty():
		var m: Vector2i = todo.pop_back()
		var bx := m.x >> 1
		var bz := m.y >> 1
		if not w.filled.has(Vector2i(bx >> 4, bz >> 4)):
			return out   # runs on into land not filled: taken as endless
		if w.water_surface(bx, bz) >= by or not w.race_at(bx, bz).is_empty() or Dams._pool_at(a, Vector2i(bx, bz)) >= 0:
			return out   # the world's own water, a channel that runs or a dam's pool
		cells.append(m.x)
		cells.append(m.y)
		if cells.size() / 2 > cap:
			return out   # a wide water: it won't drain
		for d: Vector2i in DriveTrain.DIRS:
			var n := m + d
			if not seen.has(n) and w.get_micro(n.x, top, n.y) == VoxelDefs.WATER:
				seen[n] = true
				todo.append(n)
	out["endless"] = false
	out["cells"] = cells
	return out


## The layer of dug ground the spout fills next: {"y": its micro y, "cells":
## x, z pairs} or {"why": a WAITS key}. `top` is the intake's top water cell:
## water rises at the spout to no more than lift_m over the intake's surface.
static func spout_layer(w: VoxelWorld, e: Dictionary, top: int) -> Dictionary:
	var s := spout_col(e)
	if not w.filled.has(Vector2i(s.x >> 4, s.y >> 4)):
		return {"why": "nowhere"}
	var hi := top + roundi(lift_m() * 2.0)   # the highest cell it fills
	var m := Vector2i(s.x * 2, s.y * 2)
	var my := hi
	var cur := w.get_micro(m.x, my, m.y)
	if cur == VoxelDefs.WATER:
		return {"why": "full"}
	if cur != VoxelDefs.AIR:
		return {"why": "high"}
	# Falling from the spout: through air over ground nobody dug, then to the
	# bottom of the dug ground under it.
	var fall := int(cfg().get("fall_cells", 12))
	while my > hi - fall and not _open(w, s.x, my >> 1, s.y):
		var under := w.get_micro(m.x, my - 1, m.y)
		if under == VoxelDefs.WATER:
			return {"why": "full"}   # filled to the brim of the ground dug under it
		if under != VoxelDefs.AIR:
			return {"why": "nowhere"}
		my -= 1
	if not _open(w, s.x, my >> 1, s.y):
		return {"why": "nowhere"}
	for _r in 8:
		while w.get_micro(m.x, my - 1, m.y) == VoxelDefs.AIR and _open(w, m.x >> 1, (my - 1) >> 1, m.y >> 1):
			my -= 1
		var got := _layer(w, m, my)
		if got.has("fall"):
			m = got["fall"]
			continue
		if got.has("why"):
			return got
		return {"y": my, "cells": got["cells"]}
	return {"why": "wide"}


## The open cells at micro level `my` joined side by side to `m`; {"fall":
## a cell with open ground under it} when the water would fall further, or
## {"why": "wide"} past layer_cells of them.
static func _layer(w: VoxelWorld, m: Vector2i, my: int) -> Dictionary:
	var cap := int(cfg().get("layer_cells", 512))
	var seen := {m: true}
	var todo: Array[Vector2i] = [m]
	var cells := PackedInt32Array()
	while not todo.is_empty():
		var q: Vector2i = todo.pop_back()
		if q != m and w.get_micro(q.x, my - 1, q.y) == VoxelDefs.AIR and _open(w, q.x >> 1, (my - 1) >> 1, q.y >> 1):
			return {"fall": q}
		cells.append(q.x)
		cells.append(q.y)
		if cells.size() / 2 > cap:
			return {"why": "wide"}
		for d: Vector2i in DriveTrain.DIRS:
			var n := q + d
			if not seen.has(n):
				seen[n] = true
				if w.get_micro(n.x, my, n.y) == VoxelDefs.AIR and _open(w, n.x >> 1, my >> 1, n.y >> 1):
					todo.append(n)
	return {"cells": cells}


## Intake and spout as the world stands now, kept while no block changes
## (a cache keyed by the world's edit count: nothing to save).
static func plan(a: GameAuthority, id: int, e: Dictionary) -> Dictionary:
	var cache: Dictionary = Engine.get_meta(CACHE_META) if Engine.has_meta(CACHE_META) else {}
	var key := [a.world.get_instance_id(), a.world.edit_count, e["pos"], e.get("out", [])]
	var hit = cache.get(id)
	if hit != null and (hit as Array)[0] == key:
		return (hit as Array)[1]
	var i := intake(a, e)
	var p := {"intake": i, "why": ""}
	if int(i["top"]) < 0:
		p["why"] = "intake"
	else:
		var s := spout_layer(a.world, e, int(i["top"]))
		p["spout"] = s
		p["why"] = str(s.get("why", ""))
	if cache.size() > 64:
		cache.clear()
	cache[id] = [key, p]
	Engine.set_meta(CACHE_META, cache)
	return p


## The lift since the last step: litres from the drive's work, into the
## spout's layer and out of a draining pit a layer at a time. True when
## anything shown changed.
static func step(a: GameAuthority, id: int, e: Dictionary, hours: float) -> bool:
	var p := plan(a, id, e)
	var old_why := str(e.get("why", ""))
	var old_w := float(e.get("w", 0.0))
	var i: Dictionary = p["intake"]
	e["src"] = "" if int(i["top"]) < 0 else ("stream" if bool(i["endless"]) else "pit")
	if str(p["why"]) != "":
		e["why"] = p["why"]
		e["w"] = 0.0
		return old_why != str(e["why"]) or old_w != 0.0
	var joules := DriveTrain.energy_j(a, id, hours)
	var w := DriveTrain.share_now(a, id)
	e["w"] = w
	e["why"] = "" if w > 0.0 else "power"
	var shown := old_why != str(e["why"]) or (w > 0.0) != (old_w > 0.0)
	if w <= 0.0 or joules <= 0.0:
		return shown
	var litres := joules * litres_per_j()
	var before := float(e.get("lift_l", 0.0))
	e["lift_l"] = before + litres
	e["up_l"] = float(e.get("up_l", 0.0)) + litres
	var s: Dictionary = p["spout"]
	var layer := CELL_L * float((s["cells"] as PackedInt32Array).size() / 2)
	if float(e["up_l"]) >= layer:
		e["up_l"] = float(e["up_l"]) - layer
		_set_cells(a.world, s["cells"], int(s["y"]), VoxelDefs.WATER)
	if not bool(i["endless"]):
		e["dn_l"] = float(e.get("dn_l", 0.0)) + litres
		var held := CELL_L * float((i["cells"] as PackedInt32Array).size() / 2)
		if float(e["dn_l"]) >= held:
			e["dn_l"] = float(e["dn_l"]) - held
			_set_cells(a.world, i["cells"], int(i["top"]), VoxelDefs.AIR)   # the pit's water falls a cell
	return shown or floori(before / 100.0) != floori(float(e["lift_l"]) / 100.0)


static func _set_cells(w: VoxelWorld, cells: PackedInt32Array, my: int, m: int) -> void:
	for k in cells.size() / 2:
		w.set_micro(cells[k * 2], my, cells[k * 2 + 1], m)


## The block columns lifters pour into (their spouts'): load's
## drain_stranded leaves a patch of water reaching one be.
static func spout_cols(entities: EntityManager) -> Dictionary:
	var out := {}
	for e: Dictionary in entities.typed(Machines.TYPE):
		if str(e.get("kind", "")) == KIND:
			out[spout_col(e)] = true
	return out


# --- placing ------------------------------------------------------------------

## Water top (micro y) in column `ch` for a wheel whose banks are at `g`,
## with the banks along `ax` and the channel open along the flow; -1 when
## it can't stand there.
static func _channel(w: VoxelWorld, ch: Vector2i, g: float, ax: Vector2i) -> int:
	var top := water_top(w, ch, g)
	if top < 0:
		return -1
	for sd in [1, -1]:
		var b: Vector2i = ch + ax * sd
		if absf(w.ground_height_at(b.x + 0.5, b.y + 0.5, g + 0.75) - g) > 0.26:
			return -1
	var along := Vector2i(ax.y, ax.x)
	var reach := roundi((g + float(cfg().get("rise_m", 2.3))) * 2.0)
	for sd in [0, 1, -1]:
		var q: Vector2i = ch + along * sd
		for my in range(top + 1, reach):
			for k in 4:
				if w.get_micro(q.x * 2 + (k & 1), my, q.y * 2 + (k >> 1)) != VoxelDefs.AIR:
					return -1
	return top


## Where the lifter set down at `target` would stand, or why it can't
## (Machines.plan_at; read only). Aim at a bank beside the channel, or at
## the channel itself: the wheel stands in the channel, its axle across it,
## its spout on the far bank's side, or on yours with "flip" (C, BuildFlip).
static func plan_at(a: GameAuthority, pid: int, target: Dictionary) -> Dictionary:
	var why := "Set the water lifter over a straight channel or stream one block wide, its water about a block under the banks."
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return Systems.no(why)
	var w := a.world
	var mc: Vector3i = target["micro"]
	var t := Vector2i(mc.x >> 1, mc.z >> 1)
	var g := float(mc.y + 1) * VoxelDefs.MICRO_SIZE
	var found := {}
	if w.get_micro(mc.x, mc.y + 1, mc.z) == VoxelDefs.WATER:
		for ax: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:   # aimed at its bed, through the water
			var h := minf(w.ground_height_at(t.x + ax.x + 0.5, t.y + ax.y + 0.5, g + 4.0), w.ground_height_at(t.x - ax.x + 0.5, t.y - ax.y + 0.5, g + 4.0))
			if _channel(w, t, h, ax) >= 0:
				found = {"ch": t, "ax": ax, "g": h}
				break
	if found.is_empty():
		for ax: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:   # aimed over the channel, at the banks' height
			if _channel(w, t, g, ax) >= 0:
				found = {"ch": t, "ax": ax, "g": g}
				break
	if found.is_empty():
		for d: Vector2i in DriveTrain.DIRS:   # aimed at a bank beside it
			if _channel(w, t + d, g, Vector2i(absi(d.x), absi(d.y))) >= 0:
				found = {"ch": t + d, "ax": Vector2i(absi(d.x), absi(d.y)), "g": g}
				break
	if found.is_empty():
		return Systems.no(why)
	var ch: Vector2i = found["ch"]
	var ax: Vector2i = found["ax"]
	var pos := Vector3(ch.x + 0.5, float(found["g"]), ch.y + 0.5)
	if not a._in_reach(pid, pos):
		return Systems.no("Too far away.")
	if not DriveTrain.at_cell(a, Vector3i(ch.x, roundi(pos.y), ch.y)).is_empty():
		return Systems.no("There's a piece there already.")
	if not PlacedThings.is_free(a, pos, 0.8):   # one list for every placed thing (Block, question 1651)
		return Systems.no("There's something there already.")
	var me: Vector3 = a.players[pid]["pos"]
	var away := signf((pos.x - me.x) * ax.x + (pos.z - me.z) * ax.y)
	var out := ax * (1 if away >= 0.0 else -1)
	if bool(target.get("flip", false)):
		out = -out   # the spout on the player's side (BuildFlip)
	var e := {"type": Machines.TYPE, "kind": KIND, "pos": pos, "yaw": atan2(-float(out.y), float(out.x)), "axis": "x" if ax.x != 0 else "z",
		"out": [out.x, out.y], "load": {}, "mid": {}, "work": 0.0, "done": [], "w": 0.0, "lift_l": 0.0, "up_l": 0.0, "dn_l": 0.0, "why": ""}
	if out.x + out.y > 0:
		# A shaft turns about world +X or +Z, and the wheel turns with the shaft
		# at its axle's far end, so with the spout that way its pots rise on the
		# other side: the trough's catch box goes there too, the model mirrored
		# across its x and turned round (NoriaViews; BuildParts.FLIPPED).
		e["yaw"] = float(e["yaw"]) + PI
		e["mirror"] = true
	return {"why": "", "e": e, "turn": float(e["yaw"])}


## The crosshair's box: the wheel in its channel, the A-frames and the trough to the spout.
static func aabb_of(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	var o := out_dir(e)
	var along := Vector3(absf(float(o.y)), 0.0, absf(float(o.x)))
	var across := Vector3(absf(float(o.x)), 0.0, absf(float(o.y)))
	var half := along * 1.75 + across * 0.95
	var box := AABB(p - half - Vector3(0, 1.35, 0), 2.0 * half + Vector3(0, 3.6, 0))
	var sp := p + Vector3(o.x, 0, o.y) * float(cfg().get("spout_blocks", 2))
	return box.merge(AABB(sp - Vector3(0.3, -1.6, 0.3), Vector3(0.6, 0.4, 0.6)))


# --- what the player is told -----------------------------------------------------

## Its own lines for the crosshair, after its name: power, the intake, the
## spout, how much it has lifted, or why it waits.
static func describe(e: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var why := str(e.get("why", ""))
	var w := float(e.get("w", 0.0))
	if why == "power":
		out.append("%s: it needs %s" % [WAITS["power"], Units.power(float(cfg().get("min_w", 80.0)))])
	elif why != "":
		out.append(str(WAITS.get(why, "still")))
	elif w > 0.0:
		out.append("lifting, %s reaching it" % Units.power(w))
	else:
		out.append("still: no power reaching it")
	match str(e.get("src", "")):
		"stream":
			out.append("draws from the water under it, which never runs dry")
		"pit":
			out.append("draws from a dug pit, which drains as it lifts")
	if why == "":
		out.append("pours into the ground under its spout, %s up" % Units.length(lift_m(), 0))
	var l := float(e.get("lift_l", 0.0))
	if l >= 1.0:
		out.append("%s lifted so far" % Units.volume(l, 0))
	return out


## What the drawing shows: "lift" while water runs from its spout, so the
## view is drawn again when it starts or stops.
static func look(e: Dictionary) -> String:
	return "lift" if lifting(e) else ""
