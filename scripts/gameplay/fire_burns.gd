class_name FireBurns
extends RefCounted
## Standing in a fire burns you (asked for by Kyle, 2026-12-20; first draft).
## Any lit fire burns a player whose feet are in it: a campfire in its pit by
## its stage (data/fire.json "burns"), a wild fire (FireSpread) by
## spread.hurt_m and the fuel stage's rate. Both scale with how hot the wood
## burns, like the warmth (Fires.warmth_at). Stepped each game minute from
## Fires.step_all; health lost here kills as "burns" (Survival.step reads the
## mark this leaves on the vitals). Changes only the players of the authority
## given, so the one-gateway rule holds.

const MARK := "burned"   # vitals key: health was lost to fire this game minute


static func cfg() -> Dictionary:
	return GameData.fire_cfg()["burns"]


## Health a game hour that `f` costs a player whose feet are at `feet`
## (0 when they aren't in it).
static func rate_at(f: Dictionary, feet: Vector3) -> float:
	var stage := str(f.get("stage", ""))
	var rates: Dictionary = cfg()["per_hour"]
	if not rates.has(stage):
		return 0.0
	var p: Vector3 = f["pos"]
	var dy := feet.y - p.y
	var r := float(cfg()["radius_m"])
	if FireSpread.is_wild(f):
		r = float(FireSpread.cfg()["hurt_m"])
		if absf(dy) >= 1.5:
			return 0.0
	elif dy < -float(cfg()["below_m"]) or dy > float(cfg()["above_m"]):
		return 0.0
	if Vector2(feet.x - p.x, feet.z - p.z).length() > r:
		return 0.0
	var fc := Fires.cfg()
	var hv := float(f.get("heat_v", 0.0)) if stage != "tinder" else float(fc["ref_heat_value"])
	var hm := clampf(hv / float(fc["ref_heat_value"]), float(fc["heat_min"]), float(fc["heat_max"]))
	return float(rates[stage]) * hm


## Health a game hour the hottest fire under the feet at `feet` costs.
static func rate_for(em: EntityManager, feet: Vector3) -> float:
	var f := hottest_at(em, feet)
	return rate_at(f, feet) if not f.is_empty() else 0.0


## The fire under the feet at `feet` that burns hottest ({} when none does).
static func hottest_at(em: EntityManager, feet: Vector3) -> Dictionary:
	var reach := maxf(float(cfg()["radius_m"]), float(FireSpread.cfg()["hurt_m"]))
	var best := 0.0
	var out := {}
	for f in em.within_xz(feet, reach, ["fire"]):
		var r := rate_at(f, feet)
		if r > best:
			best = r
			out = f
	return out


## Burn every player standing in a fire for `dt` game hours (at most a game
## minute at a time: a debug time jump doesn't count as minutes in the fire).
static func hurt_players(a: GameAuthority, dt: float) -> void:
	if a.survival_frozen:
		return
	dt = minf(dt, Survival.STEP_HOURS)
	for pid in a.players:
		var p: Dictionary = a.players[pid]
		if not p.has("vitals") or p.has("out"):   # out of a one-life world: nothing hurts them
			continue
		var v: Dictionary = p["vitals"]
		var hot := hottest_at(a.entities, p["pos"])
		var rate := rate_at(hot, p["pos"]) if not hot.is_empty() else 0.0
		if rate <= 0.0:
			p.erase("in_fire")
			continue
		Survival.hurt(v, rate * dt)
		Knockback.push_from(a, pid, hot["pos"], rate * dt)   # thrown out of the fire (Kyle)
		v[MARK] = true
		if bool(v.get("asleep", false)):
			v["asleep"] = false   # nobody sleeps through that
		if not bool(p.get("in_fire", false)):
			a.feedback.emit(pid, "You're standing in the fire: it burns you (health %d). Get out of it!" % roundi(Survival.health(v)))
		p["in_fire"] = true
