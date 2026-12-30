class_name BrineJars
extends RefCounted
## Salting food in brine in a lidded jar (Block, 2026-12-22, question 2012
## (b): dry salt by hand, and spring brine poured into a lidded storage jar
## salts the food in it, the way vinegar pickles). Static helpers, called
## from PlaceUses (pouring), Storage (the jar's spoil rate and soaking) and
## Pickling (a jar holds vinegar or brine, never both).
##
## A placed storage jar (Pickling's jar_items) keeps the brine poured into
## it on its own stack as "brine_l" (up to brine_l). While its lid is on and
## there is at least l_per_portion litres for every portion of raw meat or
## fish in it (Salting's food_items), the brine covers the food: it spoils at
## jar_mult and soaks ("brine_h" on the food stack). After soak_h hours the
## stack is salted (Salting.KEY) and has drunk up soak_l a portion; from then
## on it keeps like dry-salted food. Numbers in data/survival.json
## "spoilage" "salting" "jar".

const KEY_L := "brine_l"
const KEY_SOAK := "brine_h"


static func cfg() -> Dictionary:
	return (Salting.cfg().get("jar", {}) as Dictionary)


## Does this food take salt in a brine jar (raw meat and fish)?
static func takes(item_id: String) -> bool:
	return (Salting.cfg().get("food_items", []) as Array).has(item_id)


static func brine_l(e: Dictionary) -> float:
	return float(e["item"].get(KEY_L, 0.0)) if e.has("item") else 0.0


## Portions of meat and fish in the jar that the brine has to cover.
static func portions(e: Dictionary) -> int:
	var n := 0
	for st in Storage.contents(e):
		if st is Dictionary and takes(str(st["item"])):
			n += int(st["count"])
	return n


## Is the jar salting now: lidded, with brine enough to cover its meat and fish?
static func covered(e: Dictionary) -> bool:
	if not Pickling.is_jar(e) or not e["item"].has("lid") or brine_l(e) <= 0.0001:
		return false
	var n := portions(e)
	return n > 0 and brine_l(e) + 0.0001 >= float(cfg()["l_per_portion"]) * n


## The jar's spoil rate while the brine covers its food (Storage.spoil_mult), or -1.
static func jar_mult(e: Dictionary) -> float:
	return float(cfg()["jar_mult"]) if covered(e) else -1.0


## Soak the jar's meat and fish for `hours`; true when a stack became salted.
static func soak(e: Dictionary, hours: float) -> bool:
	if hours <= 0.0 or not covered(e):
		return false
	var c := cfg()
	var any := false
	for st in Storage.contents(e):
		if not (st is Dictionary) or not takes(str(st["item"])) or Salting.is_salted(st):
			continue
		st[KEY_SOAK] = float(st.get(KEY_SOAK, 0.0)) + hours
		if float(st[KEY_SOAK]) >= float(c["soak_h"]):
			st.erase(KEY_SOAK)
			st[Salting.KEY] = true
			e["item"][KEY_L] = maxf(0.0, brine_l(e) - float(c["soak_l"]) * int(st["count"]))
			any = true
	return any


static func wants_pour(st: Variant, e: Dictionary) -> bool:
	return Pickling.is_jar(e) and Salt.holds_brine(st)


## Right-click a container of brine onto a placed storage jar: pour as much
## as it takes (up to brine_l). A jar with vinegar in it takes no brine.
static func pour(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if not wants_pour(st, e):
		return a._fail(pid, "")
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	if JarLids.has_lid(st):
		return a._fail(pid, JarLids.refuse(st))
	if Pickling.vinegar_l(e) > 0.0001:
		return a._fail(pid, "The jar holds vinegar for pickling: brine and vinegar don't go in one jar.")
	var room := float(cfg()["brine_l"]) - brine_l(e)
	if room <= 0.001:
		return a._fail(pid, "The jar already holds all the brine it takes (%s)." % Units.volume(brine_l(e)))
	var l := minf(room, Liquids.amount(st))
	var g := Salt.grams(st)
	st["water_l"] = Liquids.amount(st) - l
	if Liquids.amount(st) <= 0.0001:
		Liquids.empty(st)
	else:
		st[Salt.KEY] = g * Liquids.amount(st) / (Liquids.amount(st) + l)
	e["item"][KEY_L] = brine_l(e) + l
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You pour %s of brine into the jar (%s in it). Raw meat and fish put in it with the lid on soak and are salted: %s covers each portion." % [
		Units.volume(l), Units.volume(brine_l(e)), Units.volume(float(cfg()["l_per_portion"]))])
	return {"ok": true, "action": "pour_brine_jar", "id": id, "moved_l": l, "position": e["pos"]}


## " (salting)" for a stack soaking in brine, else "".
static func tag(st: Dictionary) -> String:
	return " (salting)" if float(st.get(KEY_SOAK, 0.0)) > 0.0 and not Salting.is_salted(st) else ""


## A line for the jar's HUD description, or "".
static func describe(e: Dictionary) -> String:
	if not Pickling.is_jar(e) or brine_l(e) <= 0.0001:
		return ""
	var line := "Brine in it: %s." % Units.volume(brine_l(e))
	if covered(e):
		return line + " The brine covers the meat and fish: they are salting."
	if not e["item"].has("lid"):
		return line + " Put the lid on to salt raw meat and fish in it."
	if portions(e) > 0:
		return line + " Not enough to cover the food (%s a portion)." % Units.volume(float(cfg()["l_per_portion"]))
	return line + " Put raw meat or fish in it to salt."


# --- right click (RmbTable) ----------------------------------------------


static func rmb_pour() -> RmbRow:
	# Brine for salting (question 2012).
	return RmbRow.make("brine.pour",
		func(c: RmbClick) -> bool: return BrineJars.wants_pour(c.st, c.e),
		func(c: RmbClick) -> Dictionary: return BrineJars.pour(c.a, c.pid, c.id, c.e, c.addr)).at("storage")
