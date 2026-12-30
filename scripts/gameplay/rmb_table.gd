class_name RmbTable
extends RefCounted
## Every use of a right click with a held item, in the order they are tried:
## the first row that wants the click takes it
## (docs/design/right-click-table.md). A new use is a row in its system's own
## file and one line here, at the place it belongs. PlaceUses.route and
## RightClick.sends both read this list, so what a click does and whether the
## player sends it can't drift apart.

static var _rows: Array[RmbRow] = []


static func rows() -> Array[RmbRow]:
	if _rows.is_empty():
		_rows = _order()
	return _rows


## The row that takes this click. The last rows take anything, so there is one.
static func pick(c: RmbClick) -> RmbRow:
	for r in rows():
		if r.matches(c):
			return r
	return null

## Which of `ids` would take the click, "" when none of them would.
static func taker(c: RmbClick, ids: Array) -> String:
	for r in rows():
		if r.id in ids and r.matches(c):
			return r.id if pick(c) == r else ""
	return ""


## True when some row asks the player to send this click.
static func sends(c: RmbClick) -> bool:
	for r in rows():
		if r.sends.is_valid() and r.sends.call(c):
			return true
	return false


static func _order() -> Array[RmbRow]:
	return [
		BuildSites.rmb_start(),
		BuildSites.rmb_part(),
		LineFishing.rmb_line(),
		Bees.rmb_mead(),
		Clothing.rmb_treat(),
		Mending.rmb_mend(),
		WoodFinish.rmb_oil(),
		Salting.rmb_rub(),
		Whetting.rmb_whet(),
		FishFrames.rmb_split(),
		Sealing.rmb_seal(),
		Roofs.rmb_lay(),
		WallFinishes.rmb_apply(),
		BeeNests.rmb_open(),
		Hollowing.rmb_work(),
		Haulers.rmb_lash(),
		Rafts.rmb_lash(),
		HideBoats.rmb_grease(),
		Smokehouses.rmb_hang(),
		FireSpread.rmb_torch(),
		Lights.rmb_use(),
		Farming.rmb_work(),
		Paint.rmb_apply(),
		Paint.rmb_tint(),
		Paint.rmb_mix(),
		Paint.rmb_scrape(),
		Weirs.rmb_mend(),
		SapTaps.rmb_tap(),
		Pottery.rmb_burnish(),
		Pottery.rmb_close(),
		FoodLiquids.rmb_lamp(),
		Looms.rmb_warp(),
		Systems.rmb_use(),
		Carts.rmb_wheel(),
		Leading.rmb_put_on(),
		Husbandry.rmb_milk(),
		FireSpread.rmb_douse(),
		Smithing.rmb_lay_in_fire(),
		Embers.rmb_catch(),
		Embers.rmb_light(),
		Bloomery.rmb_build(),
		Forge.rmb_build(),
		OreRoasting.rmb_put_in(),
		Kiln.rmb_use(),
		Oven.rmb_use(),
		ShaftFurnace.rmb_use(),
		Furnace.rmb_use(),
		Smelting.rmb_use(),
		ColdWork.rmb_anneal(),
		Dairy.rmb_fire(),
		SapTaps.rmb_pour(),
		Salt.rmb_pour(),
		FoodLiquids.rmb_melt(),
		Fires.rmb_add(),
		Bees.rmb_smoke(),
		Charcoal.rmb_cover(),
		Woodpiles.rmb_add(),
		Liming.rmb_paste(),
		SoakingJars.rmb_lidded(),
		BerryMead.rmb_tops(),
		SoakingJars.rmb_bark(),
		SoakingJars.rmb_soak(),
		Liming.rmb_stir(),
		Liming.rmb_soak(),
		BeeNests.rmb_crush(),
		Dairy.rmb_vessel(),
		Juicing.rmb_strain(),
		Dyes.rmb_dip(),
		Liquids.rmb_vessel(),
		HotStones.rmb_food(),
		DryingRacks.rmb_add(),
		Pickling.rmb_pour(),
		BrineJars.rmb_pour(),
		Storage.rmb_put(),
		Mortars.rmb_add(),
		Traps.rmb_lure(),
		Traps.rmb_bait(),
		Traps.rmb_deadfall(),
		Bees.rmb_bait(),
		Husbandry.rmb_feed(),
		FishPonds.rmb_release(),
		Husbandry.rmb_let_out(),
		Workpieces.rmb_lay_onto(),
		TallGrass.rmb_blocked(),
		SoftGround.rmb_blocked(),
		Traps.rmb_set(),
		Storage.rmb_line_pit(),
		Mortars.rmb_set_down(),
		Bees.rmb_set_down(),
		Embers.rmb_not_here(),
		DryingRacks.rmb_set_up(),
		Storage.rmb_set_down(),
		HotStones.rmb_liner(),
		Panning.rmb_pan(),
		Systems.rmb_kit(),
		Systems.rmb_place_on(),
		Mining.rmb_quench(),
		Liquids.rmb_pour_out(),
		HotStones.rmb_stream(),
		WaterContainers.rmb_fill(),
		HotStones.rmb_vessel(),
		WaterContainers.rmb_drink(),
		Woodpiles.rmb_start(),
		Fires.rmb_tinder(),
		Workpieces.rmb_lay_down(),
		EatHold.rmb_how(),
		DryStone.rmb_place(),
		Shapes.rmb_place(),
		PlaceUses.rmb_no_face(),
		PlaceUses.rmb_block(),
		PlaceUses.rmb_cell(),
		PlaceUses.rmb_nothing(),
	]
