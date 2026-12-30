class_name WolfPacks
extends RefCounted
## How wolves hunt a player (asked for by Kyle, 2026-12-28: wolves that plan,
## surround you and back off). `Animals._step_wolf` hands over here once a wolf
## has a player to hunt; every animal still moves through `Animals._move`.
##
## The pack shares one plan, worked out again every plan_s seconds: which
## player it is after, a ring of places round them (the first one behind their
## back), whether it still follows or has closed in, and whose turn it is to
## strike. Each wolf's part of it is its tactic, "tac" on the entity:
##   shadow    follows at shadow_m, spreading out round the player
##   surround  holds its place on the ring at groups.circle_m, facing in
##   strike    rushes in from where the player isn't looking and bites once
##   back      springs away again after a bite, a hit or a rush that was seen
##   wait      keeps to the edge of the firelight, round it
## The plan is kept in the authority's meta and never saved: a loaded pack
## makes a new one. Host only, like all animal steps; a co-op client sees the
## wolves move and reads "tac" from the entity.
## Numbers in data/animals.json "wolf_pack".

const META := "wolf_pack_plans"
const NUMBERS := ["plan_s", "forget_s", "shadow_m", "shadow_s", "ring_turn_dps", "placed_m", "gather_s", "strike_from_m", "strike_s", "commit_m",
	"faced_deg", "bold_s", "gap_s", "back_m", "back_s", "weak_health", "running_mps", "switch_m", "turn_on_m", "lope_m"]
const WORDS := {"shadow": "following you", "surround": "circling", "strike": "rushing in", "back": "backing off", "wait": "waiting beyond the firelight"}


static func cfg() -> Dictionary:
	return GameData.animals_cfg("wolf_pack")


static func _n(key: String) -> float:
	return float(cfg()[key])


## The numbers' check at startup (GameData): each one there and above 0.
static func validate(an: Dictionary, errors: Array[String]) -> void:
	var c: Dictionary = an.get("wolf_pack", {})
	for k in NUMBERS:
		if float(c.get(k, 0.0)) <= 0.0:
			errors.append("animals.json wolf_pack: '%s' must be above 0" % k)
	if float(c.get("shadow_m", 0.0)) <= float((an.get("groups", {}) as Dictionary).get("circle_m", 5.0)):
		errors.append("animals.json wolf_pack: 'shadow_m' must be further out than groups circle_m")


static func _h(seconds: float) -> float:
	return seconds * 24.0 / GameClock.REAL_SECONDS_PER_DAY


## What the crosshair says a hunting wolf is doing.
static func describe(e: Dictionary) -> String:
	return str(WORDS.get(str(e.get("tac", "")), "closing in"))


## A direction on the ground from its angle.
static func _dir(ang: float) -> Vector3:
	return Vector3(sin(ang), 0.0, cos(ang))


static func _ang(from: Vector3, to: Vector3) -> float:
	return atan2(to.x - from.x, to.z - from.z)


## The angle behind a player's back (they look along -sin yaw, -cos yaw).
static func behind_ang(a: GameAuthority, pid: int) -> float:
	return float(a.players[pid].get("yaw", 0.0))


## Is this spot in front of the player, within faced_deg of where they look?
static func faced(a: GameAuthority, pid: int, pos: Vector3) -> bool:
	var ahead := behind_ang(a, pid) + PI
	return absf(angle_difference(ahead, _ang(a.players[pid]["pos"], pos))) < deg_to_rad(_n("faced_deg"))


## Easy prey: badly hurt, asleep or running away. The pack doesn't wait then.
static func easy(a: GameAuthority, pid: int) -> bool:
	return a._asleep(pid) or Survival.health(a.vitals(pid)) < _n("weak_health") or AnimalSenses.speed_of(a, pid) >= _n("running_mps")


# --- the plan ----------------------------------------------------------------

static func plans(a: GameAuthority) -> Dictionary:
	if not a.has_meta(META):
		a.set_meta(META, {})
	return a.get_meta(META)


## The plan of this wolf's pack, worked out again when it is plan_s old.
static func plan(a: GameAuthority, e: Dictionary) -> Dictionary:
	var all := plans(a)
	var key := int(e.get("herd", e.get("id", -1)))
	var p: Dictionary = all.get(key, {})
	var now := a.clock.hours
	if p.is_empty() or now < float(p["at_h"]) or now - float(p["seen_h"]) > _h(_n("forget_s")) or not a.players.has(p["pid"]):
		p = {"at_h": -INF, "since_h": now, "closed_h": -1.0, "pid": -1, "ring": {}, "striker": -1, "strike_h": now, "next_h": now, "behind": NAN, "seen_h": now}
		all[key] = p
		for k in all.keys():   # packs long gone
			if now - float(all[k]["seen_h"]) > _h(_n("forget_s")) or float(all[k]["seen_h"]) > now:
				all.erase(k)
	p["seen_h"] = now
	if now - float(p["at_h"]) >= _h(_n("plan_s")) or not (p["ring"] as Dictionary).has(int(e.get("id", -1))):
		_make_plan(a, e, p)
	return p


static func _make_plan(a: GameAuthority, e: Dictionary, p: Dictionary) -> void:
	var now := a.clock.hours
	var pack := AnimalGroups.hunting_pack(a, e)
	var past_s := 0.0 if is_inf(float(p["at_h"])) else (now - float(p["at_h"])) / _h(1.0)
	p["at_h"] = now
	p["pid"] = _target(a, pack, int(p["pid"]))
	var pid: int = p["pid"]
	if pid < 0:
		return
	if _broken(a, e):
		return
	var pp: Vector3 = a.players[pid]["pos"]
	# The ring turns after the player's back only so fast, so turning round
	# sharply does face the wolf that was behind.
	var behind := behind_ang(a, pid)
	if not is_nan(float(p["behind"])):
		var most := deg_to_rad(_n("ring_turn_dps")) * past_s
		behind = float(p["behind"]) + clampf(angle_difference(float(p["behind"]), behind), -most, most)
	p["behind"] = behind
	p["ring"] = _ring(pack, pp, behind)
	# Following, then closing in.
	if float(p["closed_h"]) < 0.0 and (now - float(p["since_h"]) >= _h(_n("shadow_s")) or easy(a, pid)):
		p["closed_h"] = now
	_pick_striker(a, pack, p, pid)


## The player the pack is after: the nearest to its middle, keeping to the
## one it has unless another is switch_m nearer.
static func _target(a: GameAuthority, pack: Array, had: int) -> int:
	var mid := Vector3.ZERO
	for o in pack:
		mid += o["pos"]
	mid /= float(pack.size())
	var np := Animals._nearest_player(a, mid)
	if had >= 0 and a.players.has(had) and not OneLife.is_out(a, had) and not CampWelcome.safe(a, had) \
			and (a.players[had]["pos"] as Vector3).distance_to(mid) < float(np[1]) + _n("switch_m"):
		return had
	return int(np[0])


## Half the pack beaten off or dead: the rest give up. "pack_n" on each wolf
## is the most there have been.
static func _broken(a: GameAuthority, e: Dictionary) -> bool:
	if not e.has("herd"):
		return false
	var up := AnimalGroups.members(a, int(e["herd"])).filter(func(o: Dictionary) -> bool: return not (o["state"] in ["flee", "leave"]))
	var most := up.size()
	for o in up:
		most = maxi(most, int(o.get("pack_n", 0)))
	for o in up:
		o["pack_n"] = most
	if most < 2 or up.size() * 2 > most:
		return false
	for o in up:
		o["state"] = "leave"
	return true


## Places round the player, one a wolf, the first behind their back. They are
## given out in the order the wolves already stand in, turned so that the
## pack has least far to go, so wolves don't cross through the middle.
static func _ring(pack: Array, pp: Vector3, behind: float) -> Dictionary:
	var by_ang := []
	for o in pack:
		by_ang.append([fposmod(_ang(pp, o["pos"]) - behind, TAU), int(o.get("id", -1))])
	by_ang.sort()
	var n := by_ang.size()
	var best := 0
	var best_sum := INF
	for turn in n:
		var sum := 0.0
		for i in n:
			sum += absf(angle_difference(float(by_ang[i][0]), TAU * float((i + turn) % n) / float(n)))
		if sum < best_sum - 0.001:
			best_sum = sum
			best = turn
	var out := {}
	for i in n:
		out[int(by_ang[i][1])] = behind + TAU * float((i + best) % n) / float(n)
	return out


## Whose turn it is to strike: once the pack is in its places (or has had
## gather_s to get there), the wolf the player is least looking at. While the
## player faces every wolf that could go, none does, until bold_s have passed.
static func _pick_striker(a: GameAuthority, pack: Array, p: Dictionary, pid: int) -> void:
	var now := a.clock.hours
	var cur := int(p["striker"])
	if cur >= 0:
		if pack.any(func(o: Dictionary) -> bool: return int(o.get("id", -1)) == cur) and now - float(p["strike_h"]) < _h(_n("strike_s")):
			return
		_end_strike(p, now)
	if float(p["closed_h"]) < 0.0 or now < float(p["next_h"]):
		return
	var pp: Vector3 = a.players[pid]["pos"]
	var hurry := easy(a, pid)
	var r := float(AnimalGroups.cfg()["circle_m"])
	if not hurry and now - float(p["closed_h"]) < _h(_n("gather_s")):
		for o in pack:
			var spot := pp + _dir(float(p["ring"][int(o.get("id", -1))])) * r
			if Vector2(spot.x - o["pos"].x, spot.z - o["pos"].z).length() > _n("placed_m"):
				return
	var bold := hurry or is_bold(p, now)
	var ahead := behind_ang(a, pid) + PI
	var best := -1
	var best_off := -1.0
	for o in pack:
		if now < float(o.get("back_h", -1.0)) or (o["pos"] as Vector3).distance_to(pp) > r + _n("strike_from_m"):
			continue
		if not bold and faced(a, pid, o["pos"]):
			continue
		var off := absf(angle_difference(ahead, _ang(pp, o["pos"])))
		if off > best_off:
			best_off = off
			best = int(o.get("id", -1))
	if best >= 0:
		p["striker"] = best
		p["strike_h"] = now


## Has the pack circled so long that it strikes even at a player facing it?
static func is_bold(p: Dictionary, now: float) -> bool:
	return float(p["closed_h"]) >= 0.0 and now - maxf(float(p["closed_h"]), float(p.get("bit_h", -1.0))) >= _h(_n("bold_s"))


static func _end_strike(p: Dictionary, now: float) -> void:
	p["striker"] = -1
	p["next_h"] = now + _h(_n("gap_s"))


# --- one wolf's step ---------------------------------------------------------

## Step a wolf that is hunting; `np` is the player nearest it ([id, metres]).
static func hunt(a: GameAuthority, e: Dictionary, np: Array, dt: float) -> void:
	var p := plan(a, e)
	if e["state"] == "leave":
		return   # the pack gave up just now
	var pid := int(p["pid"])
	if pid < 0 or float(np[1]) <= _n("turn_on_m"):
		pid = int(np[0])   # someone else right beside it
	if e.has("target"):   # its pup was taken: straight at them, while they are near
		var thief := int(e["target"])
		if a.players.has(thief) and not OneLife.is_out(a, thief) \
				and (a.players[thief]["pos"] as Vector3).distance_to(e["pos"]) <= float(Animals.spec(e["species"])["sense_m"]):
			pid = thief
		else:
			e.erase("target")
	var fire := _fire(a, a.players[pid]["pos"], e["pos"])
	e["tac"] = tactic(a, e, p, fire, (e["pos"] as Vector3).distance_to(a.players[pid]["pos"]))
	match str(e["tac"]):
		"wait":
			_wait(a, e, p, pid, fire, dt)
		"back":
			_back(a, e, pid, dt)
		"strike":
			_strike(a, e, p, pid, dt)
		"shadow":
			_hold(a, e, p, pid, _n("shadow_m"), dt)
		_:
			_hold(a, e, p, pid, float(AnimalGroups.cfg()["circle_m"]), dt)


## What this wolf does now, first match first.
static func tactic(a: GameAuthority, e: Dictionary, p: Dictionary, fire: Dictionary, near: float) -> String:
	if not fire.is_empty():
		return "wait"
	if a.clock.hours < float(e.get("back_h", -1.0)):
		return "back"
	if e.has("target") or int(p["striker"]) == int(e.get("id", -1)) or near <= float(Animals.spec(e["species"])["bite_m"]):
		return "strike"   # its turn, its pup taken, or someone within its bite
	return "shadow" if float(p["closed_h"]) < 0.0 else "surround"


static func _fire(a: GameAuthority, pp: Vector3, pos: Vector3) -> Dictionary:
	var fear := float(Animals.spec("wolf")["fire_fear_m"])
	var f := Animals._burning_fire_near(a, pp, fear)
	return f if not f.is_empty() else Animals._burning_fire_near(a, pos, fear)


## Go to this wolf's place on a ring of radius r round `mid`, round the ring
## rather than across it. True once it is there.
static func _to_ring(a: GameAuthority, e: Dictionary, mid: Vector3, ang: float, r: float, slow: bool, dt: float) -> bool:
	var pos: Vector3 = e["pos"]
	var here := _ang(mid, pos)
	var spot := mid + _dir(ang) * r
	var off := Vector2(spot.x - pos.x, spot.z - pos.z).length()
	if off < 0.4:
		return true
	var s := Animals.spec(e["species"])
	var goal := mid + _dir(here + clampf(angle_difference(here, ang), -0.6, 0.6)) * r
	goal.y = pos.y
	e["goal"] = goal
	var speed := float(s["walk"])
	if not slow:
		speed = float(s["run"]) if off > _n("lope_m") else speed * 2.0
	Animals._move(a, e, speed, dt)
	return false


static func _hold(a: GameAuthority, e: Dictionary, p: Dictionary, pid: int, r: float, dt: float) -> void:
	var pp: Vector3 = a.players[pid]["pos"]
	var ang := float((p["ring"] as Dictionary).get(int(e.get("id", -1)), _ang(pp, e["pos"])))
	if _to_ring(a, e, pp, ang, r, false, dt):
		_face(a, e, pp)


## Stand facing the player.
static func _face(a: GameAuthority, e: Dictionary, pp: Vector3) -> void:
	var yaw := _ang(e["pos"], pp)
	if absf(angle_difference(float(e.get("yaw", 0.0)), yaw)) > 0.08:
		e["yaw"] = yaw
		a.entities.moved(int(e["id"]))


## Keep to the edge of the firelight, spread round it when the player sits by it.
static func _wait(a: GameAuthority, e: Dictionary, p: Dictionary, pid: int, fire: Dictionary, dt: float) -> void:
	var pp: Vector3 = a.players[pid]["pos"]
	var fp: Vector3 = fire["pos"]
	var fear := float(Animals.spec(e["species"])["fire_fear_m"])
	var ang := _ang(fp, e["pos"])
	if fp.distance_to(pp) <= fear and (e["pos"] as Vector3).distance_to(fp) > fear:
		ang = float((p["ring"] as Dictionary).get(int(e.get("id", -1)), ang))
	if _to_ring(a, e, fp, ang, fear + 1.0, true, dt):
		_face(a, e, pp)


static func _strike(a: GameAuthority, e: Dictionary, p: Dictionary, pid: int, dt: float) -> void:
	var s := Animals.spec(e["species"])
	var now := a.clock.hours
	var pp: Vector3 = a.players[pid]["pos"]
	var d := (e["pos"] as Vector3).distance_to(pp)
	if d <= float(s["bite_m"]):
		if now - float(e["bite_h"]) >= Animals.bite_hours(s):
			e["bite_h"] = now
			p["bit_h"] = now
			Animals.bite(a, pid, e)
			back_off(a, e)
		return
	# Seen coming: it breaks off, unless it is nearly there or past caring.
	if d > _n("commit_m") and not e.has("target") and faced(a, pid, e["pos"]) and not is_bold(p, now) and not easy(a, pid):
		back_off(a, e)
		return
	e["goal"] = pp
	Animals._move(a, e, float(s["run"]), dt)


## Spring away for back_s: after a bite, a hit, or a rush that was seen.
static func back_off(a: GameAuthority, e: Dictionary) -> void:
	e["back_h"] = a.clock.hours + _h(_n("back_s"))
	var p: Dictionary = plans(a).get(int(e.get("herd", e.get("id", -1))), {})
	if int(p.get("striker", -1)) == int(e.get("id", -1)):
		_end_strike(p, a.clock.hours)


static func _back(a: GameAuthority, e: Dictionary, pid: int, dt: float) -> void:
	var pp: Vector3 = a.players[pid]["pos"]
	if (e["pos"] as Vector3).distance_to(pp) >= _n("back_m"):
		_face(a, e, pp)
		return
	e["goal"] = pp + _dir(_ang(pp, e["pos"])) * (_n("back_m") + 1.0)
	Animals._move(a, e, float(Animals.spec(e["species"])["run"]), dt)
