class_name StartSpot
extends RefCounted
## Where a new world starts (Block, 2026-12-28: "Always begin close to water,
## sticks, tinder and shelter materials"). The seed's first clear grass near
## `WorldStart.SPAWN_HINT` is kept when everything in NEEDS lies close to it,
## which it mostly does; when something is missing, the nearest spot within
## SEARCH_M that has it all is taken instead (or, failing that, the one that
## has the most). Only where the player starts changes, never what the seed
## generates, so saves and the generation golden are untouched.
## Distances are in a straight line, over the ground.
## Hard stones are not asked for: StartCobbles lays them beside the start.

const SEARCH_M := 48      # how far from the first pick a better spot is looked for
const STEP_M := 4         # between the spots tried
## What has to lie close: how far (m) and how much of it.
const NEEDS := {
	"water": [35.0, 1],     # a stream, river or pond to drink from
	"sticks": [30.0, 8],    # dry fallen sticks: the fire drill and the first fire
	"tinder": [30.0, 1],    # a birch's bark, mullein, reindeer lichen or cotton grass
	"timber": [40.0, 1],    # a dead fallen log: wood that burns through the night
	"poles": [40.0, 1],     # a hazel or willow to cut poles from
	"nettles": [40.0, 1],   # stalks for cordage
	"boughs": [40.0, 8],    # standing trees to lop boughs from
}
const TINDER_PLANTS := ["mullein", "reindeer_lichen", "cotton_grass"]
const POLE_PLANTS := ["hazel_coppice", "willow"]
const WATER_STEP := 2     # water is looked for every this many metres


## The start of a new world: a clear grass spot with everything close by.
static func choose(w: VoxelWorld, ents: EntityManager) -> Vector3:
	var first := WorldStart.find_spawn(w, ents)
	var found := survey(w, ents, first)
	var best := first
	var most := met(found, first).size()
	if most == NEEDS.size():
		return first
	for c in _around(first):
		var has := met(found, Vector3(c.x + 0.5, first.y, c.y + 0.5)).size()
		if has <= most:
			continue
		var p: Variant = WorldStart.clear_grass(w, ents, c.x, c.y)
		if p == null:
			continue
		best = p
		most = has
		if most == NEEDS.size():
			break
	return best


## The columns to try, nearest the first pick first.
static func _around(first: Vector3) -> Array:
	var at := Vector2i(floori(first.x), floori(first.z))
	var out: Array = []
	for dz in range(-SEARCH_M, SEARCH_M + 1, STEP_M):
		for dx in range(-SEARCH_M, SEARCH_M + 1, STEP_M):
			var d2 := dx * dx + dz * dz
			if d2 > 0 and d2 <= SEARCH_M * SEARCH_M:
				out.append([d2, dz, dx])
	out.sort()   # by distance, then by row and column, so ties never change
	return out.map(func(e: Array) -> Vector2i: return at + Vector2i(e[2], e[1]))


## Where each need can be had within reach of any spot that may be tried:
## {need: PackedVector3Array of (x, how much, z)}.
static func survey(w: VoxelWorld, ents: EntityManager, first: Vector3) -> Dictionary:
	var out := {}
	var far := 0.0
	for k in NEEDS:
		out[k] = PackedVector3Array()
		far = maxf(far, float(NEEDS[k][0]))
	var reach := float(SEARCH_M) + far
	for e in ents.within_xz(first, reach, ["item", "tree", "log", "plant"]):
		var pos: Vector3 = e["pos"]
		var type := str(e["type"])
		if type == "tree":
			_add(out, "boughs", pos, 1)
			if str(e.get("species", "")) == "birch" and Gathering.bark_left(e) > 0:
				_add(out, "tinder", pos, 1)
		elif type == "log":
			if str(e.get("condition", "")) == "deadwood":
				_add(out, "timber", pos, 1)
		elif type == "plant":
			var species := str(e.get("species", ""))
			if Gathering.plant_picked(e) or not PlantGrowth.ready(e, GameClock.START_HOUR):
				continue
			if species in TINDER_PLANTS:
				_add(out, "tinder", pos, 1)
			elif species in POLE_PLANTS:
				_add(out, "poles", pos, 1)
			elif species == "nettle":
				_add(out, "nettles", pos, 1)
		elif str(e.get("item", "")) == "stick":
			var parts: Array = (e.get("state", {}) as Dictionary).get("parts", [])
			if not parts.is_empty() and str(parts[0].get("condition", "")) == "deadwood":
				_add(out, "sticks", pos, int(e.get("count", 1)))
	var cx := floori(first.x)
	var cz := floori(first.z)
	var r := SEARCH_M + int(NEEDS["water"][0])
	for dz in range(-r, r + 1, WATER_STEP):
		for dx in range(-r, r + 1, WATER_STEP):
			if w.water_surface(cx + dx, cz + dz) >= 0:
				_add(out, "water", Vector3(cx + dx + 0.5, 0.0, cz + dz + 0.5), 1)
	return out


static func _add(out: Dictionary, need: String, pos: Vector3, amount: int) -> void:
	var list: PackedVector3Array = out[need]
	list.append(Vector3(pos.x, amount, pos.z))
	out[need] = list


## The needs (`survey`) that lie close enough to `at`.
static func met(found: Dictionary, at: Vector3) -> Array:
	var out: Array = []
	var here := Vector2(at.x, at.z)
	for k in NEEDS:
		var reach := float(NEEDS[k][0])
		var reach2 := reach * reach
		var want := int(NEEDS[k][1])
		var have := 0
		for v: Vector3 in found[k]:
			if here.distance_squared_to(Vector2(v.x, v.z)) <= reach2:
				have += int(v.y)
				if have >= want:
					out.append(k)
					break
	return out
