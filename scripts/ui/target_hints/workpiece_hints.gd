class_name WorkpieceHints
extends RefCounted
## Target box lines for workpieces lying on the ground, and the right-click line for laying a
## stack down to craft with it (CraftChoices names the likely craft).


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var tool := c.tool
	var t := c.target
	var wl := Crafting.describe(e)
	var r := Crafting.recipe_of(e)
	b.title = wl[0]
	if r.is_empty():
		b.info = "Nothing chosen yet"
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
			var iron := IronHeat.applies(e, sg)
			if iron:
				b.info += "\n" + IronHeat.describe(c.authority, e)   # its heat by glow (question 99804)
			var miss := Workpieces.missing(c.authority, c.pid, Workpieces.stage_variant(c.authority, c.pid, sg).get("uses", {}), bool(r.get("dry_wood", false)))   # the alternative carried counts (Q1332)
			if bool(sg.get("optional", false)) and miss != "" and int(e["hits"]) == 0:
				b.acts.append(["Hold LMB", "Skip this optional step (no %s)" % Crafting._uses_text(sg["uses"]), true])
			elif iron and IronHeat.refusal(c.authority, e) != "":
				b.acts.append(["Hold LMB", "%s: needs a blown forge hearth beside it" % sg["verb"], false])
			elif iron and str(sg.get("tool", "")) != "" and tool == ToolDefs.HAND:
				b.acts.append(["Hold LMB", "Put it back in the fire for a heat", true])
			elif not Crafting.tool_ok(sg, tool) or not IronGate.tool_ok(sg, Inventory.held(c.authority.inventory(c.pid))):
				b.acts.append(["Hold LMB", "%s: needs %s" % [sg["verb"], Crafting.tool_word(sg)], false])
			elif not iron and bool(sg.get("fire", false)) and not Resin.fire_near(c.authority, e["pos"]):
				b.acts.append(["Hold LMB", "%s: needs a fire right beside it" % sg["verb"], false])
			elif miss != "":
				b.acts.append(["Hold LMB", "%s: needs %s" % [sg["verb"], miss], false])
			else:
				if HandMoves.applies(e):
					b.early = HandMoveHints.ground(e, int(c.target.get("cell", -1)))   # worked place by place (question 109101)
					return
				b.acts.append(["Hold LMB", str(sg["verb"]), true])
			b.acts.append(["E", "What to make  ·  take it apart", true])


## Laying the held item down to craft with it (or placing it). Null when it has no recipe to start.
static func rmb(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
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
