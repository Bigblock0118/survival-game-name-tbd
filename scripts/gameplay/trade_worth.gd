class_name TradeWorth
extends RefCounted
## What wear and freshness do to a thing's worth in trade, and how the food in
## a band's stores ages (Block, 2026-12-28: "scale trader value by remaining
## tool durability and food freshness (and spoil band stores)";
## docs/design/settlements.md). Settlements.unit_worth multiplies by `mult`, so
## what they offer, what they ask and what they want all follow it, and a thing
## is never worth more on one side of the mat than on the other.
## Numbers: data/trade.json "condition".

const MAX_SLICES := 96   # longest unvisited stretch is one season: enough to follow its warmth


static func cfg() -> Dictionary:
	return Settlements.data().get("condition", {})


## What a unit of `st` is worth against a sound, fresh one.
static func mult(st: Dictionary) -> float:
	return wear_mult(st) * fresh_mult(st)


## A worn tool or weapon: from 1 when unworn down to its kind's worn_out share
## when it is about to break (metal can be cast again, stone can't).
static func wear_mult(st: Dictionary) -> float:
	if not st.has("dur"):
		return 1.0
	var most := Durability.max_of(st)
	if most <= 0:
		return 1.0
	var shares: Dictionary = cfg().get("worn_out", {})
	var least := float(shares.get(Settlements.kind_of_stack(st), shares.get("other", 1.0)))
	return lerpf(least, 1.0, clampf(float(st["dur"]) / float(most), 0.0, 1.0))


## Food: from 1 when fresh to `turning` when it starts to spoil, then down to
## nothing when it is rotten. Things that ripen instead aren't marked down.
static func fresh_mult(st: Dictionary) -> float:
	var item := str(st.get("item", ""))
	if not Spoilage.perishable(item) or Spoilage.ripens(item):
		return 1.0
	var turning := float(cfg().get("turning", 1.0))
	var f := Spoilage.frac(st)
	return lerpf(1.0, turning, clampf(f, 0.0, 1.0)) if f < 1.0 else turning * (1.0 - Spoilage.spoiled(st))


## A word for the trade window when wear or age costs a thing a good part of
## its worth, "" otherwise.
static func note(st: Dictionary) -> String:
	var below := float(cfg().get("say_below", 0.0))
	if Spoilage.is_spoiling(st):
		return "spoiling, worth less"
	if fresh_mult(st) < below:
		return "not fresh, worth less"
	return "worn, worth less" if wear_mult(st) < below else ""


## Age the food in `rec`'s stores up to now (host), from the hour it was last
## aged (`aged_h`; a record without one starts now). Rotten food is thrown
## out. Does nothing until step_h has passed, so clients aren't sent the
## stores every second. True when something changed.
static func age(a: GameAuthority, rec: Dictionary) -> bool:
	var now := a.clock.hours
	var from := float(rec.get("aged_h", now))
	if not rec.has("aged_h") or from > now:
		rec["aged_h"] = now
		return true
	if now - from < float(cfg().get("step_h", 1.0)):
		return false
	rec["aged_h"] = now
	var pos := place(a, rec)
	var lat := Climate.latitude_at(a.world, pos)
	var cool := Climate.cool_at(a.world, pos)
	var keep := float(cfg().get("keep_mult", 1.0))
	var slices := clampi(ceili((now - from) / float(cfg().get("step_h", 1.0))), 1, MAX_SLICES)
	var dt := (now - from) / slices
	var left := []
	for st in rec.get("stores", []):
		left.append([st, Spoilage.perishable(str(st["item"]))])
	for i in slices:
		var m := keep * Spoilage.temp_mult(Survival.air_c(from + (i + 0.5) * dt, lat, cool))
		for row in left:
			if row[1] and Spoilage.advance(row[0], dt, m):
				row[1] = false
				row[0] = null
	rec["stores"] = left.filter(func(r: Array) -> bool: return r[0] != null).map(func(r: Array) -> Dictionary: return r[0])
	return true


## Start the stores' ageing again from now: new goods came in.
static func restart(a: GameAuthority, rec: Dictionary) -> void:
	rec["aged_h"] = a.clock.hours


## Where a record's food lies: its camp (a walking trader's own round starts
## at one too), or the start of the world when it has none.
static func place(a: GameAuthority, rec: Dictionary) -> Vector3:
	var s := SettlementSites.site(a.world, str(rec.get("sid", "")))
	return s.get("pos", Vector3.ZERO)


static func validate(errors: Array[String]) -> void:
	var c := cfg()
	for k in ["turning", "say_below"]:
		if float(c.get(k, -1.0)) < 0.0 or float(c.get(k, 2.0)) > 1.0:
			errors.append("trade.json condition.%s must be between 0 and 1" % k)
	for k in ["keep_mult", "step_h"]:
		if float(c.get(k, 0.0)) <= 0.0:
			errors.append("trade.json condition.%s must be above 0" % k)
	var shares: Dictionary = c.get("worn_out", {})
	if not shares.has("other"):
		errors.append("trade.json condition.worn_out needs \"other\"")
	for k in shares:
		if float(shares[k]) < 0.0 or float(shares[k]) > 1.0:
			errors.append("trade.json condition.worn_out.%s must be between 0 and 1" % k)
