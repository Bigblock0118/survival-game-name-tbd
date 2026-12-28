extends RefCounted
## Smoke checks for peas, lentils and farm flax (Block, 2026-12-28): their art,
## the nitrogen a legume gives back at harvest, the seed lines that tame wild
## peas, lentils and flax, and the field seed camps sell. Found by itself
## (tests/step_finder.gd).


static func run(t) -> void:
	print("-- Peas, lentils and farm flax: legumes give back, seed lines, camps sell seed")
	_check_assets(t)
	_check_camps(t)
	var a: GameAuthority = t.authority
	var site: Vector3i = t._find_flat_site(300, 300)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the pulse tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_frozen := a.survival_frozen
	var was: int = a.world.get_block(site.x, site.y, site.z)
	a.survival_frozen = true
	a.world.set_block(site.x, site.y, site.z, Farming.tilled_id())
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.0))
	_check_legume(t, a, site)
	_check_taming(t, a, site, "wild_peas", "wild_pea", "peas")
	_check_taming(t, a, site, "wild_lentils", "wild_lentil", "lentils")
	_check_flax(t, a, site)
	a.world.set_block(site.x, site.y, site.z, was)
	t._clear_inv()
	a.update_player_position(1, saved_pos)
	a.survival_frozen = saved_frozen


static func _check_assets(t) -> void:
	for sp in ["wild_pea", "pea", "wild_lentil", "lentil", "flax"]:
		var d := GameData.plant(sp)
		t.check(not d.is_empty(), "%s plant species exists" % sp)
		for s in d.get("stages", []):
			t.check(BlockTextures.model("plant.%s_%s" % [sp, s[0]]) != null, "plant.%s_%s has a voxel model" % [sp, s[0]])
	for sp in ["wild_pea", "wild_lentil"]:
		t.check(str(GameData.plant(sp).get("where", "")) == "meadow" and float(GameData.plant(sp).get("density", 0.0)) > 0.0,
			"%s grows wild on meadows" % sp)
	for iid in ["wild_peas", "peas", "peas_boiled", "wild_lentils", "lentils", "lentils_boiled", "farm_flax_seed"]:
		t.check(not GameData.item(iid).is_empty(), "%s item exists" % iid)
		t.check(BlockTextures.icon(iid) != null, "%s has an icon" % iid)
		t.check(VoxelItems.has_model(iid) and VoxelItems.mesh(iid) != null, "%s has a ground voxel model" % iid)
	t.check(Juicing.pressable("farm_flax_seed"), "farm flax seed presses for oil like wild flax seed")


static func _check_camps(t) -> void:
	var found := {}
	for sn in 12:
		for st in Settlements.season_goods(1234, "0:0", sn, "spring", false):
			found[str(st.get("item", ""))] = true
	t.check(found.has("peas") and found.has("lentils"), "band camps sell field pea and lentil seed some seasons")


static func _grow_and_harvest(t, a: GameAuthority, site: Vector3i, seed_st: Dictionary, sown: String) -> Dictionary:
	t._clear_inv()
	a.give_stack(1, seed_st.duplicate(true))
	t._select(str(seed_st["item"]))
	var sr := a.request_place(1, "", t._top_target(site))
	var cid := int(sr.get("id", -1))
	var crop := a.entities.get_entity(cid)
	t.check(sr.get("ok", false) and str(crop.get("species", "")) == sown, "%s sows %s (%s)" % [seed_st["item"], sown, sr.get("reason", "")])
	if crop.is_empty():
		return {}
	crop["g"] = 1.0
	crop["fit_sum"] = Domestication.good_fit() + 0.1
	t._clear_inv()
	t._hold(ToolDefs.HAND)
	return Farming.harvest(a, 1, cid, crop)


static func _check_legume(t, a: GameAuthority, site: Vector3i) -> void:
	var p := Farming.plot(a, site)
	for k in SoilNutrients.keys():
		p[k] = 0.3
		(p["base"] as Dictionary)[k] = 0.3
	p["nut_h"] = a.clock.hours
	a.world.set_block_data(site, Farming.KEY, p, a.clock.hours)
	var hr := _grow_and_harvest(t, a, site, Quality.make_stack("wild_peas", 3), "wild_pea")
	var after := Farming.plot(a, site)
	var n := SoilNutrients.level(after, "n", a.clock.hours)
	t.check(hr.get("ok", false) and n > 0.4 and SoilNutrients.level(after, "p", a.clock.hours) < 0.3,
		"a pea harvest draws root strength and gives leaf strength back (n %.2f)" % n)
	t.check(SoilNutrients.fixes_note("wild_pea") != "" and SoilNutrients.fixes_note("wild_einkorn") == "",
		"the harvest message says a legume gave leaf strength back")


static func _check_taming(t, a: GameAuthority, site: Vector3i, seed_item: String, wild: String, field_item: String) -> void:
	var seed_st := Quality.make_stack(seed_item, 3)
	_grow_and_harvest(t, a, site, seed_st, wild)
	var got := _find_stack(a.inventory(1), seed_item)
	t.check(Domestication.line_of(got) == 1, "a well-grown %s harvest raises the seed line to 1" % seed_item)
	seed_st = Quality.make_stack(seed_item, 3)
	Domestication.set_line(seed_st, Domestication.threshold() - 1)
	var hr := _grow_and_harvest(t, a, site, seed_st, wild)
	t.check(hr.get("became_domestic", false) and a.count_item(1, field_item) >= 3 and a.count_item(1, seed_item) == 0,
		"the last good harvest of %s gives %s" % [seed_item, field_item])


static func _check_flax(t, a: GameAuthority, site: Vector3i) -> void:
	var seed_st := Quality.make_stack("flax_seed", 1)
	_grow_and_harvest(t, a, site, seed_st, "wild_flax")
	var back := _find_stack(a.inventory(1), "flax_seed")
	var stalks := _find_stack(a.inventory(1), "flax_stalks")
	t.check(Domestication.line_of(back) == 1 and not stalks.is_empty() and Domestication.line_of(stalks) == 0,
		"flax keeps the seed line on its seed, not its stalks")
	seed_st = Quality.make_stack("flax_seed", 1)
	Domestication.set_line(seed_st, Domestication.threshold() - 1)
	var hr := _grow_and_harvest(t, a, site, seed_st, "wild_flax")
	t.check(hr.get("became_domestic", false) and a.count_item(1, "farm_flax_seed") >= 1 and a.count_item(1, "flax_seed") == 0,
		"the last good harvest of wild flax gives farm flax seed")
	_grow_and_harvest(t, a, site, Quality.make_stack("farm_flax_seed", 1), "flax")
	t.check(a.count_item(1, "flax_stalks") >= 3 and a.count_item(1, "farm_flax_seed") >= 1,
		"farm flax gives stalks and its own seed back (%d stalks)" % a.count_item(1, "flax_stalks"))


static func _find_stack(inv: Dictionary, item_id: String) -> Dictionary:
	for addr in ["hand", "off"]:
		var st = Inventory.get_slot(inv, addr)
		if st != null and st["item"] == item_id:
			return st
	for section in ["hotbar", "pockets", "pack"]:
		for st in inv.get(section, []):
			if st != null and st["item"] == item_id:
				return st
	return {}
