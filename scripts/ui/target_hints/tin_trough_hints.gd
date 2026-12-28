class_name TinTroughHints
extends RefCounted
## Target box lines and the right-click line for the tinners' washing trough
## (TinTroughs).


static func fill(_c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var ln := TinTroughs.describe(e)
	b.title = ln[0]
	b.info = "  ·  ".join(ln.slice(1))
	if int(e.get("silt", 0)) > 0:
		b.acts.append(["E", "Dig a load of gravel out", true])
	elif TinTroughs.mended(e) and int(e.get("grains", 0)) + int(e.get("nuggets", 0)) + int(e.get("tin", 0)) > 0:
		b.acts.append(["E", "Take the catch", true])


static func rmb(c: HintCtx, t: Dictionary, _st: Dictionary, item: String, name: String) -> Variant:
	if t.get("kind", "") != "entity":
		return null
	var e: Dictionary = c.entities.get_entity(t["id"])
	if str(e.get("type", "")) != TinTroughs.TYPE:
		return null
	if int(e.get("silt", 0)) > 0:
		return ["RMB", "Dig the gravel out first", false]
	var plank := item == str(TinTroughs.cfg().get("board", "plank"))
	if int(e.get("gaps", 0)) > 0:
		return ["RMB", "Lay the plank in a gap (%d to go)" % int(e["gaps"]) if plank else "It needs planks to hold water", plank]
	if Sluices.feeds(item):
		return ["RMB", "Shovel the %s into the trough" % name, true]
	return ["RMB", "Only gravel, sand or crushed ore goes in the trough", false]
