class_name MarkerHints
extends RefCounted
## Target box lines for trail markers (TrailMarkers: cairns and marker
## sticks), and the right-click lines for setting one, building a cairn up,
## tying a stick and cutting a blaze into a tree.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var st = c.held()
	var item := "" if st == null else str(st["item"])
	if e["type"] == TrailMarkers.STICK:
		b.title = "Marker stick"
		b.info = TrailMarkers.describe(e)
		if not e.has("tie"):
			b.acts.append(["RMB", "Tie cut grass, birch bark or cloth to it", TrailMarkers.tie_look(item) != ""])
		b.acts.append(["E", "Pull it up", true])
		return
	b.title = "Cairn"
	b.info = TrailMarkers.describe(e)
	if not e.has("pointer"):
		var full := (e["stones"] as Array).size() >= int(TrailMarkers.cfg("cairn").get("max_stones", 5))
		b.acts.append(["RMB", "Lay a long stone on top pointing the way you face" if full else "Add a stone", TrailMarkers.is_stone(item)])
	b.acts.append(["E", "Take the top stone off (hold to take it down)", true])


## Right-click lines: a stone or stick with C set to mark the trail, a blade
## at a standing tree, or anything onto a marker.
static func rmb(c: HintCtx, t: Dictionary, _st: Dictionary, item: String, name: String) -> Variant:
	var ty := c.entity_type(t)
	if ty == TrailMarkers.CAIRN:
		if not TrailMarkers.is_stone(item):
			return ["RMB", "Only stones go on a cairn", false]
		var e := c.entities.get_entity(int(t["id"]))
		if e.has("pointer"):
			return ["RMB", "The cairn is finished", false]
		var full := (e["stones"] as Array).size() >= int(TrailMarkers.cfg("cairn").get("max_stones", 5))
		return ["RMB", "Lay the %s on top as a pointer (the way you face)" % name if full else "Add the %s to the cairn" % name, true]
	if ty == TrailMarkers.STICK:
		var e2 := c.entities.get_entity(int(t["id"]))
		if TrailMarkers.tie_look(item) == "":
			return null
		return ["RMB", "Tie the %s to the marker stick" % name, not e2.has("tie")]
	if ty == "tree" and TrailMarkers.cuts_blaze(item) and not BeeNests.wants_open(c.authority, item, t):
		return ["RMB", "Cut a blaze in the bark, facing you (marks the trail)", true]
	if c.marker and TrailMarkers.marks_with(item) and t.get("kind", "") == "voxel":
		var s := TrailMarkers.spot(c.authority, t, float(TrailMarkers.cfg("stick" if TrailMarkers.is_stick(item) else "cairn").get("radius_m", 0.3)))
		if s.has("why"):
			return ["RMB", str(s["why"]), false]
		if TrailMarkers.is_stick(item):
			return ["RMB", "Push the stick in as a trail marker, leaning the way you face (C: back to normal)", true]
		return ["RMB", "Start a cairn with the %s (C: %s)" % [name, "tip it loose" if DryStone.fits(item) else "back to normal"], true]
	return null
