class_name Boiling
extends RefCounted
## Bark pot boiling (Milestone 4, decided by Block), the rules side. Fires
## forwards here; changes go through the authority it is given.
##
## A filled water container right-clicked onto a fire that isn't burning
## becomes the fire's pot: e["pot"] = {"stack": the container stack (its
## water_l is the water in the pot), "heat_h": game hours of heating toward
## the boil, "food": [{"item", "done_h", ["boiled"]}]}. It heats only on
## embers (coals, not open flame). If the fire flares up under it, or it
## boils dry, the bark burns: the pot and what's in it are lost. Numbers in
## data/fire.json (_boil_about).


static func cfg() -> Dictionary:
	return GameData.fire_cfg()


static func has_pot(e: Dictionary) -> bool:
	return not (e.get("pot", {}) as Dictionary).is_empty()


static func boils(item_id: String) -> bool:
	return GameData.item(item_id).has("boils_into")


## Game minutes of boiling an item needs (items.json boil_minutes, else
## fire.json): leaching acorns takes longer than cooking.
static func boil_minutes(item_id: String) -> float:
	return float(GameData.item(item_id).get("boil_minutes", cfg()["boil_minutes"]))


static func water(e: Dictionary) -> float:
	return WaterContainers.water_l(e["pot"]["stack"])


static func heat_needed_h(e: Dictionary) -> float:
	return float(cfg()["heat_minutes_per_l"]) / 60.0 * maxf(0.1, water(e)) * Pottery.lid_mult(e["pot"], "heat_mult")


## Litres an hour boiling away from the pot (less under a lid, Q244).
static func boil_off(e: Dictionary) -> float:
	# A wide, shallow vessel (the salt pan, question 4951) boils off faster.
	var wide := float(GameData.item(str(e["pot"]["stack"].get("item", ""))).get("boil_off_mult", 1.0))
	return float(cfg()["boil_off_l_per_hour"]) * Pottery.lid_mult(e["pot"], "boil_off_mult") * wide


static func boiling(e: Dictionary) -> bool:
	return has_pot(e) and float(e["pot"]["heat_h"]) >= heat_needed_h(e) - 0.00001


static func max_portions(e: Dictionary) -> int:
	return maxi(1, floori(float(cfg()["portions_per_l"]) * WaterContainers.capacity(e["pot"]["stack"]["item"]) + 0.0001))


## Right-click a filled container onto a fire: set it on as a pot.
static func set_pot(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "")
	if has_pot(e):
		return a._fail(pid, "There's already a pot on it.")
	if e["stage"] in Fires.BURNING and not fireproof(st):
		return a._fail(pid, "Bark burns in an open flame: set it on the embers once the fire has burned down.")
	if WaterContainers.water_l(st) <= 0.0001:
		return a._fail(pid, "Fill it with water first." if fireproof(st) else "Fill it with water first: an empty bark pot would burn.")
	var piece := Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	e["pot"] = {"stack": piece, "heat_h": 0.0, "food": []}
	a.entities.changed(id)
	var when := "  It will heat once the fire is down to embers." if e["stage"] != "embers" else ""
	if fireproof(piece):
		when = "" if e["stage"] in ["kindling", "fuel", "embers"] else "  It will heat once the fire is lit."
	a.feedback.emit(pid, "You set the %s on the coals (%s of %s). Add raw food to boil it.%s" % [
		ItemDefs.item_name(piece["item"]).to_lower(), Units.volume(WaterContainers.water_l(piece)), Liquids.name_of(piece), when])
	return {"ok": true, "action": "pot", "id": id, "position": e["pos"]}


## Right-click raw food onto a fire with a pot: into the pot.
static func add_food(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	var item: String = st["item"]
	var pot: Dictionary = e["pot"]
	if Liquids.kind(pot["stack"]) == "spoiled_broth":
		return a._fail(pid, "The broth has gone off: empty the pot before adding food.")
	if (pot["food"] as Array).size() >= max_portions(e):
		return a._fail(pid, "The pot is full (%d portions)." % max_portions(e))
	(pot["food"] as Array).append(Spoilage.cook_entry(item, st))
	Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You put the %s in the pot (about %d game minutes once it boils)." % [
		ItemDefs.item_name(item).to_lower(), roundi(boil_minutes(item))])
	return {"ok": true, "action": "boil", "id": id, "position": e["pos"]}


## E on a fire with a pot: boiled food first, then the pot itself once it
## holds no food. Returns {} when there is nothing to take from the pot.
static func take(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not has_pot(e):
		return {}
	var why := Stews.take_refusal(e)
	if why != "":
		return a._fail(pid, why)
	var food: Array = e["pot"]["food"]
	var stew := not food.is_empty() and Stews.is_stew(food[0])
	why = Stews.bowl_refusal(a, pid, food)   # each stew portion carried needs a bowl (question 2004)
	if why != "":
		return a._fail(pid, why)
	var got := 0
	var left_item := ""
	for i in range(food.size() - 1, -1, -1):
		if not bool(food[i].get("boiled", false)):
			continue
		if Stews.give(a, pid, food[i]) > 0:
			food.remove_at(i)
			got += 1
		else:
			left_item = str(food[i]["item"])
	if got > 0:
		a.entities.changed(id)
		if stew:
			var left := Boiling.boiled_count(e)
			a.feedback.emit(pid, "You ladle %d portion%s of stew into your bowl%s.%s" % [got, "" if got == 1 else "s", "" if got == 1 else "s",
				"" if left == 0 else "  %d more %s in the pot: bring another bowl for each." % [left, "is" if left == 1 else "are"]])
		else:
			a.feedback.emit(pid, "You take %d boiled portion%s out of the pot.%s" % [got, "" if got == 1 else "s", "" if left_item == "" else " No room for the rest: it stays in the pot."])
		return {"ok": true, "action": "take_stew" if stew else "take_boiled", "count": got}
	if left_item != "":
		return a._fail(pid, a._room_for(pid, left_item) + " It stays in the pot.")
	if not food.is_empty():
		return {}
	var st: Dictionary = e["pot"]["stack"]
	if e["pot"].has("lid"):
		var lid: Dictionary = e["pot"]["lid"]
		if a.give_stack(pid, lid.duplicate(true)) == 0:
			return a._fail(pid, a._room_for(pid, lid["item"]))
		e["pot"].erase("lid")
		a.entities.changed(id)
		return {"ok": true, "action": "take_lid"}
	if a.give_stack(pid, st.duplicate(true)) == 0:
		return a._fail(pid, a._room_for(pid, st["item"]))
	e.erase("pot")
	a.entities.changed(id)
	return {"ok": true, "action": "take_pot"}


## Advance the pot by dt game hours on fire e. Returns event texts.
static func step(e: Dictionary, dt: float) -> Array:
	var out := []
	if not has_pot(e):
		return out
	var pot: Dictionary = e["pot"]
	var nm := ItemDefs.item_name(pot["stack"]["item"]).to_lower()
	if fireproof(pot["stack"]):
		return _step_fired(e, dt)
	if e["stage"] in Fires.BURNING:
		e.erase("pot")
		out.append("The fire flared up under the %s: the bark caught and burned%s." % [nm, ", with the food in it" if not (pot["food"] as Array).is_empty() else ""])
		return out
	if e["stage"] != "embers":
		return out
	if WaterContainers.water_l(pot["stack"]) <= 0.0001:
		return out   # sap boiled down to syrup: the empty pot just sits (SapTaps)
	if not boiling(e):
		pot["heat_h"] = float(pot["heat_h"]) + dt
		if boiling(e):
			UnsafeWater.on_boil(pot["stack"])
			out.append("The pot is boiling.")
		return out
	var st: Dictionary = pot["stack"]
	if SapTaps.holds_sap(st):
		SapTaps.boil_down(st, boil_off(e) * dt, pot["food"], out)
		return out
	st["water_l"] = maxf(0.0, WaterContainers.water_l(st) - boil_off(e) * dt)
	if WaterContainers.water_l(st) <= 0.0001:
		e.erase("pot")
		out.append("The %s boiled dry and burned through%s." % [nm, ": the food in it is lost" if not (pot["food"] as Array).is_empty() else ""])
		return out
	for f in pot["food"]:
		if bool(f.get("boiled", false)):
			continue
		f["done_h"] = float(f["done_h"]) + dt
		if float(f["done_h"]) * 60.0 >= boil_minutes(f["item"]):
			f["boiled"] = true
			FoodLiquids.on_boiled(st, str(f["item"]))   # broth (Block, question 254)
			f["raw"] = f["item"]   # what went in (Stews counts kinds, thickeners)
			f["item"] = GameData.item(f["item"])["boils_into"]
			Spoilage.on_cooked(f, true)
			out.append("The %s is boiled: press E on the fire to take it out." % ItemDefs.item_name(f["item"]).to_lower())
	out.append_array(Stews.settle(pot))   # foods boiled together become a stew (question 330)
	return out


## A fired clay pot (item "fireproof"): it stands open flame, heats on flames
## (flame_heat_mult faster) as well as on embers, and boiling dry only loses
## the food in it (Pottery, 2026-12-17).
static func fireproof(st: Dictionary) -> bool:
	return bool(GameData.item(str(st.get("item", ""))).get("fireproof", false))


static func _heats(e: Dictionary) -> float:
	if e["stage"] in ["kindling", "fuel"]:
		return float(cfg().get("flame_heat_mult", 1.5))
	return 1.0 if e["stage"] == "embers" else 0.0


static func _step_fired(e: Dictionary, dt: float) -> Array:
	var out := []
	var pot: Dictionary = e["pot"]
	var st: Dictionary = pot["stack"]
	if e["stage"] in ["kindling", "fuel"] and FirePots.wear(st, dt):
		# Worn out by the flames (Block, question 633: fireclay lasts longer).
		e.erase("pot")
		out.append("The %s cracked in the flames after long use%s. A fireclay pot stands the fire far longer." % [
			ItemDefs.item_name(st["item"]).to_lower(), ", spilling what was in it" if WaterContainers.water_l(st) > 0.0001 or not (pot["food"] as Array).is_empty() else ""])
		return out
	var heat := _heats(e)
	if heat <= 0.0:
		pot["heat_h"] = maxf(0.0, float(pot["heat_h"]) - dt)   # cools off the fire
		return out
	if WaterContainers.water_l(st) <= 0.0001:
		pot["heat_h"] = 0.0
		return out
	if not boiling(e):
		pot["heat_h"] = float(pot["heat_h"]) + heat * dt
		if boiling(e):
			UnsafeWater.on_boil(st)
			out.append("The pot is boiling.")
		return out
	if SapTaps.holds_sap(st):
		SapTaps.boil_down(st, boil_off(e) * heat * dt, pot["food"], out)
		return out
	if Salt.holds_brine(st):
		Salt.boil_down(st, boil_off(e) * heat * dt, pot["food"], out)   # brine leaves salt (question 2011)
		return out
	st["water_l"] = maxf(0.0, WaterContainers.water_l(st) - boil_off(e) * heat * dt)
	if WaterContainers.water_l(st) <= 0.0001:
		Liquids.empty(st)   # forget broth and the like too
		var lost := not (pot["food"] as Array).is_empty()
		pot["food"] = []
		pot["heat_h"] = 0.0
		out.append("The %s boiled dry%s. The pot itself is unharmed." % [ItemDefs.item_name(st["item"]).to_lower(), ": the food in it burned" if lost else ""])
		return out
	for f in pot["food"]:
		if bool(f.get("boiled", false)):
			continue
		f["done_h"] = float(f["done_h"]) + dt
		if float(f["done_h"]) * 60.0 >= boil_minutes(f["item"]):
			f["boiled"] = true
			FoodLiquids.on_boiled(st, str(f["item"]))   # broth (Block, question 254)
			f["raw"] = f["item"]   # what went in (Stews counts kinds, thickeners)
			f["item"] = GameData.item(f["item"])["boils_into"]
			Spoilage.on_cooked(f, true)
			out.append("The %s is boiled: press E on the fire to take it out." % ItemDefs.item_name(f["item"]).to_lower())
	out.append_array(Stews.settle(pot))   # foods boiled together become a stew (question 330)
	return out


static func boiled_count(e: Dictionary) -> int:
	var n := 0
	if has_pot(e):
		for f in e["pot"]["food"]:
			if bool(f.get("boiled", false)):
				n += 1
	return n


## "Bark pot: 0.8 l, boiling. In it: boiled fish (ready), ramps (40%)."
static func describe(e: Dictionary) -> String:
	if not has_pot(e):
		return ""
	var pot: Dictionary = e["pot"]
	var hot: bool = e["stage"] == "embers" or (fireproof(pot["stack"]) and e["stage"] in ["kindling", "fuel"])
	var state := "boiling" if boiling(e) else ("heating, %d%%" % roundi(100.0 * float(pot["heat_h"]) / heat_needed_h(e)) if hot else (
		"cold: light the fire under it" if fireproof(pot["stack"]) else "cold: set on embers to heat"))
	var what := Liquids.name_of(pot["stack"]) if Liquids.kind(pot["stack"]) != "" else "water"
	if Liquids.kind(pot["stack"]) == FoodLiquids.BROTH:
		what += Dairy.tag(pot["stack"])
	var line := "%s%s: %s of %s, %s." % [ItemDefs.item_name(pot["stack"]["item"]) + FirePots.tag(pot["stack"]), " (lidded)" if pot.has("lid") else "", Units.volume(water(e)), what, state]
	var parts := PackedStringArray()
	for f in pot["food"]:
		var fn := (Stews.stack_name(f) if Stews.is_stew(f) else ItemDefs.item_name(f["item"])).to_lower()
		parts.append(fn + (" (ready)" if bool(f.get("boiled", false)) else " (%d%%)" % roundi(100.0 * float(f["done_h"]) * 60.0 / boil_minutes(f["item"]))))
	if not parts.is_empty():
		line += " In it: %s." % ", ".join(parts)
	return line + Stews.hot_note(e)
