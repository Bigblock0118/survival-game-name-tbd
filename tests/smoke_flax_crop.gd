extends RefCounted
## Smoke checks for flax sown in plots (Block, question 1494): the seed from a
## seeding wild patch, sowing it on a tilled plot, growth, harvest (fresh stalks
## to ret, and seed back) and its art. Own file so parallel branches don't
## collide in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- flax: seed from wild patches, sown and grown in plots")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the flax tests")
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
	var item := GameData.item("flax_seed")
	t.check(str(item.get("sow", "")) == "wild_flax" and Farming.sows("flax_seed") == "wild_flax" and not Farming.crop_cfg("wild_flax").is_empty(),
		"flax seed sows wild flax, and the species has crop numbers")
	t.check(BlockTextures.icon("flax_seed") != null and VoxelItems.has_model("flax_seed"), "flax seed has an icon and a voxel ground model")
	# Seed from a seeding wild patch (not from a flowering one).
	var flax := Gathering.make_plant("wild_flax", Vector3(site.x + 3.5, site.y + 1, site.z + 1.5))
	var fd := GameData.plant("wild_flax")
	flax["sown_h"] = a.clock.hours - 1.65 * PlantGrowth._grow_h(fd)
	var fid := a.entities.add(flax)
	t.check(PlantGrowth.stage(a.entities.get_entity(fid), a.clock.hours) == "seeding", "a test flax patch is seeding")
	t._hold(ToolDefs.HAND)
	t._stand(Vector3(site.x + 3.5, site.y + 1, site.z))
	var res := a.request_interact(1, {"kind": "entity", "id": fid})
	t.check(res.get("ok", false) and a.count_item(1, "flax_seed") == 2 and a.count_item(1, "flax_stalks") >= 1,
		"gathering a seeding flax patch gives its seed with the stalks (%d seed)" % a.count_item(1, "flax_seed"))
	a.entities.remove(fid)
	var early := Gathering.make_plant("wild_flax", Vector3(site.x + 3.5, site.y + 1, site.z + 1.5))
	early["sown_h"] = a.clock.hours - 1.4 * PlantGrowth._grow_h(fd)
	t.check(Farming.wild_seeds(early, a.clock.hours).is_empty(), "a flax patch gives no seed before its bolls form")
	# Sow on a tilled plot, grow, harvest.
	w.set_block(b.x, b.y, b.z, Farming.tilled_id())
	var p := Farming.plot(a, b)
	for nk in SoilNutrients.keys():
		p[nk] = 0.9
	p["wet"] = 0.9
	w.set_block_data(b, Farming.KEY, p, a.clock.hours)
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z - 1.5))
	t._select("flax_seed")
	t.check(RightClick.sends(a, 1, "flax_seed", t._top_target(b)), "right-clicking flax seed onto a plot sows it")
	res = a.request_place(1, "", t._top_target(b))
	var cid := int(res.get("id", -1))
	var crop := a.entities.get_entity(cid)
	t.check(res.get("ok", false) and bool(crop.get("crop", false)) and crop.get("species", "") == "wild_flax" and a.count_item(1, "flax_seed") == 1,
		"a flax seed sows a crop of flax in the plot")
	res = a.request_interact(1, {"kind": "entity", "id": cid})
	t.check(not res.get("ok", false), "unripe flax can't be harvested yet")
	for i in 40:
		a.clock.hours += 12.0
		a.cure_now()
		var wp := Farming.plot(a, b)
		wp["wet"] = 0.9
		w.set_block_data(b, Farming.KEY, wp, a.clock.hours)
	crop = a.entities.get_entity(cid)
	t.check(float(crop.get("g", 0.0)) >= 1.0, "over game days the flax grows up (grown %.2f)" % float(crop.get("g", 0.0)))
	t._clear_inv()
	t._hold(ToolDefs.HAND)
	res = a.request_interact(1, {"kind": "entity", "id": cid})
	t.check(res.get("ok", false) and a.count_item(1, "flax_stalks") >= 2 and a.count_item(1, "flax_seed") >= 1 and a.entities.get_entity(cid).is_empty(),
		"E harvests the stand: %d flax stalks and %d seed back" % [a.count_item(1, "flax_stalks"), a.count_item(1, "flax_seed")])
	t.check(str(GameData.item("flax_stalks").get("spin", {}).get("needs", "")) == "retted", "grown stalks come fresh and still need retting before they spin")
	t._clear_inv()
	a.players[1]["pos"] = saved_pos
	raids["night_chance"] = raid_chance
	a.survival_frozen = false
