class_name Sealing
extends RefCounted
## Sealing bark containers with spruce pitch (Milestone 4, decided by Block:
## unsealed ones slowly leak). Stitched birch-bark containers lose water
## through their seams at the item's leak_l_per_hour of game time; an optional
## last crafting stage ("seal": true) works spruce pitch into the seams, and
## the finished container is marked "sealed" and holds water indefinitely.
## Leaking runs on the curing pass, for containers carried or lying on the
## ground. Called through the authority.


static func leak_rate(item_id: String) -> float:
	return float(GameData.item(item_id).get("leak_l_per_hour", 0.0))


static func leaks(st: Dictionary) -> bool:
	return not bool(st.get("sealed", false)) and leak_rate(st.get("item", "")) > 0.0


## Let `hours` of leaking happen to one container stack. True if it changed.
static func leak(st: Dictionary, hours: float) -> bool:
	if hours <= 0.0 or not leaks(st) or float(st.get("water_l", 0.0)) <= 0.0:
		return false
	var left := float(st["water_l"]) - leak_rate(st["item"]) * hours
	if left <= 0.0001:
		st.erase("water_l")
	else:
		st["water_l"] = left
	return true


static func leak_all(a: GameAuthority, hours: float) -> void:
	if hours <= 0.0:
		return
	for pid in a.players:
		var changed := false
		for pair in Inventory.stacks(a.inventory(pid)):
			if leak(pair[1], hours):
				changed = true
		if changed:
			a.inventory_changed.emit(pid)
	for id in a.entities.entities.keys():
		var e: Dictionary = a.entities.entities[id]
		if e["type"] == "item" and leak(e, hours):
			a.entities.changed(id)
