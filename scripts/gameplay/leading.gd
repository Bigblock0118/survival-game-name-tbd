class_name Leading
extends RefCounted
## Leading cattle, goats and sheep on a rope halter (Block, 2026-12-28:
## "Halter in stone, yoke with copper"; goats and sheep "once hand fed a
## little"; first draft). Design in docs/design/draft-animals.md, numbers
## in data/animals.json "husbandry" "leading". What a yoked one pulls is in
## Draft.
##
## On the animal's entity:
## - "halter", "yoke", "saddle": the stacks of what it wears, given back whole
##   (the pack saddle and what rides on it: Packs).
## - "led": the player who holds its rope. It walks after them and stops
##   follow_m short; further off than lose_m the rope slips and it stands.
## - "tie_at": where it was left standing. It grazes within tie_m of the spot
##   and never runs off, penned or not.
##
## Right-click a halter, then (cattle only) a yoke, onto a kept grown one that
## is tame enough; E leads it or leaves it standing; hold E takes the gear off,
## the halter last. Everything goes through request_place, request_interact and
## request_take_up, which co-op clients already forward, and each frame's step
## runs on the host (Husbandry.step_move).

const HALTER := "rope_halter"
const YOKE := "ox_yoke"
## What can be put on one: the item, and the entity field that keeps it.
const GEAR := {HALTER: "halter", YOKE: "yoke", Packs.SADDLE: "saddle"}


static func cfg() -> Dictionary:
	return Husbandry.cfg().get("leading", {})


static func has_halter(e: Dictionary) -> bool:
	return e.has("halter")


static func has_yoke(e: Dictionary) -> bool:
	return e.has("yoke")


## Can this kind be led at all?
static func can_lead(e: Dictionary) -> bool:
	return Cattle.is_line(e) or is_flock(e)


## Goats and sheep: hand feeding only gets them used to a halter.
static func is_flock(e: Dictionary) -> bool:
	return (cfg().get("flock", []) as Array).has(str(e.get("species", "")))


## Fed `ate` (share of a full belly) by hand: a goat or sheep gets used to
## you, as cattle do (Cattle.on_fed). Returns the line for the message.
static func on_fed(e: Dictionary, ate: float) -> String:
	if not is_flock(e) or Husbandry.is_young(e):
		return ""
	var need := float(cfg().get("halter_tame", 0.25))
	var had := Cattle.tame(e)
	if had >= need:
		return ""
	e["tame"] = minf(need, had + float(cfg().get("flock_per_fed", 0.15)) * ate)
	if Cattle.tame(e) >= need - 0.0001:
		e["tame"] = need
		return "  It would take a halter now."
	return "  It is getting used to you."


## Standing where it was left on its halter: it doesn't run off.
static func tied(e: Dictionary) -> bool:
	return has_halter(e)


static func is_gear(item: String) -> bool:
	return GEAR.has(item)


## Does right-clicking `item` at the target put it on an animal?
static func wants(a: GameAuthority, item: String, target: Dictionary) -> bool:
	if not is_gear(item) or target.get("kind", "") != "entity":
		return false
	var e := a.entities.get_entity(int(target["id"]))
	return str(e.get("type", "")) == "animal" and Husbandry.is_kept(e) and not e.has("village")


## Why `item` can't go on this animal, or "".
static func refusal(e: Dictionary, item: String) -> String:
	var nm := Husbandry.name_of(e).to_lower()
	if not can_lead(e):
		return "The %s won't be led." % nm
	if item == YOKE and not Cattle.is_line(e):
		return "The %s is too small to pull. The yoke is for cattle." % nm
	if item == Packs.SADDLE and not Cattle.is_line(e):
		return "The %s is too small for packs. The saddle is for cattle." % nm
	if Husbandry.is_young(e):
		return "It's too young for that: wait until it is grown."
	if item != HALTER and not has_halter(e):
		return "Put a halter on it first."
	if e.has(GEAR[item]):
		return "It wears one already."
	var need := tame_for(item)
	if Cattle.tame(e) + 0.0001 < need and is_flock(e):
		return "The %s shies away from the halter. Feed it by hand a few more times first." % nm
	if Cattle.tame(e) + 0.0001 < need:
		return "The %s tosses its head and won't have it: it must be %d%% tame first (now %d%%). Feed it by hand." % [nm, roundi(need * 100.0), Cattle.percent(e)]
	return ""


## How tame (0 to 1) one must be to wear this.
static func tame_for(item: String) -> float:
	if item == Packs.SADDLE:
		return float(Packs.cfg().get("tame", 0.4))
	return float(cfg().get("halter_tame" if item == HALTER else "yoke_tame", 0.0))


static func put_on(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var st: Dictionary = Inventory.get_slot(a.inventory(pid), addr)
	var item := str(st["item"])
	if not a._in_reach(pid, a._closest_on(pid, EntityManager.aabb_of(e))):
		return a._fail(pid, "Too far away.")
	var why := refusal(e, item)
	if why != "":
		return a._fail(pid, why)
	var worn := st.duplicate(true)
	worn["count"] = 1
	Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	var nm := Husbandry.name_of(e).to_lower()
	if item == HALTER:
		e["halter"] = worn
		_stand(e)
		a.feedback.emit(pid, "You slip the halter over the %s's head. Press E on it to lead it." % nm)
	elif item == Packs.SADDLE:
		e["saddle"] = worn
		a.feedback.emit(pid, "You strap the pack saddle on the %s. Lift a full basket or box (Shift+E on it) and right-click it on." % nm)
	else:
		e["yoke"] = worn
		a.feedback.emit(pid, "You set the yoke on the %s's neck. Lead it up to a plank sledge and press Shift+E on the sledge to hitch it." % nm)
	a.entities.changed(id)
	return {"ok": true, "action": "put_on", "item": item, "id": id}


## Hold E: what it carries comes off first, one at a time, then the pack
## saddle, the yoke (dropping what it pulls) and the halter.
static func take_off(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not Lifting.cargo_of(e).is_empty():
		if a.players[pid].has("hauling"):
			return a._fail(pid, "Let go of the hauler first (Shift+E).")
		return Lifting.take_cargo(a, pid, e)
	var key := outermost(e)
	if not e.has(key):
		return a._fail(pid, "")
	var st: Dictionary = (e[key] as Dictionary).duplicate(true)
	if a.give_stack(pid, st) <= 0:
		return a._fail(pid, a._room_for(pid, str(st["item"])))
	if key == "yoke":
		Draft.unhitch(a.entities, e)
	elif key == "halter":
		_let_go(e)
		e.erase("tie_at")
	e.erase(key)
	a.entities.changed(id)
	a.feedback.emit(pid, "You take the %s off the %s." % ["pack saddle" if key == "saddle" else key, Husbandry.name_of(e).to_lower()])
	return {"ok": true, "action": "take_up", "item": str(st["item"])}


## The next piece of gear to come off.
static func outermost(e: Dictionary) -> String:
	for k in ["saddle", "yoke"]:
		if e.has(k):
			return k
	return "halter"


## What hold E does to it, for the target box.
static func take_label(e: Dictionary) -> String:
	var cargo := Lifting.cargo_of(e)
	if not cargo.is_empty():
		return "Lift the %s off its saddle" % Lifting.name_of(cargo[-1])
	var key := outermost(e)
	return "Take its %s off" % ("pack saddle" if key == "saddle" else key)


## E on one with a halter: lead it, or leave it standing. A friend may lead
## yours; one that somebody else is leading is theirs until they stop.
static func command(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var nm := Husbandry.name_of(e).to_lower()
	var by := int(e.get("led", -1))
	if by == pid:
		_stand(e)
		a.entities.changed(id)
		a.feedback.emit(pid, "You tie the %s up here. It stays near the spot; bring it food and water." % nm)
		return {"ok": true, "action": "tie", "id": id}
	if by >= 0 and a.players.has(by):
		return a._fail(pid, "Someone else is leading it.")
	if led_by(a, pid).size() >= int(cfg().get("lead_max", 2)):
		return a._fail(pid, "You can't lead more than %d at once: tie one up first (E on it)." % int(cfg().get("lead_max", 2)))
	e["led"] = pid
	e.erase("tie_at")
	e["state"] = "idle"
	a.entities.changed(id)
	a.feedback.emit(pid, "You take the %s's rope. It follows you; press E on it again to tie it up." % nm)
	return {"ok": true, "action": "lead", "id": id}


static func _stand(e: Dictionary) -> void:
	_let_go(e)
	e["tie_at"] = e["pos"]
	e["state"] = "idle"


static func _let_go(e: Dictionary) -> void:
	e.erase("led")


## The animals this player leads.
static func led_by(a: GameAuthority, pid: int) -> Array:
	var out := []
	if not a.players.has(pid):
		return out
	for e in a.entities.within_xz(a.players[pid]["pos"], float(cfg().get("lose_m", 14.0)), ["animal"]):
		if int(e.get("led", -1)) == pid:
			out.append(e)
	return out


## Each frame for one with a halter (Husbandry.step_move). True when this
## handled it; false lets it graze about its spot like other kept ones.
static func step_move(a: GameAuthority, e: Dictionary, dt: float) -> bool:
	if not has_halter(e):
		return false
	if not e.has("led"):
		if e.has("pulls"):
			e["state"] = "idle"
			return true   # it stands in its traces
		var home: Vector3 = e.get("tie_at", e["pos"])
		if _flat(home, e["pos"]) <= float(cfg().get("tie_m", 3.0)):
			return false
		e["goal"] = home
		e["state"] = "walk"
		if not Animals._move(a, e, float(Animals.spec(e["species"])["walk"]), dt):
			e["tie_at"] = e["pos"]   # can't get back there: this is its spot now
		return true
	var pid := int(e["led"])
	var there := a.players.has(pid) and not OneLife.is_out(a, pid)
	var d := _flat(a.players[pid]["pos"], e["pos"]) if there else INF
	if d > float(cfg().get("lose_m", 14.0)):
		_stand(e)
		a.entities.changed(int(e["id"]))
		if there:
			a.feedback.emit(pid, "The %s's rope slips out of your hand. It stands where it is." % Husbandry.name_of(e).to_lower())
		return true
	if d <= float(cfg().get("follow_m", 3.0)):
		e["state"] = "idle"
		return true
	e["goal"] = a.players[pid]["pos"]
	e["state"] = "walk"
	var from: Vector3 = e["pos"]
	e.erase("stam")   # walking on a rope never wears it out (AnimalStamina)
	Animals._move(a, e, float(cfg().get("lead_mps", 4.6)) * Draft.speed_mult(a, e) * Packs.speed_mult(e), dt)
	Draft.follow(a, e, from)
	return true


static func _flat(p: Vector3, q: Vector3) -> float:
	return Vector2(p.x - q.x, p.z - q.z).length()


## What is on it falls with it: given back at the first cut of its carcass
## (Butchery.swing).
static func gear_stacks(e: Dictionary) -> Array:
	var out := []
	for k in GEAR.values():
		if e.has(k):
			out.append((e[k] as Dictionary).duplicate(true))
	return out


## The target panel's part.
static func describe(a_pid: int, e: Dictionary) -> String:
	if not has_halter(e):
		return ""
	var s := (", yoked" if has_yoke(e) else "") + Packs.describe(e)
	if e.has("pulls"):
		s += ", in the traces"
	if not e.has("led"):
		return s + ", tied up"
	return s + (", on your rope" if int(e["led"]) == a_pid else ", being led")


# --- right click (RmbTable) ----------------------------------------------


static func rmb_put_on() -> RmbRow:
	# A halter or a yoke.
	return RmbRow.make("animal.halter",
		func(c: RmbClick) -> bool: return Leading.wants(c.a, c.item, c.target),
		func(c: RmbClick) -> Dictionary: return Leading.put_on(c.a, c.pid, c.id, c.e, c.addr)).at(RmbRow.ANY_ENTITY).sent()
