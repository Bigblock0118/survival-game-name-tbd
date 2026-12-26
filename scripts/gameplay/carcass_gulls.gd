class_name CarcassGulls
extends RefCounted
## Gulls gather at a whale washed up dead on a beach (asked for by Kyle,
## 2026-12-26: "dead wails should bring in meat eating birds like seaguls").
## Each stranded carcass near a player keeps a flock of herring gulls round
## it ("gulls" in Strandings' config): they wander and peck within stay_m of
## it, scatter when a player comes near like any gull and come back once the
## scare is over. They belong to the carcass ("carcass_of" its id) and go
## when it does. Kept up by the population pass (Animals.queue_population),
## not every frame; the flock isn't counted as the island's own gulls.

const SPECIES := "gull"


static func cfg() -> Dictionary:
	return Strandings.cfg().get("gulls", {})


## Is this animal one of a carcass's gulls?
static func is_carcass_gull(e: Dictionary) -> bool:
	return e.has("carcass_of")


## Keep each stranded carcass within reach of a player in its flock, and
## send off the gulls whose carcass is gone. Host only (the population pass).
static func gather(a: GameAuthority) -> void:
	var c := cfg()
	if c.is_empty():
		return
	var far := float(Animals.cfg("spawn")["despawn_m"])
	var flock := {}   # carcass id -> its gulls
	for g in a.entities.typed_shared("animal"):
		if is_carcass_gull(g):
			var cid := int(g["carcass_of"])
			var cr := a.entities.get_entity(cid)
			if cr.is_empty() or cr.get("type", "") != "carcass":
				a.entities.remove(int(g["id"]))   # eaten or cut up: they fly off
				continue
			flock[cid] = int(flock.get(cid, 0)) + 1
	for cr in a.entities.typed_shared("carcass"):
		if not bool(cr.get("stranded", false)):
			continue
		var at: Vector3 = cr["pos"]
		var near := false
		for pid in a.players:
			if not OneLife.is_out(a, pid) and (a.players[pid]["pos"] as Vector3).distance_to(at) <= far:
				near = true
		if not near:
			continue
		var want := flock_size(int(cr["id"]))
		var have := int(flock.get(int(cr["id"]), 0))
		if have < want:
			spawn_flock(a, cr, want - have)


## How many gulls a carcass draws: count [min, max], fixed by its id.
static func flock_size(cid: int) -> int:
	var n: Array = cfg().get("count", [6, 10])
	return int(round(lerpf(float(n[0]), float(n[n.size() - 1]), WorldGenerator.hash3(cid, 0, 0, 6611))))


## Put up to n gulls on the ground round carcass cr, ring_m [min, max] from
## it. Returns how many were put down.
static func spawn_flock(a: GameAuthority, cr: Dictionary, n: int) -> int:
	var c := cfg()
	var ring: Array = c.get("ring_m", [2.5, 8.0])
	var at: Vector3 = cr["pos"]
	var cid := int(cr["id"])
	var made := 0
	for t in n * 4:
		if made >= n:
			break
		var ang := WorldGenerator.hash3(cid, t, int(a.clock.hours), 6612) * TAU
		var d := lerpf(float(ring[0]), float(ring[1]), WorldGenerator.hash3(cid, t, int(a.clock.hours), 6613))
		var p = Animals.land_spot(a, at.x + cos(ang) * d, at.z + sin(ang) * d, at.y)
		if p == null:
			continue
		var g := Animals.make(SPECIES, p)
		g["carcass_of"] = cid
		g["yaw"] = ang + PI   # facing the carcass
		a.entities.add(g)
		made += 1
	if made > 0:
		cr["scavenged_by"] = SPECIES   # "picked at by a herring gull" (Butchery.describe)
		a.entities.moved(cid)
	return made


## Where a carcass's gull walks next: a spot within stay_m of its carcass,
## or null for any other animal (or when the carcass is gone).
static func goal(a: GameAuthority, e: Dictionary) -> Variant:
	if not is_carcass_gull(e):
		return null
	var cr := a.entities.get_entity(int(e["carcass_of"]))
	if cr.is_empty():
		return null
	var at: Vector3 = cr["pos"]
	var stay := float(cfg().get("stay_m", 8.0))
	var tick := int(a.clock.hours * 120.0)
	for k in 4:
		var r1 := WorldGenerator.hash3(int(e.get("id", 0)), tick, k * 2, 6614)
		var r2 := WorldGenerator.hash3(int(e.get("id", 0)), tick, k * 2 + 1, 6614)
		var d := lerpf(1.0, stay, r2)
		var p = Animals.land_spot(a, at.x + cos(r1 * TAU) * d, at.z + sin(r1 * TAU) * d, at.y)
		if p != null:
			return p
	return e["pos"]   # no dry spot this time: it stays where it is
