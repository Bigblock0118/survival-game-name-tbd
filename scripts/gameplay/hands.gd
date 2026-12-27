class_name Hands
extends RefCounted
## The off-hand (asked for by Block, 2026-12-16). The selected hotbar slot is
## the main hand; "offhand:0" holds one more item in the other hand. Any
## one-handed item can go there; items marked "two_handed" in data/items.json
## can't (Inventory.refuse). While the off-hand holds something, work that
## takes both hands is refused until it is put away (F swaps it with the
## hotbar): using a two-handed tool (swinging, throwing or shooting it),
## knapping, hewing and driving wedges at a workpiece, weaving, felling or
## splitting with an axe, and marking a map. Blocked, not slowed (decided by
## Block, ROADMAP question 50): work that needs a braced stance or both hands
## on the tool. One-handed work stays open: eating, drinking, cutting or
## carving with a flake or knife, placing small things.
## A map that works as a minimap doesn't go in the off-hand: it has the map
## slot ("map:0", Block, 2026-12-22), and F with one in hand puts it there.
## Called through the authority.

const OFFHAND := "offhand:0"
## Crafting actions at a workpiece that take both hands.
const TWO_HAND_CRAFT := ["knap", "chop", "hew", "drive"]


static func offhand(a: GameAuthority, pid: int) -> Variant:
	return Inventory.get_slot(a.inventory(pid), OFFHAND)


static func two_handed(item_id: String) -> bool:
	return bool(GameData.item(item_id).get("two_handed", false))


## "" when both hands are free for this, otherwise why not. `what` names the
## work for the message ("felling", "knapping"...); `tool_id` is what the main
## hand holds (a two-handed tool needs the off-hand empty for any use).
static func busy_reason(a: GameAuthority, pid: int, tool_id: String, what := "") -> String:
	var full := Lifting.hands_full(a, pid)   # a basket or box carried in both hands (Lifting)
	if full != "":
		return full
	var off = offhand(a, pid)
	if off == null:
		return ""
	var held_name := ItemDefs.item_name(str(off["item"])).to_lower()
	if tool_id != ToolDefs.HAND and two_handed(tool_id):
		return "The %s takes both hands: put the %s away first (F)." % [ItemDefs.item_name(tool_id).to_lower(), held_name]
	if what != "":
		return "%s takes both hands: put the %s away first (F)." % [what.left(1).to_upper() + what.substr(1), held_name]
	return ""


## A swing at an entity: felling and splitting with an axe take both hands.
static func swing_reason(a: GameAuthority, pid: int, tool_id: String, e: Dictionary) -> String:
	var what := ""
	if ToolDefs.can_chop(tool_id):
		match str(e.get("type", "")):
			"tree", "log", "stump":
				what = "felling and cutting timber"
			"item":
				what = "splitting wood"
	return busy_reason(a, pid, tool_id, what)


## Work at a workpiece stage or pattern with this crafting action.
static func craft_reason(a: GameAuthority, pid: int, tool_id: String, action: String) -> String:
	var what := ""
	if action in TWO_HAND_CRAFT:
		what = {"knap": "knapping", "chop": "hewing", "hew": "hewing", "drive": "driving wedges"}[action]
	return busy_reason(a, pid, tool_id, what)


## F: swap the selected hotbar slot with the off-hand (either may be empty).
## A map that works as a minimap goes to the map slot instead (Block,
## 2026-12-22: minimap maps have their own slot, not the off-hand).
static func swap(a: GameAuthority, pid: int) -> Dictionary:
	var inv := a.inventory(pid)
	if not inv.has("offhand"):
		inv["offhand"] = [null]
	Inventory.ensure_areas(inv)
	var sel := Inventory.selected_addr(inv)
	var held = Inventory.get_slot(inv, sel)
	if held != null and Maps.is_live(str(held["item"])):
		return _to_map_slot(a, pid, inv, sel)
	var off = Inventory.get_slot(inv, OFFHAND)
	if held == null and off == null:
		return a._fail(pid, "Nothing in either hand. Select something on the hotbar, then F holds it in your off-hand.")
	var why := ""
	if held == null:
		why = Inventory.move(inv, OFFHAND, sel)
	else:
		why = Inventory.move(inv, sel, OFFHAND)
	if why != "":
		return a._fail(pid, why)
	a.inventory_changed.emit(pid)
	var now = Inventory.get_slot(inv, OFFHAND)
	if now == null:
		a.feedback.emit(pid, "Your off-hand is free.")
	else:
		a.feedback.emit(pid, "You hold the %s in your off-hand." % ItemDefs.item_name(str(now["item"])).to_lower())
	return {"ok": true, "action": "offhand_swap"}


## F with a minimap map in hand: put it in the map slot (swapping out the
## map that was there into the hand).
static func _to_map_slot(a: GameAuthority, pid: int, inv: Dictionary, sel: String) -> Dictionary:
	var why := Inventory.move(inv, sel, Inventory.MAP_SLOT)
	if why != "":
		return a._fail(pid, why)
	a.inventory_changed.emit(pid)
	var now: Dictionary = Inventory.get_slot(inv, Inventory.MAP_SLOT)
	a.feedback.emit(pid, "You put the %s in your map slot: it marks itself as you walk and shows as a minimap, your hands free. It stays with you if you die." % ItemDefs.item_name(str(now["item"])).to_lower())
	return {"ok": true, "action": "map_slot"}
