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
			b.acts.append(["Hold LMB", "Clear the ash: " + cr.trim_suffix("."), false])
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
	b.acts.append(["E", "Take cooked food" if Fires.cooked_count(e) > 0 else ("Take back the last piece" if e["stage"] in ["laid", "out"] and not ((e["lay"] as Array).is_empty() and (e["tinder"] as Dictionary).is_empty()) else "Inspect"), true])


## Right-click with something at a fire. Null when the target isn't a fire.
static func rmb(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if c.entity_type(t) != "fire":
		return null
	var fe := c.entities.get_entity(t["id"])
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
	if Survival.is_food(item):   # playtest finding 19: food aimed at a fire isn't eaten
		return ["RMB", "Aim away from the fire to eat the %s" % name, false]
	return ["RMB", "The %s won't help the fire" % name, false]


## Right-click tinder onto the ground: lay it to start a fire. Null when it isn't tinder.
static func rmb_tinder(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if Fires.is_tinder(item):
		return ["RMB", "Lay the tinder here to start a fire", t.get("kind", "") == "voxel"]
	return null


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
