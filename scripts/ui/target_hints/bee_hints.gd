class_name BeeHints
extends RefCounted
## Target box lines for kept beehives.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var bl := Bees.describe(c.authority, e)
	var bh = Inventory.held(c.authority.inventory(c.pid))
	var bhi: String = str(bh["item"]) if bh != null else ""
	b.title = bl.get_slice(":", 0)
	b.info = bl.get_slice(": ", 1)
	b.acts.append_array(BeeNests.actions(c.authority, e, bhi)[1])   # cap, comb, brood, tipped (BeeNests, HiveRaiders)
