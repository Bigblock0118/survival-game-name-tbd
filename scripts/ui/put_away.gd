class_name PutAway
extends RefCounted
## "Put matching away" on open storage (Block, 2026-12-28): every stack you carry
## of an item already in the basket or box goes into it, one button instead of a
## Shift+click each. Tools, gear and packed containers stay with you, as they do
## when Ctrl+Q empties matching stacks onto a ground pile.

const FROM: Array[String] = ["hotbar", "pack", "pouch"]


## The slots to send into the open store (`inv` is the view with "store"), in
## order. Tried on a copy, so a full box asks for nothing it would refuse.
static func addresses(inv: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var kinds := {}
	for st in inv.get("store", []):
		if st != null:
			kinds[st["item"]] = true
	if kinds.is_empty():
		return out
	var trial := inv.duplicate(true)
	for addr in Inventory.addresses(trial):
		if not Inventory.area_of(addr) in FROM:
			continue
		var st: Variant = Inventory.get_slot(trial, addr)
		if st == null or not kinds.has(st["item"]) or st.has("dur") or st.has("contents"):
			continue
		if Inventory.quick_move(trial, addr) == "":
			out.append(addr)
	return out
