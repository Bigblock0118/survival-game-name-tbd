class_name Frostbite
extends RefCounted
## Frostbite (asked for by Kyle, 2026-12-28, "new winter dangers"; first
## draft). Numbers in data/survival.json "frostbite".
##
## Hands and feet each have a numbness, 0 to 100. In air that feels colder
## than `from_c` it rises, faster the colder it is and the wetter you are,
## and slower the warmer what you wear there (gloves for the hands, shoes for
## the feet: every degree of `Clothing.warmth` moves the limit
## `c_per_warmth` lower). In warmer air it falls again, fastest by a fire.
## From `numb_at` they are numb: numb hands work slower and make poorer
## things, numb feet walk slower. At 100 they are frostbitten: some health
## is lost (never the last of it) and the injury lasts `bite_h` game hours,
## healing `warm_heal_mult` times as fast while you are warm.
##
## State: the vitals keys "frost_hands" and "frost_feet" (numbness) and
## "bitten_hands" and "bitten_feet" (game hours of injury left), only there
## while above 0, so older saves need nothing. Stepped in game time from
## `Survival.step`; a fixed climate (tests, early spring) never gets that cold.

const PARTS := ["hands", "feet"]
const WORN := {"hands": "gloves", "feet": "shoes"}


static func cfg() -> Dictionary:
	return Survival.cfg("frostbite")


static func numb(v: Dictionary, part: String) -> float:
	return float(v.get("frost_" + part, 0.0))


## Game hours of injury left (0: not frostbitten).
static func bitten_h(v: Dictionary, part: String) -> float:
	return float(v.get("bitten_" + part, 0.0))


static func _put(v: Dictionary, key: String, x: float) -> void:
	if x > 0.0:
		v[key] = x
	else:
		v.erase(key)


## Everything off (god mode).
static func clear(v: Dictionary) -> void:
	for part in PARTS:
		v.erase("frost_" + part)
		v.erase("bitten_" + part)


## Degrees of warmth worn on the hands or feet.
static func worn_c(worn: Variant, part: String, wet: float) -> float:
	var on: Array = Inventory.starting_clothes() if worn == null else worn
	for st in on:
		if st is Dictionary and Clothing.slot_of(str((st as Dictionary).get("item", ""))) == str(WORN[part]):
			return Clothing.warmth(st, wet)
	return 0.0


## How much numbness a game hour adds (above 0) or takes off (below 0).
static func rate(felt_c: float, warmth: float, wet: float) -> float:
	var c := cfg()
	var limit := float(c["from_c"]) - warmth * float(c["c_per_warmth"])
	if felt_c < limit:
		return (limit - felt_c) * float(c["per_c_h"]) * lerpf(1.0, float(c["wet_mult"]), clampf(wet / 100.0, 0.0, 1.0))
	return -(float(c["ease_per_h"]) + (felt_c - limit) * float(c["ease_per_c_h"]))


## Called from Survival.step with the air as it feels. Returns events like
## the other survival steps.
static func step(v: Dictionary, dt: float, felt_c: float, worn: Variant) -> Array:
	var out := []
	if v.has(GodMode.KEY):
		return out
	var c := cfg()
	var wet := float(v.get("wet", 0.0))
	for part in PARTS:
		var was := numb(v, part)
		var hurt_h := bitten_h(v, part)
		if was <= 0.0 and hurt_h <= 0.0 and felt_c >= float(c["from_c"]):
			continue
		var now := clampf(was + rate(felt_c, worn_c(worn, part, wet), wet) * dt, 0.0, 100.0)
		var at := float(c["numb_at"])
		if was < at and now >= at:
			out.append({"kind": "numb", "text": "Your hands are going numb with cold: warm them by a fire, or put on mitts." if part == "hands"
				else "Your feet are going numb with cold: warm them by a fire, or put on warmer foot wraps."})
		elif was >= at and now < at and hurt_h <= 0.0:
			out.append({"kind": "healed", "text": "The feeling comes back into your %s." % part})
		if now >= 100.0:
			if hurt_h <= 0.0:
				out.append({"kind": "frostbite", "text": "Frostbite: your %s are frozen white and hurt. %s for days unless you get warm and stay warm." % [part,
					"Everything you do with them is slow and clumsy" if part == "hands" else "You limp and can't run"]})
				Survival.hurt(v, minf(float(c["bite_health"]), maxf(Survival.health(v) - float(c["least_health"]), 0.0)))
			hurt_h = float(c["bite_h"])
		elif hurt_h > 0.0:
			hurt_h -= dt * (float(c["warm_heal_mult"]) if felt_c >= float(c["warm_c"]) else 1.0)
			if hurt_h <= 0.0:
				out.append({"kind": "healed", "text": "Your frostbitten %s have healed." % part})
		_put(v, "frost_" + part, now)
		_put(v, "bitten_" + part, hurt_h)
	return out


## The state of a part: "" (fine), "numb" or "bitten".
static func state(v: Dictionary, part: String) -> String:
	if bitten_h(v, part) > 0.0:
		return "bitten"
	return "numb" if numb(v, part) >= float(cfg()["numb_at"]) else ""


## What cold hands and feet do, for Survival's list of effects ({} when fine).
static func effect(v: Dictionary) -> Dictionary:
	var out := {}
	for part in PARTS:
		var s := state(v, part)
		if s == "":
			continue
		out.merge(cfg()["effects"][part][s])
	return out


## How much longer each swing of work takes with cold hands (1: no longer).
static func work_mult(v: Dictionary) -> float:
	return float(effect(v).get("work_time", 1.0))


## Badges for the HUD: [text, tooltip, frostbitten].
static func badges(v: Dictionary) -> Array:
	var out := []
	for part in PARTS:
		var s := state(v, part)
		if s == "":
			continue
		var fx: Dictionary = cfg()["effects"][part][s]
		var does := "work takes %s as long and comes out poorer" % Percent.of(float(fx["work_time"])) if part == "hands" \
			else "you walk at %s speed%s" % [Percent.of(float(fx["speed"])), "" if bool(fx["sprint"]) else " and can't sprint"]
		if s == "bitten":
			out.append(["Frostbitten %s" % part, "Frostbite: %s, for about %d more game hours. It heals twice as fast somewhere warm." % [does, ceili(bitten_h(v, part))], true])
		else:
			out.append(["Numb %s" % part, "Numb with cold (%d%%): %s. At 100%% it turns to frostbite. Warm up by a fire or wear %s." % [
				roundi(numb(v, part)), does, "mitts" if part == "hands" else "warmer foot wraps"], false])
	return out


## Checks for data/survival.json "frostbite" (GameData's validation).
static func validate(c: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for k in ["from_c", "c_per_warmth", "per_c_h", "wet_mult", "ease_per_h", "ease_per_c_h", "numb_at", "bite_h", "bite_health", "least_health", "warm_c", "warm_heal_mult"]:
		if not c.has(k):
			errors.append("survival.json frostbite: missing %s" % k)
	for part in PARTS:
		for s in ["numb", "bitten"]:
			var fx: Dictionary = ((c.get("effects", {}) as Dictionary).get(part, {}) as Dictionary).get(s, {})
			for k in (["work_time", "craft"] if part == "hands" else ["speed", "sprint"]):
				if not fx.has(k):
					errors.append("survival.json frostbite: effects %s %s needs %s" % [part, s, k])
	return errors
