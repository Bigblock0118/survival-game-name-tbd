class_name OvenHints
extends RefCounted
## Target box lines for the clay bread oven (Oven, question 2213; roasts and
## flatbread, Block, question 2255): building it in cob, setting food on its
## floor and taking it out.


## The E line for food in the oven ("" when there is none).
static func e_line(e: Dictionary) -> Array:
	var list := Oven.loaves(e)
	if list.is_empty():
		return []
	var last: Dictionary = list[list.size() - 1]
	var noun := Oven.kind_noun(str(last.get("kind", "loaf")))
	if bool(last.get("charred", false)):
		return ["E", "Take out the burned %s" % noun, true]
	if bool(last.get("baked", false)):
		return ["E", "Take out a done %s" % noun, true]
	return ["E", "Take the %s back out (not done yet)" % noun, true]


## Right-click lines for building the oven and cooking in it ([] if not oven work).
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
	var no_bowl := Bowls.dough_refusal(c.authority, c.pid, item)
	if no_bowl != "":
		return ["RMB", no_bowl.trim_suffix("."), false]
	if str(fe.get("stage", "out")) in Fires.FLAMING or str(fe.get("stage", "out")) == "tinder":
		return ["RMB", "Let the flames die before you set food in", false]
	if Oven.loaves(fe).size() >= int(oc["loaves_max"]):
		return ["RMB", "The oven's floor is full", false]
	var put := "Set the %s in" % name
	match Oven.kind_of(item):
		"roast":
			put = "Lay the %s on the oven's floor to roast" % name
		"flatbread":
			put = "Pat the %s flat on the oven's floor" % name
	if not Oven.is_dry(fe):
		return ["RMB", "%s (the oven is still damp)" % put, true]
	if not Oven.hot_enough(fe):
		return ["RMB", "%s (the oven is too cool to bake)" % put, true]
	if Oven.kind_of(item) == "loaf":
		put = "Set the %s on the oven's hot floor to bake" % name
	return ["RMB", put, true]
