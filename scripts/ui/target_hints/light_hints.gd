class_name LightHints
extends RefCounted
## Target box lines for torches and lamps lying about, and the right-click lines for
## lighting, filling and setting one down.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var ls: Dictionary = e["stack"]
	b.title = ItemDefs.item_name(str(ls["item"]))
	b.info = Lights.describe(c.authority, ls)
	b.acts.append(["E", "Take it (it stays %s)" % ("lit" if Lights.is_lit(c.authority, ls) else "as it is"), true])
	if not Lights.is_lit(c.authority, ls):
		b.acts.append(starter_act(c, e))


## The hold-LMB line for lighting a torch or lamp set down with a fire starter
## (TorchLighting).
static func starter_act(c: HintCtx, e: Dictionary) -> Array:
	if not Fires.can_ignite(c.tool):
		return ["Hold LMB", "Light it with a fire drill, bow drill or pyrite (and tinder)", false]
	var p := TorchLighting.plan(c.authority, c.pid, e, c.tool, c.tool_q)
	if str(p["why"]) != "":
		return ["Hold LMB", str(p["why"]).trim_suffix("."), false]
	var need := int(p["need"])
	var secs := need * Fires.stroke_seconds(c.tool, c.tool_q)
	if p["spark"]:
		return ["Hold LMB", "Strike sparks to light it: %d strikes (~%.0f s, uses one tinder)" % [need, secs], true]
	return ["Hold LMB", "Drill an ember to light it: %d strokes (~%.0f s, uses one tinder)" % [need, secs], true]


static func hint(c: HintCtx, t: Dictionary, st: Dictionary) -> Array:
	var item: String = st["item"]
	var name := ItemDefs.item_name(item).to_lower()
	if t.get("kind", "") == "voxel":
		return ["RMB", "Push the %s into the ground" % name if Lights.is_torch(item) else "Set the %s down" % name, true]
	var e := c.entities.get_entity(t["id"])
	if Lights.is_fuel(item):
		return ["RMB", "Fill the lamp with the %s" % name, true]
	var lit := Lights.is_lit(c.authority, st)
	if e["type"] == "fire":
		if lit:
			return ["RMB", "Light the tinder with the %s" % name, str(e["stage"]) in ["laid", "out"] and not (e.get("tinder", {}) as Dictionary).is_empty()]
		return ["RMB", "Light the %s at the fire" % name, (str(e["stage"]) in Smokehouses.BURNING or str(e["stage"]) == "tinder") and Lights.hours_left(c.authority, st) > 0.0]
	var ps: Dictionary = e["stack"]
	if lit and not Lights.is_lit(c.authority, ps):
		return ["RMB", "Light it from your %s" % name, Lights.hours_left(c.authority, ps) > 0.0]
	return ["RMB", "Light the %s from it" % name, not lit and Lights.is_lit(c.authority, ps) and Lights.hours_left(c.authority, st) > 0.0]


## Right-click with a light or lamp fuel at something that takes it. Null when it doesn't.
static func rmb(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if Lights.wants(c.authority, item, t):
		return hint(c, t, st)
	return null
