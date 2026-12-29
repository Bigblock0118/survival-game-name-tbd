class_name LiquidHints
extends RefCounted
## Right-click lines for mending a weir, oiling a tool, whetting a bronze edge (question 3466), salting (question 2012), water paint, scraping and tinting with
## paint, melting fat and filling a lamp with it (Block, 2026-12-18).


static func rmb(c: HintCtx, t: Dictionary, st: Dictionary) -> Array:
	var item: String = st["item"]
	if Weirs.wants_mend(c.authority, item, t):
		var wb := Weirs.aimed(c.authority, t)
		var cond := Weirs.condition(c.world, wb, c.authority.clock.hours)
		return ["RMB", "Mend the weir hurdle with fresh willow rods (%d%% sound)" % roundi(cond * 100.0), cond < float(Weirs.cfg().get("mend_below", 0.9))]
	if WoodFinish.wants_tool(c.authority.inventory(c.pid), st, t):
		return ["RMB", "Rub linseed oil into your %s: it wears slower" % ItemDefs.item_name(WoodFinish.first_unoiled(c.authority.inventory(c.pid))["item"]).to_lower(), true]
	if t.get("kind", "") == "entity" and Liming.wants_paste(item, c.entities.get_entity(t["id"])):
		return ["RMB", "Smear the lime putty on the hide and roll it up (it dehairs in about %s)" % Fires.game_time(float(Liming.cfg()["paste_h"])), true]
	if Pottery.wants_burnish(c.authority, item, t):
		var ge := c.entities.get_entity(t["id"])
		if Pottery.burnish_refusal(ge) == "":
			return ["RMB", "Burnish the leather-hard clay (%d of %d)" % [int(ge.get("burnish_n", 0)), int(Pottery.cfg()["burnish_strokes"])], true]
	if Whetting.wants(c.authority, c.pid, st, t):
		if not Whetting.whettable(st):
			return ["RMB", "Copper is too soft to whet: re-edge it with a hammer", false]
		var worn := Whetting.worn(st)
		return ["RMB", "Whet the %s on the whetstone (%d%% keen)" % [ItemDefs.stack_name(st).to_lower(), roundi(maxf(0.0, Durability.fraction(st)) * 100.0)], worn]
	if FishFrames.wants(c.authority, c.pid, st, t):
		return ["RMB", "Split the fish in your off hand open for drying", true]
	if Salting.wants_rub(c.authority.inventory(c.pid), st, t):
		var sf := Salting.first_unsalted(c.authority.inventory(c.pid))
		var need := Salting.portions_for(sf)
		var result := "it can harden on a rack" if Salting.is_cheese(str(sf["item"])) else "it keeps far longer"
		return ["RMB", "Rub %d salt into your %s: %s" % [need, ItemDefs.item_name(sf["item"]).to_lower(), result], Salting.salt_carried(c.authority.inventory(c.pid)) >= need]
	if Paint.wants_mix(c.authority, c.pid, item, t):
		var makes := str(Paint.water_cfg(item).get("makes", ""))
		if not Paint.paint_cfg(makes).is_empty():
			return ["RMB", "Stir the powder into water: water paint", true]
		if Paint.water_cfg(item).has("verb"):   # bread dough (questions 2213, 2251)
			return ["RMB", "%s: %s" % [str(Paint.water_cfg(item)["verb"]), ItemDefs.item_name(makes).to_lower()], Paint.missing(c.authority, c.pid, item) == ""]
		return ["RMB", "Stir the %s into water: %s" % [ItemDefs.item_name(item).to_lower(), ItemDefs.item_name(makes).to_lower()], true]
	if Paint.wants_scrape(c.authority, item, t):
		return ["RMB", "Scrape the painted mark off", true]
	if Paint.wants_tint(c.authority, item, t):
		return ["RMB", "Rub the paint in: tint it", true]
	if FoodLiquids.wants_lamp(c.authority, st, t):
		return ["RMB", "Pour the %s into the lamp" % Liquids.name_of(st), true]
	if t.get("kind", "") == "entity" and FoodLiquids.wants_melt(c.authority, c.pid, item, c.entities.get_entity(t["id"])):
		return ["RMB", "Melt it into your container as rendered fat", true]
	return []
