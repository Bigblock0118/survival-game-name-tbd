class_name TideStrand
extends RefCounted
## Sea animals the tide leaves behind (Kyle, 2026-12-23: "when the tide goes
## out the animals stay on the beach"). A water animal standing in sea cells
## the tide has left (Sea.water_left) makes for the nearest water still
## standing (or lies where it is until the tide brings it back): crabs and lobsters ("tide_walks" in data/animals.json) walk to
## it over the flats, fish swim off with the water as it falls (they are put
## there at once; the views ease them over). Nothing happens while the tide
## is in, or to an animal that is in water.

## How far round it an animal looks for water still standing (metres), in
## rings SEARCH_STEP_M apart of at most SEARCH_POINTS points (fish need
## deeper water than crabs, often further out).
const SEARCH_M := 32.0
const SEARCH_STEP_M := 2.0
const SEARCH_POINTS := 16
## With none found it looks again this many game hours later.
const RETRY_H := 0.25


## One step for animal e: true when it was out of the water and was moved.
static func step(a: GameAuthority, e: Dictionary, dt: float) -> bool:
	if a.world == null or a.world.tide_m >= -0.001:
		return false
	var s := Animals.spec(str(e["species"]))
	if str(s.get("habitat", "")) != "water" or str(s.get("waters", "fresh")) == "fresh":
		return false
	var pos: Vector3 = e["pos"]
	if not stranded(a, pos):
		return _too_shallow(a, e, s, pos)   # in water: deep enough for it, or it swims out with the tide
	var goal = e.get("tide_goal", null)
	if not (goal is Vector3) or not _refuge_ok(a, str(e["species"]), goal):
		if a.clock.hours < float(e.get("tide_wait_h", -INF)):
			return true   # it lies still until it looks again
		goal = refuge(a, str(e["species"]), pos)
		if goal == null:
			e["tide_wait_h"] = a.clock.hours + RETRY_H
			return true   # no water near: it lies there until the tide comes back
		e["tide_goal"] = goal
	var g: Vector3 = goal
	if not bool(s.get("tide_walks", false)):
		_arrive(e, g)
		return true
	var to := Vector2(g.x - pos.x, g.z - pos.z)
	var step_m := float(s.get("walk", 0.3)) * dt
	e["state"] = "walk"
	e["yaw"] = atan2(to.x, to.y)
	if to.length() <= step_m:
		_arrive(e, g)
		return true
	var v := to.normalized() * step_m
	var nx := pos.x + v.x
	var nz := pos.z + v.y
	var ny := a.world.ground_height_at(nx, nz, pos.y + 1.0)
	e["pos"] = Vector3(nx, ny + maxf(0.04, float(s["size"][1]) * 0.5), nz)
	return true


## A fish in water the falling tide has made too shallow for it (FishHabits
## depth_m) is taken to the nearest water of its own depth within SEARCH_M
## (the views ease it over); with none, it swims on where it is and looks
## again RETRY_H later. Crabs and lobsters ("tide_walks") stay while water
## covers them.
static func _too_shallow(a: GameAuthority, e: Dictionary, s: Dictionary, pos: Vector3) -> bool:
	if bool(s.get("tide_walks", false)) or a.clock.hours < float(e.get("shallow_wait_h", -INF)):
		return false
	if not FishHabits.too_shallow(a, str(e["species"]), pos):
		return false
	var goal = _search(a, str(e["species"]), pos, true)
	if goal == null:
		e["shallow_wait_h"] = a.clock.hours + RETRY_H
		return false
	_arrive(e, goal)
	return true


## Is an animal at pos out of the water the tide left (in or just over sea
## cells the tide has drained, or on the bare bed)?
static func stranded(a: GameAuthority, pos: Vector3) -> bool:
	var mx := floori(pos.x * 2.0)
	var my := floori(pos.y * 2.0)
	var mz := floori(pos.z * 2.0)
	if a.world.get_micro(mx, my, mz) == VoxelDefs.WATER:
		return not Sea.water_left(a.world, mx, my, mz)
	return Sea.at(a.world, floori(pos.x), floori(pos.z))   # on the bed at sea, no water over it


## The nearest spot within SEARCH_M of pos where the species can be in
## water still standing, or null.
static func refuge(a: GameAuthority, species: String, pos: Vector3) -> Variant:
	var best = _search(a, species, pos, true)
	if best == null:
		best = _search(a, species, pos, false)   # none of its own depth or bed near: any water still standing
	return best


## One ring search: strict asks the species' own habitat (FishHabits too),
## otherwise any water still standing that it could swim or lie in.
static func _search(a: GameAuthority, species: String, pos: Vector3, strict: bool) -> Variant:
	var r := 1.0
	while r <= SEARCH_M:
		Crumb.n = 91
		var n := clampi(int(r * 3.0), 8, SEARCH_POINTS)
		for i in n:
			var ang := TAU * (float(i) + 0.5 * fposmod(r, 2.0)) / float(n)
			var w = Animals.habitat_spot(a, species, pos.x + cos(ang) * r, pos.z + sin(ang) * r) if strict else _any_water(a, species, pos.x + cos(ang) * r, pos.z + sin(ang) * r)
			if w != null:
				return w
		r += SEARCH_STEP_M
	return null


static func _refuge_ok(a: GameAuthority, species: String, g: Vector3) -> bool:
	return Animals.habitat_spot(a, species, g.x, g.z) != null or _any_water(a, species, g.x, g.z) != null


## Water still standing at (x, z) at sea for this species, without its own
## depth and bed (FishHabits), or null.
static func _any_water(a: GameAuthority, species: String, x: float, z: float) -> Variant:
	if not Animals.in_waters(a, species, x, z):
		return null
	var w = Animals.water_spot(a, x, z, float(Animals.cfg("spawn")["min_water_depth_m"]))
	if w != null and bool(Animals.spec(species).get("bottom", false)):
		return Animals.bed_spot(a, species, w)
	return w


static func _arrive(e: Dictionary, g: Vector3) -> void:
	e["pos"] = g
	e.erase("tide_goal")
	e.erase("tide_wait_h")
	e.erase("goal")
	e["state"] = "idle"
