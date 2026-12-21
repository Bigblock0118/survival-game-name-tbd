class_name PoundingHints
extends RefCounted
## Target box lines for threshing floors and crushing stones (Pounding), and
## the right-click lines for putting things on one, laying a threshing floor
## and setting a crushing stone down.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var ml := Pounding.describe(e)
	b.title = ml[0].get_slice(":", 0)
	b.info = "  ·  ".join([ml[0].get_slice(": ", 1)] + Array(ml.slice(1)))
	var kind := str(e["kind"])
	var held := ""
	var st = c.held()
	if st != null:
		held = str(st["item"])
	var steps := Pounding.steps_of(kind)
	var mine := Pounding.step_of_tool(kind, held)
	for s in steps:
		if Pounding._next(e, str(s)).is_empty():
			continue
		var tools: Array = (steps[s]["tools"] as Dictionary).keys()
		var names: Array[String] = []
		for t in tools:
			names.append(ItemDefs.item_name(str(t)).to_lower())
		var verb := str({"beat": "Thresh: beat with a", "toss": "Winnow: toss in a", "crush": "Crush with a", "rub": "Grind: rub with a"}.get(str(s), str(s)))
		if mine == str(s):
			b.acts.append(["Hold LMB", "%s %s" % [verb, ItemDefs.item_name(held).to_lower()], true])
		else:
			b.acts.append(["Hold LMB", "%s %s" % [verb, " or ".join(names.slice(0, 2))], false])
	if kind == Pounding.FLOOR and mine == "toss":
		var w: Dictionary = steps["toss"].get("wind", {})
		if not w.is_empty() and c.clock != null:
			var ms := Pounding.wind_ms(c.authority, e["pos"])
			var still := "still air indoors: winnowing is slow" if Pounding.indoors(c.world, e["pos"]) else "little wind: winnowing is slow"
			b.info += "  ·  " + ("a good breeze for winnowing" if Pounding.wind_mult_at(ms, w) >= 1.0 else still)
	var empty: bool = (e["heap"] as Array).is_empty()
	var what := "Take it up" if empty else "Take what's on it"
	if empty and (e["stack"] as Dictionary).is_empty():
		what = "Clear the floor"
	b.acts.append(["E", what, true])


## Right-click onto a threshing floor or crushing stone: put things on it.
static func rmb_load(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if c.entity_type(t) == Pounding.TYPE:
		var e := c.entities.get_entity(t["id"])
		var kind := str(e["kind"])
		if Pounding.works(kind, item):
			return ["RMB", "Put the %s on the %s" % [name, Pounding._name(e).to_lower()],
				Pounding.unworked(e) < int(Pounding.kind_cfg(kind).get("max_load", 12))]
		return ["RMB", str(Pounding.kind_cfg(kind).get("refuse", "")), false]
	return null


## Lay a threshing floor (ears onto hard ground or a hide or mat lying there),
## or set the crushing stone down.
static func rmb_set_down(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if Pounding.is_stone_item(item):
		var sk := Pounding.stone_kind_of(item)
		return ["RMB", "Set the %s down here" % str(Pounding.kind_cfg(sk).get("name", "stone")).to_lower(), t.get("kind", "") == "voxel"]
	if Pounding.wants_floor(c.authority, item, t):
		var on := "the ground"
		if t.get("kind", "") == "entity":
			on = "the " + ItemDefs.item_name(str(c.entities.get_entity(t["id"]).get("item", ""))).to_lower()
		return ["RMB", "Spread the %s on %s to %s" % [name, on, "thresh" if Pounding.step_of_item(Pounding.FLOOR, item) == "beat" else "winnow"], true]
	return null
