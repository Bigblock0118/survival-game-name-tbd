class_name Pvp
extends RefCounted
## PvP: players can hurt each other (asked for by Kyle, 2026-12-28; first
## draft). Off by default: the host switches it on for the world in the Co-op
## menu ("Players can hurt each other"), and it is saved with the world, so a
## world saved with it on loads with it on and a save from before loads with
## it off (no save version bump). In co-op only the host can switch it
## (ReplicaAuthority refuses it on a client); clients get the host's switch
## through NetSync's shared state ("rules") and the welcome snapshot.
##
## With it on, the blows that hurt animals hurt players too, judged by the
## host: a strike or thrust along the look line (Thrust) and a throw or shot
## (Hunting._fly) hit the nearest of an animal and another player on the line.
## The damage is the tool's own (Hunting.damage, quality, class and Jimbo)
## times pvp.damage_mult, and the hit throws the player back (Knockback) and
## shows them where it came from (HitMarks). A player killed this way dies as
## from anything else (PlayerSurvival.die: items left where they fell), with
## the cause "player:<name>". Out players (one life), and players in god mode,
## take no harm. Numbers: data/survival.json "pvp".

const META := "pvp_on"
const KEYS := ["damage_mult", "aim_slack_m", "body_width_m", "body_height_m", "moving_mps"]
const CAUSE := "player:"


static func cfg() -> Dictionary:
	return Survival.cfg("pvp")


## True when the host has switched PvP on (on a client: the host's switch).
static func is_on(a: Object) -> bool:
	return a != null and bool(a.get_meta(META, false))


static func set_on(a: Object, on: bool) -> void:
	a.set_meta(META, on)


## What the save keeps: the switch ("pvp" in the authority's save).
static func to_save(a: Object) -> bool:
	return is_on(a)


## Loads the switch; a save from before it (no "pvp" key, null here) loads with it off.
static func from_save(a: Object, v) -> void:
	set_on(a, v is bool and bool(v))


## The host turns PvP on or off; everyone playing is told.
static func switch(a: GameAuthority, pid: int, on: bool) -> Dictionary:
	if is_on(a) == on:
		return {"ok": true, "pvp": on}
	set_on(a, on)
	var line := "PvP on: players can hurt each other." if on else "PvP off: players can't hurt each other."
	for p in a.players:
		a.feedback.emit(p, line)
	return {"ok": true, "pvp": on}


## Player `pid`'s body as a box, feet at its position.
static func body_box(a: GameAuthority, pid: int) -> AABB:
	var c := cfg()
	var w := float(c["body_width_m"])
	var h := float(c["body_height_m"]) * BodyBuild.reach_mult(a, pid)
	var pos: Vector3 = a.players[pid]["pos"]
	return AABB(pos - Vector3(w * 0.5, 0.0, w * 0.5), Vector3(w, h, w))


## Whether `pid` can be hurt by another player now.
static func can_be_hit(a: GameAuthority, pid: int) -> bool:
	if not a.players.has(pid) or OneLife.is_out(a, pid):
		return false
	return not (a.players[pid] as Dictionary).has("out")


## The other player a blow or throw from `eye` along `dir` meets first within
## `stop` metres, or {}: {"pid", "at", "distance"}. Reads only the players'
## places, so a client asks it before sending a strike and the host again.
static func find(a: GameAuthority, from_pid: int, eye: Vector3, dir: Vector3, stop: float) -> Dictionary:
	if not is_on(a):
		return {}
	var d := dir.normalized()
	var slack := float(cfg()["aim_slack_m"])
	var best := {}
	var best_d := stop
	for pid in a.players:
		if pid == from_pid or not can_be_hit(a, pid):
			continue
		var hit = body_box(a, pid).grow(slack).intersects_ray(eye, d)
		if hit == null:
			continue
		var dist := (hit as Vector3).distance_to(eye)
		if dist < best_d:
			best_d = dist
			best = {"pid": int(pid), "at": hit, "distance": dist}
	return best


## Whether player `pid` is moving fast enough to be harder to hit with a throw.
static func moving(a: GameAuthority, pid: int) -> bool:
	return AnimalSenses.speed_of(a, pid) >= float(cfg()["moving_mps"])


## Player `by` hurts player `target` for `dmg` (the blow's animal damage,
## before pvp.damage_mult). Fills `res` like a hit on an animal.
static func hit(a: GameAuthority, by: int, target: int, dmg: float, res: Dictionary) -> void:
	var lost := dmg * Jimbo.strike_mult(a, by) * float(cfg()["damage_mult"])
	var v := a.vitals(target)
	if a._asleep(target):
		PlayerSurvival.wake(a, target)
	var g := Guard.take(a, target, lost, a.players[by]["pos"])   # a raised shield and armour (Kyle, 2026-12-28)
	lost = float(g["dmg"])
	res["blocked"] = bool(g["shield"])
	Survival.hurt(v, lost)
	res["hit"] = true
	res["player"] = target
	var by_name := name_of(a, by)
	var their := name_of(a, target)
	Knockback.push_from(a, target, a.players[by]["pos"], lost)
	if Survival.health(v) <= 0.0:
		res["killed"] = true
		PlayerSurvival.die(a, target, CAUSE + by_name)
		a.feedback.emit(by, "You killed %s." % their)
		return
	a.feedback.emit(by, "%s takes your blow on a shield." % their if g["shield"] else "You hit %s." % their)
	a.feedback.emit(target, "%s hits you (health %d).%s" % [by_name, roundi(Survival.health(v)), g["note"]])


static func name_of(a: GameAuthority, pid: int) -> String:
	var n := str((a.players.get(pid, {}) as Dictionary).get("name", ""))
	return n if n != "" else "Player %d" % pid


## The death screen's words for a death at another player's hands.
static func cause_text(cause: String) -> String:
	return "%s (another player)" % cause.substr(CAUSE.length())


## GameData's check of data/survival.json "pvp".
static func validate(sv: Dictionary, errors: Array[String]) -> void:
	var c: Dictionary = sv.get("pvp", {})
	for k in KEYS:
		if not c.has(k):
			errors.append("survival.json pvp: missing '%s'" % k)
			return
	if float(c["damage_mult"]) < 0.0 or float(c["damage_mult"]) > 5.0:
		errors.append("survival.json pvp: damage_mult must be from 0 to 5")
	for k in ["body_width_m", "body_height_m"]:
		if float(c[k]) <= 0.0 or float(c[k]) > 4.0:
			errors.append("survival.json pvp: %s must be above 0 and at most 4" % k)
