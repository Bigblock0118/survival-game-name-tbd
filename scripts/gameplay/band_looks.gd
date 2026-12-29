class_name BandLooks
extends RefCounted
## How a band's person looks (PlayerLook), picked from the seed: one place for
## the bands made with the world, those that settle an empty camp and the
## people who join one. Most men have facial hair (Block, 2026-12-28); how
## often each beard comes up is data/trade.json "band"."beards".


## A look for a person with this body. Always draws the same number of times
## for a body, so what is picked after it doesn't move when the numbers do.
static func pick(rng: RandomNumberGenerator, body: String) -> Dictionary:
	return {
		"skin": rng.randi_range(1, PlayerLook.SKIN_TONES.size() - 1),
		"hair": rng.randi() % PlayerLook.HAIR_COLOURS.size(),
		"style": str(PlayerLook.STYLES[rng.randi() % 6]),
		"eyes": rng.randi() % PlayerLook.EYE_COLOURS.size(),
		"beard": "none" if body == "female" else beard(rng),
		"height": rng.randi_range(1, 3),
		"build": str(PlayerLook.BUILDS[rng.randi() % PlayerLook.BUILDS.size()]),
	}


## A man's beard, by its weight.
static func beard(rng: RandomNumberGenerator) -> String:
	var weights: Dictionary = Settlements.cfg("band").get("beards", {})
	var total := 0
	for k: String in PlayerLook.BEARDS:
		total += int(weights.get(k, 0))
	var at := rng.randi() % maxi(1, total)
	for k: String in PlayerLook.BEARDS:
		at -= int(weights.get(k, 0))
		if at < 0:
			return k
	return "short"


## Data checks (Settlements.validate): every beard named is a real one.
static func validate(errors: Array) -> void:
	var weights: Dictionary = Settlements.cfg("band").get("beards", {})
	for k in weights:
		if not PlayerLook.BEARDS.has(str(k)) or float(weights[k]) < 0.0:
			errors.append("trade.json band.beards: '%s' is not a beard with a weight of 0 or more" % k)
