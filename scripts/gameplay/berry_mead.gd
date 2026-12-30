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


const AMBER := Color8(224, 153, 53)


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
	var mead_id := str((Liquids.defs().get(must, {}) as Dictionary).get("ferments_into", "berry_mead"))
	var mead_name := str((Liquids.defs().get(mead_id, {}) as Dictionary).get("name", "berry mead"))
	a.feedback.emit(pid, "You stir %s of honey into the juice in the %s. Keep it from leaking and, in about %s, it ferments into %s." % [
		Units.volume(need, 2), what, Fires.game_time(ferment_h), mead_name])
	return {"ok": true, "action": "sweeten_juice", "id": id, "moved_l": need}


static func flavoured(st: Dictionary) -> bool:
	return st.get("liquid") in ["meadwort", "flower_must", "flower_mead"]


## Keep the age and food value of the original brew (question 3436).
static func brewing(a: GameAuthority, st: Dictionary) -> bool:
	if JarLids.has_lid(st) or Sealing.leaks(st):
		return false
	match Liquids.kind(st):
		Liquids.MEAD:
			return st.has("brew_h") and not Bees.is_mead(a, st)
		"berry_must":
			return st.has(Juicing.AGE_KEY) and a.clock.hours - float(st[Juicing.AGE_KEY]) < float(Liquids.defs()["berry_must"]["ferment_h"])
	return false


static func stir_tops(a: GameAuthority, pid: int, id: int, v: Dictionary, addr: String) -> Dictionary:
	if not a._in_reach(pid, v["pos"]):
		return a._fail(pid, "Too far away.")
	var st: Dictionary = v["stack"]
	if not brewing(a, st):
		return a._fail(pid, "Stir the flowers in while the mead is still fermenting.")
	var need := int(cfg()["tops_per_vessel"])
	var inv := a.inventory(pid)
	if int(Inventory.get_slot(inv, addr)["count"]) < need:
		return a._fail(pid, "You need %d meadowsweet tops." % need)
	Inventory.remove(inv, addr, need)
	st["liquid"] = "flower_must" if Liquids.kind(st) == "berry_must" else "meadwort"
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You stir in the flowers. Let the Meadwort finish fermenting.")
	return {"ok": true, "action": "stir_meadowsweet", "id": id}


# --- right click (RmbTable) ----------------------------------------------


static func rmb_tops() -> RmbRow:
	return RmbRow.make("mead.tops",
		func(c: RmbClick) -> bool: return c.item == "meadowsweet_tops" and Liquids.kind(c.e["stack"]) in ["mead", "berry_must", "meadwort", "flower_must", "flower_mead", "berry_mead"],
		func(c: RmbClick) -> Dictionary: return BerryMead.stir_tops(c.a, c.pid, c.id, c.e, c.addr)).at("vessel")
