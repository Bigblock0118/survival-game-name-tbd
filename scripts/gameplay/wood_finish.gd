class_name WoodFinish
extends RefCounted
## Linseed oil as a wood finish (decided by Block, 2026-12-21, question 1757
## (c): linseed oil is also a wood and tool finish against rot and wet; it
## protects wooden tools only, question 1880 (b), since nothing rots yet).
## First draft; numbers in data/survival.json, hydration liquids linseed_oil
## "finish".
##
## Tools: a carried container holding linseed oil, right-clicked at nothing
## (not the ground, a block or a thing), rubs `l` litres into the first
## wooden or hafted tool (the finish's `items`) that isn't oiled yet: the
## off-hand first, then the hotbar and the rest. An oiled tool carries
## "oiled" on its stack: the uses it is still protected for (`share` of its
## full durability), and while that lasts each use wears it `wear_mult` as
## much (Durability.wear calls `on_wear`). Oil it again once it wears off.
##
## Called through GameAuthority (request_place via PlaceUses), so every
## change still goes through it.

const STACK_KEY := "oiled"
const OIL := "linseed_oil"


static func cfg() -> Dictionary:
	return (Liquids.defs().get(OIL, {}) as Dictionary).get("finish", {})


## Is this stack a container with enough linseed oil for one finish?
static func is_oil(st: Variant) -> bool:
	if st == null or not (st is Dictionary):
		return false
	return Liquids.kind(st) == OIL and Liquids.amount(st) >= float(cfg().get("l", 0.02)) - 0.0001


## Does this tool take the finish (a wooden or hafted tool with wear)?
static func oilable_item(item_id: String) -> bool:
	return (cfg().get("items", []) as Array).has(item_id) and Durability.has_durability(item_id)


## Uses of protection a stack still has (0 when it isn't oiled).
static func uses_left(st: Variant) -> float:
	if st == null or not (st is Dictionary):
		return 0.0
	return float((st as Dictionary).get(STACK_KEY, 0.0))


static func is_oiled(st: Variant) -> bool:
	return uses_left(st) > 0.0


## A tool that takes the finish and isn't oiled now.
static func wants_oil(st: Variant) -> bool:
	return st != null and st is Dictionary and oilable_item(str(st["item"])) and not is_oiled(st)


## The first tool to oil: the off-hand, then every other slot in order
## ({} = none).
static func first_unoiled(inv: Dictionary) -> Dictionary:
	var off = Inventory.get_slot(inv, "offhand:0")
	if wants_oil(off):
		return off
	for pair in Inventory.with_belt(inv):
		if wants_oil(pair[1]):
			return pair[1]
	return {}


## A right-click with oil at nothing, with a tool to oil carried.
static func wants_tool(inv: Dictionary, st: Variant, target: Dictionary) -> bool:
	return is_oil(st) and str(target.get("kind", "")) in ["", "none"] and not first_unoiled(inv).is_empty()


static func wants(a: GameAuthority, pid: int, st: Variant, target: Dictionary) -> bool:
	return wants_tool(a.inventory(pid), st, target)


static func use(a: GameAuthority, pid: int, addr: String, _target: Dictionary) -> Dictionary:
	return oil_tool(a, pid, addr)


static func _take_oil(held: Dictionary) -> void:
	held["water_l"] = Liquids.amount(held) - float(cfg().get("l", 0.02))
	if Liquids.amount(held) <= 0.0001:
		Liquids.empty(held)


## Rub oil from the held container into the first tool that takes it.
static func oil_tool(a: GameAuthority, pid: int, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var held = Inventory.get_slot(inv, addr)
	if not is_oil(held):
		return a._fail(pid, "")
	var st := first_unoiled(inv)
	if st.is_empty():
		return a._fail(pid, "Nothing to oil: linseed oil finishes wooden tools and hafts.")
	if not a._rate_ok(pid, float(cfg().get("seconds", 1.5))):
		return {"ok": false, "reason": "rate"}
	_take_oil(held)
	if not st.has("dur"):
		Durability.init(st)
	st[STACK_KEY] = maxf(1.0, float(Durability.max_of(st)) * float(cfg().get("share", 0.5)))
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "You rub %s of linseed oil into the %s: the wood sheds wet and wears slower for a good while." % [Units.volume(float(cfg().get("l", 0.02))), ItemDefs.item_name(st["item"]).to_lower()])
	return {"ok": true, "action": "oil_tool", "item": st["item"]}


## Called by Durability.wear: an oiled tool wears wear_mult as much, and its
## protection runs down by the use.
static func on_wear(st: Dictionary, cost: float) -> float:
	var left := uses_left(st)
	if left <= 0.0:
		return cost
	left -= cost
	if left <= 0.0:
		st.erase(STACK_KEY)
	else:
		st[STACK_KEY] = left
	return cost * float(cfg().get("wear_mult", 0.7))


## " [oiled]" for an oiled tool's name, else "".
static func tag(st: Dictionary) -> String:
	return " [oiled]" if is_oiled(st) else ""


# --- right click (RmbTable) ----------------------------------------------


static func rmb_oil() -> RmbRow:
	# Linseed oil into a wooden tool or a weir hurdle (Block, question 1757).
	return RmbRow.make("wood.oil",
		func(c: RmbClick) -> bool: return WoodFinish.wants(c.a, c.pid, c.st, c.target),
		func(c: RmbClick) -> Dictionary: return WoodFinish.use(c.a, c.pid, c.addr, c.target)).sent()
