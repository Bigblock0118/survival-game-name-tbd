class_name FireEmbers
extends RefCounted
## Wind-blown embers (asked for by Block, 2026-12-20, question 1132: "more
## fire spread dangers even if a pit doesn't spread"; first draft). In a
## strong wind a big wild fire (a burning tree, woodpile or built piece)
## throws burning embers downwind, further than its own reach, so a fire can
## jump a path or a cleared gap ("spotting"). Grass fires and campfires never
## throw them (a campfire in its pit never spreads: Kyle, question 521).
## Numbers in data/fire.json "spread" "embers"; rolled from
## FireSpread._spread_from in the same seeded spread job, so the outcome is
## the same however the job is split over frames.

const TELL_META := "fire_embers_told"


static func cfg() -> Dictionary:
	return FireSpread.cfg()["embers"]


## How strongly a wild fire of this kind throws embers (0 = never).
static func source_mult(f: Dictionary) -> float:
	return float((cfg()["sources"] as Dictionary).get(str(f.get("wild", "")), 0.0))


## Embers thrown a game hour by a source at full mult in wind `wstr` (0-1):
## none below min_wind, rising to per_hour at full wind.
static func rate(wstr: float) -> float:
	var c := cfg()
	var lo := float(c["min_wind"])
	if wstr < lo:
		return 0.0
	return float(c["per_hour"]) * (wstr - lo) / maxf(0.001, 1.0 - lo)


## Where an ember thrown from `from` lands, across the ground, for two rolls
## r_dist and r_side (0-1): min_m to max_m x wind downwind, up to side_frac
## of that to either side.
static func landing(from: Vector3, wdir: Vector2, wstr: float, r_dist: float, r_side: float) -> Vector2:
	var c := cfg()
	var lo := float(c["min_m"])
	var hi := maxf(lo, float(c["max_m"]) * wstr)
	var d := lerpf(lo, hi, r_dist)
	var side := (r_side * 2.0 - 1.0) * float(c["side_frac"]) * d
	var perp := Vector2(-wdir.y, wdir.x)
	return Vector2(from.x, from.z) + wdir * d + perp * side


## One game step's ember throw from the burning wild fire `f`: maybe an ember
## flies downwind and lights something flammable where it lands. Returns the
## new wild fire's id, or -1. `burning` (keys already alight) gains what
## catches; `dry_cache` (8 m cell -> dryness) is the spread job's.
static func throw(a: GameAuthority, f: Dictionary, wdir: Vector2, wstr: float, dt: float, minute: int,
		burning: Dictionary, dry_cache: Dictionary) -> int:
	var k := source_mult(f) * rate(wstr)
	if k <= 0.0 or wdir.length_squared() < 0.0001:
		return -1
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(f.get("id", 0)), "embers", minute])
	if rng.randf() >= 1.0 - exp(-k * dt):
		return -1
	var from: Vector3 = f["pos"]
	var land := landing(from, wdir.normalized(), wstr, rng.randf(), rng.randf())
	var c := cfg()
	# Look from the ground where it lands (or the source's height over open
	# water or bare rock), up to a roof's height above it.
	var gy := TallGrass.stand_y(a.world, floori(land.x), floori(land.y))
	var y := float(gy + 1) if gy >= 0 else from.y
	var at := Vector3(land.x, y, land.y)
	var best := {}
	var best_d := INF
	for cand in FireSpread.candidates(a, at, float(c["land_m"]), true):
		if cand["kind"] == "tree" or burning.has(cand["key"]):
			continue   # a crown catches crown to crown, not from one ember
		var cp: Vector3 = cand["pos"]
		var d := Vector2(cp.x - land.x, cp.z - land.y).length()
		if d < best_d:
			best_d = d
			best = cand
	if best.is_empty():
		return -1
	var cp2: Vector3 = best["pos"]
	var cell := Vector2i(floori(cp2.x / 8.0), floori(cp2.z / 8.0))
	if not dry_cache.has(cell):
		dry_cache[cell] = FireSpread.dryness(a, cp2)
	var p := float(best["catch"]) * float(dry_cache[cell]) * float(c["catch_mult"])
	if rng.randf() >= p:
		return -1
	var id := FireSpread.ignite(a, best)
	if id < 0:
		return -1
	burning[best["key"]] = true
	_tell(a, cp2, str(best["kind"]), minute)
	return id


## Tell players near where an ember caught, at most once each tell_minutes.
static func _tell(a: GameAuthority, pos: Vector3, kind: String, minute: int) -> void:
	var c := cfg()
	var told: Dictionary = a.get_meta(TELL_META) if a.has_meta(TELL_META) else {}
	var what := {"grass": "the grass", "block": "a building", "woodpile": "a woodpile",
		"item": "something on the ground"}.get(kind, "something") as String
	for pid in a.players:
		if (a.players[pid]["pos"] as Vector3).distance_to(pos) > float(c["tell_m"]):
			continue
		if told.has(pid) and minute - int(told[pid]) < int(c["tell_minutes"]):
			continue
		told[pid] = minute
		a.feedback.emit(pid, "Embers blown on the wind have set %s alight ahead of the fire. In a strong wind a fire can jump a cleared gap: watch downwind." % what)
	a.set_meta(TELL_META, told)
