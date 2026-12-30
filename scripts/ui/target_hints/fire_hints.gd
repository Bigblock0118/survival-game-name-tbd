class_name FireHints
extends RefCounted
## Target box lines for fires (laying, lighting, hardening, pots, hot stones) and the
## right-click lines for what goes on one.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var tool := c.tool
	var fan := Fires.fan_mult(c.authority, e) if str(e.get("stage", "")) in ["kindling", "fuel"] else 1.0
	var fl := Fires.describe(e, fan)
	b.title = "Fire: " + fl[0].trim_suffix(".")
	var smg := Smudge.describe(e, c.clock.hours)
	if smg != "":
		fl.append(smg)
	b.info = "  ".join(fl.slice(1))
	if Fires.can_clear(tool) and str(e.get("stage", "")) == "embers":
		var br := Fires.bank_refusal(e)   # question 2301: rake the ash over the embers
		b.acts.append(["Hold LMB", "Bank the embers under the ash (keep about %s)" % Fires.game_time(float(Fires.cfg()["bank"]["hours"])) if br == "" else br.trim_suffix("."), br == ""])
	elif Fires.can_clear(tool):
		var cr := Fires.clear_refusal(e)
		if cr != "":
			b.acts.append(["Hold LMB", ("" if cr == FireStations.fill_refusal(e) else "Clear the ash: ") + cr.trim_suffix("."), false])
		elif Fires.ash_kg(e) > 0.0001:
			b.acts.append(["Hold LMB", "Scoop out the ash (%s)" % Units.mass(Fires.ash_kg(e)), true])
		else:
			b.acts.append(["Hold LMB", "Fill in the fire pit", true])
	elif HotStones.can_tong(tool):
		var held := HotStones.held_stone(Inventory.held(c.authority.inventory(c.pid)))
		if not held.is_empty():
			b.acts.append(["Hold LMB", "Put the stone back in the fire to heat", true])
		elif HotStones.hot_count(e) > 0:
			b.acts.append(["Hold LMB", "Lift out a hot stone (%d hot)" % HotStones.hot_count(e), true])
		else:
			b.acts.append(["Hold LMB", "No hot stones in it yet", false])
	elif e["stage"] == "laid":
		var need := Fires.strokes_needed(e, tool, c.tool_q, Survival.craft_mult(c.authority.vitals(c.pid)))
		if need > 0 and Sparks.is_spark(tool):
			var why := Sparks.refusal(c.authority, c.pid, e, tool) if not (e.get("tinder", {}) as Dictionary).is_empty() else "Put tinder on it first"
			need = Sparks.strokes(c.authority, c.pid, tool, need)
			if why == "":
				b.acts.append(["Hold LMB", "Strike sparks: %d strikes (~%.0f s)" % [need, need * Fires.stroke_seconds(tool, c.tool_q)], true])
			else:
				b.acts.append(["Hold LMB", why, false])
		elif need > 0:
			b.acts.append(["Hold LMB", "Drill an ember: %d strokes (~%.0f s)" % [need, need * Fires.stroke_seconds(tool, c.tool_q)], true])
		else:
			b.acts.append(["Hold LMB", "Light it: needs a fire drill, bow drill or pyrite", false])
		if need > 0 and Weather.falls_on_fire(c.authority, e):
			b.info += "  Rain is falling on it: lit here, it goes out before the wood catches (light it under a roof, or in a sealed kiln)."   # question 4310
	elif Fires.can_ignite(tool) and e["stage"] == "out":
		# Nothing laid yet: say what lighting needs first (question 4310, a
		# kiln Block couldn't light).
		var where := " in the firebox" if Kiln.built(e) else ""
		var then := ", then sticks" if (e["lay"] as Array).is_empty() else ""
		b.acts.append(["Hold LMB", "Light it: lay tinder%s first (right-click a tinder bundle)%s" % [where, then], false])
	if Bloomery.rakes_ore(e):
		b.acts.append(["E", "Rake the ore back out (%d)" % Bloomery.charge(e).size(), true])
		return
	if Bloomery.blooms(e) > 0 and not Bloomery.is_open(e):
		var bhot := float(Bloomery.of(e).get("t", 0.0)) >= float(Bloomery.cfg()["lift_c"])
		var tongs := not bhot or Smelting.pour_tongs(c.authority.inventory(c.pid)) != ""
		b.acts.append(["E", "Break the front open and pull the bloom out" if tongs else "Pull the bloom: carry tongs while it glows", tongs])   # the bloomery (question 98704)
		return
	if OreRoasting.done_count(e) > 0:
		b.acts.append(["E", "Rake the roasted ore out", true])   # question 98703
	if not Kiln.chamber(e).is_empty():
		var last: Dictionary = Kiln.chamber(e)[Kiln.chamber(e).size() - 1]
		var fired := str(last.get("fired", ""))
		b.acts.append(["E", "Take the quicklime out" if fired == "lime" else ("Take a fired pot out" if fired != "" else "Take the last piece back out"), true])
	var ovl := OvenHints.e_line(e)
	if not ovl.is_empty():
		b.acts.append(ovl)   # bread in the clay oven (question 2213)
	if not FireHardening.list(e).is_empty():
		var hx: Dictionary = FireHardening.list(e)[FireHardening.list(e).size() - 1]
		b.acts.append(["E", {"hardened": "Take the hardened stick off", "charred": "Take the charring stick off"}.get(
			FireHardening.state_of(float(hx["h"])), "Take the stick off (not done yet)"), true])
	elif Boiling.boiled_count(e) > 0 and Stews.is_stew(e["pot"]["food"][0]):
		var bw := Stews.bowl_refusal(c.authority, c.pid, e["pot"]["food"])   # question 2004
		b.acts.append(["E", "Ladle the stew into your bowls" if bw == "" else "Ladle the stew: carry a bowl for each portion", bw == ""])
	elif Boiling.boiled_count(e) > 0:
		b.acts.append(["E", "Take the boiled food out of the pot", true])
	elif Boiling.has_pot(e) and (e["pot"]["food"] as Array).is_empty():
		b.acts.append(["E", "Take the pot off", true])
	var cru := Smelting.crucible_of(e)
	if not cru.is_empty() and Kiln.chamber(e).is_empty():
		# E on a fire with a crucible lifts it out once cool (Interactions asks
		# Smelting first; the second Stone Age playtest, 2026-12-24: it said "Inspect").
		var cool := float(cru["t"]) < float(Smelting.cfg()["lift_c"])
		b.acts.append(["E", "Lift the crucible out" if cool else "Inspect (the crucible lifts out once it cools)", true])
		return
	if CampWelcome.seat_fire(e):
		var why := CampWelcome.sit_refusal(c.authority, c.pid, e)   # a place at a camp's fire
		b.acts.append(["E", "Get up" if CampWelcome.seated(c.authority, c.pid) else ("Sit down by their fire" if why == "" else why), why == ""])
		return
	b.acts.append(["E", "Take cooked food" if Fires.cooked_count(e) > 0 else ("Take back the last piece" if e["stage"] in ["laid", "out"] and not ((e["lay"] as Array).is_empty() and (e["tinder"] as Dictionary).is_empty()) else "Inspect"), true])


## Right-click with something at a fire. Null when the target isn't a fire.
static func rmb(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if c.entity_type(t) != "fire":
		return null
	var fe := c.entities.get_entity(t["id"])
	var bl := _bloomery_rmb(c, fe, st, item, name)
	if not bl.is_empty():
		return bl   # the bloomery and ore roasting (Block, 2026-12-27)
	if Smithing.wants_fire(st, fe):
		var lit := str(fe.get("stage", "")) in Fires.WORKING
		return ["RMB", "Lay the %s in the coals to heat" % (Smithing.held_name(st) if Smithing.is_piece(item) else ItemDefs.stack_name(st).to_lower()) if lit else "The fire is out: light it to heat metal in it", lit]
	var fg := _forge_rmb(c, fe, item)
	if not fg.is_empty():
		return fg   # the forge hearth (question 99801)
	var kl := _kiln_rmb(c, fe, st, item, name)
	if not kl.is_empty():
		return kl
	var ov := OvenHints.rmb(c, fe, item, name)
	if not ov.is_empty():
		return ov   # the clay oven (question 2213)
	if MeltControl.wants_skim(item, fe):
		return ["RMB", "Skim the dross off the molten %s with the %s" % [Smelting.metal_word(Smelting.crucible_of(fe)), name], true]   # question 4411
	var curds = DairyHints.rmb_strain(c, t, item, name)
	if curds != null:
		return curds
	var wk := _work_rmb(c, fe, st, item, name)
	if not wk.is_empty():
		return wk   # what the right-click itself hands on before the fire (PlaceUses.route, Fires.add)
	if FireHardening.hardenable(item):
		if FireHardening.is_hardened(st):
			return ["RMB", "Its point is already fire-hardened", false]
		if fe["stage"] != "embers":
			return ["RMB", "Fire-harden the point once the fire is down to embers", false]
		return ["RMB", "Lay the point in the embers to fire-harden it", FireHardening.list(fe).size() < int(GameData.fire_cfg()["max_hardening"])]
	if HeatTreating.would_bury(fe, item):
		var broom := HeatTreating.buried(fe).size() < int(HeatTreating.cfg()["max_buried"])
		return ["RMB", "Bury the %s under the pit to heat-treat it" % name if broom else "No room to bury more stones here", broom]
	if HotStones.is_stone(item):
		var room := (fe.get("stones", []) as Array).size() < int(GameData.fire_cfg()["max_stones"])
		return ["RMB", "Lay the %s in the fire to heat (%d%% chance it cracks)" % [name, roundi(100.0 * HotStones.crack_chance(st))] if room
			else "No room for more stones in the fire", room]
	if Salt.wants_pour(fe, st):
		return ["RMB", "Pour the brine into the pot to boil down for salt", Liquids.room(fe["pot"]["stack"]) > 0.0001]
	if WaterContainers.holds_water(item):
		if Boiling.has_pot(fe):
			return ["RMB", "There's already a pot on it", false]
		if fe["stage"] in Fires.BURNING:
			return ["RMB", "Set it on as a pot once the fire is down to embers", false]
		return ["RMB", "Set the %s on as a pot" % name, WaterContainers.water_l(st) > 0.0001]
	if Boiling.has_pot(fe) and Boiling.boils(item):
		if Liquids.kind(fe["pot"]["stack"]) == "spoiled_broth":
			return ["RMB", "Broth gone off: empty it before adding food", false]
		return ["RMB", "Put the %s in the pot to boil" % name, true]
	if GameData.item(item).has("cooks_into"):
		return ["RMB", "Put the %s on to cook" % name, true]
	if Fires.is_tinder(item):
		return ["RMB", "Lay the tinder", true]
	var more := " (Shift: the whole stack)" if int(st.get("count", 1)) > 1 else ""   # question 2303
	match Fires.piece_kind(item):
		"kindling":
			return ["RMB", "Add the %s as kindling%s" % [name, more], true]
		"fuel":
			return ["RMB", "Add the %s as fuel%s" % [name, more], true]
	if Pottery.fires(item):
		return ["RMB", Fires.pot_pit_refusal(fe).trim_suffix("."), false]   # 2026-12-24 playtest
	if Survival.is_food(item):   # playtest finding 19: food aimed at a fire isn't eaten
		return ItemHints.eat_row(c, st)
	return ["RMB", "The %s won't help the fire" % name, false]


## Right-click lines for the fire work that `PlaceUses.route` and `Fires.add`
## hand on before the fire itself: putting out a wild fire, fungus tinder,
## the furnaces, smelting, annealing, sap, rendering fat, pit-firing pots and
## a smudge ([] if none). The playtest of 2026-12-24 found the box saying
## "won't help the fire" for a pot, cut grass, copper, tin, bellows and a mould
## that each did their job there.
static func _work_rmb(c: HintCtx, fe: Dictionary, st: Dictionary, item: String, name: String) -> Array:
	if FireSpread.wants_douse(fe, st):
		return ["RMB", "Pour the water on the flames", true]
	if Embers.is_amadou(item):
		return ["RMB", "Catch an ember in the fungus tinder", str(fe.get("stage", "")) in Fires.BURNING or str(fe.get("stage", "")) == "embers"]
	if Embers.is_ember(item):
		var why := Embers.refuse_kindle(fe, "Fungus tinder keeps its ember for laid tinder.")
		return ["RMB", "Light the tinder with the smouldering fungus" if why == "" else why.trim_suffix("."), why == ""]
	if ShaftFurnace.wants(item, fe):
		if ShaftFurnace.is_shaft(item):
			return ["RMB", "Stack the %s on the bowl furnace" % name, Furnace.has_tuyere(fe) and ShaftFurnace.shaft_of(fe).is_empty() and Smelting.crucible_of(fe).is_empty()]
		if (Smelting.cfg()["refuse"] as Dictionary).has(item):
			return ["RMB", str(Smelting.cfg()["refuse"][item]).trim_suffix("."), false]
		return ["RMB", "Into the shaft with the %s" % name, true]
	if Furnace.wants(item, fe):
		if item == "fireclay":
			return ["RMB", "Daub fireclay into the lining's cracks", true]
		if Furnace.is_tuyere(item):
			return ["RMB", "Set the tuyere through the lining", Furnace.lined(fe) and not Furnace.has_tuyere(fe)]
		if FireStations.standing(fe) != "":
			return ["RMB", FireStations.build_refusal(fe).trim_suffix("."), false]
		return ["RMB", "Line the fire pit: a bowl furnace", not Furnace.lined(fe)]
	if Smelting.wants(item, fe, st):
		var cr := Smelting.crucible_of(fe)
		if Smelting.is_bellows(item):
			var lit := str(fe.get("stage", "")) in ["kindling", "fuel", "embers"]
			return ["RMB", "Pump the bellows" if lit else "Pump the bellows once something is burning", lit]
		if Smelting.is_mould(item):
			if cr.is_empty():
				return ["RMB", "Pour into the mould: no crucible in this fire", false]
			if not Smelting.molten(cr):
				return ["RMB", "Pour into the mould once the %s is molten" % Smelting.metal_word(cr), false]
			return ["RMB", "Pour the molten %s into the mould" % Smelting.metal_word(cr), true]
		if Smelting.is_crucible(item):
			if not cr.is_empty():
				return ["RMB", "There's already a crucible in this fire", false]
			return ["RMB", "Bed the %s down in the fire" % name, ShaftFurnace.shaft_of(fe).is_empty()]
		if (Smelting.cfg()["refuse"] as Dictionary).has(item):
			return ["RMB", str(Smelting.cfg()["refuse"][item]).trim_suffix("."), false]
		if ToolDefs.is_tool_item(item):
			return ["RMB", "A finished bronze tool can't go in: use an ingot, bar or sheet", false]
		return ["RMB", "Into the crucible with the %s" % name, true]
	if ColdWork.wants_anneal(item, fe):
		return ["RMB", "Anneal the %s in the fire" % name, str(fe.get("stage", "")) in Fires.BURNING or str(fe.get("stage", "")) == "embers"]
	if SapTaps.wants_pour(fe, st):
		return ["RMB", "Pour the sap into the pot to boil down", true]
	if FoodLiquids.wants_melt(c.authority, c.pid, item, fe):
		return ["RMB", "Melt the %s into your container" % name, true]
	if Pottery.would_set(fe, item):
		return ["RMB", "Set the %s in the pit to fire" % name, true]
	if Pottery.would_pack(fe, item):
		var need := int(Pottery.cfg()["pack_count"])
		var have := Inventory.count_item(c.authority.inventory(c.pid), item)
		return ["RMB", "Pack the %s round the pots" % name if have >= need else "Pack the pots: needs %d %s" % [need, name], have >= need]
	if Pottery.wants_lid(fe, item):
		return ["RMB", "Put the lid on the pot", true]
	if Smudge.wants(fe, st):
		return ["RMB", "Lay the green grass on as a smudge (thick smoke)", true]
	return []


## Right-click tinder onto the ground: lay it to start a fire. Null when it isn't tinder.
static func rmb_tinder(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if Fires.is_tinder(item):
		return ["RMB", "Lay the tinder here to start a fire", t.get("kind", "") == "voxel"]
	return null


## Right-click with an empty hand: a bloomery's tuyere ([] for anything else).
static func rmb_empty(c: HintCtx, t: Dictionary) -> Array:
	if c.entity_type(t) != "fire":
		return []
	var fe := c.entities.get_entity(t["id"])
	if not Bloomery.wants_air(fe):
		return []
	var names: Array = Bloomery.cfg()["air_names"]
	var nxt := str(names[(int(Bloomery.of(fe).get("air", 1)) + 1) % names.size()])
	return ["RMB", "Set the tuyere's mouth %s (now %s)" % [nxt, str(names[int(Bloomery.of(fe).get("air", 1))])], true]


## Right-click lines for building, mending and charging a bloomery, and for
## ore roasting in an open fire ([] if neither).
static func _bloomery_rmb(c: HintCtx, fe: Dictionary, st: Dictionary, item: String, name: String) -> Array:
	if OreRoasting.wants(item, fe):
		var full := OreRoasting.pieces(fe).size() >= int(OreRoasting.cfg()["max"])
		return ["RMB", "The fire has all the ore it can roast" if full else "Lay the %s in the fire to roast" % name, not full]
	if not Bloomery.wants(item, fe):
		return []
	var bc := Bloomery.cfg()
	var why := Bloomery.use_refusal(c.authority, int(fe["id"]), fe, item)
	if why != "":
		return ["RMB", why.trim_suffix("."), false]
	if item == str(bc["clay_item"]):
		if Bloomery.is_open(fe):
			return ["RMB", "Daub the bloomery's front shut with clay", true]
		return ["RMB", "Lay course %d of %d of the bloomery (%d clay)" % [Bloomery.courses(fe) + 1, int(bc["courses"]), int(bc["course_clay"])], true]
	if item == str(bc["tuyere_item"]):
		return ["RMB", "Set the tuyere at the bloomery's foot", true]
	return ["RMB", "Charge the %s into the bloomery's top" % name, true]


## Right-click lines for building a forge hearth ([] if not forge work).
static func _forge_rmb(c: HintCtx, fe: Dictionary, item: String) -> Array:
	if not Forge.wants(item, fe):
		return []
	var why := Forge.use_refusal(c.authority, int(fe["id"]), fe, item)
	if why != "":
		return ["RMB", why.trim_suffix("."), false]
	if item == str(Forge.cfg()["tuyere_item"]):
		return ["RMB", "Set the tuyere through the forge hearth's side", true]
	if Forge.walls_done(fe):
		return ["RMB", "Raise the forge's hood (%d blocks)" % int(Forge.cfg()["hood_blocks"]), true]
	return ["RMB", "Lay course %d of %d of a forge hearth" % [Forge.courses(fe) + 1, int(Forge.cfg()["courses"])], true]


## Right-click lines for building and loading an updraft kiln ([] if not kiln work).
static func _kiln_rmb(c: HintCtx, fe: Dictionary, st: Dictionary, item: String, name: String) -> Array:
	if not Kiln.wants(item, fe):
		return []
	var kc := Kiln.cfg()
	if item == str(kc["brick_item"]):
		var why := Kiln.refusal(c.authority, int(fe["id"]), fe)
		if why != "":
			return ["RMB", why.trim_suffix("."), false]
		if not Kiln.built(fe):
			return ["RMB", "Start an updraft kiln round the pit (%d bricks)" % int(kc["bricks"]), true]
		return ["RMB", "Lay a brick on the kiln (%d of %d)" % [Kiln.bricks(fe) + 1, int(kc["bricks"])], true]
	var hot := str(fe.get("stage", "out")) in Fires.BURNING or str(fe.get("stage", "out")) == "embers"
	if item == str(kc["seal_item"]):
		return ["RMB", "Daub fireclay into the kiln's joints" if not hot else "Let the kiln cool before you daub it", not hot]
	if hot:
		return ["RMB", "Load the chamber when the kiln is cold", false]
	var room := Kiln.chamber(fe).size() < int(kc["chamber_max"])
	if not room:
		return ["RMB", "The kiln's chamber is full", false]
	if Kiln.is_lime(item):
		return ["RMB", "Stack the limestone in the kiln to burn into quicklime", true]
	return ["RMB", "Set the %s in the kiln's chamber to fire" % name, true]
