class_name PlaceUses
## Where a right-click with a held item goes (GameAuthority.request_place
## forwards here; Q531, code health review, decided by Block 2026-12-18).
## The checks run in order and the first that wants the item and target
## handles it, so a new right-click use is a `X.wants` / `X.use` pair added
## at the right place in this list. `RightClick` decides which right-clicks
## the player sends at all.


static func route(a: GameAuthority, pid: int, addr: String, st: Dictionary, target: Dictionary) -> Dictionary:
	var item: String = st["item"]
	if BuildSites.starts(a, pid, item, target):
		return BuildSites.start(a, pid, addr, target)   # a big thing put up piece by piece (Block, question 109104)
	if BuildSites.wants(a, item, target):
		return BuildSites.set_part(a, pid, item, target)
	if HandLines.wants(a, pid, item, target):
		return HandLines.use(a, pid, addr, target)   # a hand line from a canoe (Block, question 3565; Kyle, question 4955)
	if item == "honeycomb" and Bees.wants_mead(a, pid, target):
		return Bees.start_mead(a, pid, addr)
	if Clothing.wants_treat(a.inventory(pid), item, target):
		return Clothing.treat(a, pid, addr)
	if Mending.wants(a.inventory(pid), item, target):
		return Mending.use(a, pid, addr, target)   # mend worn clothes with an awl, thread and patch (Block, 2026-12-28)
	if WoodFinish.wants(a, pid, st, target):
		return WoodFinish.use(a, pid, addr, target)   # linseed oil into a wooden tool or a weir hurdle (Block, question 1757)
	if Salting.wants(a, pid, st, target):
		return Salting.use(a, pid, addr, target)   # salt rubbed into meat, fish or a hide (question 2012)
	if Whetting.wants(a, pid, st, target):
		return Whetting.use(a, pid, addr, target)   # a bronze edge whetted on the stone in the off hand (question 3466)
	if FishFrames.wants(a, pid, st, target):
		return FishFrames.use(a, pid, addr, target)   # a raw fish in the off hand split open with a blade (Kyle, 2026-12-24)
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
	if Rafts.wants(a, item, target):
		return Rafts.use(a, pid, addr, target)   # rope lashes a log into a raft (Kyle, 2026-12-24)
	if HideBoats.wants(a, item, target):
		return HideBoats.grease(a, pid, addr, target)   # fat greases a hide boat's hides (Kyle, 2026-12-24)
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
	if target.get("kind", "") == "entity":
		var fe := a.entities.get_entity(int(target["id"]))
		if Systems.owns(str(fe.get("type", ""))):
			return Systems.use_on(a, pid, int(target["id"]), fe, addr, st, target)   # a registered system's own (a sluice, a threshing floor, a compost bin, a mill's hopper, a machine...)
		if Carts.wants(a, item, target):
			return Carts.put_on(a, pid, int(target["id"]), fe, addr)   # a wheel onto a cart
		if Leading.wants(a, item, target):
			return Leading.put_on(a, pid, int(target["id"]), fe, addr)   # a halter or a yoke
		if Husbandry.wants_milk(a, item, target):
			return Husbandry.milk(a, pid, int(target["id"]), fe, addr)
		if fe.get("type", "") == "fire":
			if FireSpread.wants_douse(fe, st):
				return FireSpread.douse(a, pid, fe, addr)
			if Smithing.wants_fire(st, fe):
				return Smithing.lay_in_fire(a, pid, addr, int(target["id"]), fe)   # metal to forge, in the coals (Block, 2026-12-28)
			if Embers.is_amadou(item):
				return Embers.catch_ember(a, pid, int(target["id"]), fe, addr)
			if Embers.is_ember(item):
				return Embers.light(a, pid, int(target["id"]), fe, addr)
			if Bloomery.wants(item, fe):
				return Bloomery.use(a, pid, int(target["id"]), fe, addr)   # bloomery: clay courses, tuyere, ore (Block, 2026-12-27)
			if Forge.wants(item, fe):
				return Forge.use(a, pid, int(target["id"]), fe, addr)   # forge hearth: stone or brick courses, tuyere, hood (question 99801)
			if OreRoasting.wants(item, fe):
				return OreRoasting.put_in(a, pid, int(target["id"]), fe, addr)   # iron ore roasting in the fire (question 98703)
			if Kiln.wants(item, fe):
				return Kiln.use(a, pid, int(target["id"]), fe, addr)   # updraft kiln: bricks, sealing clay, pots and limestone (2026-12-22)
			if Oven.wants(item, fe):
				return Oven.use(a, pid, int(target["id"]), fe, addr)   # clay oven: cob, then risen dough on its floor (question 2213)
			if ShaftFurnace.wants(item, fe):
				return ShaftFurnace.use(a, pid, int(target["id"]), fe, addr)   # shaft furnace: the shaft, ore straight in (M9)
			if Furnace.wants(item, fe):
				return Furnace.use(a, pid, int(target["id"]), fe, addr)   # bowl furnace lining and tuyere (M9)
			if Smelting.wants(item, fe, st):
				return Smelting.use(a, pid, int(target["id"]), fe, addr)   # crucible, charge, mould or bellows (M9)
			if ColdWork.wants_anneal(item, fe):
				return ColdWork.anneal(a, pid, int(target["id"]), fe, addr)   # anneal copper in the fire (Q654)
			if Dairy.wants(item, fe):
				return Dairy.strain(a, pid, int(target["id"]), fe, addr)   # curds strained out of the pot (question 420)
			if SapTaps.wants_pour(fe, st):
				return SapTaps.pour_into_pot(a, pid, int(target["id"]), fe, addr)
			if Salt.wants_pour(fe, st):
				return Salt.pour_into_pot(a, pid, int(target["id"]), fe, addr)   # brine to boil down for salt (question 2011)
			if FoodLiquids.wants_melt(a, pid, item, fe):
				return FoodLiquids.melt(a, pid, int(target["id"]), fe, addr)
			return Fires.add(a, pid, int(target["id"]), fe, addr, bool(target.get("lay", false)))   # Shift: the whole stack (question 2303)
		if Embers.is_ember(item) and Bees.is_home(fe):
			return Bees.smoke(a, pid, int(target["id"]), fe)
		if fe.get("type", "") == "woodpile":
			if Charcoal.wants(item, fe):
				return Charcoal.use(a, pid, int(target["id"]), fe, addr)
			return Woodpiles.add(a, pid, int(target["id"]), fe, addr, bool(target.get("lay", false)))   # Shift: as much as fits (question 2316)
		if Liming.wants_paste(item, fe):
			return Liming.paste(a, pid, int(target["id"]), fe, addr)   # lime paste rolled into a scraped hide (question 2033)
		if fe.get("type", "") == "vessel":
			if SoakingJars.lidded(fe):
				return a._fail(pid, SoakingJars.refuse_lidded(fe))   # the lid is on (question 3534 (b))
			if item == "meadowsweet_tops" and Liquids.kind(fe["stack"]) in ["mead", "berry_must", "meadwort", "flower_must", "flower_mead", "berry_mead"]:
				return BerryMead.stir_tops(a, pid, int(target["id"]), fe, addr)
			if SoakingJars.wants_bark(item, fe):
				return SoakingJars.add_bark(a, pid, int(target["id"]), fe, addr)   # oak bark steeped into tan liquor
			if SoakingJars.wants_soak(item, fe):
				return SoakingJars.soak(a, pid, int(target["id"]), fe, addr)   # a hide put in to tan
			if Liming.wants_stir(item, fe):
				return Liming.stir(a, pid, int(target["id"]), fe, addr)   # lime putty into water: limewater
			if Liming.wants_soak(item, fe):
				return Liming.soak(a, pid, int(target["id"]), fe, addr)   # a scraped hide soaked to dehair it
			if BeeNests.wants_crush(item, fe):
				return BeeNests.crush(a, pid, int(target["id"]), fe, addr)   # honey drained from the comb (Q1043)
			if Dairy.wants(item, fe):
				return Dairy.strain(a, pid, int(target["id"]), fe, addr)   # curds strained out of curdled milk (question 420)
			if Juicing.wants(item, fe):
				return Juicing.strain(a, pid, int(target["id"]), fe, addr)   # mash squeezed into juice (Q1495)
			if Dyes.wants(item, fe):
				return Dyes.dip(a, pid, int(target["id"]), fe, addr)   # cloth dipped in berry juice (Q1497)
			if WaterContainers.holds_water(item):
				return Liquids.use_on_vessel(a, pid, int(target["id"]), fe, addr, bool(target.get("lay", false)))
			return HotStones.add_food(a, pid, int(target["id"]), fe, addr)
		if fe.get("type", "") == "rack":
			return DryingRacks.add(a, pid, int(target["id"]), fe, addr)
		if fe.get("type", "") == "storage":
			if Pickling.wants_pour(st, fe):
				return Pickling.pour(a, pid, int(target["id"]), fe, addr)   # vinegar for pickling (question 612)
			if BrineJars.wants_pour(st, fe):
				return BrineJars.pour(a, pid, int(target["id"]), fe, addr)   # brine for salting (question 2012)
			return Storage.put(a, pid, int(target["id"]), fe, addr)
		if fe.get("type", "") == "mortar":
			return Mortars.add(a, pid, int(target["id"]), fe, addr)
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
	if Husbandry.is_live_item(item) and FishPonds.is_fish({"species": str(Husbandry.live_of(item).get("species", ""))}):
		return FishPonds.release(a, pid, addr, target)   # a live fish into a pond
	if Husbandry.is_live_item(item):
		return Husbandry.let_out(a, pid, addr, target)
	if TallGrass.placing_blocked(a, item, target):
		return a._fail(pid, "Tall grass grows here: pull or cut it first.")   # Kyle, 2026-12-20
	if SoftGround.placing_blocked(a, item, target):
		return a._fail(pid, "The ground is too soft to build on (bog or mud).")   # Block, question 2504
	if Traps.is_trap_item(item):
		return Traps.set_trap(a, pid, addr, target)
	if Storage.wants_pit(a, pid, item, target):
		return Storage.line_pit(a, pid, addr, target)
	if Mortars.is_mortar_item(item):
		return Mortars.set_down(a, pid, addr, target)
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
	if Systems.is_kit(item):
		return Systems.place_item(a, pid, addr, item, target)   # a registered system's kit (a sluice, a crushing stone, a compost bin, mills, shafts, machines, the press...)
	if Systems.wants_place_on(a, item, target):
		return Systems.place_on(a, pid, addr, item, target)   # a registered system's own use for it (ears spread to thresh, a rope onto a post ties a bridge)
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
	if bool(target.get("lay", false)) and Workpieces.wants(item, target):
		return Workpieces.place(a, pid, addr, target)
	if Workpieces.wants(item, target) and (not EatHold.edible(a, pid, st) or not Workpieces.surface_at(a, target).has("error")):
		return Workpieces.place(a, pid, addr, target)   # food too: a tap lays it down, held it is eaten (EatHold; Block, 2026-12-28)
	if EatHold.edible(a, pid, st):
		return a._fail(pid, EatHold.how(item))
	if DryStone.wants(item, target):
		return DryStone.place(a, pid, addr, item, target)   # rubble fitted as dry stone (Block, 2026-12-20), bricks laid in mortar (question 2031)
	if Shapes.is_shape_item(item):
		return Shapes.place(a, pid, addr, item, target)
	var into_water: bool = target.get("kind", "") == "water" and (ItemDefs.places_block(item) >= 0 or ItemDefs.places_cell(item) >= 0)
	if target.get("kind", "") != "voxel" and not into_water:
		return a._fail(pid, "Aim at the ground or a block face.")
	if ItemDefs.places_block(item) >= 0:
		return Digging.place_block(a, pid, addr, item, target)
	if ItemDefs.places_cell(item) >= 0:
		return Digging.place_cell(a, pid, addr, item, target)
	return a._fail(pid, "%s can't be placed." % ItemDefs.item_name(item))
