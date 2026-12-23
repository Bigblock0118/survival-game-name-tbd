class_name AnimalSenses
extends RefCounted
## Stalking (animal AI pass, first draft): how close a player can get before
## a prey animal bolts. The alarm distance is the species' flee distance
## times the player's motion (standing still lets you get much closer,
## sprinting scares it from further off) times cover (blocks, trunks and
## tall grass between you). Holding the sneak key (Ctrl; Block, question
## 216) counts as nearly still. Animals notice by sight and motion only, never
## scent on the wind (Block, question 217). Fish only feel motion; wolves hunt by scent and
## don't use this. Numbers in data/animals.json "senses".
##
## Each player's ground speed is smoothed every frame by `track` and kept in
## the authority's meta (never saved: it is only the last second of motion).

const META := "animal_senses"


static func cfg() -> Dictionary:
	return GameData.animals_cfg("senses")


## Smooth each player's ground speed (m/s) over the frame. Called once a
## frame from Animals.step_all, before the animals step.
static func track(a: GameAuthority, dt: float) -> void:
	if dt <= 0.0:
		return
	var m: Dictionary = a.get_meta(META, {})
	var k := clampf(dt * float(cfg().get("smoothing", 4.0)), 0.0, 1.0)
	for pid in a.players:
		var p: Vector3 = a.players[pid]["pos"]
		if not m.has(pid):
			m[pid] = {"pos": p, "speed": 0.0}
			continue
		var r: Dictionary = m[pid]
		var was: Vector3 = r["pos"]
		var d := Vector2(p.x - was.x, p.z - was.z).length()
		var v := d / dt if d < 3.0 else 0.0   # a longer jump is a teleport
		r["speed"] = lerpf(float(r["speed"]), v, k)
		r["pos"] = p
	a.set_meta(META, m)


## A player's smoothed ground speed in m/s (0 before the first frame).
static func speed_of(a: GameAuthority, pid: int) -> float:
	var m: Dictionary = a.get_meta(META, {})
	return float((m.get(pid, {}) as Dictionary).get("speed", 0.0))


## For tests and teleports: set a player's smoothed speed outright.
static func set_speed(a: GameAuthority, pid: int, v: float) -> void:
	var m: Dictionary = a.get_meta(META, {})
	m[pid] = {"pos": a.players[pid]["pos"], "speed": v}
	a.set_meta(META, m)


## How the player's motion scales the alarm distance: still_mult standing
## still, 1 at walking pace, sprint_mult at a sprint.
static func motion_mult(speed: float) -> float:
	var c := cfg()
	var still := float(c.get("still_mps", 0.4))
	var walk := float(c.get("walk_mps", 4.3))
	var sprint := float(c.get("sprint_mps", 6.8))
	if speed <= still:
		return float(c.get("still_mult", 0.45))
	if speed <= walk:
		return lerpf(float(c.get("still_mult", 0.45)), 1.0, (speed - still) / maxf(0.01, walk - still))
	return lerpf(1.0, float(c.get("sprint_mult", 1.5)), clampf((speed - walk) / maxf(0.01, sprint - walk), 0.0, 1.0))


## How cover between an animal at `from` and a player at `to` (both feet
## positions) scales the alarm distance: blocks in the way, trunks near the
## line of sight, tall grass where the player stands.
static func cover_mult(a: GameAuthority, from: Vector3, eye_h: float, to: Vector3) -> float:
	var c := cfg()
	var eye := from + Vector3(0, maxf(0.2, eye_h), 0)
	var head := to + Vector3(0, 1.5, 0)
	var seg := head - eye
	var length := seg.length()
	if length < 1.6:
		return 1.0
	var mult := 1.0
	# Solid blocks (or sealing pieces such as walls and doors) in the way.
	var n := int(length / 0.5)
	for i in range(2, n - 1):
		var q := eye + seg * (float(i) / float(n))
		var b := a.world.get_block(floori(q.x), floori(q.y), floori(q.z))
		if VoxelDefs.solid(b) or (VoxelDefs.is_shape(b) and VoxelDefs.seals(b)):
			mult *= float(c.get("blocked_mult", 0.55))
			break
	# Trunks close to the line of sight (tree queries every 6 m along it).
	var flat := Vector3(seg.x, 0, seg.z)
	var fl := flat.length()
	if fl > 0.01:
		var dir := flat / fl
		var seen := {}
		var tm := float(c.get("tree_m", 0.8))
		var trees := 0
		var steps := int(ceil(fl / 6.0))
		for i in range(steps + 1):
			var q := Vector3(from.x, from.y, from.z) + dir * minf(fl, i * 6.0)
			for t in a.entities.near(q, 5.0, "tree"):
				var id := int(t["id"])
				if seen.has(id):
					continue
				seen[id] = true
				var tp: Vector3 = t["pos"]
				var rel := Vector3(tp.x - from.x, 0, tp.z - from.z)
				var along := rel.dot(dir)
				if along <= 0.5 or along >= fl - 0.5:
					continue
				if (rel - dir * along).length() <= float(t.get("radius", 0.3)) + tm:
					trees += 1
		mult *= pow(float(c.get("tree_mult", 0.85)), trees)
	if TallGrass.at_block(a, Vector3i(floori(to.x), floori(to.y - 0.05), floori(to.z))) >= 0.6:
		mult *= float(c.get("grass_mult", 0.8))
	return maxf(mult, float(c.get("min_cover_mult", 0.5)) if mult < 1.0 else 1.0)


## Is this player holding the sneak key (Block, question 216)?
static func sneaking(a: GameAuthority, pid: int) -> bool:
	return bool((a.players.get(pid, {}) as Dictionary).get("sneak", false))


## How the player's motion scales the alarm distance, sneaking counted: a
## sneaking player at no more than a slow walk is nearly still (sneak_mult).
static func player_motion_mult(a: GameAuthority, pid: int) -> float:
	var speed := speed_of(a, pid)
	var m := motion_mult(speed)
	var c := cfg()
	if sneaking(a, pid) and speed <= float(c.get("walk_mps", 4.3)) * float(c.get("sneak_speed", 0.34)) * 1.4:
		m = minf(m, float(c.get("sneak_mult", 0.55)))
	return m


## The walking pace share while sneaking, and the eye height then (metres).
static func sneak_speed() -> float:
	return float(cfg().get("sneak_speed", 0.34))


static func sneak_eye_m() -> float:
	return float(cfg().get("sneak_eye_m", 1.15))


## The distance at which this animal bolts from player `pid` at distance d.
## `base` is the species' flee distance (already scaled while resting).
static func alarm_distance(a: GameAuthority, e: Dictionary, pid: int, base: float) -> float:
	base *= Classes.mult(a, pid, "notice")   # a hunter's quiet (Classes)
	if Herding.herded(str(e["species"])):
		base *= Classes.mult(a, pid, "herd_notice")   # goats and sheep know a herder
	var d := base * player_motion_mult(a, pid)
	if str(Animals.spec(e["species"]).get("habitat", "")) == "water":
		return d
	var reach := base * float(cfg().get("sprint_mult", 1.5)) * float(cfg().get("alert_mult", 1.5))
	var pp: Vector3 = a.players[pid]["pos"]
	if (e["pos"] as Vector3).distance_to(pp) > reach:
		return d   # far beyond any alarm: skip the line-of-sight work
	return d * cover_kept(a, e, pid, pp)


## cover_mult for this animal and player, kept between frames (code review,
## 2026-12-18): walking the line of sight costs about 0.3 ms at 40 m, and
## every animal near a player asked for it every frame (about 15 ms a frame
## with a full herd around). It is worked out again once the animal or the
## player has moved COVER_MOVE_M, a block has changed, or COVER_KEEP_S
## seconds of game time have passed (trees felled, grass cut). Kept in the
## authority's meta, never saved.
const COVER_META := "animal_cover"
const COVER_MOVE_M := 0.5
const COVER_KEEP_S := 1.0


static func cover_kept(a: GameAuthority, e: Dictionary, pid: int, pp: Vector3) -> float:
	var m: Dictionary = a.get_meta(COVER_META, {})
	var key := Vector2i(int(e.get("id", -1)), pid)
	var pos: Vector3 = e["pos"]
	var ec := a.world.edit_count if a.world != null else 0
	var now := a.clock.hours if a.clock != null else 0.0
	var keep_h := COVER_KEEP_S * 24.0 / GameClock.REAL_SECONDS_PER_DAY
	var c = m.get(key)
	if c != null and (c[0] as Vector3).distance_to(pos) < COVER_MOVE_M and (c[1] as Vector3).distance_to(pp) < COVER_MOVE_M \
			and int(c[2]) == ec and now >= float(c[3]) and now - float(c[3]) < keep_h:
		return float(c[4])
	var mult := cover_mult(a, pos, Animals.size_of(e).y * 0.85, pp)
	if m.size() > 4096:
		m.clear()   # animals come and go: start afresh now and then
	m[key] = [pos, pp, ec, now, mult]
	a.set_meta(COVER_META, m)
	return mult
