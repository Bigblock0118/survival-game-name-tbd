class_name WoodpileHints
extends RefCounted
## Target box lines for woodpiles and charcoal mounds, and the right-click lines
## for stacking wood, heaping earth and lighting a mound.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var wl := Woodpiles.describe(e)
	b.title = wl[0].trim_suffix(".")
	if Charcoal.is_clamp(e):
		b.title = "Charcoal mound"
		wl = Charcoal.describe(c.authority, e)
		b.info = "  ·  ".join(wl)
		if not Charcoal.lit(e):
			b.acts.append(["E", "Take the top load of earth back", true])
		elif Charcoal.can_open(c.authority, e):
			b.acts.append(["E", "Open it and take the charcoal", true])
	else:
		b.info = "  ·  ".join(wl.slice(1))
		b.acts.append(["E", "Take the driest piece" if (e["stacks"] as Array).size() <= 1 else "Choose which wood to take", true])


## Right-click with earth, an ember or a light at a woodpile that is (or may become) a mound.
static func rmb_mound(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if c.entity_type(t) == "woodpile" and Charcoal.wants(item, c.entities.get_entity(t["id"])):
		var cl := c.entities.get_entity(t["id"])
		if Charcoal.is_cover_item(item):
			return ["RMB", "Heap the %s over the pile to make a charcoal mound" % name, not Charcoal.lit(cl)]
		if Embers.is_ember(item) or Lights.is_light(item):
			if Charcoal.loads(c.authority, cl) < Charcoal.cover_need(c.authority, cl):
				return ["RMB", "Light it (too little earth: it will burn away)", not Charcoal.lit(cl)]
			return ["RMB", "Light the mound through its earth", not Charcoal.lit(cl)]
		return ["RMB", "No more wood goes on a charcoal mound", false]
	return null


## Right-click wood onto a woodpile.
static func rmb_pile(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if c.entity_type(t) == "woodpile":
		if Woodpiles.stackable(item):
			var more := " (Shift: as much of the stack as fits)" if int(st.get("count", 1)) > 1 else ""   # question 2316
			return ["RMB", "Stack the %s on the woodpile to dry%s" % [name, more], true]
		return ["RMB", "Only wood goes on a woodpile", false]
	return null


## Right-click wood onto the ground to start a pile.
static func rmb_start(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if Woodpiles.starts_pile(item):
		if item != "firewood":
			return ["RMB", "Start a peat stack here (cut peat dries only stacked)", t.get("kind", "") == "voxel"]
		return ["RMB", "Start a woodpile here (wood dries only in a woodpile)", t.get("kind", "") == "voxel"]
	return null
