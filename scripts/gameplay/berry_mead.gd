class_name BerryMead
extends RefCounted
## Berry mead (asked for by Block, 2026-12-21: question 1463 "jam and berry
## mead later", answered (c)). Static helpers, called through the authority.
##
## Liquid honey poured onto a set-down container of berry or elderberry juice
## stirs in and turns it into honeyed juice (the liquid `berry_must`: a
## liquid in hydration "liquids" that names its juice's `honey_into`). Like
## any juice it ferments by `juice_h` in a container that doesn't leak
## (Juicing.ferment), here into `berry_mead`, which sours into vinegar if left
## open (Souring). The honey needed is data/survival.json "juicing" "mead"
## "honey_per_l" litres a litre of juice.


static func cfg() -> Dictionary:
	return (Juicing.cfg().get("mead", {}) as Dictionary)


## The liquid `juice_kind` turns into with honey in it ("" for none).
static func must_kind(juice_kind: String) -> String:
	return str((Liquids.defs().get(juice_kind, {}) as Dictionary).get("honey_into", ""))


## Honey in `from` (a container of honey) onto juice in the set-down vessel stack `to`.
static func wants(from: Dictionary, to: Dictionary) -> bool:
	return Liquids.kind(from) == BeeNests.HONEY and WaterContainers.holds_water(str(to.get("item", ""))) \
		and not Sealing.leaks(to) and must_kind(Liquids.kind(to)) != ""


static func honey_needed(to: Dictionary) -> float:
	return float(cfg().get("honey_per_l", 0.1)) * Liquids.amount(to)


## Stir the honey from `st` (yours) into the juice in vessel `v`.
static func sweeten(a: GameAuthority, pid: int, id: int, v: Dictionary, st: Dictionary) -> Dictionary:
	var to: Dictionary = v["stack"]
	var what := ItemDefs.item_name(str(to["item"])).to_lower()
	var need := honey_needed(to)
	if Liquids.amount(st) < need - 0.0001:
		return a._fail(pid, "It takes %s of honey to sweeten the %s of juice in the %s." % [Units.volume(need, 2), Units.volume(Liquids.amount(to)), what])
	var must := must_kind(Liquids.kind(to))
	to["liquid"] = must
	to[Juicing.AGE_KEY] = a.clock.hours   # the honeyed juice starts fermenting now
	st["water_l"] = Liquids.amount(st) - need
	if Liquids.amount(st) <= 0.0001:
		Liquids.empty(st)
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	var ferment_h := float((Liquids.defs().get(must, {}) as Dictionary).get("ferment_h", 120.0))
	a.feedback.emit(pid, "You stir %s of honey into the juice in the %s. Keep it from leaking and, in about %s, it ferments into berry mead." % [
		Units.volume(need, 2), what, Fires.game_time(ferment_h)])
	return {"ok": true, "action": "sweeten_juice", "id": id, "moved_l": need}
