class_name MillHints
extends RefCounted
## Target box lines for waterwheel mills and windmills (Mills), and the
## right-click lines for pouring grain into the hopper and setting a mill down.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var out := DriveTrain.clutched(c.authority, int(e["id"]))
	var ml := Mills.describe(e, out)
	if OvershotWheels.is_overshot(e):
		var net := DriveTrain.net_for(c.authority, int(e["id"]))
		if int(net.get("tier", 0)) < DriveTrain.minimum(e):
			ml.append("Needs a bronze drive or better")
	elif not out and Mills.loaded(e) > 0 and Mills.blocked_stock(e) == "":
		var net := DriveTrain.net_for(c.authority, int(e["id"]))
		if not net.is_empty() and int(net.get("pieces", 0)) > 0:
			ml.append("grinding takes all its power: throw a clutch in beside it to drive the shafts")
	b.title = ml[0]
	b.info = "  ·  ".join(ml.slice(1))
	if OvershotWheels.is_overshot(e):
		b.acts.append(["E", "Pick up the wheel and its house", true])
		return
	var nothing: bool = Mills.loaded(e) == 0 and (e.get("done", []) as Array).is_empty()
	b.acts.append(["E", "Pick up the mill" if nothing else ("Take the flour" if not (e.get("done", []) as Array).is_empty() else ("Take what is in the hopper out" if Mills.blocked_stock(e) != "" else "Take the grain back")), true])


## Right-click grain onto a mill, or set a held mill down.
static func rmb(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if c.entity_type(t) == Mills.TYPE:
		if OvershotWheels.is_overshot(c.entities.get_entity(t["id"])):
			return null   # no hopper: a held drive piece lays on from its house (PowerHints)
		if Mills.grinds(item):
			var e := c.entities.get_entity(t["id"])
			var why := Mills.blocked_stock(e)
			return ["RMB", why if why != "" else "Pour the %s into the hopper" % name, why == "" and Mills.loaded(e) < int(Mills.cfg().get("hopper", 128))]
		return ["RMB", "The millstones grind grain, acorns and dried cattail roots", false]
	if Mills.is_mill_item(item):
		if item == Mills.WIND_ITEM:
			return ["RMB", "Raise the windmill here", t.get("kind", "") == "voxel"]
		if item == OvershotWheels.ITEM:
			return ["RMB", "Set the wheel below the dam's spill, in line with it", t.get("kind", "") == "voxel"]
		return ["RMB", "Set the mill on the bank, its wheel in the water", t.get("kind", "") == "voxel"]
	return null
