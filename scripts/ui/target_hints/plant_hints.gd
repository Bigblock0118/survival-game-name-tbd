class_name PlantHints
extends RefCounted
## Target box lines for wild plants and sown crops.


static func plant(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var tool := c.tool
	var t := c.target
	var pd := GameData.plant(e["species"])
	b.title = Mushrooms.stand_name(str(e["species"]))   # a mushroom goes by its look until known
	if bool(e.get("crop", false)):
		b.info = Farming.crop_info(c.authority, e)
		var reap := "Harvest it"
		if Reaping.reaps_with(tool) and Reaping.reaps_species(str(e["species"])):
			reap = "Reap it with the sickle, and the ripe stands beside it"
		elif Reaping.keep(str(e["species"]), tool) < 1.0:
			reap = "Harvest it (some ears shatter: a sickle saves them)"
		var weed := float(e.get("weed", 0.0))
		if float(e.get("g", 0.0)) < 1.0 and Weeds.shows(weed):
			b.acts.append(["E", "Pull the weeds by hand (%d%%)" % roundi(weed * 100.0), true])   # question 2211
		else:
			b.acts.append(["E", reap if float(e.get("g", 0.0)) >= 1.0 else "Still growing (%d%%)" % roundi(100.0 * float(e.get("g", 0.0))), float(e.get("g", 0.0)) >= 1.0])
		var crmb := RmbHints.action(c, t)
		if not crmb.is_empty():
			b.acts.append(crmb)
		b.early = b.result()
		return
	var pg := PackedStringArray()
	var gives := Gathering.plant_gives(e, c.authority.clock.hours)
	if not e.has("left"):
		Reaping.shatter(str(e["species"]), tool, gives)   # ripe ears shatter without a sickle (question 2041)
	for g in gives:
		pg.append("%d %s" % [int(g["count"]), ItemDefs.item_name(g["item"]).to_lower()])
	if bool(pd.get("look_only", false)):
		b.acts.append(["E", "Nothing on it to gather", false])
	elif Gathering.plant_picked(e) and not e.has("left"):
		b.info = "Picked clean: grows back in about %s" % Fires.game_time(Gathering.regrow_left(c.authority, e))
		b.acts.append(["E", "Nothing to gather yet", false])
	elif not e.has("left") and pd.has("gives_stage") and not (PlantGrowth.ready(e, c.authority.clock.hours) and PlantGrowth.fruit_ready(e, c.authority.clock.hours)):
		# a berry bush out of its fruit season, or still young
		b.info = PlantGrowth.too_young_text(e, c.authority.clock.hours) if not PlantGrowth.ready(e, c.authority.clock.hours) else PlantGrowth.unripe_text(e)
		b.acts.append(["E", "No ripe fruit now", false])
	elif Gathering.plant_dug(e) and not e.has("left"):
		var verb := "Cut" if Gathering.dig_action(e) == "cut" else "Dig out"
		if Gathering.can_dig_plant(tool, e):
			b.acts.append(["Hold LMB", "%s %s (%d/%d)" % [verb, ", ".join(pg), int(e.get("dig_work", 0)), Gathering.dig_plant_swings(e, tool)], true])
		else:
			b.acts.append(["Hold LMB", Gathering.dig_hint(e).trim_suffix("."), false])
	elif Reaping.reaps_with(tool) and Reaping.reaps_species(str(e["species"])):
		b.acts.append(["E", "Reap %s with the sickle, and the ripe stands beside it" % ", ".join(pg), true])
	else:
		b.acts.append(["E", "Gather %s by hand" % ", ".join(pg) + (" (some ears shatter: a sickle saves them)" if Reaping.keep(str(e["species"]), tool) < 1.0 and not e.has("left") else ""), true])
	if Uprooting.can_uproot(e) and not (Gathering.plant_dug(e) and not Gathering.plant_picked(e)):
		if Uprooting.wants(e, tool):
			b.acts.append(["Hold LMB", "Pull it up, roots and all (%d/%d)" % [int(e.get("uproot_work", 0)), Uprooting.pulls_needed(e)], true])
		else:
			b.acts.append(["Hold LMB", Uprooting.hint(e).trim_suffix("."), false])
