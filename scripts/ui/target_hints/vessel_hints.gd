class_name VesselHints
extends RefCounted
## Target box lines for tubs (hot-stone boiling), and the right-click lines for
## tubs and for water containers: pour, draw, fill, drink, set in the stream.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var tool := c.tool
	b.title = ItemDefs.item_name(e["stack"]["item"])
	b.info = HotStones.describe(e).trim_prefix(b.title + ": ")
	if HotStones.can_tong(tool):
		var hs := HotStones.held_stone(Inventory.held(c.authority.inventory(c.pid)))
		if not hs.is_empty():
			b.acts.append(["Hold LMB", "Drop the stone in" + ("" if HotStones.stone_hot(c.authority, hs) else " (it has gone cold)"), true])
		elif not (e["stones"] as Array).is_empty():
			b.acts.append(["Hold LMB", "Lift out a spent stone", true])
	else:
		b.acts.append(["Hold LMB", "Move hot stones into it with tongs", false])
	var sj := SoakingJars.describe(e)
	if sj != "":
		b.info += "  " + sj
	if SoakingJars.lidded(e):
		b.acts.append(["E", "Lift the lid off", true])
		return
	if not SoakingJars.tanning(e).is_empty():
		b.acts.append(["E", "Lift a hide out of the tan liquor", true])
		return
	var lm := Liming.describe(e)
	if lm != "":
		b.info += "  " + lm
		b.acts.append(["E", "Lift a hide out of the limewater", true])
		return
	var vfood: Array = e["food"]
	var ready := vfood.filter(func(f): return bool(f.get("boiled", false))).size()
	if ready > 0:
		b.acts.append(["E", "Take the boiled food (%d)" % ready, true])
	elif vfood.is_empty() and (e["stones"] as Array).is_empty():
		b.acts.append(["E", "Pick it up", true])
	else:
		b.acts.append(["E", "Inspect", true])


## Right-click onto a tub. Null when the target isn't a tub.
static func rmb_tub(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if c.entity_type(t) == "vessel":
		var jar: Dictionary = c.entities.get_entity(t["id"])
		if SoakingJars.lidded(jar):
			return ["RMB", SoakingJars.refuse_lidded(jar), false]
		if SoakingJars.is_jar(jar) and Pottery.closes(item, str(jar["stack"]["item"])):
			return ["RMB", "Put the lid on the soaking jar", true]
		if item == "meadowsweet_tops" and BerryMead.brewing(c.authority, jar["stack"]):
			return ["RMB", "Stir meadowsweet into the fermenting mead", int(st["count"]) >= int(BerryMead.cfg()["tops_per_vessel"])]
		if SoakingJars.wants_bark(item, jar):
			var bneed := SoakingJars.bark_needed(jar)
			return ["RMB", "%s %d %s into the water: tan liquor for hides" % ["Break" if item == str(SoakingJars.cfg()["bark"]) else "Stir", bneed, name], Inventory.count_item(c.authority.inventory(c.pid), item) >= bneed]
		if SoakingJars.wants_soak(item, jar):
			return ["RMB", "Soak the %s in the tan liquor to tan it" % name, SoakingJars.room(jar) > 0]
		if WaterContainers.holds_water(item):
			var vs: Dictionary = c.entities.get_entity(t["id"])["stack"]
			var vn := ItemDefs.item_name(vs["item"]).to_lower()
			if BerryMead.wants(st, vs) and not Input.is_key_pressed(KEY_SHIFT):
				return ["RMB", "Stir the honey into the %s (it ferments into berry mead)" % vn, Liquids.amount(st) >= BerryMead.honey_needed(vs) - 0.0001]
			if Input.is_key_pressed(KEY_SHIFT) or Liquids.amount(st) <= 0.0001 or Liquids.room(vs) <= 0.0001:
				return ["RMB", "Draw from the %s into the %s" % [vn, name], Liquids.amount(vs) > 0.0001 and Liquids.room(st) > 0.0001]
			return ["RMB", "Pour the %s into the %s (Shift: draw from it)" % [name, vn], true]
		var ve: Dictionary = c.entities.get_entity(t["id"])
		if Liming.wants_stir(item, ve):
			var need := Liming.putty_needed(ve)
			return ["RMB", "Stir %d lime putty into the water: limewater for hides" % need, Inventory.count_item(c.authority.inventory(c.pid), Liming.PUTTY) >= need]
		if Liming.wants_soak(item, ve):
			return ["RMB", "Soak the %s in the limewater to loosen its hair" % name, Liming.room(ve) > 0]
		var curds = DairyHints.rmb_strain(c, t, item, name)
		if curds != null:
			return curds
		if Juicing.wants(item, ve):
			var why := Juicing.refuse(c.authority, c.pid, item, ve)
			if why != "":
				return ["RMB", why, false]
			var through := ItemDefs.item_name(Juicing.strainer(c.authority.inventory(c.pid))).to_lower()
			return ["RMB", "Squeeze the %s through your %s into the %s" % [name, through, ItemDefs.item_name(ve["stack"]["item"]).to_lower()], true]
		if Dyes.wants(item, ve):
			var dwhy := Dyes.refuse(st, ve)
			if dwhy != "":
				return ["RMB", dwhy, false]
			return ["RMB", "Dip the %s in the %s to dye it" % [name, Liquids.name_of(ve["stack"])], true]
		if Boiling.boils(item):
			if Liquids.kind(ve["stack"]) == "spoiled_broth":
				return ["RMB", "Broth gone off: empty it before adding food", false]
			return ["RMB", "Put the %s in the tub to boil" % name, true]
		return []
	return null


## Right-click with a water container (fill, drink, set down). Null when the held item holds no water.
static func rmb_container(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if WaterContainers.holds_water(item):
		if HotStones.is_vessel_item(item) and t.get("kind", "") == "voxel":
			return ["RMB", "Set the %s down here (%s)" % [name, WaterContainers.level_text(st)], true]
		if t.get("kind", "") == "water":
			if HotStones.is_vessel_item(item) and WaterContainers.water_l(st) >= WaterContainers.capacity(item) - 0.001:
				return ["RMB", "Set the %s in the stream (for leaching acorns)" % name, true]
			return ["RMB", "Fill the %s" % name, WaterContainers.water_l(st) < WaterContainers.capacity(item) - 0.0001]
		if WaterContainers.water_l(st) > 0.0001:
			return ["RMB", "Drink from the %s (%s left)" % [name, Units.volume(WaterContainers.water_l(st))], true]
		return ["RMB", "The %s is empty: fill it at water" % name, false]
	return null
