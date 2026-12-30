class_name Pickling
extends RefCounted
## Pickling food in vinegar (Block, question 612, option b: food soaked in
## vinegar in a sealed jar keeps much longer). Static helpers, called from
## PlaceUses (pouring), Storage (the jar's spoil rate and soaking) and
## Spoilage (pickled food keeps longer anywhere).
##
## A placed storage jar keeps the vinegar poured into it on its own stack as
## "vinegar_l" (up to brine_l). While its lid is on (Pottery.close_jar) and
## there is at least l_per_portion litres for every food portion in it, the
## brine covers the food: it spoils at jar_mult and soaks ("pickle_h" on the
## food stack). After soak_h hours the stack is "pickled" and has drunk up
## soak_l a portion. Pickled food spoils at pickled_mult wherever it goes.
## Numbers in data/survival.json "spoilage" "pickling".

const VINEGAR := "vinegar"
const KEY_L := "vinegar_l"
const KEY_SOAK := "pickle_h"
const KEY_DONE := "pickled"


static func cfg() -> Dictionary:
	return GameData.survival_cfg("spoilage")["pickling"]


static func is_pickled(st: Variant) -> bool:
	return st is Dictionary and bool((st as Dictionary).get(KEY_DONE, false))


## Can this food be pickled (perishable food, not on the never list)?
static func picklable(item_id: String) -> bool:
	var d := GameData.item(item_id)
	return str(d.get("category", "")) == "food" and d.has("food") and Spoilage.perishable(item_id) \
		and not (cfg()["never"] as Array).has(item_id)


static func is_jar(e: Dictionary) -> bool:
	return e.get("type", "") == "storage" and e.has("item") and not Storage.is_pit(e) \
		and (cfg()["jar_items"] as Array).has(str(e["item"].get("item", "")))


static func vinegar_l(e: Dictionary) -> float:
	return float(e["item"].get(KEY_L, 0.0)) if e.has("item") else 0.0


## Food portions in the jar that the brine has to cover.
static func portions(e: Dictionary) -> int:
	var n := 0
	for st in Storage.contents(e):
		if st is Dictionary and picklable(str(st["item"])):
			n += int(st["count"])
	return n


## Is the jar pickling now: lidded, with vinegar enough to cover its food?
static func covered(e: Dictionary) -> bool:
	if not is_jar(e) or not e["item"].has("lid"):
		return false
	var n := portions(e)
	return n > 0 and vinegar_l(e) + 0.0001 >= float(cfg()["l_per_portion"]) * n


## The jar's spoil rate while it pickles (Storage.spoil_mult), or -1.
static func jar_mult(e: Dictionary) -> float:
	return float(cfg()["jar_mult"]) if covered(e) else -1.0


## Spoil-rate multiplier for one stack: pickled food keeps longer (Spoilage.advance).
static func stack_mult(st: Dictionary) -> float:
	return float(cfg()["pickled_mult"]) if is_pickled(st) else 1.0


## Soak the jar's food for `hours`; true when a stack became pickled.
static func soak(e: Dictionary, hours: float) -> bool:
	if hours <= 0.0 or not covered(e):
		return false
	var c := cfg()
	var need := float(c["soak_h"])
	var any := false
	for st in Storage.contents(e):
		if not (st is Dictionary) or not picklable(str(st["item"])) or is_pickled(st):
			continue
		st[KEY_SOAK] = float(st.get(KEY_SOAK, 0.0)) + hours
		if float(st[KEY_SOAK]) >= need:
			st.erase(KEY_SOAK)
			st[KEY_DONE] = true
			e["item"][KEY_L] = maxf(0.0, vinegar_l(e) - float(c["soak_l"]) * int(st["count"]))
			any = true
	return any


static func wants_pour(st: Dictionary, e: Dictionary) -> bool:
	return is_jar(e) and Liquids.kind(st) == VINEGAR


## Right-click a container of vinegar onto a placed storage jar: pour as much
## as it takes (up to brine_l).
static func pour(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not wants_pour(st, e):
		return a._fail(pid, "")
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	if JarLids.has_lid(st):
		return a._fail(pid, JarLids.refuse(st))
	if BrineJars.brine_l(e) > 0.0001:
		return a._fail(pid, "The jar holds brine for salting: brine and vinegar don't go in one jar.")
	var room := float(cfg()["brine_l"]) - vinegar_l(e)
	if room <= 0.001:
		return a._fail(pid, "The jar already holds all the vinegar it takes (%s)." % Units.volume(vinegar_l(e)))
	var l := minf(room, Liquids.amount(st))
	st["water_l"] = Liquids.amount(st) - l
	if Liquids.amount(st) <= 0.0001:
		Liquids.empty(st)
	e["item"][KEY_L] = vinegar_l(e) + l
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You pour %s of vinegar into the jar (%s in it). Food put in it with the lid on soaks and pickles: %s covers each portion." % [
		Units.volume(l), Units.volume(vinegar_l(e)), Units.volume(float(cfg()["l_per_portion"]))])
	return {"ok": true, "action": "pour_vinegar", "id": id, "moved_l": l, "position": e["pos"]}


## A note for a food stack's line.
static func tag(st: Dictionary) -> String:
	if is_pickled(st):
		return " (pickled)"
	if float(st.get(KEY_SOAK, 0.0)) > 0.0:
		return " (pickling)"
	return ""


## A line for the jar's HUD description, or "".
static func describe(e: Dictionary) -> String:
	if not is_jar(e) or vinegar_l(e) <= 0.0001:
		return ""
	var line := "Vinegar in it: %s." % Units.volume(vinegar_l(e))
	if covered(e):
		return line + " The brine covers the food: it is pickling."
	if not e["item"].has("lid"):
		return line + " Put the lid on to pickle the food in it."
	if portions(e) > 0:
		return line + " Not enough to cover the food (%s a portion)." % Units.volume(float(cfg()["l_per_portion"]))
	return line


# --- right click (RmbTable) ----------------------------------------------


static func rmb_pour() -> RmbRow:
	# Vinegar for pickling (question 612).
	return RmbRow.make("pickle.pour",
		func(c: RmbClick) -> bool: return Pickling.wants_pour(c.st, c.e),
		func(c: RmbClick) -> Dictionary: return Pickling.pour(c.a, c.pid, c.id, c.e, c.addr)).at("storage")
