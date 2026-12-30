class_name WorkpieceHints
extends RefCounted
## Target box lines for workpieces lying on the ground, and the right-click line for laying a
## stack down to craft with it (CraftChoices names the likely craft).


## Every key at a piece on the ground is a craft key: the strip shows them.
static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	_fill(c, e, b)
	CraftKeys.tag(b.acts)
	if not b.early.is_empty():
		CraftKeys.tag(b.early[2])


static func _fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var tool := c.tool
	var t := c.target
	var wl := Crafting.describe(e)
	var r := Crafting.recipe_of(e)
	b.title = wl[0]
	if BuildSites.is_site(e):
		b.early = SiteHints.site(c, e)   # a big thing going up piece by piece
		return
	if e.has("in_fire"):
		b.title = str(wl[0]).trim_suffix(" on fire") + " in the coals"
	if Smithing.lifts(e):
		_forging(c, e, b)
		if not r.is_empty():
			return
	if r.is_empty():
		b.info = "Nothing chosen yet" if b.info == "" else b.info + "\nNothing chosen yet"
		if e.has("in_fire"):
			return   # what to make is chosen on the anvil
		# Name the likely craft so the list rarely needs reading (CraftChoices; Block).
		var lk := c.likely_craft(e)
		b.acts.append(["E", "Choose what to make" if lk == "" else "Choose what to make (likely: %s)" % str(GameData.recipe(lk)["name"]).get_slice(" (", 0).to_lower(), true])
	else:
		b.info = wl[1] if wl.size() > 1 else ""
		if r["kind"] == "weave":
			b.early = CraftInWorld.weave_target(c.authority, c.pid, e, int(t.get("cell", -1)))
			return
		elif r["kind"] == "coil":
			b.early = CraftInWorld.coil_target(c.authority, c.pid, e, int(t.get("cell", -1)))
			return
		elif r["kind"] == "pattern":
			b.early = CraftInWorld.pattern_target(c.authority, c.pid, e, int(t.get("cell", -1)))
			return
		else:
			var sg := Crafting.current_stage(e)
			var ss := Crafting.stages(r)
			var si := int(e.get("stage", 0))
			b.info = "%s  ·  step %d of %d (%d/%d)" % [r["name"], si + 1, ss.size(), int(e["hits"]), int(sg["hits"])]
			if Workpieces.asks(c.authority, c.pid, e):   # do the optional step or leave it out (Block, 2026-12-28)
				b.info += "\nThis step is optional."
				b.acts.append(["RMB", Workpieces.optional_words(c.authority, c.pid, e), Workpieces.optional_refusal(c.authority, c.pid, e) == ""])
				b.acts.append(["Hold LMB", "Leave it out", true])
				b.acts.append(["E", "What to make  ·  take it apart", true])
				return
			var iron := IronHeat.applies(e, sg)
			if iron:
				b.info += "\n" + IronHeat.describe(c.authority, e)   # its heat by glow (question 99804)
			var step := Workpieces.stage_variant(c.authority, c.pid, sg)   # the alternative carried counts (Q1332)
			var unmet := RecipeRequirements.stage(c.authority, c.pid, r, step, RecipeRequirements.GROUND, e["pos"], ["fire"] if iron else [])
			var draws := {} if iron and tool == ToolDefs.HAND else ToolSwap.best(c.authority, c.pid, sg)   # taken out by the first stroke
			if iron and IronHeat.refusal(c.authority, e) != "":
				b.acts.append(["Hold LMB", "%s: needs a blown forge hearth beside it" % sg["verb"], false])
			elif iron and str(sg.get("tool", "")) != "" and tool == ToolDefs.HAND:
				b.acts.append(["Hold LMB", "Put it back in the fire for a heat", true])
			elif not unmet.is_empty():
				b.acts.append(["Hold LMB", "%s: needs %s" % [sg["verb"], unmet["short"]], false])
			else:
				if HandMoves.applies(e) and draws.is_empty():
					b.early = HandMoveHints.ground(e, int(c.target.get("cell", -1)))   # worked place by place (question 109101)
					return
				b.acts.append(["Hold LMB", str(sg["verb"]) + ToolSwap.words(draws), true])
			b.acts.append(["E", "What to make  ·  take it apart", true])


## A piece forged by hand, on the anvil or in the coals (Smithing): what it is
## becoming, its heat, how it is held, and what a blow here would do.
static func _forging(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var a := c.authority
	var hot := Smithing.now_c(a, e) > float(Smithing.heat_cfg()["tongs_c"])
	var burnt := hot and Smithing.tongs(a, c.pid) == ""
	var lifts := ["RMB", "Too hot to lift: carry tongs (wooden ones will do)" if burnt else ("Lift it with your tongs" if hot else "Pick it up"), not burnt]
	b.info = Smithing.heat_short(a, e)   # the number is on the gauge under it (HeatGauge)
	if e.has("in_fire"):
		var blast := Smithing.blast_line(a, e)
		if blast != "":
			b.info += "\n" + blast
		b.acts.append(lifts)
		return
	if not Smithing.handles(e):
		b.acts.append(lifts)
		return
	# A short box above the hotbar, so it never covers the metal (HUD.target_bottom).
	b.title = "%s, %s" % [str(Crafting.recipe_of(e)["name"]).get_slice(" (", 0).trim_suffix(", forged hot"), Smithing.POST_WORDS[int(e.get("post", 0))]]
	if StepGuide.helping():
		var next := Smithing.next_words(e)
		if next != "":
			b.info += "\nNext, at the blue box: %s." % next if Smithing.next_cell(e) >= 0 else "\nNext: %s." % next
	var no := Smithing.strike_refusal(a, e)
	var miss := Workpieces.missing(a, c.pid, Smithing.uses_of(str(e["recipe"])))
	if no != "":
		b.acts.append(["Hold LMB", "Too cold to shape: heat it in the coals" if Smithing.surface_refusal(e) == "" else Smithing.surface_refusal(e), false])
	elif Smithing.tool_refusal(e, Inventory.held(a.inventory(c.pid))) != "":
		var hammer := ToolSwap.best(a, c.pid, Smithing.hammer_stage(str(e["recipe"])))
		b.acts.append(["Hold LMB", "Shape it" + ToolSwap.words(hammer) if not hammer.is_empty() else "Shape it: needs %s" % Crafting.tool_word(Smithing.hammer_stage(str(e["recipe"]))), not hammer.is_empty()])
	elif miss != "":
		b.acts.append(["Hold LMB", "Shape it: needs %s" % miss, false])
	else:
		var w := Smithing.would_words(e, int(c.target.get("cell", -1)), c.tool)
		var cool := bool(w[1]) and Smithing.is_iron(e) and Smithing.now_c(a, e) < Smithing.work_c(e)
		b.acts.append(["Hold LMB", str(w[0]) + (", but this cool it will crack" if cool else ""), w[1]])
	b.acts.append(["R", "Turn it: flat, on end, over the edge", true])
	b.acts.append(lifts)
	b.acts.append(["E", "What to make  ·  take it apart", true])
	b.early = b.result()


## Laying the held item down to craft with it (or placing it). Null when it has no recipe to start.
static func rmb(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if BuildSites.wants(c.authority, item, t):
		return []   # SiteHints says it
	if Smithing.is_piece(item):
		var at := Workpieces.surface_at(c.authority, t)
		if at.has("error"):
			return ["RMB", str(at["error"]), false] if t.get("kind", "") == "voxel" else []
		return ["RMB", "Lay the %s down %s" % [Smithing.held_name(st), str(at.get("where", "here"))], true]
	if Hunting.can_throw(item) and not Input.is_key_pressed(KEY_SHIFT):
		return null   # a plain right click throws it (ItemHints.rmb_throw)
	if not GameData.recipes_for_input(item).is_empty() and Crafting.refuse_lay(st) == "" and ItemDefs.placeable(item) and not Input.is_key_pressed(KEY_SHIFT):
		if t.get("kind", "") == "voxel":
			return ["RMB", "Place the %s (Shift+right-click lays it down to craft with)" % name, true]
		return []
	if not GameData.recipes_for_input(item).is_empty() and Crafting.refuse_lay(st) == "":
		var spot := Workpieces.surface_at(c.authority, t)
		if not spot.has("error"):
			if Crafting.repair_only(item):
				return ["RMB", "Lay the %s here to re-edge it" % name, true]
			var lk := c.likely_craft(Crafting.make_workpiece(st, Vector3.ZERO, str(spot["surface"])))
			return ["RMB", "Lay the %s here to craft with it%s" % [name, "" if lk == "" else " (likely: %s)" % str(GameData.recipe(lk)["name"]).get_slice(" (", 0).to_lower()], true]
		if t.get("kind", "") == "voxel":
			return ["RMB", str(spot["error"]), false]
		return []
	return null
