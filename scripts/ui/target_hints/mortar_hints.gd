class_name MortarHints
extends RefCounted
## Target box lines for placed mortars, and the right-click lines for filling one
## and setting it down.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var tool := c.tool
	var ml := Mortars.describe(e)
	b.title = ml[0].get_slice(":", 0)
	b.info = "  ·  ".join([ml[0].get_slice(": ", 1)] + Array(ml.slice(1)))
	if StationWork.applies(e, tool):
		b.info += "  ·  " + StationWork.words(e)
	if Mortars.loaded(e) > 0:
		var why := Mortars.blocked_stock(e)
		b.acts.append(["Hold LMB", why if why != "" else ("Pound with the hammerstone" if Mortars.is_pestle(tool) else "Pound it with a hammerstone"), why == "" and Mortars.is_pestle(tool)])
	var nothing: bool = Mortars.loaded(e) == 0 and (e["done"] as Array).is_empty()
	b.acts.append(["E", "Pick up the mortar" if nothing else "Take the food out", true])


## Right-click onto a mortar: put something in to grind.
static func rmb_load(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if c.entity_type(t) == "mortar":
		if Mortars.grinds(item):
			var e := c.entities.get_entity(t["id"])
			var why := Mortars.blocked_stock(e)
			return ["RMB", why if why != "" else "Put the %s in the mortar" % name, why == "" and Mortars.loaded(e) < Mortars.max_load()]
		return ["RMB", "Only acorns, dried cattail roots, grain, berries and red ochre grind in the mortar", false]
	return null


## Set the held mortar down here.
static func rmb_set_down(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if Mortars.is_mortar_item(item):
		return ["RMB", "Set the mortar down here", t.get("kind", "") == "voxel"]
	return null
