class_name Packs
extends RefCounted
## Pack cattle (Block, 2026-12-28: "Yes, after the sledge works": a pack
## saddle with two baskets on a led cow, before carts; first draft). Design in
## docs/design/draft-animals.md, numbers in data/animals.json "husbandry"
## "leading" "pack".
##
## The saddle is gear like the halter and yoke (Leading), kept on the animal
## as "saddle". A full basket, box or jar carried in both hands (Lifting) is
## right-clicked onto it and rides there in the animal's "cargo", as it does
## on a sledge; hold E takes the last one back into both hands. It weighs on
## the animal's pace, but the ground doesn't: that is what packs are for. What
## is inside spoils as in a basket standing there (`step`), and all of it is
## set down where the animal dies (`shed`).

const SADDLE := "pack_saddle"


static func cfg() -> Dictionary:
	return Leading.cfg().get("pack", {})


static func has_saddle(e: Dictionary) -> bool:
	return e.has("saddle")


static func max_loads() -> int:
	return int(cfg().get("loads", 2))


## Why what `pid` carries can't go on this animal ("" when it can).
static func load_refusal(a: GameAuthority, pid: int, e: Dictionary) -> String:
	var nm := Husbandry.name_of(e).to_lower()
	if Lifting.held(a, pid).is_empty():
		return "You aren't carrying anything in your arms."
	if not has_saddle(e):
		return "The %s needs a pack saddle to carry that." % nm
	if not a._in_reach(pid, a._closest_on(pid, EntityManager.aabb_of(e))):
		return "Too far away."
	if Lifting.cargo_of(e).size() >= max_loads():
		return "The %s carries all it can: %d, one on each side." % [nm, max_loads()]
	return ""


## Right click with a basket in both hands: it goes on the saddle.
static func load_onto(a: GameAuthority, pid: int, e: Dictionary) -> Dictionary:
	var why := load_refusal(a, pid, e)
	if why != "":
		return a._fail(pid, why)
	var h: Dictionary = a.players[pid][Lifting.KEY]
	a.players[pid].erase(Lifting.KEY)
	if not e.has(Lifting.CARGO):
		e[Lifting.CARGO] = []
	(e[Lifting.CARGO] as Array).append(h)
	a.entities.changed(int(e["id"]))
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "You tie the %s onto the %s's saddle. Hold E on it to take it off again." % [Lifting.name_of(h), Husbandry.name_of(e).to_lower()])
	return {"ok": true, "action": "lift_load", "id": int(e["id"])}


## Its pace with what it carries (1 with nothing).
static func speed_mult(e: Dictionary) -> float:
	var kg := Lifting.cargo_kg(e)
	if kg <= 0.0:
		return 1.0
	var full := maxf(1.0, Lifting.max_kg() * max_loads())
	return lerpf(1.0, float(cfg().get("full_mult", 0.8)), clampf(kg / full, 0.0, 1.0))


## The hours pass for what is in its baskets, as if they stood where it does.
static func step(a: GameAuthority, e: Dictionary, hours: float) -> void:
	var changed := false
	for c in Lifting.cargo_of(e):
		c["pos"] = e["pos"]
		if Storage.step(a, c, hours, a.clock.hours):
			changed = true
		(c as Dictionary).erase("pos")
	if changed:
		a.entities.changed(int(e["id"]))


## A carcass gives up what the animal wore and carried, once: at the first cut
## or within the hour, so nothing rots away with it. True when it had any.
static func shed(a: GameAuthority, c: Dictionary) -> bool:
	var had := c.has("gear") or c.has(Lifting.CARGO)
	for st in c.get("gear", []):
		a._spawn_item(st, c["pos"])
	for load in Lifting.cargo_of(c):
		var ent: Dictionary = (load as Dictionary).duplicate(true)
		ent["type"] = "storage"
		ent["pos"] = Lifting.spot_near(a, c["pos"])
		a.entities.add(ent, true)
	c.erase("gear")
	c.erase(Lifting.CARGO)
	return had


## The target panel's part.
static func describe(e: Dictionary) -> String:
	if not has_saddle(e):
		return ""
	var names := PackedStringArray()
	for c in Lifting.cargo_of(e):
		names.append(Lifting.name_of(c))
	if names.is_empty():
		return ", saddled for packs"
	return ", carrying %s (%s)" % [" and ".join(names), Units.mass(Lifting.cargo_kg(e))]
