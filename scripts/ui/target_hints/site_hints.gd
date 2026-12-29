class_name SiteHints
extends RefCounted
## The crosshair box at a big thing going up piece by piece (BuildSites): what
## goes in next, and what each click does with what is in the hand.


static func site(c: HintCtx, e: Dictionary) -> Array:
	var r := Crafting.recipe_of(e)
	var sg := Crafting.current_stage(e)
	var title := "%s  ·  step %d of %d" % [str(r["name"]).get_slice(" (", 0), int(e.get("stage", 0)) + 1, Crafting.stages(r).size()]
	var held = Inventory.held(c.authority.inventory(c.pid))
	var item := str(held["item"]) if held != null else ""
	var info := BuildSites.next_words(e) if BuildSites.next_part(e) >= 0 else str(sg["verb"]) + "."
	var acts := []
	var j := BuildSites.next_part(e)
	if j >= 0:
		var fits := BuildSites.part_for(e, item) >= 0
		acts.append(["RMB", "Set the %s in the gold place" % ItemDefs.item_name(item).to_lower() if fits else "Set a part: needs %s" % ItemDefs.item_name(str(BuildParts.sets(BuildParts.key(e), int(e.get("stage", 0)))[j]["item"])).to_lower(), fits])
	if not BuildSites.open_marks(e).is_empty():
		var work := BuildSites.rest(e, Workpieces.stage_variant(c.authority, c.pid, sg))
		var no := RecipeRequirements.stage(c.authority, c.pid, r, work, RecipeRequirements.GROUND, e["pos"])
		if j < 0 and not no.is_empty():
			info = str(no["say"])
		var what := str(HandMoves.stage_look(e)["hint"])
		if no.is_empty():
			what += ToolSwap.words(ToolSwap.best(c.authority, c.pid, sg))   # taken out by the first stroke
		else:
			what = "%s: needs %s" % [what, no["short"]]
		acts.append(["Hold LMB", what, no.is_empty()])
	acts.append(["E", "Choose something else to make" if BuildSites.untouched(e) else "Take the last part back  ·  hold: take it all apart", true])
	return [title, info, acts]
