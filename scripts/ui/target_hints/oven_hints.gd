class_name OvenHints
extends RefCounted
## Target box lines for the clay bread oven (Oven, question 2213): building
## it in cob, setting risen dough on its floor and taking bread out.


## The E line for bread in the oven ("" when there is none).
static func e_line(e: Dictionary) -> Array:
	var list := Oven.loaves(e)
	if list.is_empty():
		return []
	var last: Dictionary = list[list.size() - 1]
	if bool(last.get("charred", false)):
		return ["E", "Take out the burned loaf", true]
	if bool(last.get("baked", false)):
		return ["E", "Take out a baked loaf", true]
	return ["E", "Take the loaf back out (not baked yet)", true]


## Right-click lines for building the oven and baking in it ([] if not oven work).
static func rmb(c: HintCtx, fe: Dictionary, item: String, name: String) -> Array:
	if not Oven.wants(item, fe):
		return []
	var oc := Oven.cfg()
	if item == str(oc["cob_item"]):
		var why := Oven.refusal(c.authority, int(fe["id"]), fe)
		if why != "":
			return ["RMB", why.trim_suffix("."), false]
		if not Oven.built(fe):
			return ["RMB", "Start a clay oven over the pit (%d cob)" % int(oc["cob"]), true]
		return ["RMB", "Press cob onto the oven (%d of %d)" % [Oven.cob(fe) + 1, int(oc["cob"])], true]
	if Oven.still_rising(item):
		return ["RMB", "Let the dough rise first", false]
	if str(fe.get("stage", "out")) in Fires.FLAMING or str(fe.get("stage", "out")) == "tinder":
		return ["RMB", "Let the flames die before you set bread in", false]
	if Oven.loaves(fe).size() >= int(oc["loaves_max"]):
		return ["RMB", "The oven's floor is full", false]
	if not Oven.is_dry(fe):
		return ["RMB", "Set the %s in (the oven is still damp)" % name, true]
	if not Oven.hot_enough(fe):
		return ["RMB", "Set the %s in (the oven is too cool to bake)" % name, true]
	return ["RMB", "Set the %s on the oven's hot floor to bake" % name, true]
