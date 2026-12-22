class_name DairyHints
extends RefCounted
## The right-click line for straining curds (Dairy, question 420): a cloth or
## grass basket aimed at a set-down vessel or a pot on a fire that holds
## curds and whey.


## Null when the held item and the aimed entity aren't a strainer and curds.
static func rmb_strain(c: HintCtx, t: Dictionary, item: String, name: String) -> Variant:
	if t.get("kind", "") != "entity":
		return null
	var e := c.entities.get_entity(t["id"])
	if not Dairy.wants(item, e):
		return null
	var why := Dairy.refuse(e)
	if why != "":
		return ["RMB", why, false]
	var n := Dairy.curds_for(Dairy.liquid_of(e), item)
	if n < 1:
		return ["RMB", "Too little curdled milk here to strain", false]
	return ["RMB", "Strain the curds through your %s (%d handful%s)" % [name, n, "" if n == 1 else "s"], true]
