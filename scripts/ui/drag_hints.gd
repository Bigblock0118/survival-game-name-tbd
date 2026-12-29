class_name DragHints
extends RefCounted
## While a stack is being carried across the inventory screen, which slots would
## take it (Block, 2026-12-28). It asks Inventory.move without doing the move,
## so the hints follow the real rules of what stacks and what fits.

const NONE := 0    # takes it, nothing special
const GOOD := 1    # a slot made for it, or a stack it tops up
const NO := -1     # would refuse it


static func verdict(inv: Dictionary, from: String, to: String, count := -1) -> int:
	var src: Variant = Inventory.get_slot(inv, from) if Inventory.valid_address(inv, from) else null
	if from == to or src == null:
		return NONE
	if Inventory.move(inv, from, to, count, true) != "":
		return NO
	var dst: Variant = Inventory.get_slot(inv, to)
	if dst != null and Inventory.same_kind(dst, src):
		return GOOD
	return GOOD if Inventory.area_of(to) in ["worn", "back", "map"] else NONE
