class_name Remedies
extends RefCounted
## Early healing items (asked for by Block, "remedies only": no new injuries).
## An item with a "remedy" block in data/items.json is used with a right-click
## like food (it goes through request_eat): yarrow and plantain poultices, a
## sphagnum moss dressing and a resin salve give health back far faster than
## resting: quick leaf poultices give a little over a game minute (1-2 real
## seconds), slow dressings and salves give more over 10-30 game minutes
## (30 s to 1 min; Block); chewed willow bark eases the Unwell and Sick
## penalties for some hours, and willow bark tea (the bark boiled in a pot or
## tub) for longer, with a drink of water (Block, question 271); swallowed
## charcoal settles an upset stomach.
##
## State lives in the player's vitals: "mend" (health still to come),
## "mend_rate" (health per game hour), "eased_h" (pain eased for this many
## more game hours). Stepped from Survival.step, so it runs on game time only.
## Numbers in data/items.json (each "remedy") and data/survival.json "remedies".


static func cfg() -> Dictionary:
	return Survival.cfg("remedies")


static func remedy_of(item_id: String) -> Dictionary:
	return GameData.item(item_id).get("remedy", {})


static func is_remedy(item_id: String) -> bool:
	return not remedy_of(item_id).is_empty()


## True when right-clicking this remedy would use it (and not lay it down
## to craft with): a remedy that only settles the stomach, such as charcoal
## powder, is swallowed only while the stomach is upset or has food in it
## (charcoal swallowed after a bad meal binds poison before the sickness
## starts: FoodPoisoning.charcoal, question 2021).
static func wants(v: Dictionary, item_id: String) -> bool:
	var r := remedy_of(item_id)
	if r.is_empty():
		return false
	if float(r.get("heal", 0.0)) <= 0.0 and float(r.get("eases_h", 0.0)) <= 0.0:
		return _has_work(v, r)
	return true


## A settling or binding remedy has something to do: an upset stomach now,
## or (binds) food still in the stomach. Courses that haven't shown yet
## don't count on their own, so swallowing charcoal never tells you whether
## that meal was bad.
static func _has_work(v: Dictionary, r: Dictionary) -> bool:
	if float(r.get("settles_h", 0.0)) > 0.0 and FoodPoisoning.is_ill(v):
		return true
	return bool(r.get("binds", false)) and float(v.get("stomach", 0.0)) > 0.0


## "" if the remedy would do something now, otherwise why not.
static func refusal(v: Dictionary, item_id: String) -> String:
	var r := remedy_of(item_id)
	if r.is_empty():
		return "That isn't a remedy."
	if _has_work(v, r):
		return ""
	if float(r.get("eases_h", 0.0)) > 0.0 and not Survival.health_stage(v).is_empty():
		return ""
	if float(r.get("water", 0.0)) > 0.0 and float(v.get("water", 100.0)) < 99.5:
		return ""   # a tea is a drink too
	if float(r.get("heal", 0.0)) > 0.0:
		if Survival.health(v) + mend_left(v) >= 99.5:
			return "You're not hurt." if mend_left(v) <= 0.0 else "You're already mending: what you've used will do."
		if mend_left(v) >= float(cfg()["max_mend"]):
			return "That's as much as you can use for now. Let it work."
		return ""
	if float(r.get("eases_h", 0.0)) > 0.0:
		return "You feel well: there's nothing to ease."
	return "Your stomach is fine."


static func mend_left(v: Dictionary) -> float:
	return float(v.get("mend", 0.0))


static func eased(v: Dictionary) -> bool:
	return float(v.get("eased_h", 0.0)) > 0.0


## Use one remedy (call refusal first). Returns the message for the player.
static func use(v: Dictionary, item_id: String, quality := 50.0, worth := 1.0) -> String:
	var r := remedy_of(item_id)
	var c := cfg()
	var parts := PackedStringArray()
	var heal := float(r.get("heal", 0.0))
	if heal > 0.0:
		# Better-made dressings and salves work a little better.
		heal *= lerpf(float(c["quality_low"]), float(c["quality_high"]), clampf(quality / 100.0, 0.0, 1.0)) * worth   # a poor batch of salve (PoorBatch)
		heal = minf(heal, float(c["max_mend"]) - mend_left(v))
		var rate := heal / (maxf(1.0, float(r.get("minutes", 1.0))) / 60.0)   # per game hour
		v["mend_rate"] = maxf(rate, float(v.get("mend_rate", 0.0))) if mend_left(v) > 0.0 else rate
		v["mend"] = mend_left(v) + heal
		parts.append("about %d health over %s" % [roundi(heal), real_span(float(r.get("minutes", 1.0)))])
	var ease := float(r.get("eases_h", 0.0))
	if ease > 0.0:
		v["eased_h"] = maxf(float(v.get("eased_h", 0.0)), ease)
		parts.append("the aches ease for a while")
	var drink := float(r.get("water", 0.0))
	if drink > 0.0:
		v["water"] = minf(100.0, float(v.get("water", 0.0)) + drink)
	var settle := float(r.get("settles_h", 0.0))
	if settle > 0.0 and FoodPoisoning.is_ill(v) and FoodPoisoning.settle(v, settle):
		parts.append("your stomach will settle soon")
	if bool(r.get("binds", false)):
		# It takes up some of any poison still in the gut, unseen (question 2021).
		FoodPoisoning.charcoal(v)
	var text := str(r.get("text", "You use the %s." % ItemDefs.item_name(item_id).to_lower()))
	return "%s (%s)." % [text, ", ".join(parts)] if not parts.is_empty() else text


## Called from Survival.step: health flows back from remedies, and pain
## relief wears off. Returns events like the other survival steps.
static func step(v: Dictionary, dt: float) -> Array:
	var out := []
	var m := mend_left(v)
	if m > 0.0:
		var give := minf(m, float(v.get("mend_rate", 0.0)) * dt)
		Survival.hurt(v, -give)
		m -= give
		if m <= 0.0001 or Survival.health(v) >= 100.0:
			v.erase("mend")
			v.erase("mend_rate")
		else:
			v["mend"] = m
	var e := float(v.get("eased_h", 0.0))
	if e > 0.0:
		e -= dt
		if e <= 0.0:
			v.erase("eased_h")
			if not Survival.health_stage(v).is_empty():
				out.append({"kind": "eased", "text": "The willow bark has worn off: the aches are back."})
		else:
			v["eased_h"] = e
	return out


## The health stage that acts on the body now: while pain is eased, the
## stages listed in survival.json remedies.eases (Unwell, Sick) stop slowing
## you and spoiling your work. Gravely ill is never eased.
static func acting_health_stage(v: Dictionary) -> Dictionary:
	var st := Survival.health_stage(v)
	if st.is_empty() or not eased(v):
		return st
	if str(st.get("name", "")) in (cfg()["eases"] as Array):
		return {}
	return st


## How long `game_minutes` feels to the player: "a moment" or "about N seconds".
static func real_span(game_minutes: float) -> String:
	var secs := game_minutes / 60.0 / 24.0 * GameClock.REAL_SECONDS_PER_DAY
	if secs <= 3.0:
		return "a moment"
	return "about %d seconds" % roundi(secs)


## Lines for an item's inspect text.
static func describe(item_id: String) -> PackedStringArray:
	var lines := PackedStringArray()
	var r := remedy_of(item_id)
	if r.is_empty():
		return lines
	if float(r.get("heal", 0.0)) > 0.0:
		lines.append("Remedy: gives back about %d health over %s%s" % [roundi(float(r["heal"])), real_span(float(r.get("minutes", 1.0))),
			"" if (GameData.item(item_id).get("parts", []) as Array).is_empty() else " (better made, a little more)"])   # a leaf or resin has no quality
	if float(r.get("eases_h", 0.0)) > 0.0:
		lines.append("Remedy: eases the Unwell and Sick aches for %d game hours" % roundi(float(r["eases_h"])))
	if float(r.get("water", 0.0)) > 0.0:
		lines.append("Also a drink: water +%d" % roundi(float(r["water"])))
	if float(r.get("settles_h", 0.0)) > 0.0:
		lines.append("Remedy: settles an upset stomach within %d game hour%s" % [roundi(float(r["settles_h"])), "" if roundi(float(r["settles_h"])) == 1 else "s"])
	lines.append("Hold right click with it in hand to use one" if float(r.get("heal", 0.0)) > 0.0 or float(r.get("eases_h", 0.0)) > 0.0
		else "Hold right click with it in hand to swallow some while your stomach is upset")
	return lines
