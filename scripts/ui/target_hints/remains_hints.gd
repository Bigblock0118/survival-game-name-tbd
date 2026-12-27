class_name RemainsHints
extends RefCounted
## Target box lines for a player's remains where they fell (Remains).


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	b.title = Remains.title_for(e, c.pid)
	b.info = Remains.describe(e)
	var list := Remains.gear(e)
	if list.is_empty():
		return
	var first: Dictionary = list[0]
	b.acts.append(["E", "Take the %s" % ItemDefs.item_name(str(first["item"])).to_lower(), true])
	b.acts.append(["Hold E", "Take everything that fits", true])
