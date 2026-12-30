class_name Whetting
extends RefCounted
## Whetting bronze and iron edges (Block, question 3466 (a), 2026-12-23: a
## sandstone whetstone held in the off hand restores a bronze tool's edge with
## a small quality loss; iron joined with the full iron tool set, 2026-12-28;
## copper keeps its anneal-and-hammer re-edge, ColdWork).
## Numbers in data/metal.json "whetting".
##
## With a whetstone in the off hand and a worn tool in the main hand whose
## metal part is one of `materials`, a right-click at nothing (not
## the ground, a block or a thing) whets it: its wear is back to full, its
## quality drops `q_loss` points (never below `min_q`), and the whetstone
## wears `stone_wear`. A copper tool is refused with a pointer to re-edging,
## since copper is too soft to hold a whetted edge.
##
## Called through GameAuthority (request_place via PlaceUses), so every
## change still goes through it.

const STONE := "whetstone"


static func cfg() -> Dictionary:
	return GameData.metal_cfg("whetting")


## Is the off hand holding a whetstone?
static func stone_held(inv: Dictionary) -> bool:
	var off = Inventory.get_slot(inv, Hands.OFFHAND)
	return off != null and str(off["item"]) == STONE


## The metal of a stack's edge ("" when it has no metal edge: a hammer has
## no edge to whet).
static func metal_of(st: Variant) -> String:
	if st == null or not (st is Dictionary):
		return ""
	for p in (st as Dictionary).get("state", {}).get("parts", []):
		var m := str(p.get("material", ""))
		if ToolDefs.is_edge_role(str(p.get("role", ""))) and str(GameData.material(m).get("category", "")) == "metal":
			return m
	return ""


## Can this stack take a whetted edge (a tool with wear, edged in bronze)?
static func whettable(st: Variant) -> bool:
	return metal_of(st) in (cfg().get("materials", []) as Array) and (st as Dictionary).has("dur")


## Is it worn at all?
static func worn(st: Dictionary) -> bool:
	return int(st.get("dur", 0)) < Durability.max_of(st)


## A right-click at nothing with a metal tool in hand and a whetstone in the
## off hand (a copper tool too, so the refusal can say why).
static func wants(a: GameAuthority, pid: int, st: Variant, target: Dictionary) -> bool:
	if not str(target.get("kind", "")) in ["", "none"]:
		return false
	return metal_of(st) != "" and stone_held(a.inventory(pid))


static func use(a: GameAuthority, pid: int, addr: String, _target: Dictionary) -> Dictionary:
	return whet(a, pid, addr)


## The quality a tool of quality q has after one whetting.
static func q_after(q: float) -> float:
	var c := cfg()
	return maxf(minf(q, float(c.get("min_q", 5.0))), q - float(c.get("q_loss", 1.0)))


## Whet the tool in `addr` on the whetstone in the off hand.
static func whet(a: GameAuthority, pid: int, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null or not stone_held(inv):
		return a._fail(pid, "")
	var name := ItemDefs.stack_name(st).to_lower()
	if not whettable(st):
		if metal_of(st) in ["copper", Arsenic.metal()]:
			return a._fail(pid, "Copper is too soft to hold a whetted edge: re-edge the %s with a hammer instead (anneal it in a fire first if it has grown brittle)." % name)
		return a._fail(pid, "The whetstone only sharpens bronze and iron edges.")
	if not worn(st):
		return a._fail(pid, "The %s is already keen." % name)
	if not a._rate_ok(pid, float(cfg().get("seconds", 3.0))):
		return {"ok": false, "reason": "rate"}
	st["q"] = q_after(float(st.get("q", 50.0)))
	st["dur"] = Durability.max_of(st)
	st.erase("wear_acc")
	var res := {"ok": true, "action": "whet", "item": st["item"], "q": float(st["q"])}
	var off: Dictionary = Inventory.get_slot(inv, Hands.OFFHAND)
	var msg := "You whet the %s on the stone until the edge is keen again." % name
	if Durability.wear(off, float(cfg().get("stone_wear", 1.0))):
		Inventory._put(inv, Hands.OFFHAND, null)
		res["broke"] = STONE
		msg += "  The whetstone is worn through and crumbles."
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, msg)
	return res


# --- right click (RmbTable) ----------------------------------------------


static func rmb_whet() -> RmbRow:
	# A bronze edge whetted on the stone in the off hand (question 3466).
	return RmbRow.make("edge.whet",
		func(c: RmbClick) -> bool: return Whetting.wants(c.a, c.pid, c.st, c.target),
		func(c: RmbClick) -> Dictionary: return Whetting.use(c.a, c.pid, c.addr, c.target)).sent()
