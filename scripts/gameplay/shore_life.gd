class_name ShoreLife
extends RefCounted
## Small life of the sandy beaches and tide pools (asked for by Kyle,
## 2026-12-28: "small fish to the beaches minnows and stuff like that",
## "hemit crabs in the tide pools"; first draft): shoals of sand eels and
## three-spined sticklebacks in the shallows, sand gobies on the sand, hermit
## crabs in the tide pools. They are ordinary water animals (data/animals.json,
## Animals, FishHabits, TideStrand); this helper adds what is their own, read
## from optional keys of the species:
##   shore {out_m, along_m}   spawns in the strip of sea out_m [from, to]
##                            metres off the shore line, along_m [from, to]
##                            along the shore from the player: a ring of random
##                            spots (Animals) seldom hits so narrow a strip.
##                            With pools "only": in a pool that far along.
##   pools "only" / "also"    lives only in tide pools, or in them as well as
##                            in its own water. No other species does.
##   hides {how, after_s, for_s}  "sand": after fleeing after_s seconds over
##                            sand it dives into it, and it sleeps buried
##                            outside its hours; "shell": it stops and draws
##                            into its shell instead of fleeing. Hidden (state
##                            "hide") for for_s [from, to] seconds, and longer
##                            while a player is still too near.
##   despawn_m, calm_m        its own spawn.despawn_m and Animals.CALM_NEAR_M:
##                            tiny animals are not seen far off, so they are
##                            kept near the player and stepped 10 times a
##                            second from closer in.
## Design: docs/design/shore-life.md.

const SALT := 110300
## A player further than this from the shore line has no shore strip near.
const SHORE_REACH_M := 40.0
## Sea distance is read this far apart to find which way the shore runs.
const SLOPE_M := 3.0
## A buried fish lies this far under the top of the sand.
const BURIED_M := 0.06
## Not clear yet when its time is up: it looks again this many seconds later.
const LOOK_AGAIN_S := 1.0
## How far one dart of a small fish goes, and the ways it tries, from
## straight away from the threat round to past it.
const DART_M := 3.0
const DART_TURNS := [0.0, 0.7, -0.7, 1.4, -1.4, 2.2, -2.2]


static func _hours(seconds: float) -> float:
	return seconds * 24.0 / GameClock.REAL_SECONDS_PER_DAY


## "only", "also" or "": does the species live in tide pools?
static func pools(species: String) -> String:
	return str(Animals.spec(species).get("pools", ""))


## Is (x, z) the water of a tide pool? Reads the column's water level first,
## so most of the land answers without the sea's distance.
static func in_pool(world: VoxelWorld, x: int, z: int) -> bool:
	return world.water_surface(x, z) == Basins.SEA_LEVEL and TidePools.at(world, x, z)


static func despawn_m(species: String, usual: float) -> float:
	return float(Animals.spec(species).get("despawn_m", usual))


static func hidden(e: Dictionary) -> bool:
	return str(e.get("state", "")) == "hide"


## Where to try spawning a shore species for a player at pp, on try t: null
## for a species with no "shore" (Animals picks the spot), Vector3.INF when
## there is no shore or pool here for it.
static func spawn_spot(a: GameAuthority, species: String, pp: Vector3, t: int) -> Variant:
	var sh: Dictionary = Animals.spec(species).get("shore", {})
	if sh.is_empty():
		return null
	var w := a.world
	var d := Sea.shore_dist(w, pp.x, pp.z)
	if absf(d) > SHORE_REACH_M:
		return Vector3.INF
	# Inland is the way the sea's distance grows.
	var inland := Vector2(Sea.shore_dist(w, pp.x + SLOPE_M, pp.z) - d, Sea.shore_dist(w, pp.x, pp.z + SLOPE_M) - d)
	if inland.length() < 0.01:
		return Vector3.INF
	inland = inland.normalized()
	var minute := int(a.clock.hours * 60.0)
	var sd := species.hash()
	var along: Array = sh["along_m"]
	var side := lerpf(float(along[0]), float(along[1]), WorldGenerator.hash3(minute, t, sd, SALT))
	if WorldGenerator.hash3(minute, t, sd, SALT + 1) < 0.5:
		side = -side
	var r := WorldGenerator.hash3(minute, t, sd, SALT + 2)
	var only_pools := pools(species) == "only"
	var want := 0.5 * (TidePools.POOL_FROM_M + TidePools.POOL_TO_M)
	if not only_pools:
		var out: Array = sh["out_m"]
		want = -lerpf(float(out[0]), float(out[1]), r)
	var p := Vector2(pp.x, pp.z) + inland * (want - d) + Vector2(-inland.y, inland.x) * side
	if not only_pools:
		return Vector3(p.x, pp.y, p.y)
	var pool := TidePools.pool_in_cell(floori(p.x / TidePools.POOL_CELL), floori(p.y / TidePools.POOL_CELL), w.world_seed)
	if pool.z <= 0.0:
		return Vector3.INF
	return Vector3(pool.x, pp.y, pool.y)


## One step of a species that hides: true when it did all it does this step.
static func step(a: GameAuthority, e: Dictionary) -> bool:
	var s := Animals.spec(str(e["species"]))
	if not s.has("hides"):
		return false
	var h: Dictionary = s["hides"]
	var now := a.clock.hours
	var sand := str(h["how"]) == "sand"
	var awake := Animals.active(str(e["species"]), a.clock.hour_of_day())
	if hidden(e):
		if now < float(e.get("hide_h", 0.0)) or (sand and not awake):
			return true
		if _player_near(a, e) or not _come_out(a, e, sand):
			e["hide_h"] = now + _hours(LOOK_AGAIN_S)
		return true
	if not sand:
		if not _player_near(a, e):
			return false
		_hide(a, e, h)
		return true
	if str(e.get("state", "")) != "flee":
		e.erase("dart_h")
		return not awake and _bury(a, e, h)
	if not e.has("dart_h"):
		e["dart_h"] = now
	return now - float(e["dart_h"]) >= _hours(float(h.get("after_s", 0.0))) and _bury(a, e, h)


## Something frightened it (Animals.scare): true when it stays hidden, or
## draws into its shell, instead of fleeing.
static func scared(a: GameAuthority, e: Dictionary) -> bool:
	var h: Dictionary = Animals.spec(str(e["species"])).get("hides", {})
	if h.is_empty() or (str(h["how"]) == "sand" and not hidden(e)):
		return false
	_hide(a, e, h)
	return true


## Where a small shore fish darts to: DART_M off, straight away from what
## frightened it or the nearest way to that it can swim. A whole shoal picks
## in one frame, and Animals.flee_goal's walk of 12 ways 8 m long costs up to
## 10 ms a fish, so this only looks at the middle and end of each way and
## takes the first that will do.
static func dart_goal(a: GameAuthority, e: Dictionary, away: Vector3) -> Vector3:
	var pos: Vector3 = e["pos"]
	var lean := (Animals._rand(e, a, SALT + 4) - 0.5) * 0.5   # so they fan out a little
	for turn: float in DART_TURNS:
		var way := away.rotated(Vector3.UP, turn + lean) * DART_M
		if Animals._step_spot(a, e, pos, way * 0.5) != null and Animals._step_spot(a, e, pos, way) != null:
			return pos + way
	return pos


static func _player_near(a: GameAuthority, e: Dictionary) -> bool:
	var np := Animals._nearest_player(a, e["pos"])
	if int(np[0]) < 0:
		return false
	return float(np[1]) < AnimalSenses.alarm_distance(a, e, int(np[0]), Animals.flee_distance(a, e))


static func _hide(a: GameAuthority, e: Dictionary, h: Dictionary) -> void:
	var span: Array = h["for_s"]
	e["state"] = "hide"
	e["goal"] = e["pos"]
	e["hide_h"] = a.clock.hours + _hours(lerpf(float(span[0]), float(span[1]), Animals._rand(e, a, SALT + 3)))


## Dive into the bed where it swims, if that is sand.
static func _bury(a: GameAuthority, e: Dictionary, h: Dictionary) -> bool:
	var pos: Vector3 = e["pos"]
	var bed := FishHabits.water_here(a, pos.x, pos.z, pos.y + 1.0).y
	if FishHabits.bed_kind(a, pos.x, pos.z, bed) != "sand":
		return false
	e["pos"] = Vector3(pos.x, bed - BURIED_M, pos.z)
	e.erase("dart_h")
	_hide(a, e, h)
	return true


## Out of its shell, or up out of the sand: false when the tide has left no
## water over it to swim in, and it stays buried.
static func _come_out(a: GameAuthority, e: Dictionary, sand: bool) -> bool:
	if sand:
		var pos: Vector3 = e["pos"]
		var up = Animals.habitat_spot(a, str(e["species"]), pos.x, pos.z)
		if up == null:
			return false
		e["pos"] = up
	e["state"] = "idle"
	e["until_h"] = a.clock.hours
	e.erase("hide_h")
	return true


## What the crosshair box adds for a hidden animal.
static func describe(e: Dictionary) -> String:
	var how := str((Animals.spec(str(e["species"])).get("hides", {}) as Dictionary).get("how", ""))
	return ", buried in the sand" if how == "sand" else ", drawn into its shell"


## Problems in a species' own keys (GameData, at startup).
static func validate(species: String, d: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var w := "animals.json species %s" % species
	if d.has("pools") and not (str(d["pools"]) in ["only", "also"]):
		errors.append("%s: pools must be only or also" % w)
	if d.has("shore"):
		var sh: Dictionary = d["shore"]
		var keys := ["along_m"] if str(d.get("pools", "")) == "only" else ["along_m", "out_m"]
		for k in keys:
			if not (sh.get(k) is Array) or (sh[k] as Array).size() != 2:
				errors.append("%s: shore needs %s [from, to]" % [w, k])
	if d.has("hides"):
		var h: Dictionary = d["hides"]
		if not (str(h.get("how", "")) in ["sand", "shell"]) or not (h.get("for_s") is Array) or (h["for_s"] as Array).size() != 2:
			errors.append("%s: hides needs how (sand or shell) and for_s [from, to]" % w)
	return errors
