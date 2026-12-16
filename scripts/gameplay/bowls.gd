class_name Bowls
extends RefCounted
## Bowls (M4, decided by Block): a wooden bowl carved from raw timber or a
## folded birch-bark bowl. First draft of how they're used ("mix of both" while
## Block's answer is pending): a bowl carried anywhere in the inventory lets you
## mix flour or meal into dough (items with "dough": true need one to go on the
## fire as flatbread) and eat gruel (items with "eat_from_bowl": true).


static func is_bowl(item_id: String) -> bool:
	return bool(GameData.item(item_id).get("bowl", false))


static func carried(a: GameAuthority, pid: int) -> bool:
	for pair in Inventory.stacks(a.inventory(pid)):
		if is_bowl(pair[1]["item"]):
			return true
	return false


## Why this food can't go on the fire to bake now, or "".
static func dough_refusal(a: GameAuthority, pid: int, item_id: String) -> String:
	if bool(GameData.item(item_id).get("dough", false)) and not carried(a, pid):
		return "Mix the %s into dough first: carry a bowl (a wooden or folded bark bowl)." % ItemDefs.item_name(item_id).to_lower()
	return ""


static func eat_refusal(a: GameAuthority, pid: int, item_id: String) -> String:
	if bool(GameData.item(item_id).get("eat_from_bowl", false)) and not carried(a, pid):
		return "You need a bowl to eat the %s from." % ItemDefs.item_name(item_id).to_lower()
	return ""
