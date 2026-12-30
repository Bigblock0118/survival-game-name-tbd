class_name Shelters

## Rooms and shelter classes (M5 PR 2, first draft; Block's classes, Q51).
## The structure where a player stands, for the HUD, the inventory's
## Surroundings panel and warmth (`GameAuthority.warmth_sources["shelter"]`).
##
## How it is judged (numbers in data/survival.json "shelter"):
## - A room is the air around the player, flood-filled through blocks that
##   don't seal (`VoxelDefs.seals`: full solid blocks, wall panels and shut
##   doors and shutters seal; open ones don't), at most room_max_m across and
##   ceiling_max_m high. A spot with nothing that covers (`VoxelDefs.covers`)
##   within ceiling_max_m above it is open sky: the fill stops there, and each
##   gap to the sky is an opening (decided by Block, question 81: a gap of up
##   to blocks_per_opening blocks, a doorway, counts once, a bigger one once
##   per blocks_per_opening blocks).
## - Classes: none (open sky overhead); covered (a roof overhead); partial (a
##   roof and walls on 3+ sides); shelter (a closed room with at most
##   openings_max openings); solid shelter (a shelter whose walls and roof keep
##   heat in at least solid_min). A room too big or too tall, or with more
##   openings, falls back to covered or partial.
## - How well a room keeps heat in: the mean insulation of the blocks walling
##   and roofing it (blocks.json `insulation`), each placed piece scaled by its
##   quality and its wood's condition (green wood keeps less); a wall two
##   blocks thick adds thick_share of the second block's (Block, question 90);
##   less opening_cost per opening.
## - Warmth: covered_c, partial_c, or shelter_c / solid_c scaled by that
##   insulation. A burning fire inside a closed room adds to it (fire_boost),
##   spread over the room: a room bigger than heat_easy_m square needs more
##   fires and warms more slowly. A room warms up over warm_hours and cools
##   over cool_hours (`step`, per player, in game time).
## The result is cached per player spot until a block changes.

## Block's classes, lowest first (Q51).
const CLASSES := ["none", "covered", "partial", "shelter", "solid_shelter"]
const NAMES := {
	"none": "Open air",
	"covered": "Covered",
	"partial": "Partial shelter",
	"shelter": "Shelter",
	"solid_shelter": "Solid shelter",
}
const EFFECTS := {
	"none": "no protection",
	"covered": "keeps rain off",
	"partial": "keeps rain and some wind off",
	"shelter": "full weather protection, holds warmth",
	"solid_shelter": "stronger warmth buffering over a wider range",
}
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const N6 := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1), Vector3i(0, 1, 0), Vector3i(0, -1, 0)]
const CACHE_META := "survival_shelter_cache"
const MAX_GAP_MARKS := 12   # open gaps marked in the world (LeakMarkers)


static func cfg() -> Dictionary:
	return GameData.survival_cfg("shelter")


## {"class", "name", "effect", "roof_m" (-1 = none), "walls" (0-4),
##  "next": [String], "cellar": String, "smokehouse": String,
##  "room": {"closed", "cells", "area", "width", "depth", "ceiling",
##           "openings", "gaps", "insulation", "too_big"} (closed room only),
##  "interior": {Vector3i: true} (closed room only)}
## pos: the player's feet. with_cellar: also measure the depth below the
## ground around (a few dozen column reads; the panel asks, the HUD doesn't).
static func evaluate(world: VoxelWorld, pos: Vector3, with_cellar := false) -> Dictionary:
	var c := cfg()
	var ceil_m := int(c["ceiling_max_m"])
	var bx := floori(pos.x)
	var bz := floori(pos.z)
	var feet := floori(pos.y + 0.05)
	var head := feet + 1
	var key := [world.get_instance_id(), world.edit_count, bx, feet, bz]
	var cache: Dictionary = Engine.get_meta(CACHE_META, {})
	var out: Dictionary
	if cache.get("key", []) == key:
		out = (cache["out"] as Dictionary).duplicate()
	else:
		var roof := -1
		for dy in range(1, ceil_m + 1):
			if _covers(world, bx, head + dy, bz):
				roof = dy + 1
				break
		var walls := 0
		for d in DIRS:
			for r in range(1, ceil_m + 1):
				var x: int = bx + int(d.x) * r
				var z: int = bz + int(d.y) * r
				if _seals(world, x, feet, z) or _seals(world, x, head, z):
					walls += 1
					break
		var cls := "none"
		if roof > 0:
			cls = "partial" if walls >= 3 else "covered"
		out = {"class": cls, "roof_m": roof, "walls": walls}
		if roof > 0 and walls >= 3:
			var room := room_at(world, Vector3i(bx, feet, bz))
			if bool(room["closed"]):
				out["room"] = room
				out["interior"] = room["interior"]
				(room as Dictionary).erase("interior")
				out["class"] = "solid_shelter" if float(room["insulation"]) >= float(c["solid_min"]) else "shelter"
				out["timber"] = TimberHouse.check(world, out["interior"], room["door_at"])
			else:
				out["room"] = room
				(room as Dictionary).erase("interior")
		Engine.set_meta(CACHE_META, {"key": key, "out": out.duplicate()})
	var cls2: String = out["class"]
	out["name"] = NAMES[cls2]
	out["effect"] = EFFECTS[cls2]
	out["next"] = next_tier(cls2, int(out["walls"]), out.get("room", {}))
	var timber: Dictionary = out.get("timber", {})
	if bool(timber.get("done", false)):
		out["name"] = "%s (timber house)" % NAMES[cls2]
	(out["next"] as Array).append_array(TimberHouse.missing(timber))
	if with_cellar:
		out["cellar"] = cellar_text(world, bx, feet, bz)
	out["smokehouse"] = Smokehouses.requirements_text()
	return out


## Flood-fill the room around the block `start` (the player's feet).
## {"closed": bool, "too_big": bool, "cells", "area", "width", "depth",
##  "ceiling", "openings", "insulation", "interior": {Vector3i: true}}
static func room_at(world: VoxelWorld, start: Vector3i) -> Dictionary:
	var c := cfg()
	var ceil_m := int(c["ceiling_max_m"])
	var span := int(c["room_max_m"])
	var per_open := maxi(1, int(c["blocks_per_opening"]))
	var thick := float(c.get("thick_share", 0.0))
	var limit := span * span * ceil_m
	if _seals(world, start.x, start.y, start.z):
		start += Vector3i.UP
	var interior := {}
	var sky := {}            # open-sky cells next to the room
	var leak_from := {}      # sky cell -> the room cell it was reached from (where the room leaks)
	var queue: Array[Vector3i] = [start]
	interior[start] = true
	var lo := start
	var hi := start
	var too_big := false
	var ins_sum := 0.0
	var ins_n := 0
	var washed := 0.0   # limewashed wall and roof surface (LimeWash)
	var pieces := {"doors": {}, "shutters": {}, "chimneys": {}}
	var qi := 0
	while qi < queue.size():
		var p: Vector3i = queue[qi]
		qi += 1
		for d in N6:
			var n: Vector3i = p + d
			if interior.has(n) or sky.has(n):
				continue
			if not world.in_bounds_block(n.x, n.y, n.z):
				if d != Vector3i.DOWN:
					sky[n] = true
				continue
			if _seals(world, n.x, n.y, n.z):
				if d != Vector3i.DOWN:   # the floor doesn't count as wall or roof
					ins_sum += wall_insulation(world, n, d, thick)
					ins_n += 1
					washed += LimeWash.face_share(world, n, d)
				_note_piece(world, n, pieces)
				continue
			if not _roofed(world, n, ceil_m):
				sky[n] = true
				leak_from[n] = p
				continue
			# Roof that sticks out past the walls (a porch, an eave) is not part of
			# the room (Block, 2026-12-28, question 114702): a cell at floor level
			# counts only with walls on both sides of it, along some line.
			if n.y <= start.y + 1 and not interior.has(n + Vector3i.DOWN) and not _between_walls(world, n, span, ceil_m):
				sky[n] = true
				leak_from[n] = p
				continue
			interior[n] = true
			queue.append(n)
			lo = Vector3i(mini(lo.x, n.x), mini(lo.y, n.y), mini(lo.z, n.z))
			hi = Vector3i(maxi(hi.x, n.x), maxi(hi.y, n.y), maxi(hi.z, n.z))
			if hi.x - lo.x + 1 > span or hi.z - lo.z + 1 > span or hi.y - lo.y + 1 > ceil_m or interior.size() > limit:
				too_big = true
				break
		if too_big:
			break
	# Openings: groups of open-sky cells touching each other, by size.
	var openings := 0
	var seen := {}
	var gaps: Array = []   # one {lo, hi} box of room cells per opening, for the leak marks
	for s in sky:
		if seen.has(s):
			continue
		var n_cells := 0
		var stack: Array[Vector3i] = [s]
		seen[s] = true
		var g_lo := Vector3i(1 << 30, 1 << 30, 1 << 30)
		var g_hi := Vector3i(-(1 << 30), -(1 << 30), -(1 << 30))
		while not stack.is_empty():
			var q: Vector3i = stack.pop_back()
			n_cells += 1
			if leak_from.has(q):
				var rc: Vector3i = leak_from[q]
				g_lo = Vector3i(mini(g_lo.x, rc.x), mini(g_lo.y, rc.y), mini(g_lo.z, rc.z))
				g_hi = Vector3i(maxi(g_hi.x, rc.x), maxi(g_hi.y, rc.y), maxi(g_hi.z, rc.z))
			for d in N6:
				var m: Vector3i = q + d
				if sky.has(m) and not seen.has(m):
					seen[m] = true
					stack.append(m)
		openings += ceili(float(n_cells) / float(per_open))
		if g_lo.x <= g_hi.x and gaps.size() < MAX_GAP_MARKS and not too_big:
			gaps.append({"lo": g_lo, "hi": g_hi})
	var cols := {}
	for p in interior:
		cols[Vector2i(p.x, p.z)] = true
	var ins := ins_sum / float(ins_n) if ins_n > 0 else 0.0
	ins = maxf(0.0, ins - float(c["opening_cost"]) * openings)
	# A shale- or brick-paved floor keeps heat in too (Block, question 442): up to
	# paving_bonus more insulation, by the share of the floor paved.
	var paved := 0
	for p in interior:
		if BrickHearths.is_paving(world.get_block(p.x, p.y, p.z)):   # shale or fireclay brick floors
			paved += 1
	if paved > 0 and not cols.is_empty():
		ins = minf(1.0, ins + float(c.get("paving_bonus", 0.0)) * minf(1.0, float(paved) / float(cols.size())))
	var closed := not too_big and openings <= int(c["openings_max"])
	return {"closed": closed, "too_big": too_big, "cells": interior.size(), "area": cols.size(),
		"width": hi.x - lo.x + 1, "depth": hi.z - lo.z + 1, "ceiling": hi.y - lo.y + 1,
		"openings": openings, "gaps": gaps, "insulation": ins, "interior": interior, "paved": paved,
		"washed": float(washed) / float(ins_n) if ins_n > 0 else 0.0,
		"floor_y": lo.y, "lo": lo, "hi": hi,
		"doors": (pieces["doors"] as Dictionary).size(), "door_at": (pieces["doors"] as Dictionary).keys(), "shutters": (pieces["shutters"] as Dictionary).size(),
		"chimneys": (pieces["chimneys"] as Dictionary).keys()}


## Is the cell n between walls along the x line or the z line: something that
## seals, at its own height, within `span` blocks on both sides? (A cell above
## room floor is in the room already.)
static func _between_walls(world: VoxelWorld, n: Vector3i, span: int, ceil_m: int) -> bool:
	for axis in [Vector3i(1, 0, 0), Vector3i(0, 0, 1)]:
		var found := 0
		for sign in [1, -1]:
			for k in range(1, span + 1):
				var m: Vector3i = n + axis * (k * sign)
				if _seals(world, m.x, n.y, m.z):
					found += 1
					break
				if not _roofed(world, m, ceil_m):
					break   # the line runs out from under the roof: a porch, not a room
		if found == 2:
			return true
	return false


## Doors (two-block pieces that open), shutters (one-block pieces that open)
## and chimney blocks walling a room, for the cellar and smokehouse checks. A double door is one doorway (one entry for both leaves).
static func _note_piece(world: VoxelWorld, n: Vector3i, pieces: Dictionary) -> void:
	var m := world.get_block(n.x, n.y, n.z)
	if not VoxelDefs.is_shape(m):
		return
	if Smokehouses.is_chimney(m):
		(pieces["chimneys"] as Dictionary)[n] = true
	elif Doors.is_openable(m):
		if BlockRegistry.property(m, "half") != "":
			# The two leaves of a double door fill one opening, so they count as one
			# doorway for the cellar's door limit (Block, question 1280).
			var base := Shapes.base_block(world, n, m)
			var mate := Doors.pair_of(world, base, world.get_block(base.x, base.y, base.z))
			var key := base
			if mate != base and (mate.x < base.x or (mate.x == base.x and (mate.y < base.y or (mate.y == base.y and mate.z < base.z)))):
				key = mate
			(pieces["doors"] as Dictionary)[key] = true
		else:
			(pieces["shutters"] as Dictionary)[n] = true


## How well the wall or roof block n (reached going d from the room) keeps
## heat in. A wall two blocks thick (decided by Block, question 90) adds
## thick_share of the second block's insulation, up to 1.
static func wall_insulation(world: VoxelWorld, n: Vector3i, d: Vector3i, thick: float) -> float:
	var v := block_insulation(world, n)
	if thick <= 0.0 or d.y != 0:
		return v
	var o := n + d
	if world.in_bounds_block(o.x, o.y, o.z) and _seals(world, o.x, o.y, o.z):
		v = minf(1.0, v + thick * block_insulation(world, o))
	return v


## How well the block at b keeps heat in: its type's insulation, scaled by
## the quality and condition of the piece it was placed from (if any).
static func block_insulation(world: VoxelWorld, b: Vector3i) -> float:
	var m := world.get_block(b.x, b.y, b.z)
	if m == VoxelDefs.SUBDIV:
		var best := 0.0
		for cm in world.get_cells(b.x, b.y, b.z):
			best = maxf(best, VoxelDefs.insulation(cm))
		return best
	var v := VoxelDefs.insulation(m)
	if not VoxelDefs.is_shape(m):
		return v
	# A bare ridge beam under the roof keeps heat in like the roof over it.
	var over := Roofs.ridge_coverings(world, b, m)
	if not over.is_empty():
		return minf(block_insulation(world, over[0]), block_insulation(world, over[1]))
	var at := Shapes.base_block(world, b, m)
	# Roof pieces: extra layers and what the covering is made of (Roofs,
	# Block's questions 105 and 106).
	v = minf(1.0, v * Roofs.insulation_mult(world, at, m))
	var d := world.get_block_data(at, Shapes.DATA_KEY)
	if d.is_empty() or typeof(d[0]) != TYPE_DICTIONARY:
		return v
	return v * piece_factor(d[0])


## Quality and condition factor of a placed piece's stack.
static func piece_factor(st: Dictionary) -> float:
	var c := cfg()
	var f := lerpf(float(c["quality_min"]), float(c["quality_max"]), clampf(float(st.get("q", 50.0)) / 100.0, 0.0, 1.0))
	for p in st.get("parts", []):
		if typeof(p) == TYPE_DICTIONARY and str((p as Dictionary).get("condition", "")) == "green":
			f *= float(c["green_mult"])
			break
	return f


## Degrees C the structure adds right now for player pid, before warm-up.
static func target_c(a: GameAuthority, pid: int) -> float:
	var c := cfg()
	var pos: Vector3 = a.players[pid]["pos"]
	var st := evaluate(a.world, pos)
	match String(st["class"]):
		"covered":
			return float(c["covered_c"]) * bonus_share(a, pid)
		"partial":
			return float(c["partial_c"]) * bonus_share(a, pid)
		"shelter", "solid_shelter":
			var room: Dictionary = st["room"]
			var ins := float(room["insulation"])
			var base := float(c["solid_c"] if st["class"] == "solid_shelter" else c["shelter_c"]) * ins
			return base * bonus_share(a, pid) + even_c(a, pid, ins) + fire_c(a, st, ins)
	return 0.0


## Seasons (Block, question 89): a closed room evens out the inside air,
## pulling it toward the day's mean by the room's insulation, so it is
## cooler on a hot afternoon and warmer on a cold night. Degrees C added
## (negative when the outside is above the day's mean). data/climate.json
## "shelter". Nothing in a fixed climate (tests), as before seasons.
static func even_c(a: GameAuthority, pid: int, ins: float) -> float:
	if a.clock == null or Climate.is_fixed():
		return 0.0
	var lat := Climate.latitude_at(a.world, a.players[pid]["pos"])
	var cool := Climate.cool_at(a.world, a.players[pid]["pos"])
	var air := Climate.air_c(a.clock.hours, lat, cool)
	var mean := Climate.day_mean_c(a.clock.hours, lat, cool)
	var share := clampf(float(Climate.cfg("shelter")["even_share"]) * ins, 0.0, 1.0)
	return (mean - air) * share


## How much of a structure's flat warmth bonus applies: all of it in cold
## air, fading out as the air warms (Block, question 89: on hot days a
## shelter shouldn't add heat). 1 in a fixed climate.
static func bonus_share(a: GameAuthority, pid: int) -> float:
	if a.clock == null or Climate.is_fixed():
		return 1.0
	var sc := Climate.cfg("shelter")
	var air := Climate.air_c(a.clock.hours, Climate.latitude_at(a.world, a.players[pid]["pos"]), Climate.cool_at(a.world, a.players[pid]["pos"]))
	var lo := float(sc["bonus_full_below_c"])
	var hi := float(sc["bonus_none_above_c"])
	return clampf((hi - air) / maxf(0.01, hi - lo), 0.0, 1.0)


## Extra warmth from fires burning inside a closed room: each fire's heat,
## times fire_boost and the room's insulation, spread over the room (a room
## up to heat_easy_m square heats normally from one fire). A fire on a shale
## hearth counts hearth_boost times.
static func fire_c(a: GameAuthority, st: Dictionary, ins: float) -> float:
	var c := cfg()
	var interior: Dictionary = st.get("interior", {})
	var room: Dictionary = st["room"]
	var easy := float(c["heat_easy_m"]) * float(c["heat_easy_m"])
	var total := 0.0
	var pos := Vector3.ZERO
	for p in interior:
		pos = Vector3(p) + Vector3(0.5, 0.0, 0.5)
		break
	var reach := float(c["room_max_m"])
	for e in a.entities.near(pos, reach, "fire"):
		var fp: Vector3 = e["pos"]
		var fb := Vector3i(floori(fp.x), floori(fp.y + 0.05), floori(fp.z))
		if not interior.has(fb):
			continue
		var w := Fires.warmth_at(e, fp + Vector3(1.0, 0.0, 0.0))
		if bool(e.get("hearth", false)):
			w *= float(c.get("hearth_boost", 1.0))   # a shale hearth gives the room more (Block, question 441)
		total += w
	return total * float(c["fire_boost"]) * ins * minf(1.0, easy / maxf(1.0, float(room["area"])))


## Move player pid's room warmth toward the target over dt game hours:
## warming takes warm_hours (longer in a room bigger than heat_easy_m
## square), cooling cool_hours. Outside a closed room it follows at once.
static func step(a: GameAuthority, pid: int, dt: float) -> void:
	var p: Dictionary = a.players[pid]
	var target := target_c(a, pid)
	var cur := float(p.get("room_heat_c", 0.0))
	var st := evaluate(a.world, p["pos"])
	Smokehouses.indoor_smoke(a, pid, st, dt)
	if not st.has("interior"):
		p["room_heat_c"] = target
		return
	var c := cfg()
	var easy := float(c["heat_easy_m"]) * float(c["heat_easy_m"])
	var tau := float(c["cool_hours"])
	if target > cur:
		tau = float(c["warm_hours"]) * maxf(1.0, float((st["room"] as Dictionary)["area"]) / easy)
	p["room_heat_c"] = target + (cur - target) * exp(-dt / maxf(tau, 0.001))


## Warmth source: degrees C the structure adds for player pid now.
static func warmth_for(a: GameAuthority, pid: int) -> float:
	return float(a.players[pid].get("room_heat_c", 0.0))


## What the next class up needs, as short lines.
static func next_tier(cls: String, walls: int, room: Dictionary = {}) -> Array[String]:
	var c := cfg()
	var ceil_m := int(c["ceiling_max_m"])
	var span := int(c["room_max_m"])
	var easy := int(c["heat_easy_m"])
	var out: Array[String] = []
	match cls:
		"none":
			out.append("Covered: a roof overhead, no more than %s up" % Units.length(ceil_m, 0))
		"covered":
			out.append("Partial shelter: walls on at least 3 sides (now %d)" % walls)
		"partial":
			out.append("Shelter: a closed room, every doorway shut by a door and every window by a shutter (%d or more open gaps lose it)" % (int(c["openings_max"]) + 1))
			if not room.is_empty():
				if bool(room["too_big"]):
					out.append("This space is too big or too tall to close in")
				else:
					out.append("Open gaps here: %d (outlined in red)" % int(room["openings"]))
			out.append("Room at most %s across, ceiling at most %s; up to %s across heats normally from one fire" % [
				Units.length(span, 0), Units.length(ceil_m, 0), Units.length(easy, 0)])
		"shelter":
			out.append("Solid shelter: walls and roof that keep heat in better (now %d%%, needs %d%%): daub on the wattle, cob, packed logs, earth, sod or stone, walls two blocks thick, or pieces of higher quality and seasoned wood" % [
				roundi(float(room.get("insulation", 0.0)) * 100.0), roundi(float(c["solid_min"]) * 100.0)])
	return out


## Cellar requirements with the depth measured here.
## What a cellar needs, with the depth measured here (outside a closed room).
static func cellar_text(world: VoxelWorld, bx: int, feet: int, bz: int) -> String:
	var c := Cellars.cfg()
	var depth := ground_avg(world, bx, bz) - float(feet)
	return "Cellar: a closed room %s below the ground around (now %s), no open gaps or windows, at most %d doors" % [
		Units.length(float(c["depth_m"]), 0), Units.length(maxf(depth, 0.0)), int(c["doors_max"])]


## Average surface height (top solid block + 1) on a coarse grid within
## the cellar radius of a column.
static func ground_avg(world: VoxelWorld, bx: int, bz: int) -> float:
	var radius := int(Cellars.cfg()["radius_m"])
	var sum := 0.0
	var n := 0
	var step_m := 8
	for dz in range(-radius, radius + 1, step_m):
		for dx in range(-radius, radius + 1, step_m):
			if dx * dx + dz * dz > radius * radius:
				continue
			var x := bx + dx
			var z := bz + dz
			if not world.in_bounds_block(x, 0, z):
				continue
			sum += float(world.surface_block_y(x, z) + 1)
			n += 1
	return sum / float(n) if n > 0 else 0.0


## Is there something that covers within `up` blocks above b (b excluded)?
## Public for Weather (rain reaches a spot with nothing over it).
static func roofed(world: VoxelWorld, b: Vector3i, up: int) -> bool:
	return _roofed(world, b, up)


static func _roofed(world: VoxelWorld, b: Vector3i, up: int) -> bool:
	for dy in range(1, up + 1):
		if _covers(world, b.x, b.y + dy, b.z):
			return true
	return false


static func _seals(world: VoxelWorld, x: int, y: int, z: int) -> bool:
	return _half_cells(world, x, y, z, true)


static func _covers(world: VoxelWorld, x: int, y: int, z: int) -> bool:
	return _half_cells(world, x, y, z, false)


## A block counts as sealing (or covering) when its state does; a block
## built from cells when at least half of it is solid.
static func _half_cells(world: VoxelWorld, x: int, y: int, z: int, seal: bool) -> bool:
	if not world.in_bounds_block(x, y, z):
		return false
	var m := world.get_block(x, y, z)
	if m != VoxelDefs.SUBDIV:
		if VoxelDefs.seals(m) if seal else VoxelDefs.covers(m):
			return true
		return Roofs.ridge_closed(world, Vector3i(x, y, z), m)
	var n := 0
	for c in world.get_cells(x, y, z):
		if VoxelDefs.solid(c):
			n += 1
	return n >= 4
