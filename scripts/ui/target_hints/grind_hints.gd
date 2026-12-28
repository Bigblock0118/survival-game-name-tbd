class_name GrindHints
extends RefCounted
## Target box lines for the grindstones (Grindstones) and the right-click
## line for setting one down.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var ml := Grindstones.describe(c.authority, e)
	b.title = ml[0]
	b.info = "  ·  ".join(ml.slice(1))
	var st = Inventory.get_slot(c.authority.inventory(c.pid), Inventory.selected_addr(c.authority.inventory(c.pid)))
	var why := Grindstones.refusal(st)
	if st != null and why == "":
		var keen := int((st as Dictionary).get("dur", 0)) >= Durability.max_of(st)
		b.acts.append(["Hold RMB", "Grind the %s" % ItemDefs.stack_name(st).to_lower() if not keen else "It is already keen", not keen])
	else:
		b.acts.append(["Hold RMB", "Grind a worn tool held in your hand", false])
	b.acts.append(["Hold E", "Pick it up", true])


## Right-click a held grindstone onto the ground.
static func rmb(_c: HintCtx, t: Dictionary, _st: Dictionary, item: String, name: String) -> Variant:
	if not Grindstones.is_grindstone_item(item):
		return null
	return ["RMB", "Set the %s down here" % name, t.get("kind", "") == "voxel"]
