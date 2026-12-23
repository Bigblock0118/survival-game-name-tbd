class_name SluiceHints
extends RefCounted
## Target box lines for sluices, and the right-click lines for panning, feeding a
## sluice and setting one in a stream.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var sl := Sluices.describe(e)
	b.title = sl[0]
	b.info = "  ·  ".join(sl.slice(1))
	b.acts.append(["E", "Take the catch" if int(e.get("grains", 0)) + int(e.get("nuggets", 0)) > 0 else "Pick it up", true])


## Right-click with a pan at water, a load at a sluice, or a sluice at water.
static func rmb(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if t.get("kind", "") == "water" and Panning.is_pan(item):
		if Inventory.count_item(c.authority.inventory(c.pid), "crushed_ore") > 0:
			return ["RMB", "Wash a panful of crushed ore", true]
		if Inventory.count_item(c.authority.inventory(c.pid), str(Panning.tcfg().get("item", "tin_sand"))) >= maxi(1, int(Panning.tcfg().get("wash_takes", 2))):
			return ["RMB", "Wash a panful of black tin sand", true]
		return ["RMB", "Swirl a panful from the bed", true]
	if t.get("kind", "") == "entity" and c.entities.get_entity(t["id"]).get("type", "") == "sluice":
		return ["RMB", "Shovel the %s into the sluice" % name if Sluices.feeds(item) else "Only gravel, sand or crushed ore goes in a sluice", Sluices.feeds(item)]
	if t.get("kind", "") == "water" and Sluices.is_sluice_item(item):
		return ["RMB", "Set the sluice in the stream", true]
	return null
