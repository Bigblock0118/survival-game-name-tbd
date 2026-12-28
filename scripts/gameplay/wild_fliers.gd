class_name WildFliers
extends RefCounted
## Big birds that really fly (picked by Kyle, 2026-12-28): the raven and the
## white-tailed eagle. Both circle high up on spread wings, come down to feed
## and take off when anyone comes near.
##
## - Ravens gather over a carcass, wherever it came from, and circle there:
##   seen from afar, they lead a hunter to meat. With nobody near they land and
##   peck a little of it away. Now and then a deer that something else killed
##   lies out there with ravens over it (`finds`), so following them pays.
## - The eagle circles over the water it was found beside, stoops on a fish
##   near it and carries it ashore to eat. Drive it off and it leaves the fish.
##
## A bird in the air has "air": "circle" (round "ring", a point on the
## ground) or "land" (down to "goal"), and "foot", the ground under it, where
## it drops when killed (`foot`). Everything else about it is an ordinary
## animal's. Host only (Animals.step and the population pass); numbers in each
## species' "flies" and in data/animals.json "raven_finds".

const SALT := 9641
const FINDS_META := "raven_finds_day"


static func cfg(species: String) -> Dictionary:
	return Animals.spec(species).get("flies", {})


static func in_air(e: Dictionary) -> bool:
	return str(e.get("air", "")) != ""


## The ground an animal stands on, or would fall to: under a bird in the air,
## at the foot of the trunk for one up a tree (Climbers).
static func foot(e: Dictionary) -> Vector3:
	return e["foot"] if e.has("foot") else e["pos"]


static func _s(seconds: float) -> float:
	return seconds * 24.0 / GameClock.REAL_SECONDS_PER_DAY


static func _roll(a: GameAuthority, e: Dictionary, k: int) -> float:
	return WorldGenerator.hash3(int(e.get("id", 0)), int(a.clock.hours * 600.0), k, SALT)


## The ground or water surface under (x, z).
static func surface(a: GameAuthority, x: float, z: float) -> float:
	var g := a.world.ground_height_at(x, z, float(a.world.size_blocks.y) - 1.0)
	var top := g
	while top < g + 40.0 and Animals._water_at(a, Vector3(x, top + 0.25, z)):
		top += 0.5
	return top


## Step a flier. True while it is in the air or feeding, or just took off.
static func step(a: GameAuthority, e: Dictionary, dt: float) -> bool:
	var c := cfg(e["species"])
	if c.is_empty() or Husbandry.is_kept(e):
		return false
	var np := Animals._nearest_player(a, e["pos"])
	var close: bool = np[0] >= 0 and float(np[1]) < Animals.flee_distance(a, e)
	var day := Animals.active(e["species"], a.clock.hour_of_day())
	if in_air(e):
		_fly(a, e, c, close, day, dt)
		return true
	if close or str(e["state"]) == "flee":
		_drop_fish(a, e)
		take_off(a, e, c)
		return true
	if str(e["state"]) == "feed":
		if a.clock.hours < float(e.get("feed_until_h", 0.0)):
			return true
		e.erase("fish")   # eaten
		e["state"] = "idle"
		e["until_h"] = a.clock.hours
	if day and a.clock.hours >= float(e.get("rest_until_h", 0.0)):
		take_off(a, e, c)
		return true
	return false


## Up into the air: it climbs to its circling height round where it was, or
## over the carcass it belongs to.
static func take_off(a: GameAuthority, e: Dictionary, c: Dictionary) -> void:
	e["air"] = "circle"
	e["state"] = "fly"
	e["foot"] = e["pos"]
	e["ring"] = e["pos"]
	var r: Array = c.get("soar_s", [40.0, 90.0])
	e["soar_until_h"] = a.clock.hours + _s(lerpf(float(r[0]), float(r[1]), _roll(a, e, 1)))


static func _fly(a: GameAuthority, e: Dictionary, c: Dictionary, close: bool, day: bool, dt: float) -> void:
	var pos: Vector3 = e["pos"]
	var over := _over(a, e)
	if e.has("over") and over.is_empty():
		e.erase("over")   # its carcass is gone
	if not over.is_empty():
		e["ring"] = over["pos"]
	var to: Vector3
	if str(e["air"]) == "land":
		to = e["goal"]
		if close and str(e.get("fish", "")) == "":
			e["air"] = "circle"   # someone is there: up again
			e["soar_until_h"] = a.clock.hours + _s(20.0)
			to = _ring_point(e, c, pos)
	else:
		if a.clock.hours >= float(e.get("soar_until_h", 0.0)) or not day:
			_pick_landing(a, e, c, over, day)
		to = e["goal"] if str(e["air"]) == "land" else _ring_point(e, c, pos)
	var speed := float(c.get("speed", 8.0))
	var flat := Vector3(to.x - pos.x, 0.0, to.z - pos.z)
	var d := flat.length()
	var landing := str(e["air"]) == "land"
	if landing:
		speed = minf(speed, maxf(2.0, d * 1.5))
	var stepl := minf(d, speed * dt)
	var nxt := pos + (flat / d * stepl if d > 0.001 else Vector3.ZERO)
	var ground := surface(a, nxt.x, nxt.z)
	var want := to.y
	if landing:
		# A long glide down: no lower than the slope to its landing spot.
		want = to.y + d * 0.55
	else:
		want = maxf((e["ring"] as Vector3).y, ground) + float(c.get("height_m", 12.0))
	var climb := float(c.get("climb", 3.0)) * dt
	nxt.y = maxf(pos.y + clampf(want - pos.y, -climb * 2.0, climb), ground)
	e["pos"] = nxt
	e["foot"] = Vector3(nxt.x, ground, nxt.z)
	if stepl > 0.001:
		e["yaw"] = atan2(flat.x, flat.z)
	if landing and d < 0.3 and nxt.y - to.y < 0.35:
		_touch_down(a, e, c)
	a.entities.moved(int(e["id"]))


## A point a little ahead of it on its circle, so that it flies onto the
## circle from anywhere and round it.
static func _ring_point(e: Dictionary, c: Dictionary, pos: Vector3) -> Vector3:
	var ring: Vector3 = e["ring"]
	var r := float(c.get("circle_m", 10.0)) * (0.8 + 0.4 * fposmod(float(int(e.get("id", 0))) * 0.618, 1.0))
	var ang := atan2(pos.z - ring.z, pos.x - ring.x) + 0.6
	return ring + Vector3(cos(ang) * r, 0.0, sin(ang) * r)


## Done circling: down to its carcass, onto a fish, or to rest on the ground.
static func _pick_landing(a: GameAuthority, e: Dictionary, c: Dictionary, over: Dictionary, day: bool) -> void:
	var ring: Vector3 = e["ring"]
	e["soar_until_h"] = a.clock.hours + _s(12.0)   # nothing yet: looks again soon
	if day and not over.is_empty():
		if not Predators.scavengeable(a, over):
			return   # someone stands by it, or it is picked clean: keeps circling
		var ang := _roll(a, e, 2) * TAU
		var p = Animals.land_spot(a, ring.x + cos(ang) * 0.7, ring.z + sin(ang) * 0.7, ring.y)
		if p != null:
			e["goal"] = p
			e["air"] = "land"
		return
	if day and c.has("fish"):
		var f := _fish_near(a, e, c)
		if not f.is_empty():
			var fp: Vector3 = f["pos"]
			e["fish"] = str(f["species"])
			e["fish_id"] = int(f["id"])
			e["goal"] = Vector3(fp.x, surface(a, fp.x, fp.z), fp.z)
			e["air"] = "land"
			return
	for k in 6:
		var ang := _roll(a, e, 10 + k) * TAU
		var d := 2.0 + _roll(a, e, 20 + k) * float(c.get("circle_m", 10.0))
		var p = Animals.habitat_spot(a, e["species"], ring.x + cos(ang) * d, ring.z + sin(ang) * d)
		if p != null and Animals.far_from_players(a, p, Animals.flee_distance(a, e) * 1.2):
			e["goal"] = p
			e["air"] = "land"
			return


static func _touch_down(a: GameAuthority, e: Dictionary, c: Dictionary) -> void:
	if e.has("fish_id"):
		_grab(a, e, c)
		return
	e.erase("air")
	e.erase("foot")
	e["pos"] = e["goal"]
	e["state"] = "idle"
	e["until_h"] = a.clock.hours
	e["rest_until_h"] = a.clock.hours + _s(float(c.get("rest_s", 60.0)) * (0.6 + 0.8 * _roll(a, e, 3)))
	if str(e.get("fish", "")) != "":
		e["state"] = "feed"
		e["feed_until_h"] = a.clock.hours + _s(float(c.get("feed_s", 60.0)))
		return
	var over := _over(a, e)
	if over.is_empty() or not Predators.scavengeable(a, over):
		return
	over["yield"] = float(over.get("yield", 1.0)) * (1.0 - clampf(float(c.get("pecks", 0.05)), 0.0, 0.5))
	over["scavenged_by"] = str(e["species"])
	a.entities.changed(int(over["id"]))
	var at: Vector3 = over["pos"]
	var pos: Vector3 = e["pos"]
	e["yaw"] = atan2(at.x - pos.x, at.z - pos.z)
	e["state"] = "feed"
	e["feed_until_h"] = a.clock.hours + _s(float(c.get("feed_s", 40.0)))


# --- the eagle's fish ---------------------------------------------------------------

static func _fish_near(a: GameAuthority, e: Dictionary, c: Dictionary) -> Dictionary:
	var fc: Dictionary = c["fish"]
	var ring: Vector3 = e["ring"]
	var kinds: Array = fc.get("species", [])
	var best := {}
	var best_d := INF
	for f in a.entities.near(ring, float(fc.get("look_m", 30.0)), "animal"):
		if not kinds.has(str(f["species"])) or Husbandry.is_kept(f) or f.has("line"):
			continue
		var fp: Vector3 = f["pos"]
		if surface(a, fp.x, fp.z) - fp.y > float(fc.get("deep_m", 2.0)):
			continue   # too deep to snatch
		var d := fp.distance_to(ring)
		if d < best_d and Animals.far_from_players(a, fp, 8.0):
			best_d = d
			best = f
	return best


## At the water: the fish is taken if it is still near, then carried to the
## nearest shore to eat; otherwise up again with nothing.
static func _grab(a: GameAuthority, e: Dictionary, c: Dictionary) -> void:
	var f := a.entities.get_entity(int(e["fish_id"]))
	e.erase("fish_id")
	var pos: Vector3 = e["pos"]
	e["air"] = "circle"
	e["soar_until_h"] = a.clock.hours + _s(30.0)
	var got := false
	if not f.is_empty() and str(f.get("type", "")) == "animal":
		var fp: Vector3 = f["pos"]
		got = Vector2(fp.x - pos.x, fp.z - pos.z).length() < 2.5 and _roll(a, e, 4) < float((c["fish"] as Dictionary).get("catch", 0.6))
		if got:
			a.entities.remove(int(f["id"]))
		else:
			Animals.scare(a, f, pos, Animals.scare_hours(f))
	if not got:
		e.erase("fish")
		return
	for ringm: float in [4.0, 8.0, 14.0, 22.0, 32.0]:
		for k in 8:
			var ang := (k + _roll(a, e, 5)) * TAU / 8.0
			var x: float = pos.x + cos(ang) * ringm
			var z: float = pos.z + sin(ang) * ringm
			var p = Animals.land_spot(a, x, z, a.world.ground_height_at(x, z, float(a.world.size_blocks.y) - 1.0))
			if p != null:
				e["goal"] = p
				e["air"] = "land"
				return
	e.erase("fish")   # no shore near: it eats on the wing


## Driven off its meal: the fish is left lying, partly eaten.
static func _drop_fish(a: GameAuthority, e: Dictionary) -> void:
	var sp := str(e.get("fish", ""))
	if sp == "":
		return
	e.erase("fish")
	var carc := Butchery.make(Animals.make(sp, e["pos"]))
	carc["killed_by"] = str(e["species"])
	a.entities.add(carc)


# --- ravens and carcasses -------------------------------------------------------------

## The carcass this raven keeps to, or {}.
static func _over(a: GameAuthority, e: Dictionary) -> Dictionary:
	if not e.has("over"):
		return {}
	var cr := a.entities.get_entity(int(e["over"]))
	return cr if str(cr.get("type", "")) == "carcass" else {}


## Ravens find each carcass near a player that is big enough and has lain a
## while (the population pass): a pair or so flies in from out of sight.
static func gather(a: GameAuthority) -> void:
	var sp := "raven"
	var g: Dictionary = cfg(sp).get("gathers", {})
	if g.is_empty() or not Animals.active(sp, a.clock.hour_of_day()):
		return
	var have := {}
	var total := 0
	for r: Dictionary in a.entities.typed_shared("animal"):
		if str(r["species"]) == sp:
			total += 1
			if r.has("over"):
				have[int(r["over"])] = true
	for cr: Dictionary in a.entities.typed_shared("carcass"):
		if total >= int(g.get("max", 6)):
			return
		if have.has(int(cr["id"])) or float(cr.get("spoil", 0.0)) < float(g.get("spoil", 0.04)) \
				or float(cr.get("yield", 1.0)) < float(Predators.scav_cfg().get("min_yield", 0.15)):
			continue
		if float((Animals.spec(str(cr["species"])).get("size", [0.0]) as Array)[0]) < float(g.get("size_m", 0.9)):
			continue   # a hare is not seen from the sky
		var at: Vector3 = cr["pos"]
		if Animals.far_from_players(a, at, float(Animals.cfg("spawn")["despawn_m"]) * 0.9) or StoreRooms.indoors(a.world, at):
			continue
		total += _fly_in(a, sp, cr, g)


## [min, max] ravens for a carcass, by its id. Returns how many came.
static func _fly_in(a: GameAuthority, sp: String, cr: Dictionary, g: Dictionary) -> int:
	var n: Array = g.get("count", [1, 3])
	var cid := int(cr["id"])
	var want := roundi(lerpf(float(n[0]), float(n[1]), WorldGenerator.hash3(cid, 1, 0, SALT)))
	var at: Vector3 = cr["pos"]
	var c := cfg(sp)
	for k in want:
		var ang := WorldGenerator.hash3(cid, 2 + k, 0, SALT) * TAU
		var from := at + Vector3(cos(ang), 0.0, sin(ang)) * 45.0
		var e := Animals.make(sp, from + Vector3(0.0, float(c.get("height_m", 12.0)) + 4.0, 0.0))
		e["over"] = cid
		var id := a.entities.add(e)
		take_off(a, a.entities.get_entity(id), c)
		var bird := a.entities.get_entity(id)
		bird["ring"] = at
		bird["foot"] = Vector3(from.x, at.y, from.z)
	return want


## Once a game day for each player: maybe a deer killed by something else,
## half eaten, lies out of sight, and the ravens are already over it.
static func finds(a: GameAuthority) -> void:
	var day := int(floor(a.clock.hours / 24.0))
	if not a.has_meta(FINDS_META):
		a.set_meta(FINDS_META, day)
		return
	# Not before it is light, so the ravens can be seen.
	if int(a.get_meta(FINDS_META)) == day or not Animals.active("raven", a.clock.hour_of_day()):
		return
	a.set_meta(FINDS_META, day)
	var c := Animals.cfg("raven_finds")
	for pid: int in a.players:
		if not OneLife.is_out(a, pid) and WorldGenerator.hash3(day, int(pid), a.world.world_seed, SALT + 1) < float(c.get("chance_per_day", 0.0)):
			find_near(a, pid, day)


## Lay such a carcass near player `pid`. Its id, or -1 when no spot was found.
static func find_near(a: GameAuthority, pid: int, salt := 0) -> int:
	var c := Animals.cfg("raven_finds")
	var pp: Vector3 = a.players[pid]["pos"]
	var nm: Array = c.get("near_m", [45.0, 70.0])
	var kinds: Array = c.get("species", ["roe_deer"])
	for t in int(c.get("tries", 24)):
		var ang := WorldGenerator.hash3(salt, t, 0, SALT + 2) * TAU
		var d := lerpf(float(nm[0]), float(nm[1]), WorldGenerator.hash3(salt, t, 1, SALT + 2))
		var x := pp.x + cos(ang) * d
		var z := pp.z + sin(ang) * d
		if not a.world.region_ready(Vector2i(floori(x / VoxelDefs.CHUNK), floori(z / VoxelDefs.CHUNK))):
			continue
		var sp := str(kinds[int(WorldGenerator.hash3(salt, t, 2, SALT + 2) * kinds.size()) % kinds.size()])
		var p = Animals.habitat_spot(a, sp, x, z)
		if p == null:
			continue
		var carc := Butchery.make(Animals.make(sp, p))
		var y: Array = c.get("yield", [0.35, 0.65])
		var sl: Array = c.get("spoil", [0.1, 0.4])
		carc["yaw"] = ang
		carc["yield"] = lerpf(float(y[0]), float(y[1]), WorldGenerator.hash3(salt, t, 3, SALT + 2))
		carc["spoil"] = lerpf(float(sl[0]), float(sl[1]), WorldGenerator.hash3(salt, t, 4, SALT + 2))
		carc["scavenged_by"] = "raven"
		var id := a.entities.add(carc)
		_fly_in(a, "raven", a.entities.get_entity(id), cfg("raven").get("gathers", {}))
		return id
	return -1


## What the crosshair adds for one in the air or at a meal, or "".
static func says(e: Dictionary) -> String:
	if str(e.get("air", "")) == "land":
		return ", coming down"
	if in_air(e):
		return ", circling over something" if e.has("over") else ", circling"
	return ""


static func validate(species: Dictionary, an: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for sp: String in species:
		var c: Dictionary = species[sp].get("flies", {})
		if c.is_empty():
			continue
		for k: String in ["speed", "climb", "circle_m", "height_m", "rest_s", "feed_s"]:
			if float(c.get(k, 0.0)) <= 0.0:
				errors.append("animals.json %s flies: '%s' must be above 0" % [sp, k])
		for f: String in (c.get("fish", {}) as Dictionary).get("species", []):
			if not species.has(f):
				errors.append("animals.json %s flies: unknown fish '%s'" % [sp, f])
	for sp: String in (an.get("raven_finds", {}) as Dictionary).get("species", []):
		if not species.has(sp):
			errors.append("animals.json raven_finds: unknown species '%s'" % sp)
	return errors
