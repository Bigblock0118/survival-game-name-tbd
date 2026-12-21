class_name PlaceUses
## Where a right-click with a held item goes (GameAuthority.request_place
## forwards here; Q531, code health review, decided by Block 2026-12-18).
## The checks run in order and the first that wants the item and target
## handles it, so a new right-click use is a `X.wants` / `X.use` pair added
## at the right place in this list. `RightClick` decides which right-clicks
## the player sends at all.


static func route(a: GameAuthority, pid: int, addr: String, st: Dictionary, target: Dictionary) -> Dictionary:
	var item: String = st["item"]
	if item == "honeycomb" and Bees.wants_mead(a, pid, target):
		return Bees.start_mead(a, pid, addr)
	if Clothing.wants_treat(a.inventory(pid), item, target):
		return Clothing.treat(a, pid, addr)
	if Sealing.is_pitch(item) and Sealing.wants(a, pid, target):
		return Sealing.seal(a, pid, addr, target)
	if Roofs.wants(a, pid, item, target):
		return Roofs.lay(a, pid, addr, item, target)
	if WallFinishes.wants(a, item, target):
		return WallFinishes.apply(a, pid, addr, item, target)   # daub or chink a wall (Block, 2026-12-20)
	if BeeNests.wants_open(a, item, target):
		return BeeNests.open_nest(a, pid, int(target["id"]), a.entities.get_entity(int(target["id"])), item)   # cut a bee tree's hollow open (Q1041)
	if Hollowing.wants(a, item, target):
		return Hollowing.use(a, pid, addr, target)
	if Haulers.wants_lash(a, pid, item, target):
		return Haulers.lash(a, pid, addr, target)
	if Smokehouses.wants_hang(a, item, target):
		return Smokehouses.hang(a, pid, addr, target)
	if FireSpread.wants_torch(a, st, target):
		return FireSpread.torch(a, pid, addr, target)   # a lit torch sets it alight (Kyle, question 521)
	if Lights.wants(a, item, target):
		return Lights.use(a, pid, addr, target)
	if Farming.wants(a, item, target):
		return Farming.use(a, pid, addr, target)
	if Paint.wants(a, item, target):
		return Paint.apply(a, pid, addr, target)
	if Paint.wants_tint(a, item, target):
		return Paint.tint(a, pid, addr, target)
	if Paint.wants_mix(a, pid, item, target):
		return Paint.mix(a, pid, addr, target)
	if Paint.wants_scrape(a, item, target):
		return Paint.scrape(a, pid, target)
	if Weirs.wants_mend(a, item, target):
		return Weirs.mend(a, pid, addr, target)
	if SapTaps.wants(a, item, target):
		return SapTaps.use(a, pid, addr, target)
	if Pottery.wants_burnish(a, item, target):
		return Pottery.burnish(a, pid, int(target["id"]), a.entities.get_entity(int(target["id"])))
	if Pottery.wants_close(a, pid, item, target):
		return Pottery.close_jar(a, pid, addr, target)
	if FoodLiquids.wants_lamp(a, st, target):
		return FoodLiquids.fill_lamp(a, pid, int(target["id"]), a.entities.get_entity(int(target["id"])), addr)
	if Looms.wants(a, item, target):
		return Looms.warp(a, pid, addr, target)   # spun thread onto a loom
	if Pounding.wants_floor(a, item, target):
		return Pounding.lay_floor(a, pid, addr, target)   # ears spread to thresh (Block, question 1480)
	if target.get("kind", "") == "entity":
		var fe := a.entities.get_entity(int(target["id"]))
		if fe.get("type", "") == DriveTrain.TYPE:
			if DriveTrain.is_belt_item(item):
				return DriveTrain.belt(a, pid, int(target["id"]), fe, addr)   # a rope belt between two pulleys (Q1520)
			if DriveTrain.is_drive_item(item):
				return DriveTrain.set_down(a, pid, addr, target)   # carry a shaft run on
			return a._fail(pid, "Right-click a rope onto a pulley to belt it, or a shaft onto a shaft to carry the run on.")
		if fe.get("type", "") == Machines.TYPE:
			return Machines.add(a, pid, int(target["id"]), fe, addr)   # work into a powered machine
		if Husbandry.wants_milk(a, item, target):
			return Husbandry.milk(a, pid, int(target["id"]), fe, addr)
		if fe.get("type", "") == Compost.TYPE:
			return Compost.add(a, pid, int(target["id"]), fe, addr)
		if fe.get("type", "") == "fire":
			if FireSpread.wants_douse(fe, st):
				return FireSpread.douse(a, pid, fe, addr)
			if Embers.is_amadou(item):
				return Embers.catch_ember(a, pid, int(target["id"]), fe, addr)
			if Embers.is_ember(item):
				return Embers.light(a, pid, int(target["id"]), fe, addr)
			if ShaftFurnace.wants(item, fe):
				return ShaftFurnace.use(a, pid, int(target["id"]), fe, addr)   # shaft furnace: the shaft, ore straight in (M9)
			if Furnace.wants(item, fe):
				return Furnace.use(a, pid, int(target["id"]), fe, addr)   # bowl furnace lining and tuyere (M9)
			if Smelting.wants(item, fe):
				return Smelting.use(a, pid, int(target["id"]), fe, addr)   # crucible, charge, mould or bellows (M9)
			if ColdWork.wants_anneal(item, fe):
				return ColdWork.anneal(a, pid, int(target["id"]), fe, addr)   # anneal copper in the fire (Q654)
			if SapTaps.wants_pour(fe, st):
				return SapTaps.pour_into_pot(a, pid, int(target["id"]), fe, addr)
			if FoodLiquids.wants_melt(a, pid, item, fe):
				return FoodLiquids.melt(a, pid, int(target["id"]), fe, addr)
			return Fires.add(a, pid, int(target["id"]), fe, addr)
		if Embers.is_ember(item) and Bees.is_home(fe):
			return Bees.smoke(a, pid, int(target["id"]), fe)
		if fe.get("type", "") == Sluices.TYPE:
			return Sluices.add(a, pid, int(target["id"]), fe, addr)
		if fe.get("type", "") == JuicePress.TYPE:
			if WaterContainers.holds_water(item):
				return JuicePress.draw(a, pid, int(target["id"]), fe, addr)   # juice drawn off the trough
			return JuicePress.add(a, pid, int(target["id"]), fe, addr)   # mash into the basket (Block, 2026-12-21)
		if fe.get("type", "") == Mills.TYPE:
			return Mills.add(a, pid, int(target["id"]), fe, addr)   # grain into a mill's hopper
		if fe.get("type", "") == "woodpile":
			if Charcoal.wants(item, fe):
				return Charcoal.use(a, pid, int(target["id"]), fe, addr)
			return Woodpiles.add(a, pid, int(target["id"]), fe, addr)
		if fe.get("type", "") == "vessel":
			if BeeNests.wants_crush(item, fe):
				return BeeNests.crush(a, pid, int(target["id"]), fe, addr)   # honey drained from the comb (Q1043)
			if Juicing.wants(item, fe):
				return Juicing.strain(a, pid, int(target["id"]), fe, addr)   # mash squeezed into juice (Q1495)
			if WaterContainers.holds_water(item):
				return Liquids.use_on_vessel(a, pid, int(target["id"]), fe, addr, bool(target.get("lay", false)))
			return HotStones.add_food(a, pid, int(target["id"]), fe, addr)
		if fe.get("type", "") == "rack":
			return DryingRacks.add(a, pid, int(target["id"]), fe, addr)
		if fe.get("type", "") == "storage":
			if Pickling.wants_pour(st, fe):
				return Pickling.pour(a, pid, int(target["id"]), fe, addr)   # vinegar for pickling (question 612)
			return Storage.put(a, pid, int(target["id"]), fe, addr)
		if fe.get("type", "") == "mortar":
			return Mortars.add(a, pid, int(target["id"]), fe, addr)
		if fe.get("type", "") == Pounding.TYPE:
			return Pounding.add(a, pid, int(target["id"]), fe, addr)
		if fe.get("type", "") == "trap" and Traps.is_lure(item):
			return Traps.lure(a, pid, int(target["id"]), fe, addr)
		if fe.get("type", "") == "trap" and Traps.takes_bait(str(fe.get("kind", "")), item):
			return Traps.bait(a, pid, int(target["id"]), fe, addr)
		if fe.get("type", "") == "log" and Traps.is_trap_item(item) and Traps.takes_log(item):
			return Traps.set_trap(a, pid, addr, target)   # a felled log as the deadfall's weight (question 801)
		if fe.get("type", "") == "beehive" and item == "beeswax":
			return Bees.bait(a, pid, int(target["id"]), fe, addr)
		if Husbandry.wants_feed(a, item, target):
			return Husbandry.feed(a, pid, int(target["id"]), fe, addr)
	if Husbandry.is_live_item(item):
		return Husbandry.let_out(a, pid, addr, target)
	if TallGrass.placing_blocked(a, item, target):
		return a._fail(pid, "Tall grass grows here: pull or cut it first.")   # Kyle, 2026-12-20
	if Traps.is_trap_item(item):
		return Traps.set_trap(a, pid, addr, target)
	if Storage.wants_pit(a, pid, item, target):
		return Storage.line_pit(a, pid, addr, target)
	if Mortars.is_mortar_item(item):
		return Mortars.set_down(a, pid, addr, target)
	if Pounding.is_stone_item(item):
		return Pounding.set_down(a, pid, addr, target)
	if Compost.is_bin_item(item):
		return Compost.set_down(a, pid, addr, target)
	if Bees.is_hive_item(item):
		return Bees.set_down(a, pid, addr, target)
	if Embers.is_ember(item):
		return Embers.not_here(a, pid, addr)
	if DryingRacks.is_rack_item(item):
		return DryingRacks.set_up(a, pid, addr, target)
	if Storage.is_placeable(item):
		return Storage.set_down(a, pid, addr, target)
	if HotStones.is_pit_liner(item):
		return HotStones.set_down(a, pid, addr, target)
	if Panning.wants(item, target):
		return Panning.use(a, pid, addr, target)
	if Sluices.is_sluice_item(item):
		return Sluices.set_in_stream(a, pid, addr, target)
	if Mills.is_mill_item(item):
		return Mills.set_down(a, pid, addr, target)
	if DriveTrain.is_drive_item(item):
		return DriveTrain.set_down(a, pid, addr, target)
	if Machines.is_machine_item(item):
		return Machines.set_down(a, pid, addr, target)
	if JuicePress.is_press_item(item):
		return JuicePress.set_down(a, pid, addr, target)
	if Mining.wants_quench(a, st, target):
		return Mining.quench(a, pid, addr, target)   # water on fire-set rock (Block, question 602)
	if WaterContainers.holds_water(item):
		if bool(target.get("lay", false)) and target.get("kind", "") != "water":
			if WaterContainers.water_l(st) <= 0.0 and Workpieces.wants(item, target):
				return Workpieces.place(a, pid, addr, target)   # an empty pot laid down to break up for sherds
			return Liquids.pour_out(a, pid, addr)   # Shift+right-click: pour it out
		if target.get("kind", "") == "water":
			if HotStones.is_vessel_item(item) and WaterContainers.water_l(st) >= WaterContainers.capacity(item) - 0.001:
				return HotStones.set_in_stream(a, pid, addr, target)
			return WaterContainers.fill(a, pid, addr, target)
		if HotStones.is_vessel_item(item) and target.get("kind", "") == "voxel":
			return HotStones.set_down(a, pid, addr, target)
		return WaterContainers.drink(a, pid, addr)
	if Woodpiles.starts_pile(item):
		return Woodpiles.lay_new(a, pid, addr, target)
	if Fires.is_tinder(item):
		return Fires.lay_new(a, pid, addr, target)
	if Survival.is_food(item) or (Remedies.is_remedy(item) and Remedies.wants(a.vitals(pid), item)):
		return a.request_eat(pid, addr)
	if Workpieces.wants(item, target):
		return Workpieces.place(a, pid, addr, target)
	if Shapes.is_shape_item(item):
		return Shapes.place(a, pid, addr, item, target)
	if target.get("kind", "") != "voxel":
		return a._fail(pid, "Aim at the ground or a block face.")
	if ItemDefs.places_block(item) >= 0:
		return Digging.place_block(a, pid, addr, item, target)
	if DryStone.wants(item, target):
		return DryStone.place(a, pid, addr, item, target)   # rubble fitted as dry stone (Block, 2026-12-20)
	if ItemDefs.places_cell(item) >= 0:
		return Digging.place_cell(a, pid, addr, item, target)
	return a._fail(pid, "%s can't be placed." % ItemDefs.item_name(item))
