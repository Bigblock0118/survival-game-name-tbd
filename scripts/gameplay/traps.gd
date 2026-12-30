class_name Traps
extends RefCounted
## Traps (M4.1 batch 2, first draft; net and pit trap batch 4; catches decided by Block: a chance per
## game hour first, real animals walking in later). Snares and deadfalls are
## set on the ground, basket fish traps and baited gorge lines in water. Each
## game hour a set trap may catch an animal that lives there and is active
## then. E takes the catch as a carcass (it spoils from when it was caught),
## or the trap back when it is empty. Called through GameAuthority. Numbers
## in data/animals.json "traps".
##
## Entity: {"type": "trap", "kind", "pos", "stack" (the trap item),
## "kept" (stacks given back with it), "rolled_h", "catch" (species or ""),
## "caught_h", "lure" and "lure_until_h" while a scent lure works,
## "bait" and "bait_until_h" while bait is on it, "sprung" once a trap that
## springs (the deadfall) has fallen, "fell_empty" when it fell on nothing,
## "cracked" when its trigger cracked in the fall, "log" (a felled log taken
## in as its weight, put back as a log when it is taken up)}.

const SALT := 4471


static func cfg() -> Dictionary:
	return GameData.animals_cfg("traps")


static func is_trap_item(item_id: String) -> bool:
	return cfg().has(item_id)


static func kind_cfg(kind: String) -> Dictionary:
	return cfg().get(kind, {})


static func in_water(kind: String) -> bool:
	return bool(kind_cfg(kind).get("water", false))


## What the set trap is called ("deadfall" for a set deadfall trigger).
static func trap_name(kind: String) -> String:
	return str(kind_cfg(kind).get("set_name", ItemDefs.item_name(kind))).to_lower()


## Does this kind fall on its catch and need propping up again (deadfall)?
static func springs(kind: String) -> bool:
	return bool(kind_cfg(kind).get("springs", false))


static func is_sprung(e: Dictionary) -> bool:
	return bool(e.get("sprung", false))


## True when a water trap set at sea has been left dry by the ebb (question
## 2457): no catch while stranded, and it starts again once the sea covers it.
## Checks the tide at `hour` when rolling past hours (Traps.step) with a live
## climate, or the world's current tide_m when checking now (target hints,
## WalkIns, or tests in a fixed climate). Freshwater traps are never stranded.
static func stranded(a: GameAuthority, e: Dictionary, hour: float = NAN) -> bool:
	if a == null or a.world == null or not in_water(str(e.get("kind", ""))):
		return false
	var w: VoxelWorld = a.world
	var pos: Vector3 = e["pos"]
	if not Sea.at(w, floori(pos.x), floori(pos.z)):
		return false
	var mx: int = floori(pos.x * 2.0)
	var mz: int = floori(pos.z * 2.0)
	var bed: float = w.ground_height_at(pos.x, pos.z, pos.y + 1.0)
	var my: int = floori((bed + 0.1) * 2.0)
	if w.get_micro(mx, my, mz) != VoxelDefs.WATER:
		return true
	if is_nan(hour) or Climate.is_fixed():
		return not Sea.water_left(w, mx, my, mz)
	var top: int = my
	var fall: int = ceili(float(GameData.climate("tides").get("spring_range_m", 2.0)) * 2.0)
	while top - my < fall and w.get_micro(mx, top + 1, mz) == VoxelDefs.WATER:
		top += 1
	if top - my >= fall:
		return false
	return (my + 0.5) * 0.5 >= (top + 1) * 0.5 + Sea.tide_m(hour)


## Right click a trap item onto the ground (land traps) or onto water.
static func set_trap(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "")
	var kind: String = st["item"]
	var kc := kind_cfg(kind)
	var nm := trap_name(kind)
	var pos: Vector3
	var aimed_log := {}
	if target.get("kind", "") == "entity" and takes_log(kind):
		# Right-clicked onto a felled log: set it on the ground beside the log's
		# nearest point, the log to be propped on it (Block, question 801).
		aimed_log = a.entities.get_entity(int(target["id"]))
		if str(aimed_log.get("type", "")) != "log":
			return a._fail(pid, "Set the %s on top of the ground." % nm)
		pos = spot_by_log(a, pid, aimed_log)
		if a.world.get_micro(floori(pos.x / VoxelDefs.MICRO_SIZE), floori(pos.y / VoxelDefs.MICRO_SIZE), floori(pos.z / VoxelDefs.MICRO_SIZE)) != VoxelDefs.AIR:
			return a._fail(pid, "No room beside the log.")
	elif in_water(kind):
		if target.get("kind", "") != "water":
			return a._fail(pid, "Set the %s in water (right-click the water's surface)." % nm)
		var tp: Vector3 = target["position"]
		if Ice.frozen_at(a.world, floori(tp.x), floori(tp.z), a.clock.hours):
			return a._fail(pid, "The water is frozen over: the %s can't go in until it thaws." % nm)
		var spot = Animals.water_spot(a, tp.x, tp.z, float(Animals.cfg("spawn")["min_water_depth_m"]))
		if spot == null:
			return a._fail(pid, "The water is too shallow here for the %s." % nm)
		pos = spot
	else:
		if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
			return a._fail(pid, "Set the %s on top of the ground." % nm if not bool(kc.get("pit", false)) else "Lay the %s over the floor of a pit you've dug." % nm)
		var mc: Vector3i = target["micro"]
		var c := GameAuthority.micro_center(mc)
		pos = Vector3(c.x, (mc.y + 1) * VoxelDefs.MICRO_SIZE, c.z)
		if a.world.get_micro(mc.x, mc.y + 1, mc.z) != VoxelDefs.AIR:
			return a._fail(pid, "No room on top.")
		if bool(kc.get("pit", false)):
			var why := pit_refuse(a, mc, float(kc.get("depth_m", 1.5)))
			if why != "":
				return a._fail(pid, why)
			# The cover lies at the rim, hiding the pit below it.
			pos.y += float(kc.get("depth_m", 1.5))
	if not a._in_reach(pid, pos):
		return a._fail(pid, "Too far away.")
	for _t in a.entities.near(pos, 1.0, "trap"):
		return a._fail(pid, "There's a trap set here already.")
	if not Storage.at(a, pos).is_empty():
		return a._fail(pid, "There's storage there.")
	# What it needs: bait used up, or a stone kept with it (or a felled log
	# beside it, for a trap that takes one).
	var kept := []
	var used := ""
	var lg := aimed_log if not aimed_log.is_empty() else log_near(a, kind, pos)
	var log_why := log_refuse(kind, lg)
	if not aimed_log.is_empty() and log_why != "":
		return a._fail(pid, log_why)
	for k in ["bait", "keeps"]:
		var need: Array = kc.get(k, [])
		if need.is_empty() or (k == "keeps" and not lg.is_empty() and log_why == ""):
			continue
		var found := ""
		for iid in need:
			if a.count_item(pid, str(iid)) > 0:
				found = str(iid)
				break
		if found == "":
			var names := PackedStringArray()
			for iid in need:
				names.append(ItemDefs.item_name(str(iid)).to_lower())
			if k == "keeps" and log_why != "":
				return a._fail(pid, log_why + "  Or carry a heavy stone: %s." % " or ".join(names))
			return a._fail(pid, "The %s needs %s: %s.%s" % [nm, "bait" if k == "bait" else "a heavy stone", " or ".join(names),
				"  Or set it right beside a felled log." if k == "keeps" and takes_log(kind) else ""])
		var from := ""
		for ad in Inventory.addresses(inv):
			var s2 = Inventory.get_slot(inv, ad)
			if s2 != null and s2["item"] == found:
				from = ad
				break
		var one := Inventory.remove(inv, from, 1)
		if k == "keeps":
			kept.append(one)
		else:
			used = found
	addr = ""
	for ad in Inventory.addresses(inv):
		var s3 = Inventory.get_slot(inv, ad)
		if s3 != null and s3["item"] == kind:
			addr = ad
			break
	var trap := Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	var te := {"type": "trap", "kind": kind, "pos": pos, "stack": trap, "kept": kept, "by": pid,
		"rolled_h": a.clock.hours, "catch": "", "caught_h": -1.0}
	if not lg.is_empty() and log_why == "":
		te["log"] = take_log(a, lg)
	var id := a.entities.add(te, true)
	var how := "  It may catch something within a few game hours; check it with E."
	if used != "":
		how = "  Baited with %s.%s" % [ItemDefs.item_name(used).to_lower(), how]
	if not kept.is_empty():
		how = "  You prop the %s up on it.%s" % [ItemDefs.item_name(kept[0]["item"]).to_lower(), how]
	elif te.has("log"):
		how = "  You lift the end of the %s log (%s) and prop it on the trigger.%s" % [
			log_name(te["log"]).to_lower(), Units.mass(Haulers.log_kg(te["log"])), how]
	if not (kc.get("baits", {}) as Dictionary).is_empty():
		how += "  " + str(kc.get("bait_hint", "Right-click food onto it to bait it."))
	a.feedback.emit(pid, "You set the %s.%s" % [nm, how])
	return {"ok": true, "action": "set_trap", "id": id, "position": pos}


## Why a pit cover can't go over the floor cell `mc` ("" = it can): the
## pit must be open for depth_m above its floor, with ground standing at
## least that high a block away on all four sides (a narrow, deep hole).
static func pit_refuse(a: GameAuthority, mc: Vector3i, depth: float) -> String:
	var floor_y := (mc.y + 1) * VoxelDefs.MICRO_SIZE
	var cells := int(ceil(depth / VoxelDefs.MICRO_SIZE))
	for k in range(1, cells + 1):
		if a.world.get_micro(mc.x, mc.y + k, mc.z) != VoxelDefs.AIR:
			return "The pit must be open to the sky above its floor."
	var c := GameAuthority.micro_center(mc)
	for off in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var o: Vector2 = off
		var gy := a.world.ground_height_at(c.x + o.x, c.z + o.y, floor_y + depth + 2.0)
		if gy < floor_y + depth - 0.01:
			return "Dig the pit deeper and narrower first: at least %s deep and no more than a block across." % Units.length(depth)
	return ""


## Does this species live where the trap is set?
static func lives_here(a: GameAuthority, species: String, pos: Vector3) -> bool:
	var hab: String = Animals.spec(species)["habitat"]
	if hab == "water":
		return Animals.in_waters(a, species, pos.x, pos.z)   # sea kinds in a trap set at sea only
	var biome: Variant = Animals.spec(species).get("biome", "")
	if str(biome) != "" and not Animals.in_biome(biome, Wind.biome_at(a.world, pos.x, pos.z)):
		return false   # the aurochs falls into pits in its wildwood only, the mountain hare into snares in the north
	if hab == "any":
		return true
	var trees := a.entities.near(pos, 6.0, "tree").size()
	if hab == "open":
		return trees == 0
	if hab == "forest":
		return trees >= 2
	if hab == "shore":
		return Animals.water_m(a, pos.x, pos.z) <= float(Animals.cfg("spawn").get("shore_m", 4.0))
	if hab == "hills":
		return Animals.on_hills(a, pos.x, pos.z)
	return true


## Roll each whole game hour since the last roll. Called with curing.
static func step(a: GameAuthority, id: int, e: Dictionary) -> bool:
	if str(e["catch"]) != "" or is_sprung(e):
		e["rolled_h"] = a.clock.hours
		return Raiders.rob_trap(a, id, e)
	var changed := false
	var catch: Dictionary = kind_cfg(e["kind"]).get("catch", {})
	if bool(kind_cfg(e["kind"]).get("pit", false)) and a.clock.hours - float(e["rolled_h"]) >= 1.0:
		catch = driven_catch(catch, drive_arms(a, e["pos"]))
	elif a.clock.hours - float(e["rolled_h"]) >= 1.0:
		catch = weir_catch(e["kind"], catch, weir_arms(a, e["pos"]))
	var tidal := 0
	if in_water(e["kind"]) and a.clock.hours - float(e["rolled_h"]) >= 1.0:
		tidal = TidalWeirs.arms(a, str(e["kind"]), e["pos"])   # a stone tidal weir on the sea flats
	while a.clock.hours - float(e["rolled_h"]) >= 1.0:
		e["rolled_h"] = float(e["rolled_h"]) + 1.0
		var hour := int(floor(float(e["rolled_h"])))
		if in_water(e["kind"]) and stranded(a, e, float(e["rolled_h"])):
			continue   # ebb left it dry: no catch this hour (question 2457)
		if in_water(e["kind"]) and Ice.trap_frozen(a, e, float(e["rolled_h"])):
			continue   # frozen in: no catch this hour (question 126)
		var k := 0
		var odds := WildStocks.scaled_odds(a, odds_now(e, TidalWeirs.catch_at(catch, tidal, float(e["rolled_h"]))), e["pos"])   # fished or trapped out (question 2210)
		for sp in odds:
			k += 1
			if not Animals.active(sp, fmod(float(hour), 24.0)) or not lives_here(a, sp, e["pos"]):
				continue
			if WorldGenerator.hash3(id, hour, k, SALT) < float(odds[sp]) * FishRuns.mult(sp, float(e["rolled_h"]), "trap_mult"):   # the eels' autumn run
				caught(e, sp, float(e["rolled_h"]))
				changed = true
				break
		if not changed and in_water(e["kind"]):
			var kept_sp := FishPonds.trap_roll(a, id, e, hour)   # one of the fish kept in this pond
			if kept_sp != "":
				caught(e, kept_sp, float(e["rolled_h"]))
				e["pond"] = true
				changed = true
		if not changed and springs(str(e["kind"])) \
				and WorldGenerator.hash3(id, hour, 101, SALT) < float(kind_cfg(e["kind"]).get("false_spring_h", 0.0)) * trigger_mult(e):
			# It fell with nothing under it (wind, a mouse, a thief at the bait;
			# Block, question 800).
			_fall(e, float(e["rolled_h"]), true)
			changed = true
		if changed:
			break
	return changed


# --- drive fences (M4.1 leftovers, decided by Block 2026-12-17) ---------------

## How many fence arms meet at the pit at `pos` (the cover sits at the
## rim): pieces within radius_m are grouped by their direction from the pit
## (neighbours within arm_spread_deg join one arm); arms of per_arm pieces
## or more count. Returns 2 when two of them lie 30-150 degrees apart (a
## funnel), else 1 if any arm counts, else 0.
static func drive_arms(a: GameAuthority, pos: Vector3) -> int:
	return arms_of(a, pos, "drive_fence", GameData.animals_cfg("drive_fences"))


## Arms of `type_name` pieces meeting at `pos` (see drive_arms), with
## radius_m, per_arm and arm_spread_deg from `dc`.
static func arms_of(a: GameAuthority, pos: Vector3, type_name: String, dc: Dictionary) -> int:
	var r := float(dc.get("radius_m", 10.0))
	var ri := int(ceil(r))
	var c := Vector3i(floori(pos.x), floori(pos.y), floori(pos.z))
	var angs: Array[float] = []
	for x in range(c.x - ri, c.x + ri + 1):
		for z in range(c.z - ri, c.z + ri + 1):
			var off := Vector2(x + 0.5 - pos.x, z + 0.5 - pos.z)
			if off.length() > r or off.length() < 0.5:
				continue
			for y in range(c.y - 2, c.y + 2):
				var s := a.world.get_block(x, y, z)
				if VoxelDefs.is_shape(s) and BlockRegistry.type_name(s) == type_name:
					angs.append(rad_to_deg(atan2(off.y, off.x)))
					break
	return arms_from(angs, dc)


## Arms from the directions (degrees) of the pieces round a trap: groups of
## at least per_arm within arm_spread_deg of each other; 2 when two arms
## meet in a V (30 to 150 degrees apart). Shared with TidalWeirs.
static func arms_from(angs: Array[float], dc: Dictionary) -> int:
	if angs.is_empty():
		return 0
	angs.sort()
	var spread := float(dc.get("arm_spread_deg", 20.0))
	var per := int(dc.get("per_arm", 3))
	# Group sorted directions into arms, joining across -180/180.
	var groups: Array = [[angs[0]]]
	for i in range(1, angs.size()):
		if angs[i] - angs[i - 1] <= spread:
			(groups[-1] as Array).append(angs[i])
		else:
			groups.append([angs[i]])
	if groups.size() > 1 and angs[0] + 360.0 - angs[-1] <= spread:
		var last: Array = groups.pop_back()
		for v in last:
			(groups[0] as Array).append(float(v) - 360.0)
	var arms: Array[float] = []
	for g in groups:
		if (g as Array).size() >= per:
			var sum := 0.0
			for v in g:
				sum += float(v)
			arms.append(sum / float((g as Array).size()))
	for i in arms.size():
		for j in range(i + 1, arms.size()):
			var d := fposmod(arms[j] - arms[i], 360.0)
			d = minf(d, 360.0 - d)
			if d >= 30.0 and d <= 150.0:
				return 2
	return 1 if not arms.is_empty() else 0


## A pit's catch chances with its drive fences: two arms meeting at it
## raise the species they turn by pit_mult, and goats, sheep and aurochs ("only_driven",
## Block's question 421) are caught only then.
static func driven_catch(catch: Dictionary, arms: int) -> Dictionary:
	var dc: Dictionary = GameData.animals_cfg("drive_fences")
	if arms < 2:
		var only: Array = dc.get("only_driven", [])
		if only.is_empty():
			return catch
		var plain := catch.duplicate()
		for sp in only:
			plain.erase(sp)
		return plain
	var out := catch.duplicate()
	for sp in dc.get("turns", []):
		if out.has(sp):
			out[sp] = float(out[sp]) * float(dc.get("pit_mult", 4.0))
	return out


# --- wattle fish weirs (M5 leftovers, first draft) ----------------------------

## How many weir arms lead to the fish trap at `pos`: pen hurdles driven into
## the bed around it, grouped like drive fences (data/animals.json "weirs"),
## and only where the water runs (a current within flow_m of the trap). A
## weir leads fish swimming with or against the current along its wattle
## into the basket at its mouth.
static func weir_arms(a: GameAuthority, pos: Vector3) -> int:
	var wc: Dictionary = GameData.animals_cfg("weirs")
	if not running_water(a, pos, float(wc.get("flow_m", 2.0)), float(wc.get("min_flow", 0.05))):
		return 0
	return arms_of(a, pos, str(wc.get("piece", "pen_hurdle")), wc)


## Is there a current at least min_flow within r metres of pos?
static func running_water(a: GameAuthority, pos: Vector3, r: float, min_flow: float) -> bool:
	var w := a.world
	if not w.has_column_data():
		return false
	var ri := int(ceil(r))
	var cx := floori(pos.x)
	var cz := floori(pos.z)
	for x in range(cx - ri, cx + ri + 1):
		for z in range(cz - ri, cz + ri + 1):
			if w.flow_at(x, z).length() >= min_flow:
				return true
	return false


## A water trap's catch chances with its weir: one arm multiplies them by
## mult[0], two arms meeting in a V by mult[1] (only the kinds in "traps").
static func weir_catch(kind: String, catch: Dictionary, arms: int) -> Dictionary:
	var wc: Dictionary = GameData.animals_cfg("weirs")
	if arms <= 0 or not (wc.get("traps", []) as Array).has(kind):
		return catch
	var mults: Array = wc.get("mult", [1.5, 2.5])
	var m := float(mults[mini(arms, mults.size()) - 1])
	var out := catch.duplicate()
	for sp in out:
		out[sp] = float(out[sp]) * m
	return out


## The trap takes `species` at game hour `h`: a trap that springs falls on
## it, and the bait is eaten. Also used by an animal walking in (WalkIns).
static func caught(e: Dictionary, species: String, h: float) -> void:
	e["catch"] = species
	e["caught_h"] = h
	e.erase("thief_h")
	e.erase("stolen")
	if springs(str(e["kind"])):
		_fall(e, h, false)
	e.erase("bait")
	e.erase("bait_until_h")


## A trap that springs falls at game hour h, on a catch or on nothing; its
## trigger's notches may crack (Block, question 802), less often the better
## it was made.
static func _fall(e: Dictionary, h: float, empty: bool) -> void:
	e["sprung"] = true
	e["fell_empty"] = empty
	e.erase("bait")
	e.erase("bait_until_h")
	var kc := kind_cfg(str(e["kind"]))
	if WorldGenerator.hash3(int(e.get("id", 0)), int(floor(h)), 102, SALT) < float(kc.get("crack_chance", 0.0)) * trigger_mult(e):
		e["cracked"] = true


## How much more often a poorly made trigger falls empty or cracks:
## quality_ref / its quality, clamped to quality_mult [least, most].
static func trigger_mult(e: Dictionary) -> float:
	var kc := kind_cfg(str(e["kind"]))
	var q := float((e.get("stack", {}) as Dictionary).get("q", -1.0))
	if q < 0.0:
		return 1.0
	var lim: Array = kc.get("quality_mult", [1.0, 1.0])
	return clampf(float(kc.get("quality_ref", 50.0)) / maxf(q, 1.0), float(lim[0]), float(lim[1]))


## The catch chances this hour (at rolled_h): the kind's own, less the
## species its weight is too light for, then bait, then a scent lure.
static func odds_now(e: Dictionary, catch: Dictionary) -> Dictionary:
	return lured_catch(e, baited_catch(e, weighted_catch(e, catch)))


# --- the deadfall: its weight and bait (finished 2026-12-19, Block chose the full version) ---

## The weight propped on the trap (the kept stones), in kg.
static func weight_kg(e: Dictionary) -> float:
	var kg := 0.0
	for k in e.get("kept", []):
		kg += Inventory.stack_weight(k)
	if e.has("log"):
		kg += Haulers.log_kg(e["log"])
	return kg


# --- a felled log as the weight (Block, question 801) ---------------------------

static func takes_log(kind: String) -> bool:
	return float(kind_cfg(kind).get("log_m", 0.0)) > 0.0


## The felled log lying within log_m of a deadfall set at pos, or {}.
static func log_near(a: GameAuthority, kind: String, pos: Vector3) -> Dictionary:
	var r := float(kind_cfg(kind).get("log_m", 0.0))
	if r <= 0.0:
		return {}
	var best := {}
	var best_d := r
	for le in a.entities.near(pos, r + float(kind_cfg(kind).get("log_max_m", 3.0)) + 1.0, "log"):
		var dd := TreeLogic.log_closest(le, pos).distance_to(pos)
		if dd <= best_d:
			best_d = dd
			best = le
	return best


## Why this log can't be propped on a deadfall ("" = it can, or no log).
static func log_refuse(kind: String, lg: Dictionary) -> String:
	if lg.is_empty():
		return ""
	var max_m := float(kind_cfg(kind).get("log_max_m", 3.0))
	if float(lg.get("length", 0.0)) > max_m + 0.001:
		return "That log is too long to lift onto a trigger: cut it down to %s or less first." % Units.length(max_m, 1)
	return ""


## Where a deadfall right-clicked onto a log goes: on the ground beside the
## point of the log nearest the player.
static func spot_by_log(a: GameAuthority, pid: int, lg: Dictionary) -> Vector3:
	var me := a._eye(pid) - Vector3(0, GameAuthority.EYE_HEIGHT, 0)
	var p := TreeLogic.log_closest(lg, me)
	var side := Vector3(me.x - p.x, 0, me.z - p.z)
	if side.length() < 0.01:
		side = (lg["dir"] as Vector3).cross(Vector3.UP)
	p += side.normalized() * (float(lg.get("radius", 0.2)) + 0.25)
	p.y = a.world.ground_height_at(p.x, p.z, p.y + 2.0)
	return p


## Take the log entity into the trap: kept whole, with where it lay.
static func take_log(a: GameAuthority, lg: Dictionary) -> Dictionary:
	var out := lg.duplicate(true)
	out.erase("id")
	a.entities.remove(int(lg["id"]))
	return out


## Lay the trap's log back in the world where it lay before.
static func _put_log_back(a: GameAuthority, e: Dictionary) -> void:
	if not e.has("log"):
		return
	var lg: Dictionary = (e["log"] as Dictionary).duplicate(true)
	lg["type"] = "log"
	a.entities.add(lg, false)
	e.erase("log")


static func log_name(lg: Dictionary) -> String:
	var sp := str(lg.get("species", ""))
	return str(TreeLogic.SPECIES[sp]["name"]) if TreeLogic.SPECIES.has(sp) else "Felled"


## Species in heavy_species are only killed under a stone of heavy_kg or
## more (a fox under a sandstone slab, not a lump of rubble).
static func weighted_catch(e: Dictionary, catch: Dictionary) -> Dictionary:
	var kc := kind_cfg(str(e["kind"]))
	var heavy: Array = kc.get("heavy_species", [])
	if heavy.is_empty() or weight_kg(e) >= float(kc.get("heavy_kg", 0.0)):
		return catch
	var out := catch.duplicate()
	for sp in heavy:
		out.erase(sp)
	return out


## The bait group an item belongs to on this kind of trap ("" if none).
static func bait_group(kind: String, item_id: String) -> String:
	var bgs: Dictionary = kind_cfg(kind).get("baits", {})
	for g in bgs:
		if (bgs[g].get("items", []) as Array).has(item_id):
			return str(g)
	return ""


## The species a bait group draws: its "draws", or with "draws_all" every
## species the trap catches (chum draws every fish to a basket trap or net).
static func bait_draws(kind: String, group: String) -> Array:
	var g: Dictionary = kind_cfg(kind).get("baits", {}).get(group, {})
	if bool(g.get("draws_all", false)):
		return (kind_cfg(kind).get("catch", {}) as Dictionary).keys()
	return g.get("draws", [])


static func takes_bait(kind: String, item_id: String) -> bool:
	return bait_group(kind, item_id) != ""


## Is `item` right-clicked at `target` bait for the set trap aimed at?
## (RightClick: then food goes on the bait stick rather than being eaten.)
static func wants_bait(a: GameAuthority, item: String, target: Dictionary) -> bool:
	if target.get("kind", "") != "entity":
		return false
	var e := a.entities.get_entity(int(target["id"]))
	return str(e.get("type", "")) == "trap" and takes_bait(str(e.get("kind", "")), item)


## A trap with 'baits': species the bait draws are caught at the full
## chance times bait_mult (1 unless set: chum in a basket fish trap or net),
## others (and all of them unbaited or with stale bait) at unbaited_mult.
static func baited_catch(e: Dictionary, catch: Dictionary) -> Dictionary:
	var kc := kind_cfg(str(e["kind"]))
	var bgs: Dictionary = kc.get("baits", {})
	if bgs.is_empty():
		return catch
	var draws: Array = []
	var bait := str(e.get("bait", ""))
	if bait != "" and float(e["rolled_h"]) <= float(e.get("bait_until_h", -1.0)):
		draws = bait_draws(str(e["kind"]), bait_group(str(e["kind"]), bait))
	var m := float(kc.get("unbaited_mult", 1.0))
	var bm := float(kc.get("bait_mult", 1.0))   # chum in a basket trap or net: drawn fish come more often
	var out := catch.duplicate()
	for sp in out:
		out[sp] = float(out[sp]) * (bm if draws.has(sp) else m)
	return out


## Right-click a bait item onto a set trap that takes bait (the deadfall's
## bait stick): one is used, fresh for bait_hours game hours.
static func bait(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null or not takes_bait(str(e["kind"]), st["item"]):
		return a._fail(pid, "")
	var nm := trap_name(str(e["kind"]))
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	if str(e["catch"]) != "":
		return a._fail(pid, "Take the catch out of the %s first (E)." % nm)
	if is_sprung(e):
		return a._fail(pid, "The %s has fallen: prop it up again first (E)." % nm)
	var item: String = st["item"]
	Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	var kc := kind_cfg(str(e["kind"]))
	var fresh := str(e.get("bait", "")) != "" and a.clock.hours <= float(e.get("bait_until_h", -1.0))
	e["bait"] = item
	e["bait_until_h"] = a.clock.hours + float(kc.get("bait_hours", 48.0))
	a.entities.changed(id)
	var draws: Array = bait_draws(str(e["kind"]), bait_group(str(e["kind"]), item))
	var who := PackedStringArray()
	for sp in draws:
		if weighted_catch(e, {sp: 1.0}).has(sp):
			who.append(Animals.name_of({"species": sp}).to_lower() + "s")
	var into := str(kc.get("bait_into", "%s's bait stick"))   # where the bait goes ("%s" = the trap's name)
	var msg := "You %s the %s with %s" % ["re-bait" if fresh else "bait", into % nm, ItemDefs.item_name(item).to_lower()]
	var bh := float(kc.get("bait_hours", 48.0))
	var for_how := ("about %d game days" % int(round(bh / 24.0))) if bh >= 36.0 else ("about %d game hours" % int(round(bh)))
	msg += (": it draws %s for %s." % [" and ".join(who), for_how]) if not who.is_empty() else "."
	if (kc.get("heavy_species", []) as Array).size() > 0 and weight_kg(e) < float(kc.get("heavy_kg", 0.0)):
		msg += "  Its stone is too light to kill a fox: a heavier one (a %s) would." % ItemDefs.item_name("sandstone_slab").to_lower()
	a.feedback.emit(pid, msg)
	return {"ok": true, "action": "bait_trap", "id": id}


# --- scent lures (M4.1 leftovers, decided by Block 2026-12-17) -------------------

static func lure_cfg(item_id: String) -> Dictionary:
	return (GameData.animals_cfg("lures") as Dictionary).get(item_id, {})


static func is_lure(item_id: String) -> bool:
	return not lure_cfg(item_id).is_empty()


## The catch chances while a lure works (from rolled_h): mult raises
## species already caught there, adds brings in new ones.
static func lured_catch(e: Dictionary, catch: Dictionary) -> Dictionary:
	var lc := lure_cfg(str(e.get("lure", "")))
	if lc.is_empty() or float(e["rolled_h"]) > float(e.get("lure_until_h", -1.0)):
		return catch
	var out := catch.duplicate()
	var mult: Dictionary = lc.get("mult", {})
	for sp in out:
		out[sp] = float(out[sp]) * float(mult.get(sp, 1.0))
	var adds: Dictionary = lc.get("adds", {})
	for sp in adds:
		if not out.has(sp):
			out[sp] = float(adds[sp])
	return out


## Right-click a lure onto a set land trap: it draws animals for a few days.
static func lure(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null or not is_lure(st["item"]):
		return a._fail(pid, "")
	var lc := lure_cfg(st["item"])
	var nm := trap_name(str(e["kind"]))
	if not (lc.get("traps", []) as Array).has(e["kind"]):
		return a._fail(pid, "%s works on a snare or deadfall on land, not on the %s." % [ItemDefs.item_name(st["item"]), nm])
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	e["lure"] = st["item"]
	e["lure_until_h"] = a.clock.hours + float(lc.get("hours", 72.0))
	a.entities.changed(id)
	a.feedback.emit(pid, "You smear the %s on the %s: its scent draws foxes, wolves and beavers for about %d game days." % [
		ItemDefs.item_name(st["item"]).to_lower().get_slice(" (", 0), nm, int(round(float(lc.get("hours", 72.0)) / 24.0))])
	return {"ok": true, "action": "lure", "id": id}


## How many animals this catch brings (the kind's 'count' range, fixed by
## the trap id and the hour it caught).
static func catch_count(id: int, e: Dictionary) -> int:
	var cr: Array = kind_cfg(e["kind"]).get("count", [1, 1])
	var lo := int(cr[0])
	var hi := int(cr[1])
	return lo + mini(hi - lo, int(WorldGenerator.hash3(id, int(e["caught_h"]), 13, SALT) * float(hi - lo + 1)))


## Chance a snare's cord snaps on a catch, by its material.
static func break_chance(e: Dictionary) -> float:
	var bc: Dictionary = kind_cfg(e["kind"]).get("break_chance", {})
	if bc.is_empty():
		return 0.0
	var parts: Array = (e["stack"] as Dictionary).get("state", {}).get("parts", [])
	var mat: String = parts[0]["material"] if not parts.is_empty() else "default"
	return float(bc.get(mat, bc.get("default", 0.0))) * Cords.break_mult(e["stack"])   # twine snaps half as often (question 1491)


## E on a trap: take the catch (left as a carcass by it), or take it up.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var nm := trap_name(str(e["kind"]))
	if str(e["catch"]) != "" and bool(kind_cfg(e["kind"]).get("live", false)):
		# A live trap (box trap): the animal comes out alive (Husbandry).
		var lsp: String = e["catch"]
		var young := (kind_cfg(e["kind"]).get("live_young", []) as Array).has(lsp)
		var got := Husbandry.take_live(a, pid, lsp, young)
		if not bool(got.get("ok", false)):
			return a._fail(pid, str(got.get("reason", "")))
		e["catch"] = ""
		e["rolled_h"] = a.clock.hours
		a.entities.changed(id)
		WildStocks.take(a, lsp, e["pos"], 1, young, pid)
		Ownership.tell_owner(a, e, pid, "took the live %s out of your %s." % [ItemDefs.item_name(got["item"]).to_lower(), nm])
		a.feedback.emit(pid, "The %s holds a %s, alive. Let it out in a pen (right-click the ground inside it).  It's set again." % [nm, ItemDefs.item_name(got["item"]).to_lower()])
		return {"ok": true, "action": "take_live", "species": lsp, "item": got["item"]}
	if str(e["catch"]) != "" and Herding.pit_live(str(e["catch"])):
		return Herding.haul_out(a, pid, id, e)   # a driven goat or sheep, alive
	if str(e["catch"]) != "":
		var alive := FishPonds.take_alive(a, pid, id, e)   # carrying water: the fish comes out alive (fish ponds)
		if not alive.is_empty():
			return alive
	if str(e["catch"]) != "":
		var sp: String = e["catch"]
		var cpos: Vector3 = e["pos"]
		if in_water(e["kind"]):
			cpos = a._eye(pid) - Vector3(0, GameAuthority.EYE_HEIGHT, 0)
		# A net brings in several at once ('count').
		var n := catch_count(id, e)
		var cids := []
		for i in n:
			var beast := Animals.make(sp, cpos + Vector3(0.3 * i, 0, 0))
			Animals.winter_coat(a, beast)
			var c := Butchery.make(beast)
			Butchery.spoil(a, c, a.clock.hours - float(e["caught_h"]))
			cids.append(a.entities.add(c, true))
		e["catch"] = ""
		e["rolled_h"] = a.clock.hours
		WildStocks.take(a, sp, e["pos"], n)
		var res := {"ok": true, "action": "take_catch", "species": sp, "carcass": cids[0], "carcasses": cids}
		var msg := "The %s caught a %s. Butcher it with a sharp edge." % [nm, Animals.name_of({"species": sp}).to_lower()]
		if n > 1:
			msg = "The %s caught %d %s. Butcher them with a sharp edge." % [nm, n, Animals.name_of({"species": sp}).to_lower()]
		if WorldGenerator.hash3(id, int(e["caught_h"]), 9, SALT) < break_chance(e):
			res["broke"] = true
			msg += "  The cord snapped: the snare is spent."
			_give_back(a, pid, e, false)
			a.entities.remove(id)
		elif is_sprung(e) and bool(e.get("cracked", false)):
			res["spent"] = true
			msg += "  The trigger's notches cracked when it fell: it's spent.%s" % ("  You take back the stone." if not (e.get("kept", []) as Array).is_empty() else "")
			_give_back(a, pid, e, false)
			a.entities.remove(id)
		elif is_sprung(e):
			msg += "  The %s is down: press E to prop it up again, then bait it." % ("log" if e.has("log") else "stone")
			a.entities.changed(id)
		elif bool(kind_cfg(e["kind"]).get("single_use_bait", false)):
			msg += "  The bait is gone: take it up and set it again with fresh bait."
			a.entities.changed(id)
		else:
			msg += "  It's set again."
			a.entities.changed(id)
		a.feedback.emit(pid, msg)
		var thin := WildStocks.band_text(WildStocks.group_of(sp), WildStocks.level_for(a, sp, e["pos"]))
		if thin != "":
			a.feedback.emit(pid, thin)   # a place trapped or fished hard (question 2210)
		Ownership.tell_owner(a, e, pid, "emptied your %s: %s." % [nm, Animals.name_of({"species": sp}).to_lower() if n == 1 else "%d %s" % [n, Animals.name_of({"species": sp}).to_lower()]])
		return res
	if is_sprung(e):
		# A fallen deadfall: lift the stone and set the trigger under it again.
		if not a._in_reach(pid, e["pos"]):
			return a._fail(pid, "Too far away.")
		var empty_note := "It fell with nothing under it, and the bait is gone.  " if bool(e.get("fell_empty", false)) else ""
		if bool(e.get("cracked", false)):
			_give_back(a, pid, e, false)
			a.entities.remove(id)
			a.feedback.emit(pid, "%sThe trigger's notches cracked when it fell: it's spent.%s" % [empty_note,
				"  You take back the stone." if not (e.get("kept", []) as Array).is_empty() else ""])
			Ownership.tell_owner(a, e, pid, "found your %s fallen with its trigger cracked." % nm)
			return {"ok": true, "action": "trap_spent", "id": id}
		e["sprung"] = false
		e.erase("fell_empty")
		e.erase("stolen")
		e["rolled_h"] = a.clock.hours
		a.entities.changed(id)
		a.feedback.emit(pid, "%sYou lift the %s and prop it on the trigger again.%s  E again takes it up." % [empty_note, "log" if e.has("log") else "stone",
			"  Right-click food onto it to bait it." if not (kind_cfg(e["kind"]).get("baits", {}) as Dictionary).is_empty() else ""])
		return {"ok": true, "action": "reset_trap", "id": id}
	var worn := Ice.trap_wear(e)
	if not _give_back(a, pid, e, true):
		return a._fail(pid, a._room_for(pid, e["kind"]))
	a.entities.remove(id)
	a.feedback.emit(pid, "You take up the %s.%s" % [nm, "  The ice has worn it." if worn > 0.0 else ""])
	Ownership.tell_owner(a, e, pid, "took up your %s and kept it." % nm)
	return {"ok": true, "action": "take_trap"}


## Give back the trap (unless spent) and what was kept with it.
static func _give_back(a: GameAuthority, pid: int, e: Dictionary, with_trap: bool) -> bool:
	if with_trap:
		if a.give_stack(pid, (e["stack"] as Dictionary).duplicate(true)) <= 0:
			return false
	for k in e.get("kept", []):
		if a.give_stack(pid, (k as Dictionary).duplicate(true)) <= 0:
			a._spawn_item(k, e["pos"])
	_put_log_back(a, e)
	return true


static func describe(e: Dictionary) -> String:
	var t := "%s, %s" % [trap_name(str(e["kind"])).capitalize(), "fallen" if is_sprung(e) else "set"]
	var kept: Array = e.get("kept", [])
	if not kept.is_empty():
		t += " under a %s" % ItemDefs.item_name(str((kept[0] as Dictionary)["item"])).to_lower()
	elif e.has("log"):
		t += " under a %s log" % log_name(e["log"]).to_lower()
	if is_sprung(e) and bool(e.get("fell_empty", false)):
		t += ", on nothing"
	if bool(e.get("cracked", false)):
		t += ", its trigger cracked"
	if str(e.get("bait", "")) != "":
		t += ", baited with %s" % ItemDefs.item_name(str(e["bait"])).to_lower()
	if float(e.get("iced_h", 0.0)) > 0.0:
		t += ", worn by ice"
	if str(e["catch"]) == "":
		t += Raiders.robbed(e)
	if str(e["catch"]) != "":
		var herd_pit := bool(kind_cfg(e["kind"]).get("pit", false)) and Herding.pit_live(str(e["catch"]))
		var held := Herding.pit_count(int(e.get("id", 0)), e) if herd_pit else 1
		if held > 1:
			t += ": caught %d %s" % [held, Herding.plural(Animals.name_of({"species": e["catch"]}).to_lower())]   # a driven pair (Q1324)
		else:
			t += ": caught a %s" % Animals.name_of({"species": e["catch"]}).to_lower()
		if bool(kind_cfg(e["kind"]).get("live", false)) or herd_pit:
			t += ", alive"
	return t


# --- right click (RmbTable) ----------------------------------------------


static func rmb_lure() -> RmbRow:
	return RmbRow.make("trap.lure",
		func(c: RmbClick) -> bool: return Traps.is_lure(c.item),
		func(c: RmbClick) -> Dictionary: return Traps.lure(c.a, c.pid, c.id, c.e, c.addr)).at("trap").sent_when(func(c: RmbClick) -> bool: return c.type == "trap" and Traps.is_lure(c.item))


static func rmb_bait() -> RmbRow:
	return RmbRow.make("trap.bait",
		func(c: RmbClick) -> bool: return Traps.takes_bait(str(c.e.get("kind", "")), c.item),
		func(c: RmbClick) -> Dictionary: return Traps.bait(c.a, c.pid, c.id, c.e, c.addr)).at("trap").sent_when(func(c: RmbClick) -> bool: return c.type == "trap" and Traps.wants_bait(c.a, c.item, c.target))


static func rmb_deadfall() -> RmbRow:
	# A felled log as the deadfall's weight (question 801).
	return RmbRow.make("trap.deadfall",
		func(c: RmbClick) -> bool: return Traps.is_trap_item(c.item) and Traps.takes_log(c.item),
		func(c: RmbClick) -> Dictionary: return Traps.set_trap(c.a, c.pid, c.addr, c.target)).at("log")


static func rmb_set() -> RmbRow:
	return RmbRow.make("trap.set",
		func(c: RmbClick) -> bool: return Traps.is_trap_item(c.item),
		func(c: RmbClick) -> Dictionary: return Traps.set_trap(c.a, c.pid, c.addr, c.target)).sent()
