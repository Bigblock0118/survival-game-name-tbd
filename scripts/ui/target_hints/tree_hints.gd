class_name TreeHints
extends RefCounted
## Target box lines for trees, logs and stumps (felling, bark, resin, sap taps,
## horse-hoof fungus, bees' hollows, boughs).


static func tree(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var tool := c.tool
	var sp: Dictionary = TreeLogic.SPECIES[e["species"]]
	b.title = "%s tree (%s)" % [sp["name"], sp["wood"]]
	b.info = TreeLogic.cut_status(e, c.pos)
	var best := MaterialAdvice.tree_line(str(e["species"]))   # what its wood is best for (Block, question 3131)
	if best != "":
		b.info = best if b.info == "" else b.info + "\n" + best
	if ToolDefs.can_chop(tool):
		b.acts.append(["Hold LMB", "Chop: notch the side it should fall toward first, then back-cut", true])
	else:
		b.acts.append(["Hold LMB", "Felling needs an axe (stone hand axe or hafted stone axe)", false])
	if Gathering.strips(e):
		b.acts.append(TreeHints.strip_action(e, tool, c.authority.clock.hours))
	if Resin.scrapes(e):
		var rl := Resin.left(c.authority, e)
		if not Gathering.can_strip(tool):
			b.acts.append(["Hold LMB", "Scraping resin needs a sharp flake", false])
		elif rl <= 0:
			b.acts.append(["Hold LMB", "No resin left (it weeps more in a couple of days)", false])
		else:
			b.acts.append(["Hold LMB", "Scrape resin (%d left)" % rl, true])
	var held_st = Inventory.held(c.authority.inventory(c.pid))
	var sap: Array = SapTaps.actions(c.authority, c.pid, e, "" if held_st == null else str(held_st["item"]))
	if str(sap[1]) != "":
		b.info += "  " + str(sap[1])
	b.acts.append_array(sap[0])
	if SapTaps.tapped(e):
		pass   # E is taken by the tap (SapTaps.actions)
	elif Bees.has_hive(e):
		var bn := BeeNests.actions(c.authority, e, "" if held_st == null else str(held_st["item"]))   # Kyle's honeycomb plan
		b.info += "  " + str(bn[0])
		b.acts.append_array(bn[1])
	elif Embers.fungus_left(e) > 0:
		b.acts.append(["E", "Knock off hoof fungus (%d on it)" % Embers.fungus_left(e), true])
	elif WildFoods.grubs_left(e) == 0 and Boughs.can_lop(tool):
		b.acts.append(Boughs.action(c.authority, e, tool))   # early building (Block, 2026-12-20)
	else:
		b.acts.append(["E", "Inspect", true])


static func fallen_log(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var tool := c.tool
	b.title = "%s log (%s, %s)" % [TreeLogic.SPECIES[e["species"]]["name"], e.get("condition", "green"), Units.length(float(e["length"]))]
	if ToolDefs.can_chop(tool):
		b.acts.append(["Hold LMB", "Cut raw timber (%d/%d)" % [int(e.get("buck", 0)), Gathering.buck_needed(e)], true])
	else:
		b.acts.append(["Hold LMB", "Cutting raw timber needs an axe", false])
	if Gathering.strips(e):
		b.acts.append(TreeHints.strip_action(e, tool, c.authority.clock.hours))
	b.info = "A work surface: right-click a crafting material onto it"
	if not BeeNests.log_nest(e).is_empty():
		var ln := BeeNests.actions(c.authority, e, tool)   # a felled bee tree (Q1045)
		b.info = str(ln[0])
		b.acts.append_array(ln[1])
	elif Embers.fungus_left(e) > 0:
		b.acts.append(["E", "Knock off hoof fungus (%d on it)" % Embers.fungus_left(e), true])
	elif WildFoods.grubs_left(e) > 0:
		b.acts.append(["E", "Break it open for beetle grubs", true])
	else:
		b.acts.append(Boughs.action(c.authority, e, tool))


static func stump(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	b.title = "%s stump" % TreeLogic.SPECIES[e["species"]]["name"]
	b.info = "A good work surface, best for carving: right-click a crafting material onto it"
	var shoots := StumpShoots.hint(c.authority, e)
	if shoots != "":
		b.info += ". " + shoots


static func strip_action(e: Dictionary, tool: String, hours: float) -> Array:
	if Gathering.bark_left(e) <= 0:
		return ["Hold LMB", "No bark left to peel", false]
	if Gathering.can_strip(tool):
		if Gathering.BAST.has(e["species"]):
			return ["Hold LMB", "Peel bark for its inner bark, a cord fibre (%d left)" % Gathering.bark_left(e), true]
		if e["species"] == "oak":
			var slow := "" if SoakingJars.bark_in_season(hours) else ", slow out of season"
			return ["Hold LMB", "Peel oak bark for tanning (%d left%s)" % [Gathering.bark_left(e), slow], true]
		return ["Hold LMB", "Peel bark (%d left)" % Gathering.bark_left(e), true]
	return ["Hold LMB", "Peeling bark needs a sharp flake", false]
