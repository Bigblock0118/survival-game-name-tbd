extends RefCounted
## Smoke checks for wild grain domestication over generations of saved seed
## (Block, question 2215 (a)). Discovered automatically by tests/step_finder.gd.


static func run(t) -> void:
	print("-- Domestication: saved seed lines, less shattering, emmer and domestic barley")
	_check_assets(t)
	_check_math(t)
	var a: GameAuthority = t.authority
	var site: Vector3i = t._find_flat_site(280, 280)
	t.check(site != Vector3i(-1, -1, -1), "found flat site for domestication")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_frozen := a.survival_frozen
	var saved_hours := a.clock.hours
	var was: int = a.world.get_block(site.x, site.y, site.z)
	a.survival_frozen = true
	a.world.set_block(site.x, site.y, site.z, Farming.tilled_id())
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.0))
	_test_einkorn_to_emmer(t, a, site)
	_test_barley_to_domestic(t, a, site)
	_test_thresh_winnow_preserves_line(t, a)
	a.world.set_block(site.x, site.y, site.z, was)
	t._clear_inv()
	a.update_player_position(1, saved_pos)
	a.clock.hours = saved_hours
	a.survival_frozen = saved_frozen


static func _check_assets(t) -> void:
	for sp in ["emmer", "barley"]:
		t.check(not GameData.plant(sp).is_empty(), "%s plant species exists" % sp)
		t.check(str(GameData.plant(sp).get("where", "")) == "farmed" and float(GameData.plant(sp).get("density", 1.0)) == 0.0,
			"%s is farmed-only (never generated)" % sp)
		t.check(Reaping.reaps_species(sp) and not Reaping.shatters(sp),
			"%s is swept by sickles and does not shatter by hand" % sp)
		for st in ["young", "mature", "ripe"]:
			t.check(BlockTextures.model("plant.%s_%s" % [sp, st]) != null,
				"plant.%s_%s has a voxel model" % [sp, st])
	for iid in ["emmer_ears", "emmer_threshed", "emmer_grain", "domestic_barley_ears", "domestic_barley_threshed", "domestic_barley_grain"]:
		t.check(not GameData.item(iid).is_empty(), "%s item exists" % iid)
		t.check(BlockTextures.icon(iid) != null, "%s has an icon" % iid)
		t.check(VoxelItems.has_model(iid) and VoxelItems.mesh(iid) != null, "%s has a ground voxel model" % iid)


static func _check_math(t) -> void:
	var thr := Domestication.threshold()
	t.check(thr >= 2, "domestication threshold is at least 2 (%d)" % thr)
	t.check(Reaping.keep("wild_einkorn", ToolDefs.HAND, 3) > Reaping.keep("wild_einkorn", ToolDefs.HAND, 0),
		"higher saved seed line shatters less when gathered by hand")
	t.check(Domestication.yield_mult("wild_einkorn", 3) > Domestication.yield_mult("wild_einkorn", 0),
		"higher saved seed line raises yield multiplier")
	var a_st := Quality.make_stack("einkorn_grain", 2)
	var b_st := Quality.make_stack("einkorn_grain", 2)
	Domestication.set_line(b_st, 2)
	t.check(not Inventory.same_kind(a_st, b_st), "different seed lines stay in separate inventory stacks")
	t.check(Inventory.label(b_st).contains("line 2/"), "inventory label shows seed line (%s)" % Inventory.label(b_st))


static func _test_einkorn_to_emmer(t, a: GameAuthority, site: Vector3i) -> void:
	var thr := Domestication.threshold()
	var seed_st := Quality.make_stack("einkorn_grain", 2)
	for gen in thr:
		t._clear_inv()
		a.give_stack(1, seed_st.duplicate(true))
		t._select("einkorn_grain")
		var sr := a.request_place(1, "", t._top_target(site))
		var cid := int(sr.get("id", -1))
		t.check(sr.get("ok", false) and cid > 0, "gen %d: sowed einkorn_grain (%s)" % [gen, sr.get("reason", "")])
		if cid <= 0:
			return
		var crop := a.entities.get_entity(cid)
		t.check(Domestication.line_of(crop) == gen, "gen %d: crop carries line %d (got %d)" % [gen, gen, Domestication.line_of(crop)])
		# Simulate a well-grown plot (mean fit >= good_fit).
		crop["g"] = 1.0
		crop["fit_sum"] = Domestication.good_fit() + 0.1
		if gen == 1:
			t.check(Farming.crop_info(a, crop).contains("line 1/"), "crop_info shows saved seed line")
		var hr := Farming.harvest(a, 1, cid, crop)
		if gen < thr - 1:
			var ears := _find_stack(a.inventory(1), "einkorn_ears")
			t.check(hr.get("ok", false) and not bool(hr.get("became_domestic", false)) and Domestication.line_of(ears) == gen + 1,
				"gen %d: well-grown harvest advances ears to line %d (got %d)" % [gen, gen + 1, Domestication.line_of(ears)])
			seed_st = Quality.make_stack("einkorn_grain", 2)
			Domestication.set_line(seed_st, gen + 1)
		else:
			var emmer_ears := _find_stack(a.inventory(1), "emmer_ears")
			t.check(hr.get("ok", false) and bool(hr.get("became_domestic", false)) and not emmer_ears.is_empty(),
				"gen %d: reaching threshold turns einkorn harvest into emmer_ears" % gen)
	# Poorly grown plot must NOT advance the line.
	t._clear_inv()
	var s2 := Quality.make_stack("einkorn_grain", 2)
	Domestication.set_line(s2, 2)
	a.give_stack(1, s2)
	t._select("einkorn_grain")
	var psr := a.request_place(1, "", t._top_target(site))
	var pcid := int(psr.get("id", -1))
	if pcid > 0:
		var pcrop := a.entities.get_entity(pcid)
		pcrop["g"] = 1.0
		pcrop["fit_sum"] = 0.25
		var phr := Farming.harvest(a, 1, pcid, pcrop)
		var pears := _find_stack(a.inventory(1), "einkorn_ears")
		t.check(phr.get("ok", false) and Domestication.line_of(pears) == 2,
			"poorly grown plot holds seed line at 2 (got %d)" % Domestication.line_of(pears))
	# Domestic emmer_grain sows emmer with 0 shattering by hand.
	t._clear_inv()
	a.give(1, "emmer_grain", 2)
	t._select("emmer_grain")
	var esr := a.request_place(1, "", t._top_target(site))
	var ecid := int(esr.get("id", -1))
	t.check(esr.get("ok", false) and ecid > 0 and str(a.entities.get_entity(ecid).get("species", "")) == "emmer",
		"emmer_grain sows domestic emmer crop")
	if ecid > 0:
		var ecrop := a.entities.get_entity(ecid)
		ecrop["g"] = 1.0
		ecrop["fit_sum"] = 0.9
		var ehr := Farming.harvest(a, 1, ecid, ecrop)
		t.check(ehr.get("ok", false) and int(ehr.get("lost", 1)) == 0 and a.count_item(1, "emmer_ears") > 0,
			"domestic emmer harvests without shattering loss (lost=%s)" % str(ehr.get("lost", -1)))


static func _test_barley_to_domestic(t, a: GameAuthority, site: Vector3i) -> void:
	var thr := Domestication.threshold()
	t._clear_inv()
	var s := Quality.make_stack("barley_grain", 2)
	Domestication.set_line(s, thr - 1)
	a.give_stack(1, s)
	t._select("barley_grain")
	var sr := a.request_place(1, "", t._top_target(site))
	var cid := int(sr.get("id", -1))
	if cid > 0:
		var crop := a.entities.get_entity(cid)
		crop["g"] = 1.0
		crop["fit_sum"] = Domestication.good_fit() + 0.1
		var hr := Farming.harvest(a, 1, cid, crop)
		t.check(hr.get("ok", false) and bool(hr.get("became_domestic", false)) and a.count_item(1, "domestic_barley_ears") > 0,
			"wild barley at threshold becomes domestic_barley_ears")
	t._clear_inv()
	a.give(1, "domestic_barley_grain", 2)
	t._select("domestic_barley_grain")
	var dsr := a.request_place(1, "", t._top_target(site))
	var dcid := int(dsr.get("id", -1))
	t.check(dsr.get("ok", false) and dcid > 0 and str(a.entities.get_entity(dcid).get("species", "")) == "barley",
		"domestic_barley_grain sows domestic barley crop")
	if dcid > 0:
		a.entities.remove(dcid)


static func _test_thresh_winnow_preserves_line(t, a: GameAuthority) -> void:
	var ears := Quality.make_stack("einkorn_ears", 1)
	Domestication.set_line(ears, 3)
	var eid := a.entities.add({"type": Pounding.TYPE, "kind": Pounding.FLOOR, "pos": Vector3.ZERO,
		"stack": {}, "heap": [ears], "work": {}, "yaw": 0.0}, false)
	var ent := a.entities.get_entity(eid)
	Pounding.work_step(a, eid, ent, "beat", 10.0)
	var threshed := {}
	for st in ent["heap"]:
		if str(st["item"]) == "einkorn_threshed":
			threshed = st
	t.check(not threshed.is_empty() and Domestication.line_of(threshed) == 3,
		"threshing carries saved seed line onto einkorn_threshed (got %d)" % Domestication.line_of(threshed))
	Pounding.work_step(a, eid, ent, "toss", 10.0)
	var grain := {}
	for st in ent["heap"]:
		if str(st["item"]) == "einkorn_grain":
			grain = st
	t.check(not grain.is_empty() and Domestication.line_of(grain) == 3,
		"winnowing carries saved seed line onto einkorn_grain (got %d)" % Domestication.line_of(grain))
	a.entities.remove(eid)


static func _find_stack(inv: Dictionary, item_id: String) -> Dictionary:
	for pair in Inventory.stacks(inv):
		if str(pair[1]["item"]) == item_id:
			return pair[1]
	return {}
