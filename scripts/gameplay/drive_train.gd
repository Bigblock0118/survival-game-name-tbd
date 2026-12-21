class_name DriveTrain
extends RefCounted
## Mechanical power: shafts, gears and rope belts that carry a mill's
## turning power to machines (asked for by Block, 2026-12-21: "add mechanical
## systems for crafting cordage, rope, threshing and crushing with the
## rotational power added"; Block chose shafts, gears and rope belts,
## question 1520).
##
## Every piece stands in one block cell (x, row, z), where the row is the
## height of the ground or floor it was set on (`cell_of`). Pieces pass power
## to the block beside them through their ports (`ports`):
## - a line shaft along its axis, both ends ("drive", kind "shaft");
## - a gear box (a cog wheel meshing with a lantern pinion in a frame) to all
##   four sides, so a run turns a corner or splits ("drive", kind "gear");
## - a pulley along its axis like a shaft, and through its rope belt to the
##   pulley at the belt's other end, across a gap or up a floor ("drive",
##   kind "pulley", "belt": the other pulley's id);
## - a mill (Mills) to every side but its wheel's: the source;
## - a machine (Machines) to every side it takes power from: a consumer.
## Two neighbours are joined when each has a port facing the other.
##
## A joined set of pieces is a drive network. Its power is the sum of its
## mills' power (Mills.power_at). Each working consumer (a mill whose hopper
## has grain in it, a machine with work in it) asks for its max_w, and the
## power is shared out in proportion to what each asks, at most what it
## asks. Every shaft, gear and belt between the nearest mill and a consumer
## loses a little to friction (`loss_*`); a consumer whose share arrives
## below its min_w stalls and its share goes to the others. Numbers in
## data/survival.json "power".
##
## Networks are worked out from the entities alone and kept until a drive
## piece, mill or machine is added or removed, or a belt is put on or taken
## off (EntityManager.type_version; it was any entity anywhere, which while
## new land joins is about every frame: the efficiency audit, question 1600),
## so the host
## (a.drive_nets) and the views (DriveViews) each keep their own copy and
## clients need nothing more than the replicated entities. The power itself
## is read where the mills read it (the curing pass, near players), so a
## network far from everyone costs nothing and catches up like a mill.
## Host only for changes; placing and linking go through request_place and
## request_interact.

const TYPE := "drive"
const SHAFT_ITEM := "line_shaft"
const GEAR_ITEM := "gear_box"
const PULLEY_ITEM := "belt_pulley"
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
## Entity types that take part in a drive network.
const NODE_TYPES := ["drive", "mill", "machine"]


static func cfg() -> Dictionary:
	return GameData.survival_cfg("power")


static func is_drive_item(item_id: String) -> bool:
	return item_id == SHAFT_ITEM or item_id == GEAR_ITEM or item_id == PULLEY_ITEM


static func is_drive(e: Dictionary) -> bool:
	return str(e.get("type", "")) == TYPE


static func kind_of_item(item_id: String) -> String:
	match item_id:
		GEAR_ITEM:
			return "gear"
		PULLEY_ITEM:
			return "pulley"
	return "shaft"


## True when `item_id` can be strung between two pulleys as a rope belt.
static func is_belt_item(item_id: String) -> bool:
	return (cfg().get("belt", {}) as Dictionary).get("items", []).has(item_id)


## The block cell a piece stands in: its column and the row of the ground
## (or floor) top it stands on, rounded so a half step joins its neighbours.
static func cell_of(e: Dictionary) -> Vector3i:
	var p: Vector3 = e["pos"]
	return Vector3i(floori(p.x), roundi(p.y), floori(p.z))


static func axis_dirs(axis: String) -> Array:
	return [Vector2i(1, 0), Vector2i(-1, 0)] if axis == "x" else [Vector2i(0, 1), Vector2i(0, -1)]


## The sides of `e` that pass power on, as block steps.
static func ports(e: Dictionary) -> Array:
	match str(e.get("type", "")):
		TYPE:
			if str(e.get("kind", "")) == "gear":
				return DIRS
			return axis_dirs(str(e.get("axis", "x")))
		Mills.TYPE:
			if str(e.get("kind", "")) == "water" and e.has("col"):
				var col: Array = e["col"]
				var c := cell_of(e)
				var wd := Vector2i(signi(int(col[0]) - c.x), signi(int(col[1]) - c.z))
				var out := []
				for d in DIRS:
					if d != wd:
						out.append(d)
				return out
			return DIRS
		Machines.TYPE:
			return Machines.ports(e)
	return []


## What one piece passes on after friction (1 = nothing lost).
static func pass_share(e: Dictionary) -> float:
	var c := cfg()
	match str(e.get("kind", "")):
		"gear":
			return 1.0 - float(c.get("loss_gear", 0.04))
		"pulley":
			return 1.0 - float(c.get("loss_pulley", 0.01))
	return 1.0 - float(c.get("loss_shaft", 0.01))


# --- networks ------------------------------------------------------------

## The drive networks among `ents`, kept in `cache` until an entity is added
## or removed: {"ver", "cell": {Vector3i: id}, "net_of": {id: index},
## "nets": [{"sources": [mill ids], "consumers": [ids], "eta": {consumer id:
## share of the power that reaches it}, "pieces": shafts, gears and pulleys,
## "belts": belts}]}.
static func nets(ents: EntityManager, cache: Dictionary) -> Dictionary:
	var ver := ents.type_version(NODE_TYPES)
	if int(cache.get("ver", -1)) == ver and cache.get("ents") == ents:
		return cache
	cache.clear()
	cache["ver"] = ver
	cache["ents"] = ents
	var cell := {}
	for t in NODE_TYPES:
		for id in ents.made_ids(t):
			var e := ents.get_entity(id)
			if not e.is_empty():
				cell[cell_of(e)] = int(id)
	cache["cell"] = cell
	var net_of := {}
	var out := []
	for c in cell:
		var start: int = cell[c]
		if net_of.has(start):
			continue
		var idx := out.size()
		var members := [start]
		net_of[start] = idx
		var k := 0
		while k < members.size():
			for nb in _neighbours(ents, cell, members[k]):
				if not net_of.has(nb):
					net_of[nb] = idx
					members.append(nb)
			k += 1
		out.append(_net_of_members(ents, cell, members))
	cache["net_of"] = net_of
	cache["nets"] = out
	return cache


## Ids joined to `id`: the pieces beside it with facing ports, and the
## other end of its belt.
static func _neighbours(ents: EntityManager, cell: Dictionary, id: int) -> Array:
	var e := ents.get_entity(id)
	var out := []
	if e.is_empty():
		return out
	var c := cell_of(e)
	for d: Vector2i in ports(e):
		var nc := c + Vector3i(d.x, 0, d.y)
		if not cell.has(nc):
			continue
		var nid: int = cell[nc]
		if ports(ents.get_entity(nid)).has(-d):
			out.append(nid)
	var other := belt_other(ents, e)
	if other > 0:
		out.append(other)
	return out


## The pulley at the far end of `e`'s belt, when both ends name each other.
static func belt_other(ents: EntityManager, e: Dictionary) -> int:
	if str(e.get("kind", "")) != "pulley" or int(e.get("belt", 0)) <= 0:
		return 0
	var o := ents.get_entity(int(e["belt"]))
	if o.is_empty() or int(o.get("belt", 0)) != int(e["id"]):
		return 0
	return int(e["belt"])


static func _net_of_members(ents: EntityManager, cell: Dictionary, members: Array) -> Dictionary:
	var sources := []
	var consumers := []
	var pieces := 0
	var belts := 0
	for id in members:
		var e := ents.get_entity(id)
		match str(e["type"]):
			Mills.TYPE:
				sources.append(id)
				consumers.append(id)   # its own millstones
			Machines.TYPE:
				consumers.append(id)
			TYPE:
				pieces += 1
				if belt_other(ents, e) > 0 and e.has("belt_stack"):
					belts += 1   # counted once, at the pulley holding the rope
	sources.sort()
	consumers.sort()
	# What reaches each piece from the nearest mill: relax the joins until
	# nothing improves (a network is a few dozen pieces at most).
	var eta := {}
	for s in sources:
		eta[s] = 1.0
	var changed := not sources.is_empty()
	var rounds := 0
	var belt_keep := 1.0 - float((cfg().get("belt", {}) as Dictionary).get("loss", 0.05))
	while changed and rounds < members.size() + 2:
		changed = false
		rounds += 1
		for id in members:
			if not eta.has(id):
				continue
			var e := ents.get_entity(id)
			var here := float(eta[id])
			var other := belt_other(ents, e)
			for nb in _neighbours(ents, cell, id):
				var ne := ents.get_entity(nb)
				var through := here
				if nb == other:
					through *= belt_keep
				if is_drive(ne):
					through *= pass_share(ne)
				elif str(ne["type"]) == Mills.TYPE:
					through = maxf(through, 1.0) if sources.has(nb) else through
				if through > float(eta.get(nb, 0.0)) + 1e-6:
					eta[nb] = through
					changed = true
	var ceta := {}
	for cid in consumers:
		ceta[cid] = float(eta.get(cid, 0.0))
	return {"sources": sources, "consumers": consumers, "eta": ceta, "pieces": pieces, "belts": belts}


## The network `id` is part of (host cache), or {}.
static func net_for(a: GameAuthority, id: int) -> Dictionary:
	var n := nets(a.entities, a.drive_nets)
	if not (n["net_of"] as Dictionary).has(id):
		return {}
	return (n["nets"] as Array)[int(n["net_of"][id])]


# --- sharing the power ---------------------------------------------------

## [min_w, max_w] that consumer `e` asks for now; [0, 0] when idle (a mill
## with an empty hopper, a machine with nothing in it is thrown out of gear).
static func demand(e: Dictionary) -> Array:
	match str(e.get("type", "")):
		Mills.TYPE:
			if Mills.loaded(e) > 0:
				var c := Mills.cfg()
				return [float(c.get("min_w", 10.0)), float(c.get("max_w", 2500.0))]
		Machines.TYPE:
			return Machines.demand(e)
	return [0.0, 0.0]


## Watts that reach each working consumer of `net` when its mills give
## `total_w` between them: {consumer id: watts}. A consumer missing from the
## result gets nothing (idle, or stalled below its min_w).
static func shares(ents: EntityManager, net: Dictionary, total_w: float) -> Dictionary:
	var active := {}
	for cid in net["consumers"]:
		var dm := demand(ents.get_entity(cid))
		if float(dm[1]) > 0.0 and float((net["eta"] as Dictionary).get(cid, 0.0)) > 0.0:
			active[cid] = dm
	var out := {}
	for _round in active.size() + 1:
		out.clear()
		var asked := 0.0
		for cid in active:
			asked += float(active[cid][1])
		if asked <= 0.0 or total_w <= 0.0:
			return {}
		var part := minf(1.0, total_w / asked)
		var stalled := []
		for cid in active:
			var got := float(active[cid][1]) * part * float(net["eta"][cid])
			if got < float(active[cid][0]):
				stalled.append(cid)
			else:
				out[cid] = got
		if stalled.is_empty():
			return out
		for cid in stalled:
			active.erase(cid)
	return out


## Sum of the power of a network's mills at game hour `hours` (read anew).
static func power_at(a: GameAuthority, net: Dictionary, hours: float) -> float:
	var w := 0.0
	for sid in net["sources"]:
		var s := a.entities.get_entity(sid)
		if not s.is_empty():
			w += Mills.power_at(a, s, hours)
	return w


## The power of a network's mills as last read (each mill's "w").
static func power_now(ents: EntityManager, net: Dictionary) -> float:
	var w := 0.0
	for sid in net["sources"]:
		w += float(ents.get_entity(sid).get("w", 0.0))
	return w


## Joules of work that reach consumer `id` over the last `hours`: the mills'
## power as last read for a short step (read anew when older than
## sample_h), or read at up to max_samples points across a long catch-up.
## Brings each mill's reading ("w", "w_h") up to now, marking another mill
## changed when its look moved.
static func energy_j(a: GameAuthority, id: int, hours: float) -> float:
	if hours <= 0.0:
		return 0.0
	var net := net_for(a, id)
	if net.is_empty() or (net["sources"] as Array).is_empty():
		return 0.0
	var mc := Mills.cfg()
	var sample_h := maxf(0.01, float(mc.get("sample_h", 0.1)))
	var now := a.clock.hours
	var fresh := true
	for sid in net["sources"]:
		if now - float(a.entities.get_entity(sid).get("w_h", -INF)) >= sample_h:
			fresh = false
	if hours <= sample_h and fresh:
		return float(shares(a.entities, net, power_now(a.entities, net)).get(id, 0.0)) * hours * 3600.0
	var n := clampi(ceili(hours / sample_h), 1, int(mc.get("max_samples", 8)))
	var joules := 0.0
	var last := {}
	for i in n:
		var t := now - hours + (float(i) + 0.5) * hours / float(n)
		var total := 0.0
		for sid in net["sources"]:
			var w := Mills.power_at(a, a.entities.get_entity(sid), t)
			last[sid] = w
			total += w
		joules += float(shares(a.entities, net, total).get(id, 0.0)) * hours / float(n) * 3600.0
	for sid in last:
		var s := a.entities.get_entity(sid)
		if Mills.note_power(a, s, float(last[sid]), now) and int(sid) != id:
			a.entities.changed(int(sid))
	return joules


## Watts reaching consumer `id` now, from the mills' last readings.
static func share_now(a: GameAuthority, id: int) -> float:
	var net := net_for(a, id)
	if net.is_empty():
		return 0.0
	return float(shares(a.entities, net, power_now(a.entities, net)).get(id, 0.0))


# --- placing -------------------------------------------------------------

## The piece of a drive network in block cell `c`, or {}.
static func at_cell(a: GameAuthority, c: Vector3i) -> Dictionary:
	var n := nets(a.entities, a.drive_nets)
	if not (n["cell"] as Dictionary).has(c):
		return {}
	return a.entities.get_entity(int(n["cell"][c]))


## Right-click a shaft, gear box or pulley onto the top of the ground (or a
## floor), or onto the end of a shaft to carry the run on.
static func set_down(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not is_drive_item(st["item"]):
		return a._fail(pid, "")
	var item: String = st["item"]
	var c := Vector3i.ZERO
	var top := 0.0
	if target.get("kind", "") == "entity":
		var te := a.entities.get_entity(int(target.get("id", -1)))
		if not is_drive(te) or str(te.get("kind", "")) == "gear":
			return a._fail(pid, "Set it down on top of the ground, or at the end of a shaft.")
		# Carry the run on past the end the player looks along.
		var tc := cell_of(te)
		var look: Vector3 = (te["pos"] as Vector3) - (a.players[pid]["pos"] as Vector3)
		var dirs := axis_dirs(str(te.get("axis", "x")))
		var d: Vector2i = dirs[0] if Vector2(dirs[0]).dot(Vector2(look.x, look.z)) >= 0.0 else dirs[1]
		c = tc + Vector3i(d.x, 0, d.y)
		while not at_cell(a, c).is_empty() and is_drive(at_cell(a, c)) and str(at_cell(a, c).get("kind", "")) != "gear" \
				and str(at_cell(a, c).get("axis", "")) == str(te.get("axis", "")) and c.distance_to(tc) < 32.0:
			c += Vector3i(d.x, 0, d.y)   # past the pieces already laid in that run
		top = float((te["pos"] as Vector3).y)
		var below := a.world.get_block(c.x, c.y - 1, c.z)
		if below == VoxelDefs.AIR:
			return a._fail(pid, "Nothing under that end to set the next bearing on.")
	elif target.get("kind", "") == "voxel" and target.get("normal", Vector3i.ZERO) == Vector3i(0, 1, 0):
		var mc: Vector3i = target["micro"]
		top = float(mc.y + 1) * VoxelDefs.MICRO_SIZE
		c = Vector3i(mc.x >> 1, roundi(top), mc.z >> 1)
	else:
		return a._fail(pid, "Set it down on top of the ground, or at the end of a shaft.")
	var pos := Vector3(c.x + 0.5, top, c.z + 0.5)
	if not a._in_reach(pid, pos):
		return a._fail(pid, "Too far away.")
	if not at_cell(a, c).is_empty():
		return a._fail(pid, "There's a piece there already.")
	var y0 := floori(top / VoxelDefs.MICRO_SIZE + 0.01)
	for my in range(y0, y0 + 2):
		for dx in 2:
			for dz in 2:
				if a.world.get_micro(c.x * 2 + dx, my, c.z * 2 + dz) != VoxelDefs.AIR:
					return a._fail(pid, "No room for it here.")
	for t in ["fire", "woodpile", "vessel", "rack", "mortar", "storage", "sluice", "beehive", "compost"]:
		if not a.entities.near(pos, 0.7, t).is_empty():
			return a._fail(pid, "There's something there already.")
	var kind := kind_of_item(item)
	var e := {"type": TYPE, "kind": kind, "pos": pos}
	if kind != "gear":
		e["axis"] = choose_axis(a, pid, c, pos)
	e["stack"] = Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	var id := a.entities.add(e, true)
	var net := net_for(a, id)
	var linked := not net.is_empty() and not (net["sources"] as Array).is_empty()
	var what: String = {"shaft": "You lay a length of shaft on its bearings.", "gear": "You set the gear box down.",
		"pulley": "You set the pulley on its bearings. Right-click a rope onto it, then onto another pulley, to belt them."}[kind]
	a.feedback.emit(pid, what + (" It's joined to the mill's drive." if linked else ""))
	return {"ok": true, "action": "set_drive", "id": id, "kind": kind, "linked": linked}


## Which way a new shaft or pulley lies in cell `c`: toward a neighbour with
## a port facing it (the one most in line with the player's look), otherwise
## along the player's look.
static func choose_axis(a: GameAuthority, pid: int, c: Vector3i, pos: Vector3) -> String:
	var look: Vector3 = pos - (a.players[pid]["pos"] as Vector3)
	var lv := Vector2(look.x, look.z).normalized()
	var best := ""
	var best_dot := -INF
	for d: Vector2i in DIRS:
		var ne := at_cell(a, c + Vector3i(d.x, 0, d.y))
		if ne.is_empty() or not ports(ne).has(-d):
			continue
		var dot := absf(Vector2(d).dot(lv))
		if dot > best_dot:
			best_dot = dot
			best = "x" if d.x != 0 else "z"
	if best != "":
		return best
	return "x" if absf(lv.x) >= absf(lv.y) else "z"


# --- belts ---------------------------------------------------------------

## Right-click a rope onto a pulley: the first pulley is remembered, the
## second ties the belt between them (parallel axles, the run across them,
## within reach of max_m, clear air between).
static func belt(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not is_belt_item(st["item"]):
		return a._fail(pid, "")
	if str(e.get("kind", "")) != "pulley":
		return a._fail(pid, "A belt runs between two pulleys.")
	if not a._in_reach(pid, a._closest_on(pid, EntityManager.aabb_of(e))):
		return a._fail(pid, "Too far away.")
	if belt_other(a.entities, e) > 0:
		return a._fail(pid, "This pulley is belted already. Take the belt off first (E).")
	var from := int(a.players[pid].get("belt_from", 0))
	var fe := a.entities.get_entity(from)
	if from <= 0 or from == id or fe.is_empty() or str(fe.get("kind", "")) != "pulley" or belt_other(a.entities, fe) > 0:
		a.players[pid]["belt_from"] = id
		a.feedback.emit(pid, "You tie the rope's end round this pulley. Right-click it onto the pulley at the other end.")
		return {"ok": true, "action": "belt_start", "id": id}
	var bc: Dictionary = cfg().get("belt", {})
	var p0 := belt_wheel(fe)
	var p1 := belt_wheel(e)
	var span := p0.distance_to(p1)
	if str(fe.get("axis", "")) != str(e.get("axis", "")):
		return a._fail(pid, "The two pulleys' axles must lie the same way for a belt to run between them.")
	var ax := Vector3(1, 0, 0) if str(e.get("axis", "x")) == "x" else Vector3(0, 0, 1)
	if span < float(bc.get("min_m", 1.5)):
		return a._fail(pid, "The pulleys are too close for a belt.")
	if span > float(bc.get("max_m", 8.0)):
		return a._fail(pid, "Too far: a rope belt reaches at most %s." % Units.length(float(bc.get("max_m", 8.0)), 0))
	if absf((p1 - p0).normalized().dot(ax)) > 0.2:
		return a._fail(pid, "Set the pulleys in line, so the belt runs straight from one to the other.")
	var steps := ceili(span / 0.25)
	for i in range(1, steps):
		var q := p0.lerp(p1, float(i) / float(steps))
		if a.world.get_block(floori(q.x), floori(q.y), floori(q.z)) != VoxelDefs.AIR:
			return a._fail(pid, "Something is in the way of the belt.")
	var need := maxi(1, ceili(span * 2.0 / float(bc.get("m_per_item", 4.0))))
	if a.count_item(pid, st["item"]) < need:
		return a._fail(pid, "A belt this long takes %d %s." % [need, ItemDefs.item_name(st["item"]).to_lower()])
	var used := Inventory.remove(a.inventory(pid), addr, mini(need, int(st["count"])))
	if int(used["count"]) < need:
		a.take(pid, st["item"], need - int(used["count"]))
		used["count"] = need
	a.inventory_changed.emit(pid)
	e["belt"] = from
	e["belt_stack"] = used
	e["belt_to"] = p0   # where the other wheel is, for the view
	fe["belt"] = id
	a.players[pid].erase("belt_from")
	a.entities.changed(id)
	a.entities.changed(from)
	a.entities.bump_type(TYPE)   # the networks join: work them out again
	a.feedback.emit(pid, "You stretch the rope round both pulleys and tie it off taut (%s)." % Units.length(span, 1))
	return {"ok": true, "action": "belt", "id": id, "other": from, "span": span}


## Where a pulley's wheel turns (the belt runs round it).
static func belt_wheel(e: Dictionary) -> Vector3:
	return (e["pos"] as Vector3) + Vector3(0, float(cfg().get("shaft_m", 0.5)), 0)


## E on a drive piece: its belt first (the rope back), then the piece.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var other := belt_other(a.entities, e)
	if other > 0:
		var oe := a.entities.get_entity(other)
		var holder: Dictionary = e if e.has("belt_stack") else oe
		var rope: Dictionary = holder.get("belt_stack", {})
		if not rope.is_empty() and a.give_stack(pid, rope.duplicate(true)) < int(rope["count"]):
			return a._fail(pid, a._room_for(pid, rope["item"]))
		for x in [e, oe]:
			x.erase("belt")
			x.erase("belt_stack")
			x.erase("belt_to")
		a.entities.changed(id)
		a.entities.changed(other)
		a.entities.bump_type(TYPE)   # the networks part: work them out again
		return {"ok": true, "action": "take_belt", "id": id}
	var ps: Dictionary = e["stack"]
	if a.give_stack(pid, ps.duplicate(true)) == 0:
		return a._fail(pid, a._room_for(pid, ps["item"]))
	if e.has("belt") and int(e["belt"]) > 0:
		var half := a.entities.get_entity(int(e["belt"]))
		if not half.is_empty():
			half.erase("belt")
	a.entities.remove(id)
	return {"ok": true, "action": "take_drive", "item": ps["item"]}


## The box the crosshair and reach use.
static func aabb_of(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	var h := float(cfg().get("shaft_m", 0.5))
	if str(e.get("kind", "")) == "gear":
		return AABB(p - Vector3(0.45, 0, 0.45), Vector3(0.9, 0.95, 0.9))
	var r := 0.32 if str(e.get("kind", "")) == "pulley" else 0.12
	if str(e.get("axis", "x")) == "x":
		return AABB(p + Vector3(-0.5, 0, -r), Vector3(1.0, h + r, 2.0 * r))
	return AABB(p + Vector3(-r, 0, -0.5), Vector3(2.0 * r, h + r, 1.0))


## Player-facing lines: the piece, whether it turns, the power on its network.
static func describe(a: GameAuthority, e: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	out.append({"shaft": "Drive shaft", "gear": "Gear box", "pulley": "Belt pulley"}.get(str(e.get("kind", "")), "Shaft"))
	var net := net_for(a, int(e["id"]))
	if net.is_empty() or (net["sources"] as Array).is_empty():
		out.append("not joined to a mill")
	else:
		var w := power_now(a.entities, net)
		out.append("turning, %s from %s" % [Units.power(w), "the mill" if (net["sources"] as Array).size() == 1 else "%d mills" % (net["sources"] as Array).size()] if w > 0.0 else "still: the mill isn't turning")
		var used := 0.0
		for v in shares(a.entities, net, w).values():
			used += float(v)
		var n := 0
		for cid in net["consumers"]:
			if str(a.entities.get_entity(cid).get("type", "")) == Machines.TYPE:
				n += 1
		out.append("%d machine%s on it, %s at work" % [n, "" if n == 1 else "s", Units.power(used)])
	if str(e.get("kind", "")) == "pulley":
		out.append("belted" if belt_other(a.entities, e) > 0 else "no belt: right-click a rope onto it")
	return out


## What the shared dispatchers call for a shaft, gear box or pulley
## (Systems, question 1603). PowerHints.rmb answers for machines too.
static func system_hooks() -> Dictionary:
	return {
		"types": {TYPE: {
			"aabb": aabb_of,
			"interact": interact,
			"take_up": true,
			"takes": true,
			"use_on": _use_on,
			"hint": PowerHints.fill_drive,
			"mesh": DriveViews.mesh_for,
			"redraw": true,
		}},
		"place_item": [is_drive_item, set_down],
		"rmb_hint": PowerHints.rmb,
		"views": [DriveViews],
	}


## Something right-clicked onto a shaft: a rope belts a pulley, a shaft
## carries the run on.
static func _use_on(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String, st: Dictionary, target: Dictionary) -> Dictionary:
	var item := str(st["item"])
	if is_belt_item(item):
		return belt(a, pid, id, e, addr)   # a rope belt between two pulleys (Q1520)
	if is_drive_item(item):
		return set_down(a, pid, addr, target)   # carry a shaft run on
	return a._fail(pid, "Right-click a rope onto a pulley to belt it, or a shaft onto a shaft to carry the run on.")
