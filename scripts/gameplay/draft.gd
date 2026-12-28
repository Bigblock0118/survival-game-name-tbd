class_name Draft
extends RefCounted
## An ox pulling a hauler (Block, 2026-12-28: "an ox that pulls the sledge").
## Kept general: anything whose `haul` block has an "ox" part can be hitched
## to a yoked animal (the plank sledge now; a cart, a plough and the horse
## whim later). Design in docs/design/draft-animals.md.
##
## The pair know each other by id: "pulls" on the animal, "ox" on the hauler.
## EntityManager.remove calls `on_removed`, so whichever goes, the other is
## let loose. The ox's own numbers are in the hauler's `haul` "ox": max_kg,
## rope_m (from the middle of the animal to the middle of the load),
## empty_mult and full_mult; the ground counts as it does for a person.


static func ox_cfg(e: Dictionary) -> Dictionary:
	if not Haulers.is_hauler(e):
		return {}
	return Haulers.haul_cfg(str(e["item"]["item"])).get("ox", {})


## The animal pulling this hauler, or {}.
static func ox_of(a: GameAuthority, e: Dictionary) -> Dictionary:
	return a.entities.get_entity(int(e.get("ox", -1))) if e.has("ox") else {}


## The hauler this animal pulls, or {}.
static func load_of(a: GameAuthority, ox: Dictionary) -> Dictionary:
	return a.entities.get_entity(int(ox.get("pulls", -1))) if ox.has("pulls") else {}


## The yoked animal `pid` leads that stands near enough to hitch to `e`, or {}.
static func team_for(a: GameAuthority, pid: int, e: Dictionary) -> Dictionary:
	if ox_cfg(e).is_empty():
		return {}
	var best := {}
	var bd := float(Leading.cfg().get("hitch_m", 6.0))
	for ox in Leading.led_by(a, pid):
		if not Leading.has_yoke(ox) or ox.has("pulls"):
			continue
		var d := Leading._flat(ox["pos"], e["pos"])
		if d <= bd:
			bd = d
			best = ox
	return best


## Shift+E or "Hitch up" at a hauler (Haulers): with an ox in it, take the ox
## out; leading a yoked one, put it in. {} leaves it to the player's own back.
static func toggle(a: GameAuthority, pid: int, e: Dictionary) -> Dictionary:
	var nm := ItemDefs.item_name(str(e["item"]["item"])).to_lower()
	if e.has("ox"):
		unhitch(a.entities, ox_of(a, e))
		e.erase("ox")
		a.entities.changed(int(e["id"]))
		a.feedback.emit(pid, "You unhitch the ox from the %s." % nm)
		return {"ok": true, "action": "unhitch_ox", "id": int(e["id"])}
	var ox := team_for(a, pid, e)
	if ox.is_empty():
		return {}
	if Carts.is_cart(e) and not Carts.is_whole(e):
		return a._fail(pid, Carts.hitch_refusal(e))
	if e.has("hitched"):
		return a._fail(pid, "Let go of its traces first (Shift+E)." if int(e["hitched"]) == pid else "Someone else is pulling it.")
	e["ox"] = int(ox["id"])
	e["moved_m"] = 0.0
	ox["pulls"] = int(e["id"])
	if Carts.is_cart(e):
		ox["shafts"] = true   # drawn between shafts, with no rope traces
	a.entities.changed(int(e["id"]))
	a.entities.changed(int(ox["id"]))
	a.feedback.emit(pid, "You hitch the %s to the ox. Lead it and the load comes along (up to %s)." % [nm, Units.mass(float(ox_cfg(e).get("max_kg", 0.0)), 0)])
	return {"ok": true, "action": "hitch_ox", "id": int(e["id"]), "ox": int(ox["id"])}


## Take the animal out of its traces; the load stays where it is.
static func unhitch(ents: EntityManager, ox: Dictionary) -> void:
	if not ox.has("pulls"):
		return
	var e := ents.get_entity(int(ox["pulls"]))
	ox.erase("pulls")
	ox.erase("shafts")
	if e.has("ox"):
		e.erase("ox")
		e.erase("moved_m")
		ents.changed(int(e["id"]))
	ents.changed(int(ox["id"]))


## An entity is about to go (EntityManager.remove): loose the other of a pair.
static func on_removed(ents: EntityManager, e: Dictionary) -> void:
	for k in [["pulls", "ox"], ["ox", "pulls"]]:
		if not e.has(k[0]):
			continue
		var o := ents.get_entity(int(e[k[0]]))
		if o.has(k[1]):
			o.erase(k[1])
			o.erase("shafts")
			ents.changed(int(o["id"]))


## The animal walked from `from`: its load comes after it. A cart held at a
## step holds the ox too, and its leader is told once.
static func follow(a: GameAuthority, ox: Dictionary, from: Vector3) -> void:
	var e := load_of(a, ox)
	if e.is_empty():
		return
	if Haulers.drag_to(a, e, ox["pos"], float(ox_cfg(e).get("rope_m", 2.6))):
		if Leading._flat(ox["pos"], from) > 0.001:
			ox.erase("held")
		return
	ox["pos"] = from
	ox["state"] = "idle"
	a.entities.moved(int(ox["id"]))
	if not ox.has("held"):
		ox["held"] = true
		if ox.has("led"):
			a.feedback.emit(int(ox["led"]), "That step is too high for the cart. Lead the ox another way, or cut the step down to one block or less.")


## How fast it goes with what it pulls (1 with nothing).
static func speed_mult(a: GameAuthority, ox: Dictionary) -> float:
	var e := load_of(a, ox)
	if e.is_empty():
		return 1.0
	return Haulers.pull_mult(a, e, ox_cfg(e))


## Someone leading a loaded ox walks no faster than it does once its rope is
## taut, so it doesn't fall behind until the rope slips.
static func leader_mult(a: GameAuthority, pid: int) -> float:
	var m := 1.0
	for ox in Leading.led_by(a, pid):
		if (ox.has("pulls") or not Lifting.cargo_of(ox).is_empty()) and Leading._flat(ox["pos"], a.players[pid]["pos"]) > float(Leading.cfg().get("taut_m", 4.5)):
			m = minf(m, speed_mult(a, ox) * Packs.speed_mult(ox))
	return m
