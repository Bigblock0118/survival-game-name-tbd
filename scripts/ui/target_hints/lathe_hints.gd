class_name LatheHints
extends RefCounted
## The right-click line for something held at a powered lathe (Lathes;
## docs/design/lathes.md): a chisel into its slide rest, blanks or what the
## craft adds into it, or a turned piece onto its pattern peg.


static func rmb(e: Dictionary, st: Dictionary, name: String) -> Array:
	if Lathes.accepts(e, st):
		if Lathes.is_chisel(st):
			return ["RMB", "Clamp the %s in its slide rest" % name, Lathes.room_for(e, st) > 0]
		return ["RMB", "Put the %s in the lathe" % name, Lathes.room_for(e, st) > 0]
	var rid := Lathes.pattern_for(str(st.get("item", "")))
	if rid != "":
		return ["RMB", "Hang the %s on its pattern peg" % name, rid != Lathes.pattern(e)]
	if Lathes.pattern(e) == "":
		return ["RMB", "Set its pattern first: right-click a turned piece onto it", false]
	return ["RMB", "It turns only %s now" % ItemDefs.item_name(str(GameData.recipe(Lathes.pattern(e))["input"])).to_lower(), false]
