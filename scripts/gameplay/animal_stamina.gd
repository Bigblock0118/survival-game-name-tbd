class_name AnimalStamina
extends RefCounted
## Tiring (asked for by Block, 2026-12-18: "animals should slow while bleeding
## and get exhausted from fleeing"). An animal running (faster than run_above
## times its walk) spends stamina, faster while it bleeds; walking or
## standing it gets it back over game time. As it runs out its speed falls to
## tired_mult, so a long chase wears prey down and a hunter (or a predator)
## can close on it. On the animal: "stam" (0 spent .. 1 fresh) and "stam_h"
## (the game hour it was last worked out). Numbers in data/animals.json
## "stamina".


static func cfg() -> Dictionary:
	return GameData.animals_cfg("stamina")


## Seconds of running from fresh to spent.
static func run_s(species: String) -> float:
	var c := cfg()
	return maxf(1.0, float((c.get("run_s", {}) as Dictionary).get(species, c.get("default_run_s", 30.0))))


static func level(e: Dictionary) -> float:
	return clampf(float(e.get("stam", 1.0)), 0.0, 1.0)


## Speed multiplier from tiredness: 1 fresh, tired_mult spent.
static func speed_mult(e: Dictionary) -> float:
	return lerpf(float(cfg().get("tired_mult", 0.45)), 1.0, level(e))


## How spent it is, 0 fresh .. 1 spent.
static func spent(e: Dictionary) -> float:
	return 1.0 - level(e)


## Work out stamina for `dt` real seconds of moving at `speed` m/s (before
## tiredness): running spends it, anything slower gets it back. Recovery
## over time spent standing still between moves is counted from stam_h.
static func step(a: GameAuthority, e: Dictionary, speed: float, dt: float) -> void:
	var c := cfg()
	var s := Animals.spec(e["species"])
	var st := level(e)
	var bleeding := Wounds.bleeding(e)
	var real_since := (a.clock.hours - float(e.get("stam_h", a.clock.hours))) * GameClock.REAL_SECONDS_PER_DAY / 24.0
	var rec := float(c.get("recover_s", 60.0)) * (2.0 if bleeding else 1.0)
	if speed > float(s.get("walk", 1.0)) * float(c.get("run_above", 1.5)):
		# Running this step: the time since the last step (beyond this one) rested.
		st += maxf(0.0, real_since - dt) / rec
		st -= dt / run_s(e["species"]) * (float(c.get("bleed_drain_mult", 1.6)) if bleeding else 1.0)
	else:
		st += maxf(real_since, dt) / rec
	e["stam"] = clampf(st, 0.0, 1.0)
	e["stam_h"] = a.clock.hours
	if e["stam"] >= 1.0:
		e.erase("stam")
		e.erase("stam_h")


static func describe(e: Dictionary) -> String:
	var l := level(e)
	if l < 0.25:
		return " (exhausted)"
	if l < 0.6:
		return " (tiring)"
	return ""
