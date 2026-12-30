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
## - a clutch (a shaft in two halves, a dog collar slid by a lever) along
##   its axis like a shaft while it is thrown in ("engaged"), and nowhere
##   when it is thrown out, so it parts a run ("drive", kind "clutch");
## - an upright shaft, a crown gear, a flywheel and a full-bin trip
##   (DriveParts, automation step 2): an upright shaft up and down, a crown
##   gear to all four sides and up and down, a flywheel like a shaft, a trip
##   like a clutch that throws itself;
## - a mill (Mills) to every side but its wheel's: the source; a treadwheel
##   (Treadwheels) is a source too, along its axle;
## - a machine (Machines) to every side it takes power from: a consumer.
## - a powered grindstone (Grindstones, automation step 3) from its stub's
##   side: a consumer only while someone grinds on it.
## Two neighbours are joined when each has a port facing the other.
##
## A joined set of pieces is a drive network. Its power is the sum of the
## power of the mills that feed it (Mills.power_at). A mill whose stones are
## grinding takes all its own power and gives the shafts nothing (Block,
## question 1473: "when milling it uses all power itself so a clutch is
## required to disconnect"): a clutch thrown in right beside a mill lifts
## its millstones out of gear and sends all the mill's power down the shaft
## (`clutched`). A mill with an empty hopper feeds the shafts too. Each
## working machine asks for its max_w, and the power is shared out in
## proportion to what each asks, at most what it asks. A network carries
## no more than its weakest piece's `carries_w` (wooden shafts and gears;
## Block, question 1524: metal ones will carry more). Every shaft, gear and belt between the nearest mill and a consumer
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
const TIERS := ["wood", "copper", "bronze", "iron"]
const SHAFT_ITEM := "line_shaft"
const GEAR_ITEM := "gear_box"
const PULLEY_ITEM := "belt_pulley"
const CLUTCH_ITEM := "drive_clutch"
## Cast copper shafts and gear boxes carry more (Block, question 1733 (b)).
const COPPER_SHAFT_ITEM := "copper_shaft"
const COPPER_GEAR_ITEM := "copper_gear_box"
## Copper clutches and pulleys too, so a whole run carries as much (Block,
## question 1737 (d)).
const COPPER_PULLEY_ITEM := "copper_belt_pulley"
const COPPER_CLUTCH_ITEM := "copper_clutch"
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
## Entity types that take part in a drive network.
const NODE_TYPES := ["drive", "mill", "machine", "tread", "grindstone"]


static func cfg() -> Dictionary:
	return GameData.survival_cfg("power")


static func tier(item: String) -> int:
	var metal := item.get_slice("_", 0)
	if item.trim_prefix(metal + "_") in ["shaft", "gear_box", "clutch", "belt_pulley"]:
		return maxi(0, TIERS.find(metal))
	return 0


static func piece_tier(e: Dictionary) -> int:
	return tier(str(e.get("stack", {}).get("item", "")))


## Whether piece `e` sets a run's tier. Upright shafts, crown gears,
## flywheels and bin trips come only in wood, so they cap the run's power
## by their own carries_w but don't hold a bronze or iron run back (Block,
## question 118603).
static func sets_tier(e: Dictionary) -> bool:
	return not DriveParts.is_part_item(str(e.get("stack", {}).get("item", "")))


static func is_drive_item(item_id: String) -> bool:
	return tier(item_id) > 0 or item_id in [SHAFT_ITEM, GEAR_ITEM, PULLEY_ITEM, CLUTCH_ITEM] or DriveParts.is_part_item(item_id)


static func is_drive(e: Dictionary) -> bool:
	return str(e.get("type", "")) == TYPE


static func kind_of_item(item_id: String) -> String:
	if DriveParts.is_part_item(item_id):
		return DriveParts.ITEMS[item_id]
	if tier(item_id) > 1:
		item_id = "copper_" + item_id.trim_prefix(TIERS[tier(item_id)] + "_")
	match item_id:
		GEAR_ITEM, COPPER_GEAR_ITEM:
			return "gear"
		PULLEY_ITEM, COPPER_PULLEY_ITEM:
			return "pulley"
		CLUTCH_ITEM, COPPER_CLUTCH_ITEM:
			return "clutch"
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
			if str(e.get("kind", "")) in DriveParts.UPRIGHT_KINDS:
				return DriveParts.level_ports(e)
			if str(e.get("kind", "")) in ["clutch", "trip"] and not engaged(e):
				return []   # thrown out: the run is parted here
			return axis_dirs(str(e.get("axis", "x")))
		Treadwheels.TYPE:
			return Treadwheels.ports(e)
		Mills.TYPE:
			if str(e.get("kind", "")) == OvershotWheels.KIND:
				return OvershotWheels.ports(e)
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
		Grindstones.TYPE:
			return Grindstones.ports(e)
	return []


## The weakest drive piece caps the run (questions 1524 and 101919).
static func carries_w(e: Dictionary) -> float:
	return float(cfg()["tiers"][TIERS[piece_tier(e)]]["watts"])


## What one piece passes on after friction (1 = nothing lost).
static func pass_share(e: Dictionary) -> float:
	var c := cfg()
	var scale := float(c["tiers"][TIERS[piece_tier(e)]]["friction"])
	if e.has("greased_until"):
		scale *= 0.5
	match str(e.get("kind", "")):
		"gear", "crown":
			return 1.0 - scale * float(c.get("loss_gear", 0.04))
		"pulley":
			return 1.0 - scale * float(c.get("loss_pulley", 0.01))
		"clutch", "trip":
			return 1.0 - scale * float(c.get("loss_clutch", 0.02))
	return 1.0 - scale * float(c.get("loss_shaft", 0.01))


## True when clutch `e` is thrown in (passes power); a new one is.
static func engaged(e: Dictionary) -> bool:
	return bool(e.get("engaged", true))


# --- networks ------------------------------------------------------------

## The drive networks among `ents`, kept in `cache` until an entity is added
## or removed: {"ver", "cell": {Vector3i: id}, "net_of": {id: index},
## "nets": [{"sources": [mill ids], "consumers": [ids], "eta": {consumer id:
## share of the power that reaches it}, "pieces": shafts, gears and pulleys,
## "belts": belts, "clutched": its mills whose stones a clutch has lifted
## out of gear}], "off": {mill id: the clutch id beside it}}.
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
	var off := _clutched_mills(ents, cell)
	cache["off"] = off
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
		out.append(_net_of_members(ents, cell, members, off))
	cache["net_of"] = net_of
	cache["nets"] = out
	return cache


## Mills with a clutch thrown in right beside them, joined to a port:
## {mill id: clutch id}. Their millstones are out of gear (question 1473).
static func _clutched_mills(ents: EntityManager, cell: Dictionary) -> Dictionary:
	var off := {}
	for id in ents.made_ids(TYPE):
		var e := ents.get_entity(id)
		if e.is_empty() or str(e.get("kind", "")) != "clutch" or not engaged(e):
			continue
		var c := cell_of(e)
		for d: Vector2i in ports(e):
			var nc := c + Vector3i(d.x, 0, d.y)
			if not cell.has(nc):
				continue
			var mid := int(cell[nc])
			var m := ents.get_entity(mid)
			if Mills.is_mill(m) and ports(m).has(-d) and not off.has(mid):
				off[mid] = int(id)
	return off


## Ids joined to `id`: the pieces beside it with facing ports, the upright
## pieces above and below it (DriveParts.vports), and the other end of its
## belt.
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
	for dy: int in DriveParts.vports(e):
		var vc := c + Vector3i(0, dy, 0)
		if cell.has(vc) and DriveParts.vports(ents.get_entity(int(cell[vc]))).has(-dy):
			out.append(int(cell[vc]))
	var other := belt_other(ents, e)
	if other > 0:
		out.append(other)
	out.append_array(DriveJoins.side_of(ents, cell, e))   # a machine beside a shaft lying the same way
	return out


## The pulley at the far end of `e`'s belt, when both ends name each other.
static func belt_other(ents: EntityManager, e: Dictionary) -> int:
	if str(e.get("kind", "")) != "pulley" or int(e.get("belt", 0)) <= 0:
		return 0
	var o := ents.get_entity(int(e["belt"]))
	if o.is_empty() or int(o.get("belt", 0)) != int(e["id"]):
		return 0
	return int(e["belt"])


static func _net_of_members(ents: EntityManager, cell: Dictionary, members: Array, off: Dictionary) -> Dictionary:
	var sources := []
	var consumers := []
	var clutched := []
	var flys := []
	var pieces := 0
	var belts := 0
	var weakest := TIERS.size() - 1
	var cap := INF
	for id in members:
		var e := ents.get_entity(id)
		match str(e["type"]):
			Mills.TYPE:
				sources.append(id)   # its millstones take its own power, not the network's
				if off.has(id):
					clutched.append(id)
			Treadwheels.TYPE:
				sources.append(id)
			Machines.TYPE, Grindstones.TYPE:
				consumers.append(id)
			TYPE:
				pieces += 1
				if sets_tier(e):
					weakest = mini(weakest, piece_tier(e))
				cap = minf(cap, carries_w(e))
				if str(e.get("kind", "")) == "flywheel":
					flys.append(id)
				if belt_other(ents, e) > 0 and e.has("belt_stack"):
					belts += 1   # counted once, at the pulley holding the rope
	if pieces == 0:
		weakest = 0
	sources.sort()
	consumers.sort()
	# What reaches each piece from the nearest mill: relax the joins until
	# nothing improves (a network is a few dozen pieces at most).
	var eta := {}
	for s in sources:
		eta[s] = 1.0
	var changed := not sources.is_empty()
	var rounds := 0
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
					through *= DriveParts.belt_keep(e, ne)   # a leather belt loses less (question 1525 (c))
				elif DriveJoins.is_side(e, ne):
					through *= DriveJoins.side_keep()   # the short belt from beside a shaft
				if is_drive(ne):
					through *= pass_share(ne)
				elif str(ne["type"]) in [Mills.TYPE, Treadwheels.TYPE]:
					through = maxf(through, 1.0) if sources.has(nb) else through
				if through > float(eta.get(nb, 0.0)) + 1e-6:
					eta[nb] = through
					changed = true
	var ceta := {}
	for cid in consumers:
		var machine := ents.get_entity(cid)
		var delivered := float(eta.get(cid, 0.0))
		if delivered > 0.0 and machine.has("greased_until"):
			delivered += (1.0 - delivered) * 0.5
		ceta[cid] = delivered if minimum(machine) <= weakest else 0.0
	clutched.sort()
	flys.sort()
	return {"members": members, "tier": weakest, "sources": sources, "consumers": consumers, "eta": ceta, "pieces": pieces, "belts": belts, "clutched": clutched, "cap_w": cap, "flys": flys}


## The weakest tier machine `e` turns on: the first whose capacity covers
## its kind's greatest draw, so only a machine too strong for wood needs
## bronze or iron (Block, question 118603). A min_tier on the entity wins.
static func minimum(e: Dictionary) -> int:
	if e.has("min_tier"):
		return maxi(0, TIERS.find(str(e["min_tier"])))
	if str(e.get("type", "")) != Machines.TYPE:
		return 0
	var draw := float(Machines.cfg(str(e.get("kind", ""))).get("max_w", 0.0))
	var tiers: Dictionary = cfg()["tiers"]
	for i: int in TIERS.size():
		if draw <= float(tiers[TIERS[i]]["watts"]):
			return i
	return TIERS.size() - 1


static func lubricant(st: Dictionary) -> bool:
	return st.get("item", "") == "tallow" or WoodFinish.is_oil(st)


static func grease(a: GameAuthority, pid: int, id: int, addr: String, st: Dictionary) -> Dictionary:
	var net := net_for(a, id)
	var ids: Array[int] = []
	var drive := is_drive(a.entities.get_entity(id))
	for other: int in net.get("members", [id]):
		var piece := a.entities.get_entity(other)
		if (is_drive(piece) if drive else other == id) and float(piece.get("greased_until", -1.0)) <= a.clock.hours:
			ids.append(other)
	if ids.is_empty():
		return a._fail(pid, "Already greased.")
	if WoodFinish.is_oil(st):
		WoodFinish._take_oil(st)
	elif st.get("item", "") != "tallow" or Inventory.remove(a.inventory(pid), addr, 1).is_empty():
		return a._fail(pid, "Use tallow or linseed oil.")
	var until := a.clock.hours + 24.0 * float(cfg()["grease_days"])
	for other: int in ids:
		a.entities.get_entity(other)["greased_until"] = until
		a.entities.changed(other)
	a.entities.bump_type(TYPE)
	a.inventory_changed.emit(pid)
	return {"ok": true, "action": "grease", "count": ids.size()}


static func dry(a: GameAuthority, id: int, e: Dictionary) -> void:
	if e.has("greased_until") and a.clock.hours >= float(e["greased_until"]):
		e.erase("greased_until")
		a.entities.changed(id)
		a.entities.bump_type(TYPE)


## The network `id` is part of (host cache), or {}.
static func net_for(a: GameAuthority, id: int) -> Dictionary:
	var n := nets(a.entities, a.drive_nets)
	if not (n["net_of"] as Dictionary).has(id):
		return {}
	return (n["nets"] as Array)[int(n["net_of"][id])]


## True when a clutch beside mill `id` has lifted its millstones out of
## gear, in networks `n` (DriveTrain.nets: the host's or the views' own).
static func clutched_in(n: Dictionary, id: int) -> bool:
	return (n.get("off", {}) as Dictionary).has(id)


## The same on the host's (or a client authority's) own networks.
static func clutched(a: GameAuthority, id: int) -> bool:
	return clutched_in(nets(a.entities, a.drive_nets), id)


## True when mill `sid` of `net` gives its power to the shafts: its stones
## are out of gear, or idle with nothing in the hopper. A grinding mill keeps
## all its power for its stones (Block, question 1473).
static func feeds(ents: EntityManager, net: Dictionary, sid: int) -> bool:
	if Treadwheels.is_tread(ents.get_entity(sid)):
		return true
	return (net.get("clutched", []) as Array).has(sid) or Mills.loaded(ents.get_entity(sid)) <= 0


# --- sharing the power ---------------------------------------------------

## [min_w, max_w] that consumer `e` asks for now; [0, 0] when idle (a
## machine with nothing in it is thrown out of gear).
static func demand(e: Dictionary) -> Array:
	if str(e.get("type", "")) == Machines.TYPE:
		return Machines.demand(e)
	if Grindstones.is_grindstone(e):
		return Grindstones.demand(e)
	return [0.0, 0.0]


## Watts that reach each working consumer of `net` when its mills give
## `total_w` between them: {consumer id: watts}. A consumer missing from the
## result gets nothing (idle, or stalled below its min_w). No more than the
## network's weakest piece carries goes through it (`cap_w`).
static func shares(ents: EntityManager, net: Dictionary, total_w: float) -> Dictionary:
	total_w = minf(total_w, float(net.get("cap_w", INF)))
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


## Sum of the power of the mills feeding a network at game hour `hours`
## (read anew).
static func power_at(a: GameAuthority, net: Dictionary, hours: float) -> float:
	var feeding := []
	for sid in net["sources"]:
		if not a.entities.get_entity(sid).is_empty() and feeds(a.entities, net, sid):
			feeding.append(sid)
	if not (net.get("flys", []) as Array).is_empty():
		return DriveParts.smoothed_w(a, feeding, (net["flys"] as Array).size(), hours)
	var w := 0.0
	for sid in feeding:
		w += DriveParts.source_power_at(a, a.entities.get_entity(sid), hours)
	return w


## The power of the mills feeding a network as last read (each mill's "w");
## with a flywheel, the smoothed power its first flywheel noted.
static func power_now(ents: EntityManager, net: Dictionary) -> float:
	var flys: Array = net.get("flys", [])
	if not flys.is_empty():
		return float(ents.get_entity(int(flys[0])).get("w", 0.0))
	var w := 0.0
	for sid in net["sources"]:
		if feeds(ents, net, sid):
			w += float(ents.get_entity(sid).get("w", 0.0))
	return w


## Joules of work that reach machine `id` over the last `hours`: the
## feeding mills' power as last read for a short step (read anew when older
## than sample_h), or read at up to max_samples points across a long
## catch-up. Brings each feeding mill's reading ("w", "w_h") up to now,
## marking it changed when its look moved. (A grinding mill's stones take
## their own power: Mills.energy_j.)
static func energy_j(a: GameAuthority, id: int, hours: float) -> float:
	if hours <= 0.0:
		return 0.0
	var net := net_for(a, id)
	if net.is_empty() or (net["sources"] as Array).is_empty():
		return 0.0
	var feeding := []
	for sid in net["sources"]:
		if feeds(a.entities, net, sid):
			feeding.append(sid)
	if feeding.is_empty():
		return 0.0
	var mc := Mills.cfg()
	var sample_h := maxf(0.01, float(mc.get("sample_h", 0.1)))
	var now := a.clock.hours
	var flys: Array = net.get("flys", [])
	if not flys.is_empty():
		# A flywheel: the machines turn on the sources' power over the
		# last few minutes (DriveParts.smoothed_w), so a lull doesn't stall them.
		var fn := clampi(ceili(hours / sample_h), 1, int(mc.get("max_samples", 8)))
		var fj := 0.0
		var fw := 0.0
		for i in fn:
			fw = DriveParts.smoothed_w(a, feeding, flys.size(), now - hours + (float(i) + 0.5) * hours / float(fn))
			fj += float(shares(a.entities, net, fw).get(id, 0.0)) * hours / float(fn) * 3600.0
		DriveParts.note_flywheel(a, net, fw)
		for sid in feeding:
			var src := a.entities.get_entity(sid)
			if DriveParts.note_source(a, src, DriveParts.source_power_at(a, src, now), now) and int(sid) != id:
				a.entities.changed(int(sid))
		return fj
	var fresh := true
	for sid in feeding:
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
		for sid in feeding:
			var w := DriveParts.source_power_at(a, a.entities.get_entity(sid), t)
			last[sid] = w
			total += w
		joules += float(shares(a.entities, net, total).get(id, 0.0)) * hours / float(n) * 3600.0
	for sid in last:
		var s := a.entities.get_entity(sid)
		if DriveParts.note_source(a, s, float(last[sid]), now) and int(sid) != id:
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


## Where a shaft, gear box or pulley set down at `target` would stand, or why it can't
## (Systems.plan_item). Read only.
static func plan_at(a: GameAuthority, pid: int, item: String, target: Dictionary) -> Dictionary:
	var c := Vector3i.ZERO
	var top := 0.0
	var te := a.entities.get_entity(int(target.get("id", -1))) if target.get("kind", "") == "entity" else {}
	if not te.is_empty() and DriveParts.goes_on_top(item, te):
		# An upright shaft or crown gear stood on top of another: the run goes up a block.
		c = cell_of(te) + Vector3i(0, 1, 0)
		top = float((te["pos"] as Vector3).y) + 1.0
	elif target.get("kind", "") == "entity":
		if not is_drive(te) or str(te.get("kind", "")) in ["gear", "crown", "upright"] or kind_of_item(item) in DriveParts.UPRIGHT_KINDS:
			return Systems.no("Stand an upright shaft or crown gear on top of an upright shaft or crown gear." if kind_of_item(item) in DriveParts.UPRIGHT_KINDS or str(te.get("kind", "")) == "upright" else "Set it down on top of the ground, or at the end of a shaft.")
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
			return Systems.no("Nothing under that end to set the next bearing on.")
	elif target.get("kind", "") == "voxel" and target.get("normal", Vector3i.ZERO) == Vector3i(0, 1, 0):
		var mc: Vector3i = target["micro"]
		top = float(mc.y + 1) * VoxelDefs.MICRO_SIZE
		c = Vector3i(mc.x >> 1, roundi(top), mc.z >> 1)
	else:
		return Systems.no("Set it down on top of the ground, or at the end of a shaft.")
	var pos := Vector3(c.x + 0.5, top, c.z + 0.5)
	if not a._in_reach(pid, pos):
		return Systems.no("Too far away.")
	if not at_cell(a, c).is_empty():
		return Systems.no("There's a piece there already.")
	var y0 := floori(top / VoxelDefs.MICRO_SIZE + 0.01)
	for my in range(y0, y0 + 2):
		for dx in 2:
			for dz in 2:
				if a.world.get_micro(c.x * 2 + dx, my, c.z * 2 + dz) != VoxelDefs.AIR:
					return Systems.no("No room for it here.")
	if not PlacedThings.is_free(a, pos, 0.7):   # one list for every placed thing (Block, question 1651)
		return Systems.no("There's something there already.")
	var kind := kind_of_item(item)
	var e := {"type": TYPE, "kind": kind, "pos": pos}
	if kind != "gear" and not kind in DriveParts.UPRIGHT_KINDS:
		e["axis"] = choose_axis(a, pid, c, pos)
	if kind == "trip":
		e["board"] = DriveParts.board_side(str(e["axis"]), pos - (a.players[pid]["pos"] as Vector3))
	return {"why": "", "e": e, "turn": DriveViews.turn_of(e)}


## Right-click a shaft, gear box or pulley onto the top of the ground (or a
## floor), or onto the end of a shaft to carry the run on.
static func set_down(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not is_drive_item(st["item"]):
		return a._fail(pid, "")
	var p := plan_at(a, pid, str(st["item"]), target)
	if str(p["why"]) != "":
		return a._fail(pid, str(p["why"]))
	var e: Dictionary = p["e"]
	var kind := str(e["kind"])
	e["stack"] = Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	var id := a.entities.add(e, true)
	DriveJoins.align_beside(a, e)   # a machine it reaches turns its shaft to meet it
	DriveJoins.touch_sides(a, e)   # and one beside its side draws its belt
	var net := net_for(a, id)
	var linked := not net.is_empty() and not (net["sources"] as Array).is_empty()
	var what: String = {"shaft": "You lay a length of shaft on its bearings.", "gear": "You set the gear box down.",
		"pulley": "You set the pulley on its bearings. Right-click a rope onto it, then onto another pulley, to belt them.",
		"clutch": "You lay the clutch on its bearings, thrown in. E throws its lever out or in.",
		"upright": "You stand the upright shaft in its frame. A crown gear at its foot or top joins it to a level run.",
		"crown": "You set the crown gear down. Shafts at its sides and an upright shaft on top turn together.",
		"flywheel": "You lay the flywheel on its bearings. While it turns it carries the drive through a short lull.",
		"trip": "You lay the full-bin trip in the run, its weighing board beside it. Set a store on the board: when the store is full the trip throws the run out, and back in when there is room."}[kind]
	if kind == "clutch" and mill_beside(a, e) > 0:
		what += " Beside the mill, thrown in, it lifts the millstones out of gear and sends the power down the shaft."
	var why := "" if linked else DriveJoins.why_unjoined(a, e)
	a.feedback.emit(pid, what + (" It's joined to the mill's drive." if linked else (" It isn't joined: %s." % why if why != "" else "")))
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
	var how := "You stretch the rope round both pulleys and tie it off taut (%s)."
	if not str(used["item"]) in ["rope", "cordage"]:
		how = "You run the " + ItemDefs.item_name(str(used["item"])).to_lower() + " round both pulleys and lace its ends together taut (%s)."
	a.feedback.emit(pid, how % Units.length(span, 1))
	return {"ok": true, "action": "belt", "id": id, "other": from, "span": span}


## Where a pulley's wheel turns (the belt runs round it).
static func belt_wheel(e: Dictionary) -> Vector3:
	return (e["pos"] as Vector3) + Vector3(0, float(cfg().get("shaft_m", 0.5)), 0)


## E on a drive piece: a clutch's lever is thrown in or out; on anything
## else its belt comes off first (the rope back), then the piece.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if str(e.get("kind", "")) == "clutch":
		return throw_clutch(a, pid, id, e)
	return take(a, pid, id, e)


## Throw clutch `e`'s lever: in, its dogs mesh and the run beyond turns with
## the drive; out, the run is parted there. Thrown in right beside a mill it
## lifts the millstones out of gear, so all the mill's power goes down the
## shaft (Block, question 1473).
static func throw_clutch(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not a._in_reach(pid, a._closest_on(pid, EntityManager.aabb_of(e))):
		return a._fail(pid, "Too far away.")
	var now_in := not engaged(e)
	e["engaged"] = now_in
	a.entities.changed(id)
	a.entities.bump_type(TYPE)   # the networks join or part: work them out again
	var by_mill := mill_beside(a, e)
	var what := ""
	if now_in:
		what = "You push the lever over and the clutch's dogs slide into mesh."
		if by_mill > 0:
			what += " The millstones lift out of gear: the mill's power goes down the shaft."
	else:
		what = "You pull the lever back and the clutch slides apart: the shaft beyond stops."
		if by_mill > 0:
			what += " The millstones drop back into gear and grind whatever is in the hopper."
	a.feedback.emit(pid, what)
	return {"ok": true, "action": "clutch_in" if now_in else "clutch_out", "id": id, "mill": by_mill}


## The mill whose port clutch `e` sits against (in line with its axis), or 0.
static func mill_beside(a: GameAuthority, e: Dictionary) -> int:
	var c := cell_of(e)
	for d: Vector2i in axis_dirs(str(e.get("axis", "x"))):
		var m := at_cell(a, c + Vector3i(d.x, 0, d.y))
		if Mills.is_mill(m) and ports(m).has(-d):
			return int(m["id"])
	return 0


## Take a drive piece back (E, or each step of hold E): its belt first (the
## rope back), then the piece itself.
static func take(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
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
	DriveJoins.touch_sides(a, e)   # a machine belted from its side loses its belt
	a.entities.remove(id)
	return {"ok": true, "action": "take_drive", "item": ps["item"]}


## The box the crosshair and reach use.
static func aabb_of(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	var h := float(cfg().get("shaft_m", 0.5))
	if str(e.get("kind", "")) in ["gear", "crown"]:
		return AABB(p - Vector3(0.45, 0, 0.45), Vector3(0.9, 0.95, 0.9))
	if str(e.get("kind", "")) == "upright":
		return AABB(p - Vector3(0.45, 0, 0.45), Vector3(0.9, 1.0, 0.9))
	if str(e.get("kind", "")) == "trip":   # the lever runs out under the store beside it
		var bc := board_box(e)
		return AABB(p + Vector3(-0.5, 0, -0.15) if str(e.get("axis", "x")) == "x" else p + Vector3(-0.15, 0, -0.5), Vector3(1.0, 0.95, 0.3) if str(e.get("axis", "x")) == "x" else Vector3(0.3, 0.95, 1.0)).merge(bc)
	if str(e.get("kind", "")) == "clutch":   # the lever stands to the side of the shaft
		if str(e.get("axis", "x")) == "x":
			return AABB(p + Vector3(-0.5, 0, -0.15), Vector3(1.0, 0.95, 0.55))
		return AABB(p + Vector3(-0.4, 0, -0.5), Vector3(0.55, 0.95, 1.0))
	var r: float = {"pulley": 0.32, "flywheel": 0.46}.get(str(e.get("kind", "")), 0.12)
	if str(e.get("axis", "x")) == "x":
		return AABB(p + Vector3(-0.5, 0, -r), Vector3(1.0, h + r, 2.0 * r))
	return AABB(p + Vector3(-r, 0, -0.5), Vector3(2.0 * r, h + r, 1.0))


## A full-bin trip's lever and weighing board, reaching under the next block.
static func board_box(e: Dictionary) -> AABB:
	var b: Array = e.get("board", [0, 1])
	var p: Vector3 = e["pos"]
	var bx := Vector3(float(b[0]), 0, float(b[1]))
	var near_c := p + bx * 0.3
	var far_c := p + bx * 1.15
	return AABB(near_c.min(far_c) - Vector3(0.4, 0, 0.4) * (Vector3.ONE - bx.abs()), (far_c - near_c).abs() + Vector3(0.8, 0.0, 0.8) * (Vector3.ONE - bx.abs())).merge(AABB(near_c - Vector3(0.05, 0, 0.05), Vector3(0.1, 0.55, 0.1)))


## Player-facing lines: the piece, whether it turns, the power on its network.
static func describe(a: GameAuthority, e: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var kind := str(e.get("kind", ""))
	var it := str((e.get("stack", {}) as Dictionary).get("item", ""))
	if tier(it) > 0:
		out.append(str(GameData.item(it).get("name", "Shaft")))
	else:
		out.append({"shaft": "Drive shaft", "gear": "Gear box", "pulley": "Belt pulley", "clutch": "Clutch", "upright": "Upright shaft", "crown": "Crown gear", "flywheel": "Flywheel", "trip": "Full-bin trip"}.get(kind, "Shaft"))
	if kind == "trip":
		out.append_array(DriveParts.describe_trip(a, e))
	if kind == "clutch":
		var by_mill := mill_beside(a, e) > 0
		if engaged(e):
			out.append("thrown in: the millstones beside it are out of gear" if by_mill else "thrown in: the run turns through it")
		else:
			out.append("thrown out: the millstones beside it have the power" if by_mill else "thrown out: the run is parted here")
	var net := net_for(a, int(e["id"]))
	if net.is_empty() or (net["sources"] as Array).is_empty():
		if not kind in ["clutch", "trip"] or engaged(e):
			var why := DriveJoins.why_unjoined(a, e)
			out.append("not joined to a mill" + (": " + why if why != "" else ""))
	else:
		var w := power_now(a.entities, net)
		var milling := 0
		for sid in net["sources"]:
			if not feeds(a.entities, net, sid):
				milling += 1
		if w > 0.0:
			out.append("turning, %s from %s" % [Units.power(w), _sources_name(a, net)])
			if not (net.get("flys", []) as Array).is_empty():
				out.append("a flywheel carries it through short lulls")
			if w > float(net.get("cap_w", INF)):
				out.append("only %s of it goes through: its weakest shaft or gear carries no more" % Units.power(float(net["cap_w"])))
		elif milling > 0:
			out.append("still: the millstones take all the power while they grind (throw a clutch in beside the mill)")
		else:
			out.append("still: nobody is walking the treadwheel" if _sources_name(a, net).contains("treadwheel") else "still: the mill isn't turning")
		var used := 0.0
		for v in shares(a.entities, net, w).values():
			used += float(v)
		var n := 0
		for cid in net["consumers"]:
			if str(a.entities.get_entity(cid).get("type", "")) in [Machines.TYPE, Grindstones.TYPE]:
				n += 1
		out.append("%d machine%s on it, %s at work" % [n, "" if n == 1 else "s", Units.power(used)])
	if str(e.get("kind", "")) == "pulley":
		if belt_other(a.entities, e) > 0:
			out.append("belted with a leather belt" if _belt_item(a.entities, e) != "rope" and _belt_item(a.entities, e) != "cordage" else "belted")
		else:
			out.append("no belt: right-click a rope onto it")
	return out


## "the mill", "3 mills", "the treadwheel" or "2 sources": what turns a network.
static func _sources_name(a: GameAuthority, net: Dictionary) -> String:
	var src: Array = net["sources"]
	var treads := 0
	for sid in src:
		if Treadwheels.is_tread(a.entities.get_entity(sid)):
			treads += 1
	if treads == 0:
		return "the mill" if src.size() == 1 else "%d mills" % src.size()
	if treads == src.size():
		return "the treadwheel" if treads == 1 else "%d treadwheels" % treads
	return "%d mills and treadwheels" % src.size()


## The item a pulley's belt is made of (rope, cordage, a leather belt).
static func _belt_item(ents: EntityManager, e: Dictionary) -> String:
	var o := ents.get_entity(int(e.get("belt", 0)))
	var holder: Dictionary = e if e.has("belt_stack") else o
	return str((holder.get("belt_stack", {}) as Dictionary).get("item", "rope"))


## What the shared dispatchers call for a shaft, gear box or pulley
## (Systems, question 1603). PowerHints.rmb answers for machines too.
static func system_hooks() -> Dictionary:
	return {
		"types": {TYPE: {
			"aabb": aabb_of,
			"interact": interact,
			"take_up": true,
			"take_step": take,
			"takes": true,
			"step": DriveParts.step,
			"use_on": _use_on,
			"hint": PowerHints.fill_drive,
			"mesh": DriveViews.mesh_for,
			"redraw": true,
		}},
		"place_item": [is_drive_item, set_down],
		"plan_item": plan_at,
		"rmb_hint": PowerHints.rmb,
		"views": [DriveViews],
	}


## Something right-clicked onto a shaft: a rope belts a pulley, a shaft (or
## a clutch) carries the run on.
static func _use_on(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String, st: Dictionary, target: Dictionary) -> Dictionary:
	var item := str(st["item"])
	if lubricant(st):
		return grease(a, pid, id, addr, st)
	if is_belt_item(item):
		return belt(a, pid, id, e, addr)   # a rope belt between two pulleys (Q1520)
	if is_drive_item(item):
		return set_down(a, pid, addr, target)   # carry a shaft run on
	return a._fail(pid, "Right-click a rope onto a pulley to belt it, or a shaft onto a shaft to carry the run on.")
