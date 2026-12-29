class_name RightClick
extends RefCounted
## Which right-clicks the player sends to GameAuthority.request_place, and
## which it answers itself (throwing, or the "select something
## usable" hint). The authority's request_place decides what really happens;
## this only keeps the player from swallowing a right-click the authority
## would have used.
##
## Playtest fix (Block's M6 notes, "storage containers are not placeable"):
## the player used to send only blocks, materials with recipes and a short
## list of fire items, so baskets, boxes, the raised cache, mortars, hives,
## drying racks, pit liners, carried embers and pitch never reached the
## authority, and a tool or other item right-clicked onto placed storage was
## refused. Food right-clicked onto storage, a rack, a mortar or a tub was
## eaten instead of put in.
##
## Eating isn't a click any more: right click held for a moment eats
## (EatHold; Block, 2026-12-28), and a tap goes through here like anything else.

## Placed things that take what is right-clicked onto them (fed to a fire,
## stacked on a woodpile, put into storage, hung on a rack, ground in a
## mortar, boiled in a tub).
## Registered systems say so themselves ("takes" in Systems).
const TAKES := ["fire", "woodpile", "storage", "rack", "mortar", "vessel"]


## The type of the entity aimed at, or "".
static func target_type(a: GameAuthority, target: Dictionary) -> String:
	if target.get("kind", "") != "entity":
		return ""
	return str(a.entities.get_entity(int(target["id"])).get("type", ""))


## True when a right click takes the aimed thing up instead of using the held
## item: it is lying on the ground (an item or a pile), Shift is not held, and
## what is in hand has no work to do on it. Shift+right click keeps the old
## right click (laying, placing, throwing). Block, 2026-12-26: "right click
## should be the pickup item key bind", "shift right click would be the place
## to craft option".
static func picks_up(a: GameAuthority, target: Dictionary, shift: bool, pid := 1, st: Variant = null) -> bool:
	return not shift and target_type(a, target) == "item" and not works_on(a, pid, st, target)


## True when the held stack does something to the very thing lying there: the
## stone burnishes a leather-hard pot, lime putty goes on a hide, paint tints
## a tool, ears are spread on a hide to thresh. That comes before picking it
## up (Block, 2026-12-28); E still picks it up.
static func works_on(a: GameAuthority, _pid: int, st: Variant, target: Dictionary) -> bool:
	if st == null or target_type(a, target) != "item":
		return false
	var item := str(st["item"])
	var e := a.entities.get_entity(int(target["id"]))
	if Pottery.wants_burnish(a, item, target):
		return Pottery.burnish_refusal(e) == ""
	if Paint.wants_tint(a, item, target):
		return str(e.get("tint", "")) != str(Paint.paint_cfg(item).get("name", "red"))
	return Liming.wants_paste(item, e) or Pounding.wants_floor(a, item, target)


## True when a right click lifts the aimed metal off the anvil or out of the
## coals (Smithing), unless a piece is in hand already.
static func lifts_work(a: GameAuthority, pid: int, target: Dictionary) -> bool:
	if target.get("kind", "") != "entity" or not Smithing.lifts(a.entities.get_entity(int(target["id"]))):
		return false
	var held = Inventory.held(a.inventory(pid))
	return held == null or not Smithing.is_piece(str(held["item"]))


## True when the aimed entity takes items right-clicked onto it.
static func target_takes(a: GameAuthority, target: Dictionary) -> bool:
	var t := target_type(a, target)
	return t in TAKES or Systems.flag(t, "takes")


## Shift+right click with craft stock in hand: it is laid down to craft with
## (Workpieces.lays), not built as a beam run and not thrown. A thrown weapon
## only where it can lie, since Shift is also the sprint key.
static func lays(a: GameAuthority, st: Variant, target: Dictionary, shift: bool) -> bool:
	if not shift or target_takes(a, target) or not Workpieces.lays(st, target.merged({"lay": true}, true)):
		return false
	return not (Hunting.can_throw(str(st["item"])) or Hunting.can_shoot(str(st["item"]))) or not Workpieces.surface_at(a, target).has("error")


## Does a right click with a beam or pole in hand start or end a run? Not
## with Shift, and not onto something that takes it (a store, a woodpile, a
## fire) unless a start is set.
static func runs(a: GameAuthority, st: Dictionary, target: Dictionary, shift: bool, started: bool) -> bool:
	return Beams.is_run_item(str(st["item"])) and not lays(a, st, target, shift) and (started or not target_takes(a, target))


## True when the authority has something to do with `item` right-clicked at
## `target` (it may still refuse, with feedback saying why).
static func sends(a: GameAuthority, pid: int, item: String, target: Dictionary) -> bool:
	if target_takes(a, target) or BuildSites.starts(a, pid, item, target) or BuildSites.wants(a, item, target):
		return true
	if Storage.is_placeable(item) or Storage.wants_pit(a, pid, item, target):
		return true
	if Husbandry.wants_milk(a, item, target) or Leading.wants(a, item, target):
		return true
	if Mortars.is_mortar_item(item) or Bees.is_hive_item(item) or DryingRacks.is_rack_item(item) or HotStones.is_pit_liner(item):
		return true
	if Embers.is_ember(item) or Traps.is_trap_item(item):
		return true
	if Smithing.is_piece(item):
		return true
	if Panning.wants(item, target) or Systems.is_kit(item) or Systems.wants_place_on(a, item, target):
		return true
	if Farming.wants(a, item, target):
		return true
	if Paint.wants(a, item, target) or Paint.wants_tint(a, item, target) or Paint.wants_mix(a, pid, item, target) or Paint.wants_scrape(a, item, target):
		return true
	if SapTaps.wants(a, item, target):
		return true
	if Pottery.wants_burnish(a, item, target) or Pottery.wants_close(a, pid, item, target):
		return true
	if Weirs.wants_mend(a, item, target) or WallFinishes.wants(a, item, target):
		return true
	if WoodFinish.wants(a, pid, Inventory.get_slot(a.inventory(pid), Inventory.selected_addr(a.inventory(pid))), target):
		return true
	if Salting.wants(a, pid, Inventory.get_slot(a.inventory(pid), Inventory.selected_addr(a.inventory(pid))), target):
		return true
	if Whetting.wants(a, pid, Inventory.get_slot(a.inventory(pid), Inventory.selected_addr(a.inventory(pid))), target):
		return true   # a bronze edge on the whetstone in the off hand (question 3466)
	if FishFrames.wants(a, pid, Inventory.get_slot(a.inventory(pid), Inventory.selected_addr(a.inventory(pid))), target):
		return true   # a raw fish in the off hand split with a blade (FishFrames)
	if Hollowing.wants(a, item, target) or Haulers.wants_lash(a, pid, item, target) or BeeNests.wants_open(a, item, target):
		return true
	if Rafts.wants(a, item, target) or HideBoats.wants(a, item, target):
		return true   # lashing a raft, greasing a hide boat (Kyle, 2026-12-24)
	if Sealing.is_pitch(item) and Sealing.wants(a, pid, target):
		return true
	if Smokehouses.wants_hang(a, item, target) or Lights.wants(a, item, target) or Clothing.wants_treat(a.inventory(pid), item, target):
		return true
	if Mending.wants(a.inventory(pid), item, target):
		return true
	if Lights.is_torch(item) and FireSpread.wants_torch(a, Inventory.get_slot(a.inventory(pid), Inventory.selected_addr(a.inventory(pid))), target):
		return true
	if item == "honeycomb" and Bees.wants_mead(a, pid, target):
		return true
	if target_type(a, target) == "trap" and (Traps.is_lure(item) or Traps.wants_bait(a, item, target)):
		return true
	if target_type(a, target) == "beehive" and item == "beeswax":
		return true
	if Husbandry.is_live_item(item) or Husbandry.wants_feed(a, item, target):
		return true
	return Fires.is_tinder(item) or Woodpiles.starts_pile(item) or WaterContainers.holds_water(item) or ItemDefs.placeable(item) \
		or Roofs.is_cover_item(item) or not GameData.recipes_for_input(item).is_empty()


## True when nothing here takes the food or healing remedy (Remedies) in hand:
## a tap has nothing to put it in, onto or into (storage, a fire or rack, a
## mortar or tub, a light or fur treatment, mead), so eating is what is left.
static func eats(a: GameAuthority, pid: int, item: String, target: Dictionary) -> bool:
	if Remedies.is_remedy(item) and not Survival.is_food(item):
		return not target_takes(a, target) and Remedies.wants(a.vitals(pid), item)   # used like food
	if not Survival.is_food(item) or target_takes(a, target):
		return false
	if Lights.wants(a, item, target) or Clothing.wants_treat(a.inventory(pid), item, target) or Farming.wants(a, item, target):
		return false
	if Paint.wants(a, item, target):
		return false   # berry pulp smeared on a block face paints it
	if Husbandry.wants_feed(a, item, target) or Traps.wants_bait(a, item, target):
		return false
	return not (item == "honeycomb" and Bees.wants_mead(a, pid, target))
