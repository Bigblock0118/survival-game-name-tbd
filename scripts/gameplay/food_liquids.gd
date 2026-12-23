class_name FoodLiquids
extends RefCounted
## Broth and rendered fat as liquids (decided by Block, 2026-12-18, question
## 254; first draft). Static helpers, called through GameAuthority.
##
## Broth: meat, fish, bones and fat boiled in a pot or tub of water give some
## of their goodness to the water (`broth_kcal` on the raw item in
## data/items.json). The first one turns the water into the liquid "broth"
## (data/survival.json hydration "liquids"); the stack keeps "broth_kcal", the
## food energy in it, shared out by litres when it is poured (Liquids.transfer)
## or sipped (Liquids.sip_kcal). Boiling it down keeps the energy, so it gets
## richer. Milk waits for kept goats or sheep (question 333).
##
## Rendered fat: tallow or animal fat right-clicked onto a burning fire while
## you carry a container that doesn't leak (empty, or already holding fat)
## melts into it, `melt_l` litres a piece. It can't be drunk. Poured onto a fat
## lamp set down (right-click the lamp with it) it fuels it: `fuel_l` litres
## give the lamp's `fuel_h`.

const BROTH := "broth"
const FAT := "rendered_fat"


static func fat_cfg() -> Dictionary:
	return Liquids.defs().get(FAT, {})


# --- broth ------------------------------------------------------------------------------

## Food energy a raw item gives the water it is boiled in (0 = none).
static func broth_kcal_of(item_id: String) -> float:
	return float(GameData.item(item_id).get("broth_kcal", 0.0))


## `raw_item` has just finished boiling in container stack `st`: its goodness
## goes into the water. Returns true when the liquid became (or stayed) broth.
static func on_boiled(st: Dictionary, raw_item: String) -> bool:
	var per := broth_kcal_of(raw_item)
	if per <= 0.0 or Liquids.amount(st) <= 0.0001:
		return false
	var k := Liquids.kind(st)
	if k != Liquids.WATER and k != BROTH:
		return false
	st["liquid"] = BROTH
	st.erase("unsafe")   # it has boiled
	st["broth_kcal"] = float(st.get("broth_kcal", 0.0)) + per
	return true


# --- rendered fat -----------------------------------------------------------------------

static func melts(item_id: String) -> bool:
	return item_id in (fat_cfg().get("melts", []) as Array)


## A carried container that can take melted fat: it doesn't leak and is empty
## or holds fat with room for another piece. One already holding fat first.
static func melt_vessel(a: GameAuthority, pid: int) -> Dictionary:
	var need := float(fat_cfg().get("melt_l", 0.1))
	var best: Dictionary = {}
	for pair in Inventory.stacks(a.inventory(pid)):
		var st: Dictionary = pair[1]
		if not WaterContainers.holds_water(str(st["item"])) or Sealing.leaks(st) or JarLids.has_lid(st):
			continue
		var k := Liquids.kind(st)
		if k == FAT and Liquids.room(st) >= need - 0.0001:
			return st
		if k == "" and Liquids.room(st) >= need - 0.0001 and best.is_empty():
			best = st
	return best


## Right-clicking `item` onto fire `fire`: melt it into a carried container?
static func wants_melt(a: GameAuthority, pid: int, item: String, fire: Dictionary) -> bool:
	return melts(item) and str(fire.get("stage", "")) in Fires.BURNING and not melt_vessel(a, pid).is_empty()


static func melt(a: GameAuthority, pid: int, id: int, fire: Dictionary, addr: String) -> Dictionary:
	if not a._in_reach(pid, fire["pos"]):
		return a._fail(pid, "Too far away.")
	var st := melt_vessel(a, pid)
	if st.is_empty():
		return a._fail(pid, "Carry an open container that doesn't leak, with room for the melted fat.")
	var piece := Inventory.remove(a.inventory(pid), addr, 1)
	var got := Liquids.add(st, FAT, float(fat_cfg().get("melt_l", 0.1)))
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "You melt the %s over the flames and pour it into the %s (%s of rendered fat in it)." % [
		ItemDefs.item_name(str(piece["item"])).to_lower(), ItemDefs.item_name(str(st["item"])).to_lower(), Units.volume(Liquids.amount(st))])
	return {"ok": true, "action": "melt_fat", "id": id, "added_l": got, "position": fire["pos"]}


## Right-clicking container stack `st` at `target`: pour fat into a lamp?
static func fuel_l_of(kind: String) -> float:
	return float((Liquids.defs().get(kind, {}) as Dictionary).get("fuel_l", 0.0))


static func wants_lamp(a: GameAuthority, st: Dictionary, target: Dictionary) -> bool:
	if fuel_l_of(Liquids.kind(st)) <= 0.0 or target.get("kind", "") != "entity":
		return false
	var e := a.entities.get_entity(int(target["id"]))
	return e.get("type", "") == Lights.PLACED and Lights.is_lamp(str(e["stack"]["item"]))


static func fill_lamp(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	var ps: Dictionary = e["stack"]
	var c := Lights.cfg(str(ps["item"]))
	var left := Lights.hours_left(a, ps)
	var per_l := float(c["fuel_h"]) / maxf(0.001, fuel_l_of(Liquids.kind(st)))
	var fuel_name := Liquids.name_of(st)
	var want_l := (float(c["fuel_max_h"]) - left) / per_l
	if want_l <= 0.001:
		return a._fail(pid, "The lamp is full (%s of light)." % Fires.game_time(left))
	var poured := minf(want_l, Liquids.amount(st))
	st["water_l"] = Liquids.amount(st) - poured
	if Liquids.amount(st) <= 0.0001:
		Liquids.empty(st)
	a.inventory_changed.emit(pid)
	ps["burn_h"] = left + poured * per_l
	if bool(ps.get("lit", false)):
		ps["lit_at"] = a.clock.hours
	a.entities.changed(id)
	a.feedback.emit(pid, "You pour %s of %s into the lamp's bowl: %s of light." % [Units.volume(poured), fuel_name, Fires.game_time(float(ps["burn_h"]))])
	return {"ok": true, "action": "fill_lamp", "id": id, "left_h": float(ps["burn_h"])}
