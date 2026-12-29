class_name BagRules
extends RefCounted
## Where picked-up things go once a basket or pack is worn (Block, 2026-12-28:
## "Make it a toggle for baskets and packs, possibly an item filter you can
## select an item like grass to keep filling inventory once a stack is filled
## even with a open hot bar"). Both are off until the player sets them, so the
## hotbar still fills first (Kyle, 2026-12-20). Kept on the player's inventory:
## "bag_first" (bool) and "bag_items" (item ids).

const GATHERED: Array[String] = ["material", "part", "food", "bulk", "waste"]
const MOST := 8   # how many kinds the filter holds


static func first(inv: Dictionary) -> bool:
	return bool(inv.get("bag_first", false))


static func items(inv: Dictionary) -> Array:
	return inv.get("bag_items", [])


## What the switch covers: materials and food, not tools, pots or skins.
static func gathered(item_id: String) -> bool:
	var d := GameData.item(item_id)
	return not d.has("holds_water_l") and str(d.get("category", "")) in GATHERED


## Whether a new stack of this item starts in the basket, not in an empty
## hotbar slot. Stacks already started are topped up before that (Inventory.add).
static func wants_bag(inv: Dictionary, item_id: String) -> bool:
	if Inventory.pack(inv).is_empty():
		return false
	return item_id in items(inv) or (first(inv) and gathered(item_id))


static func set_first(inv: Dictionary, on: bool) -> void:
	inv["bag_first"] = on


## Add or take off a kind in the filter. "" or why not.
static func set_item(inv: Dictionary, item_id: String, on: bool) -> String:
	if GameData.item(item_id).is_empty():
		return "No such item."
	var list := items(inv).duplicate()
	list.erase(item_id)
	if on:
		if list.size() >= MOST:
			return "The basket can keep %d kinds: take one off first." % MOST
		list.append(item_id)
	inv["bag_items"] = list
	return ""


## Dying gives a fresh inventory; what the player chose stays.
static func carry_over(from: Dictionary, to: Dictionary) -> void:
	for key in ["bag_first", "bag_items"]:
		if from.has(key):
			to[key] = from[key]
