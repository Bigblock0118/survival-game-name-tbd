extends RefCounted
## Smoke checks for M5 Stone Age farming (Farming): tilling with a digging
## stick or hoe, plots with moisture and fertility, sowing seed and grain,
## watering, wood ash, growth by fit, harvest, seed from wild patches and
## the wild cereals. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- M5 farming: tilling, sowing, watering, ash, harvest, wild cereals")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the farming tests")
	if site.x < 0:
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	var raids := GameData.animals_cfg("crop_raiders")   # growth alone here: deer and boar are in smoke_crop_raiders
	var raid_chance: float = raids["night_chance"]
	raids["night_chance"] = 0.0
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z - 1.5))
	var b := site
	# Tilling: strokes with a digging stick until the grass is a plot.
	t._hold("digging_stick_basic")
	var res := a.request_place(1, "", t._top_target(b))
	t.check(res.get("ok", false) and res.get("action", "") == "till" and float(res.get("progress", 0.0)) < 1.0 and w.get_block(b.x, b.y, b.z) == VoxelDefs.GRASS,
		"one stroke of a digging stick starts tilling the grass (%s)" % res.get("reason", ""))
	var stick_step := float(res.get("progress", 0.0))
	var strokes := 1
	while w.get_block(b.x, b.y, b.z) != Farming.tilled_id() and strokes < 20:
		res = a.request_place(1, "", t._top_target(b))
		strokes += 1
	t.check(Farming.is_tilled(w.get_block(b.x, b.y, b.z)) and strokes >= 2, "after %d strokes the ground is a tilled plot" % strokes)
	t.check(RightClick.sends(a, 1, "digging_stick_basic", t._top_target(b + Vector3i(1, 0, 0))), "the player sends a right-click with a digging stick on grass")
	var b2 := b + Vector3i(1, 0, 0)
	t._hold("wooden_hoe")
	res = a.request_place(1, "", t._top_target(b2))
	t.check(float(res.get("progress", 0.0)) > stick_step * 1.5, "a wooden hoe tills about twice as fast as a digging stick")
	t.check(not GameData.recipes_making("wooden_hoe").is_empty() and HeldModels.has_model("wooden_hoe"), "the wooden hoe is carved from raw timber and has a held model")
	# The plot reads its moisture and fertility from the soil.
	var m0 := Farming.moisture(a, b)
	var f0 := Farming.fertility(a, b)
	t.check(m0 > 0.0 and f0 > 0.0 and Farming.reading(a, b).contains("Moisture"), "the plot reads its moisture and fertility (%s)" % Farming.reading(a, b))
	# Sowing grain.
	a.give(1, "einkorn_grain", 3)
	t._select("einkorn_grain")
	res = a.request_place(1, "", t._top_target(b))
	var cid := int(res.get("id", -1))
	var crop := a.entities.get_entity(cid)
	t.check(res.get("ok", false) and bool(crop.get("crop", false)) and crop.get("species", "") == "wild_einkorn" and a.count_item(1, "einkorn_grain") == 1,
		"2 einkorn wheat grains sow a crop of einkorn wheat in the plot (%s, %d grain left)" % [str(crop), a.count_item(1, "einkorn_grain")])
	for i in SeedCast.N - 1:   # the rest of the plot (smoke_farm_work)
		a.request_place(1, "", {"kind": "entity", "id": cid})
	res = a.request_place(1, "", {"kind": "entity", "id": cid})
	t.check(not res.get("ok", false) and a.count_item(1, "einkorn_grain") == 1, "a sown plot can't be sown again")
	# Watering and ash.
	var cont := Quality.make_stack("bark_container")
	cont["water_l"] = 1.0
	a.give_stack(1, cont)
	t._select("bark_container")
	res = a.request_place(1, "", t._top_target(b))
	t.check(res.get("ok", false) and Farming.moisture(a, b) > m0 + 0.1, "pouring water on the plot makes it wetter (%.2f -> %.2f)" % [m0, Farming.moisture(a, b)])
	a.clock.hours += 48.0
	t.check(Farming.moisture(a, b) < m0 + 0.1, "the water dries out over two game days")
	a.clock.hours -= 48.0
	a.give(1, "wood_ash", 1)
	t._select("wood_ash")
	res = a.request_place(1, "", t._top_target(b))
	# Wood ash is mostly potassium (question 2211): it raises the plot's mean fertility a little.
	t.check(res.get("ok", false) and Farming.fertility(a, b) > f0 + 0.05, "wood ash worked in raises fertility (%.2f -> %.2f)" % [f0, Farming.fertility(a, b)])
	# Growth: a well-suited plot grows faster than a poor, dry one.
	var good := Farming.suits(a, b, "wild_einkorn")
	var p2 := Farming.plot(a, b2)
	for nk in SoilNutrients.keys():
		p2[nk] = 0.05
	w.set_block_data(b2, Farming.KEY, p2, a.clock.hours)
	t.check(good > Farming.suits(a, b2, "wild_einkorn"), "a crop suits a rich, watered plot better than a poor one (%.2f vs %.2f)" % [good, Farming.suits(a, b2, "wild_einkorn")])
	res = a.request_interact(1, {"kind": "entity", "id": cid})
	t.check(not res.get("ok", false), "an unripe crop can't be harvested yet")
	for i in 30:
		a.clock.hours += 12.0
		a.cure_now()
	crop = a.entities.get_entity(cid)
	t.check(float(crop.get("g", 0.0)) >= 1.0 and PlantGrowth.stage(crop, a.clock.hours) == "ripe", "over game days the einkorn wheat ripens (grown %.2f)" % float(crop.get("g", 0.0)))
	var nut0 := float(Farming.plot(a, b)["n"])
	t._hold(ToolDefs.HAND)
	res = a.request_interact(1, {"kind": "entity", "id": cid})
	t.check(res.get("ok", false) and a.count_item(1, "einkorn_ears") >= 2 and a.entities.get_entity(cid).is_empty(),
		"E harvests the whole stand into %d einkorn wheat ears" % a.count_item(1, "einkorn_ears"))
	t.check(float(Farming.plot(a, b)["n"]) < nut0, "each harvest draws down the nitrogen einkorn feeds on")
	t.check(str(Pounding.how("einkorn_ears", "threshes_into").get("item", "")) == "einkorn_threshed" and GameData.item("einkorn_grain")["grinds_into"] == "grain_flour"
		and GameData.item("grain_flour")["cooks_into"] == "grain_flatbread", "ears are threshed on a threshing floor (Q1480); the mortar grinds grain into flour for flatbread")
	# Ramps replant from the bulb instead of being eaten.
	a.give(1, "ramps", 1)
	t._select("ramps")
	t.check(not RightClick.eats(a, 1, "ramps", t._top_target(b)) and RightClick.sends(a, 1, "ramps", t._top_target(b)), "right-clicking ramps onto a plot sows them, not eats them")
	res = a.request_place(1, "", t._top_target(b))
	var rid := int(res.get("id", -1))
	t.check(res.get("ok", false) and a.entities.get_entity(rid).get("species", "") == "ramps", "ramps planted in the plot")
	# A crop dies with its plot.
	w.set_block(b.x, b.y, b.z, VoxelDefs.DIRT)
	a.clock.hours += 2.0
	a.cure_now()
	t.check(a.entities.get_entity(rid).is_empty(), "a crop whose plot is dug away dies")
	# Seed from wild patches at their seed stage.
	var nettle := Gathering.make_plant("nettle", Vector3(site.x + 3.5, site.y + 1, site.z + 1.5))
	var nd := GameData.plant("nettle")
	nettle["sown_h"] = a.clock.hours - 1.45 * PlantGrowth._grow_h(nd)
	var nid := a.entities.add(nettle)
	t.check(PlantGrowth.stage(a.entities.get_entity(nid), a.clock.hours) == "flowering", "a test nettle patch is flowering")
	t._clear_inv()
	t._stand(Vector3(site.x + 3.5, site.y + 1, site.z))
	res = a.request_interact(1, {"kind": "entity", "id": nid})
	t.check(res.get("ok", false) and a.count_item(1, "nettle_seed") == 2, "gathering a flowering nettle patch also gives nettle seed")
	a.entities.remove(nid)
	# Wild cereals in the world.
	var cereals := 0
	var dand := 0
	for id in a.entities.entities:
		var e: Dictionary = a.entities.entities[id]
		if e["type"] == "plant" and str(e.get("species", "")) in ["wild_einkorn", "wild_barley"]:
			cereals += 1
		if e["type"] == "plant" and str(e.get("species", "")) == "dandelion":
			dand += 1
	t.check(cereals > 0 and BlockTextures.icon("einkorn_grain") != null and BlockTextures.icon("wooden_hoe") != null,
		"wild einkorn wheat and barley grow in the world (%d stands, %d dandelions), and the new items have icons" % [cereals, dand])
	w.set_block(b2.x, b2.y, b2.z, VoxelDefs.GRASS)
	a.work.erase(GameAuthority.work_key("till", b2))
	t._clear_inv()
	a.players[1]["pos"] = saved_pos
	raids["night_chance"] = raid_chance
	a.survival_frozen = false
