class_name SaltLicks
extends RefCounted
## Grazing animals come to lick salt springs (Block, question 2015 (b),
## 2026-12-23: deer, goats and sheep within a few hundred metres sometimes
## drift to a salt spring, making it a hunting spot). Numbers per species in
## data/animals.json "salt_licks", first drafts from Grok's research note
## (vault notes/2026-12-24-salt-licks.md); how visits appear is question 4620.
##
## Animals only exist near a player (spawned 24 to 48 m off, gone past
## despawn_m), so a visit shows two ways:
## - A herd's leader that is out (its active hours) and idle, within its
##   species' draw_m of a spring, rolls once a game hour with per_day / 24
##   chance (times its season's share) to set off for the spring: it walks
##   there in route legs (`leg`), its herd following, stays stay_h game hours
##   wandering on the crust, then goes back to its routes ("lick" on the
##   entity: {"x", "z", "r", "since_h", "till_h"}; "lick_rest_h" after).
## - Spawning (`spawn_spot`): while a player is within draw_m of a spring in
##   season, a spawn of these species takes the spring with chance `lean`:
##   at the spring itself when it lies inside the spawn ring's reach (a herd
##   already there), otherwise on the spring's side of the player, already
##   set off for it.
## Springs are read from the generator's cache of laid-out regions only
## (SaltSprings.cached_near), so nothing is laid out while playing.

const SALT := 7731


static func cfg() -> Dictionary:
	return Animals.cfg("salt_licks")


## The species' salt lick numbers, or empty when it doesn't come to salt.
static func of(species: String) -> Dictionary:
	return (cfg().get("species", {}) as Dictionary).get(species, {})


## The share of the base chance in this season (0 to 1).
static func season_share(a: GameAuthority, d: Dictionary) -> float:
	return float((d.get("seasons", {}) as Dictionary).get(Calendar.season(a.clock.hours), 0.0))


## The nearest salt spring to `p` within `max_m` of its pool's middle, as
## Vector4(x, z, radius, level), or Vector4.ZERO with radius 0 if none.
static func nearest(a: GameAuthority, p: Vector3, max_m: float) -> Vector4:
	if a.world == null or a.world.gen == null:
		return Vector4.ZERO
	var r := WorldGenerator.region_of_column(Vector2i(floori(p.x / VoxelDefs.CHUNK), floori(p.z / VoxelDefs.CHUNK)))
	var best := Vector4.ZERO
	var best_d := max_m
	for s in SaltSprings.cached_near(a.world.gen, r):
		var d := Vector2(p.x - s.x, p.z - s.y).length()
		if d <= best_d:
			best_d = d
			best = s
	return best


## Is the animal at a spring's crust (within the pool's radius and the crust)?
static func at_spring(e: Dictionary) -> bool:
	if not e.has("lick"):
		return false
	var l: Dictionary = e["lick"]
	var p: Vector3 = e["pos"]
	return Vector2(p.x - float(l["x"]), p.z - float(l["z"])).length() <= float(l["r"]) + SaltSprings.CRUST_M


## The idle herd leader's next goal for a salt trip, or null (go on as
## before). Starts a trip by the hourly roll, walks it, and ends it.
static func goal(a: GameAuthority, e: Dictionary) -> Variant:
	var d := of(str(e.get("species", "")))
	if d.is_empty() or Husbandry.is_kept(e) or Husbandry.is_young(e):
		return null
	var h := a.clock.hours
	if not e.has("lick"):
		if h < float(e.get("lick_rest_h", -1.0)):
			return null
		var hour := floori(h)
		if int(e.get("lick_roll_h", -1)) == hour:
			return null
		e["lick_roll_h"] = hour
		var chance := float(d.get("per_day", 0.0)) / 24.0 * season_share(a, d)
		if chance <= 0.0 or WorldGenerator.hash3(int(e.get("id", 0)), hour, SALT, 0) >= chance:
			return null
		var s := nearest(a, e["pos"], float(d.get("draw_m", 0.0)))
		if s.z <= 0.0:
			return null
		start(a, e, s)
	var l: Dictionary = e["lick"]
	if at_spring(e):
		if float(l.get("till_h", -1.0)) < 0.0:
			l["till_h"] = h + float(d.get("stay_h", 0.25))   # arrived: lick a while
		if h >= float(l["till_h"]):
			finish(a, e)
			return null
		# Wander on the crust round the pool while it licks.
		var ang := WorldGenerator.hash3(int(e.get("id", 0)), int(h * 600.0), SALT, 1) * TAU
		var rr := float(l["r"]) + 0.5 + WorldGenerator.hash3(int(e.get("id", 0)), int(h * 600.0), SALT, 2) * (SaltSprings.CRUST_M - 1.0)
		var to = Animals.land_spot(a, float(l["x"]) + cos(ang) * rr, float(l["z"]) + sin(ang) * rr, (e["pos"] as Vector3).y)
		if to != null and Animals.path_end(a, e, e["pos"], (to as Vector3) - (e["pos"] as Vector3)) != null:
			return to
		return e["pos"]
	if h - float(l.get("since_h", h)) > float(cfg().get("give_up_h", 12.0)):
		finish(a, e)   # never got there (cut off by water or cliffs): give up
		return null
	var step = leg(a, e, Vector2(float(l["x"]), float(l["z"])))
	if step == null:
		finish(a, e)
	return step


## Set the animal off for spring `s` (Vector4 from `nearest`).
static func start(a: GameAuthority, e: Dictionary, s: Vector4) -> void:
	e["lick"] = {"x": s.x, "z": s.y, "r": s.z, "since_h": a.clock.hours, "till_h": -1.0}


## End a trip: back to its routes, with no new trip for rest_h game hours.
static func finish(a: GameAuthority, e: Dictionary) -> void:
	e.erase("lick")
	e["lick_rest_h"] = a.clock.hours + float(cfg().get("rest_h", 24.0))


## One route leg toward `to`: the walkable step of step_m (Animals' routes)
## that gets nearest it, worn trails pulling a little as on any route.
static func leg(a: GameAuthority, e: Dictionary, to: Vector2) -> Variant:
	var rc := Animals.cfg("routes")
	var pos: Vector3 = e["pos"]
	var here := Vector2(pos.x, pos.z).distance_to(to)
	var step_m := minf(float(rc.get("step_m", 6.0)), maxf(here, 1.0))
	var best = null
	var best_score := -INF
	for i in 12:
		var ang := TAU * i / 12.0
		var x := pos.x + cos(ang) * step_m
		var z := pos.z + sin(ang) * step_m
		var p = Animals.land_spot(a, x, z, pos.y)
		if p == null:
			continue
		var end = Animals.path_end(a, e, pos, (p as Vector3) - pos)
		if end == null or ((end as Vector3) - (p as Vector3)).length() > 0.8:
			continue   # not walkable straight there
		var score := here - Vector2(x, z).distance_to(to)
		score += minf(Trails.wear_at(a, Vector2i(floori(x), floori(z))), 60.0) / 60.0 * float(rc.get("trail_pull_m", 3.0))
		if score > best_score:
			best_score = score
			best = p
	return best


## Where a new herd of `species` spawns for player position `pp`, given the
## ring's angle and distance: Vector3(x, 1 if at the spring else 0, z), or
## null to spawn as usual. `t` is the spawn try (for the roll).
static func spawn_spot(a: GameAuthority, species: String, pp: Vector3, ang: float, d: float, t: int) -> Variant:
	var sd := of(species)
	if sd.is_empty():
		return null
	var share := season_share(a, sd)
	if share <= 0.0:
		return null
	var s := nearest(a, pp, float(sd.get("draw_m", 0.0)))
	if s.z <= 0.0:
		return null
	var roll := WorldGenerator.hash3(int(a.clock.hours * 60.0), t, species.hash(), SALT + 3)
	if roll >= float(cfg().get("lean", 0.5)) * share:
		return null
	var to := Vector2(s.x - pp.x, s.y - pp.z)
	var far := float(Animals.cfg("spawn").get("despawn_m", 80.0))
	if to.length() + s.z + SaltSprings.CRUST_M < far - 8.0:
		# Close enough to be kept: the herd is already at the spring.
		var rr := s.z + 0.5 + WorldGenerator.hash3(int(a.clock.hours * 60.0), t, species.hash(), SALT + 4) * (SaltSprings.CRUST_M - 1.0)
		return Vector3(s.x + cos(ang) * rr, 1.0, s.y + sin(ang) * rr)
	# Further off: on the spring's side of the player, within a quarter turn.
	var spread := (fposmod(ang, TAU) / TAU - 0.5) * PI * 0.5
	var dir := to.normalized().rotated(spread)
	return Vector3(pp.x + dir.x * d, 0.0, pp.z + dir.y * d)


## After a salt spawn at `at` (from spawn_spot), set the new leader off for
## the spring, or mark it already there.
static func spawned(a: GameAuthority, e: Dictionary, at: Vector3) -> void:
	var sd := of(str(e.get("species", "")))
	var s := nearest(a, e["pos"], float(sd.get("draw_m", 0.0)) + float(Animals.cfg("spawn").get("radius_max_m", 48.0)))
	if s.z <= 0.0:
		return
	start(a, e, s)
	if at.y > 0.5:
		(e["lick"] as Dictionary)["till_h"] = a.clock.hours + float(sd.get("stay_h", 0.25))
