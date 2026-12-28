class_name HaulOuts
extends RefCounted
## Seals, walrus and otters by the sea (asked for by Kyle, 2026-12-24;
## first draft): animals that rest hauled out on the shore and take to the
## sea when someone comes near. A species with "hauls_out" in
## data/animals.json:
##   swim      m/s in the water (its "run" is its pace humping over land)
##   swim_m    [min, max] metres it swims out from the shore when scared
##   back_h    [min, max] game hours it stays out before it comes back in
##   head_m    how much of it shows over the water as it swims
## Its state is kept on the entity: "haul" is "out" (on land, the default),
## "sea" (out in the water) or "in" (swimming back to haul out again).
##
## A species with "defends" stands its ground instead of fleeing when a
## player comes within defends.m: grey seal bulls in the pupping season
## (defends.months, the share of the herd that are bulls, by id) and
## walrus all year. It faces them and bites (Animals.bite, bite_m, bite_s,
## bite_damage) until they back off, or flees once badly hurt.
##
## Host only (Animals.step from GameAuthority.tick); positions reach
## clients like other animals'.

const SALT := 5521
## Water this deep or more is deep enough to swim off in.
const SWIM_DEPTH_M := 0.6
## Metres a scared animal looks seaward for water to dive into.
const SEA_LOOK_M := 40.0
## Hurt below this share of its health, a defender gives up and flees.
const GIVE_UP_HP := 0.45
## Game hours a seal with no way to the sea lies still before it looks again
## (half an hour: about a real minute).
const CORNERED_H := 0.5


static func hauls_out(species: String) -> bool:
	return Animals.spec(species).has("hauls_out")


static func _cfg(e: Dictionary) -> Dictionary:
	return Animals.spec(e["species"])["hauls_out"]


## Habitat "coast": dry land just up from the sea's edge, not up a dune or a
## bank (habitat_spot).
static func coast_ok(a: GameAuthority, p: Vector3) -> bool:
	var sd := Sea.shore_dist(a.world, p.x, p.z)
	if sd < 0.3 or sd > float(Animals.cfg("spawn").get("coast_m", 8.0)):
		return false
	return p.y <= float(Basins.SEA_LEVEL) + 2.5


## Does species sp haul out on this stretch of coast? Seals keep to some
## stretches and leave the rest bare (asked for by Kyle, 2026-12-25: some
## beaches were packed with seals and walrus): "colonies" in its hauls_out
## gives the stretch size (square_m) and the share of stretches it uses.
static func colony_here(sp: String, p: Vector3) -> bool:
	var c: Dictionary = Animals.spec(sp).get("hauls_out", {}).get("colonies", {})
	if c.is_empty():
		return true
	var sq := float(c.get("square_m", 512.0))
	return WorldGenerator.hash3(floori(p.x / sq), floori(p.z / sq), sp.hash() & 0xFFFF, SALT + 2) < float(c.get("share", 1.0))


## Is this one standing its ground now (grey seal bulls in the pupping
## season, walrus always)?
static func defends(a: GameAuthority, e: Dictionary) -> bool:
	var d: Dictionary = Animals.spec(e["species"]).get("defends", {})
	if d.is_empty() or str(e.get("haul", "out")) != "out":
		return false
	if d.has("months") and not FishWaters.in_months(d["months"], Calendar.month(a.clock.hours)):
		return false
	if d.has("share") and WorldGenerator.hash3(int(e.get("id", 0)), 0, 0, SALT) >= float(d["share"]):
		return false   # a cow or a young one: it flees like the rest
	return float(e.get("hp", 1.0)) >= float(Animals.spec(e["species"])["hp"]) * GIVE_UP_HP


## One step for animal e; true when it was handled here (the rest of
## Animals.step is skipped).
static func step(a: GameAuthority, e: Dictionary, dt: float) -> bool:
	if not hauls_out(str(e["species"])):
		return false
	var s := Animals.spec(e["species"])
	var pos: Vector3 = e["pos"]
	var np := Animals._nearest_player(a, pos)
	var near_m := float(np[1]) if int(np[0]) >= 0 else INF
	var haul := str(e.get("haul", "out"))
	var flee_m := Animals.flee_distance(a, e)
	if haul == "out":
		if defends(a, e) and near_m < float(s["defends"]["m"]):
			_stand(a, e, s, int(np[0]), near_m)
			return true
		# Scared while someone is near, or until its fright wears off
		# (scared_h): a seal that can't reach the water gives up and rests
		# again instead of lying in its flight pose for ever.
		if a.clock.hours < float(e.get("cornered_h", -INF)):
			_rest(a, e)   # found no way to the sea a moment ago
			return true
		var scared: bool = near_m < flee_m or (e["state"] == "flee" and a.clock.hours < float(e.get("scared_h", 0.0)))
		if scared:
			if e["state"] != "flee" and int(np[0]) >= 0:
				Animals.scare(a, e, a.players[np[0]]["pos"], Animals.scare_hours(e))
				AnimalGroups.alarm(a, e, a.players[np[0]]["pos"], Animals.scare_hours(e))
			_to_sea(a, e, s, dt)
			return true
		if e["state"] == "defend":
			e["state"] = "idle"
		e.erase("sea_goal")
		_rest(a, e)
		return true
	if SeaPlaceLife.step_seal(a, e, s, dt):
		return true   # feeding over a fishing bank, far from any beach
	if haul == "sea":
		_swim_out(a, e, s, dt, near_m, flee_m)
		return true
	_swim_in(a, e, s, dt, near_m, flee_m)
	return true


## Lying hauled out: it rests where it is.
static func _rest(a: GameAuthority, e: Dictionary) -> void:
	if e["state"] != "idle":
		e["state"] = "idle"
		e["until_h"] = a.clock.hours


## A defender faces the player and bites when they come within bite_m.
static func _stand(a: GameAuthority, e: Dictionary, s: Dictionary, pid: int, d: float) -> void:
	var pos: Vector3 = e["pos"]
	var pp: Vector3 = a.players[pid]["pos"]
	if e["state"] != "defend":
		e["state"] = "defend"
		a.feedback.emit(pid, str(s["defends"].get("says", "It stands its ground.")))
	e["yaw"] = atan2(pp.x - pos.x, pp.z - pos.z)
	if d <= float(s["bite_m"]) and a.clock.hours - float(e.get("bite_h", -INF)) >= Animals.bite_hours(s):
		e["bite_h"] = a.clock.hours
		Animals.bite(a, pid, e)


## Scared on land: hump down to the water, then swim off.
static func _to_sea(a: GameAuthority, e: Dictionary, s: Dictionary, dt: float) -> void:
	var pos: Vector3 = e["pos"]
	if _swimmable(a, pos.x, pos.z):
		_set_out(a, e, s)
		return
	var g = e.get("sea_goal", null)
	if not (g is Vector3):
		g = sea_spot(a, pos)
		if g == null:
			_corner(a, e)   # no water near enough to swim off in
			return
		e["sea_goal"] = g
	_go(a, e, s, g, float(s["run"]) * Wounds.speed_mult(e), dt)
	if e.get("blocked", false):
		_corner(a, e)   # walled in on every side it tried


## No way to the sea from here: it lies still and keeps watch for a while
## instead of searching again every frame (Kyle's frozen seals, 2026-12-25:
## six scared seals with no water in reach redid the search each frame, near
## 200 ms a frame, and lay stuck in their flight pose).
static func _corner(a: GameAuthority, e: Dictionary) -> void:
	e.erase("blocked")
	e["sea_goal"] = null
	e["cornered_h"] = a.clock.hours + CORNERED_H
	e["scared_h"] = a.clock.hours
	_rest(a, e)


## Out at sea: swim out to its spot, keep there, and come back in later.
static func _swim_out(a: GameAuthority, e: Dictionary, s: Dictionary, dt: float, near_m: float, flee_m: float) -> void:
	var c := _cfg(e)
	var g: Vector3 = e.get("swim_goal", e["pos"])
	_go(a, e, s, g, float(c["swim"]), dt)
	if a.clock.hours < float(e.get("back_at_h", 0.0)) or near_m < flee_m * 1.5:
		return
	var pos: Vector3 = e["pos"]
	var land = shore_spot(a, e, pos)
	if land == null:
		e["back_at_h"] = a.clock.hours + 0.25   # no beach near: look again later
		return
	e["haul"] = "in"
	e["land_goal"] = land


## Coming back in to haul out again.
static func _swim_in(a: GameAuthority, e: Dictionary, s: Dictionary, dt: float, near_m: float, flee_m: float) -> void:
	if near_m < flee_m:
		_set_out(a, e, s)   # someone on the beach: off out again
		return
	var g = e.get("land_goal", null)
	if not (g is Vector3):
		e["haul"] = "sea"
		return
	var pos: Vector3 = e["pos"]
	var speed := float(_cfg(e)["swim"]) if _swimmable(a, pos.x, pos.z) else float(s["walk"])
	var there := _go(a, e, s, g, speed, dt)
	if e.get("blocked", false):
		# A bank too high to climb on the way in: try another beach later.
		e.erase("blocked")
		e.erase("land_goal")
		e["haul"] = "sea"
		e["swim_goal"] = e["pos"]
		e["back_at_h"] = a.clock.hours + 0.25
		return
	if there:
		e["haul"] = "out"
		e.erase("land_goal")
		e.erase("sea_goal")
		e["state"] = "idle"
		e["until_h"] = a.clock.hours


## Take to the water: pick a spot swim_m out to sea and stay out back_h.
static func _set_out(a: GameAuthority, e: Dictionary, s: Dictionary) -> void:
	var c := _cfg(e)
	var pos: Vector3 = e["pos"]
	var id := int(e.get("id", 0))
	var r := WorldGenerator.hash3(id, floori(a.clock.hours * 4.0), 1, SALT)
	var sm: Array = c["swim_m"]
	var dist := lerpf(float(sm[0]), float(sm[1]), r)
	var out := _seaward(a, pos)
	var side := (WorldGenerator.hash3(id, floori(a.clock.hours * 4.0), 2, SALT) - 0.5) * 1.2
	var dir := out.rotated(side)
	var g := Vector3(pos.x + dir.x * dist, pos.y, pos.z + dir.y * dist)
	if not _swimmable(a, g.x, g.z):
		g = Vector3(pos.x + out.x * dist, pos.y, pos.z + out.y * dist)
	e["haul"] = "sea"
	e["swim_goal"] = _swim_point(a, s, g) if _swimmable(a, g.x, g.z) else pos
	var bh: Array = c["back_h"]
	e["back_at_h"] = a.clock.hours + lerpf(float(bh[0]), float(bh[1]), WorldGenerator.hash3(id, floori(a.clock.hours * 4.0), 3, SALT))
	e["state"] = "flee"
	e.erase("sea_goal")


## Move e toward g at `speed` over land and water; true once there.
static func _go(a: GameAuthority, e: Dictionary, s: Dictionary, g: Vector3, speed: float, dt: float) -> bool:
	var pos: Vector3 = e["pos"]
	var to := Vector2(g.x - pos.x, g.z - pos.z)
	var l := to.length()
	if l < 0.2:
		return true
	var step_m := minf(l, speed * dt)
	var v := Vector2.ZERO
	var nx := pos.x
	var nz := pos.z
	var ny := pos.y
	var moved := false
	# Straight at the goal, or round a step too high to climb: half and
	# quarter turns either way (it was stuck in place against a bank).
	for turn: float in [0.0, 0.785, -0.785, 1.571, -1.571]:
		v = (to / l * step_m).rotated(turn)
		nx = pos.x + v.x
		nz = pos.z + v.y
		if _swimmable(a, nx, nz):
			ny = _swim_point(a, s, Vector3(nx, pos.y, nz)).y
			moved = true
			break
		var gy := a.world.ground_height_at(nx, nz, pos.y + 1.0)
		if gy <= pos.y + 1.05:
			ny = gy
			moved = true
			break
	if not moved:
		e["sea_goal"] = null   # walled in this way: pick another
		e["blocked"] = true
		return false
	e.erase("blocked")
	e["pos"] = Vector3(nx, ny, nz)
	e["yaw"] = atan2(v.x, v.y)
	if e["state"] not in ["flee", "walk"]:
		e["state"] = "walk"
	a.entities.moved(int(e["id"]))
	return l - step_m < 0.2


## Where it swims at (x, z): low in the water, head_m showing.
static func _swim_point(a: GameAuthority, s: Dictionary, p: Vector3) -> Vector3:
	var wh := FishHabits.water_here(a, p.x, p.z, p.y + 2.0)
	var h := float(s["size"][1])
	var y := wh.y + wh.x - h + float(s["hauls_out"].get("head_m", 0.15))
	return Vector3(p.x, maxf(y, wh.y), p.z)


## Is (x, z) sea deep enough to swim in now (the tide counted)?
static func _swimmable(a: GameAuthority, x: float, z: float) -> bool:
	if not Sea.at(a.world, floori(x), floori(z)):
		return false
	return FishHabits.water_here(a, x, z).x >= SWIM_DEPTH_M


## The way out to sea from (x, z): down the shore's slope, unit length.
static func _seaward(a: GameAuthority, p: Vector3) -> Vector2:
	var e := 2.0
	var gx := Sea.shore_dist(a.world, p.x + e, p.z) - Sea.shore_dist(a.world, p.x - e, p.z)
	var gz := Sea.shore_dist(a.world, p.x, p.z + e) - Sea.shore_dist(a.world, p.x, p.z - e)
	var g := Vector2(-gx, -gz)
	return g.normalized() if g.length() > 0.001 else Vector2(1, 0)


## The nearest water to swim off in, seaward of `from`, or null.
static func sea_spot(a: GameAuthority, from: Vector3) -> Variant:
	var out := _seaward(a, from)
	var d := 1.0
	while d <= SEA_LOOK_M:
		var x := from.x + out.x * d
		var z := from.z + out.y * d
		if not a.world.in_map_xz(floori(x), floori(z)):
			return null
		if _swimmable(a, x, z):
			return Vector3(x, from.y, z)
		d += 1.0
	return null


## A place to haul out again near `from` (out at sea): back up the slope
## to the shore, on coast ground, or null.
static func shore_spot(a: GameAuthority, e: Dictionary, from: Vector3) -> Variant:
	var id := int(e.get("id", 0))
	var back := -_seaward(a, from)
	var far := Sea.shore_dist(a.world, from.x, from.z)
	for t in 6:
		var dir := back.rotated((WorldGenerator.hash3(id, t, floori(a.clock.hours), SALT + 1) - 0.5) * 1.4)
		# In along that way till it stands up the beach: the shore is seldom
		# as far off as Sea.shore_dist says, since it counts bays and river
		# mouths too (a seal stayed out for good off a wide shallow).
		var want := 1.0 + 4.0 * WorldGenerator.hash3(id, t, 1, SALT + 1)
		var d := 0.0
		var sd := far
		var x := from.x
		var z := from.z
		for i in 16:
			d += maxf(1.0, sd * -0.6)
			x = from.x + dir.x * d
			z = from.z + dir.y * d
			sd = Sea.shore_dist(a.world, x, z)
			if sd >= want:
				break
		if sd < want:
			continue
		if not a.world.region_ready(Vector2i(floori(x / VoxelDefs.CHUNK), floori(z / VoxelDefs.CHUNK))):
			continue
		# Coast ground, colony or not: one already swimming here hauls out
		# on the nearest beach (colony_here only picks where they spawn).
		var p = Animals.land_spot(a, x, z, a.world.ground_height_at(x, z, float(a.world.size_blocks.y) - 1.0))
		if p != null and coast_ok(a, p):
			return p
	return null
