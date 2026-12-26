extends RefCounted
## Smoke checks for three soil nutrients, crop rotation and weeds (Block,
## question 2211, 2026-12-22: "three nutrients plus weeds"; SoilNutrients,
## Weeds). Own file so parallel branches don't collide in smoke_test.gd;
## run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Soil nutrients, rotation and weeds (question 2211)")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the soil nutrient tests")
	if site.x < 0:
		return
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 2.5, site.y + 1, site.z - 1.5))
	var h0 := a.clock.hours
	# Data: every crop feeds on one of three nutrients, and rotating is possible.
	t.check(SoilNutrients.keys().size() == 3 and SoilNutrients.feeds("wild_einkorn") == "n" and SoilNutrients.feeds("wild_flax") == "k"
		and SoilNutrients.feeds("ramps") == "p", "three soil nutrients; einkorn feeds on nitrogen, flax on potassium, ramps on phosphorus")
	# Tilling makes a plot with three nutrients near the soil's own levels.
	var b := site
	t._hold("wooden_hoe")
	for i in 10:
		var r := a.request_place(1, "", t._top_target(b))
		if bool(r.get("completed", false)) or not r.get("ok", false):
			break
	var p := Farming.plot(a, b)
	var base: Dictionary = p.get("base", {})
	t.check(Farming.is_tilled(w.get_block(b.x, b.y, b.z)) and p.has("n") and p.has("p") and p.has("k") and base.size() == 3,
		"a tilled plot keeps nitrogen, phosphorus and potassium and the soil's own level of each (%s)" % str(base))
	var rd := Farming.reading(a, b, "wild_einkorn")
	t.check(rd.contains("Leaf strength") and rd.contains("root strength") and rd.contains("ash strength") and rd.contains("feeds mostly on leaf strength"),
		"the plot reading names all three and what the crop feeds on (%s)" % rd)
	# The harvest draws mostly on the nutrient the crop feeds on.
	var q := {"n": 0.6, "p": 0.6, "k": 0.6, "base": {"n": 0.6, "p": 0.6, "k": 0.6}, "nut_h": h0, "sown": true}
	var drawn := SoilNutrients.on_harvest(q, "wild_einkorn", h0)
	var draw := float(Farming.crop_cfg("wild_einkorn")["draw"])
	t.check(drawn == "n" and absf(float(q["n"]) - (0.6 - draw)) < 0.001 and float(q["p"]) > float(q["n"]) and float(q["p"]) < 0.6 and not bool(q["sown"]),
		"an einkorn harvest takes most of its draw from nitrogen, a little from the others (n %.2f, p %.2f)" % [float(q["n"]), float(q["p"])])
	# Rotation: a plot worn out of nitrogen still suits flax.
	var worn := {"n": 0.1, "p": 0.6, "k": 0.6, "base": {"n": 0.6, "p": 0.6, "k": 0.6}, "nut_h": h0, "fert": {}}
	var f_ein := SoilNutrients.fertility(worn, h0, "wild_einkorn")
	var f_flax := SoilNutrients.fertility(worn, h0, "wild_flax")
	t.check(f_flax > f_ein + 0.2, "a plot worn out of nitrogen is poor for einkorn but still good for flax (%.2f vs %.2f): rotating crops pays" % [f_ein, f_flax])
	# Fallow: nutrients creep back toward the soil's level, faster with nothing sown.
	var half := float(SoilNutrients.cfg()["recover_half_h"])
	var fallow := SoilNutrients.level(worn, "n", h0 + half)
	var under := worn.duplicate(true)
	under["sown"] = true
	var cropped := SoilNutrients.level(under, "n", h0 + half)
	t.check(absf(fallow - 0.35) < 0.01 and cropped > 0.1 and cropped < fallow,
		"a fallow plot gets half its lost nitrogen back in %d game days (%.2f), more slowly under a crop (%.2f)" % [roundi(half / 24.0), fallow, cropped])
	t.check(Farming.reading(a, b, "wild_einkorn").length() > 0 and SoilNutrients.best_fertilizer("k") == "wood_ash" and SoilNutrients.best_fertilizer("p") == "bone_meal",
		"the best fertilizer for potassium is wood ash, for phosphorus bone meal")
	# Fertilizers feed the nutrients in their own mix.
	var before := Farming.plot(a, b)
	var k0 := SoilNutrients.with_fert(before, "k", a.clock.hours)
	var n0 := SoilNutrients.with_fert(before, "n", a.clock.hours)
	a.give(1, "wood_ash", 1)
	t._select("wood_ash")
	var res := a.request_place(1, "", t._top_target(b))
	var after := Farming.plot(a, b)
	t.check(res.get("ok", false) and SoilNutrients.with_fert(after, "k", a.clock.hours) > k0 + 0.1 and absf(SoilNutrients.with_fert(after, "n", a.clock.hours) - n0) < 0.001,
		"wood ash raises potassium (%.2f -> %.2f) and not nitrogen" % [k0, SoilNutrients.with_fert(after, "k", a.clock.hours)])
	a.give(1, "manure", 1)
	t._select("manure")
	res = a.request_place(1, "", t._top_target(b))
	after = Farming.plot(a, b)
	t.check(res.get("ok", false) and SoilNutrients.with_fert(after, "n", a.clock.hours) > n0 + 0.15, "manure raises nitrogen most")
	# Weeds: pressure from the wild ground round a plot.
	var pr_grass := Weeds.pressure(w, b + Vector3i(2, 0, 0))
	t.check(pr_grass > 0.7, "a plot in grassland has strong weed pressure (%.2f)" % pr_grass)
	# Sow two plots alike; weeds on one slow its crop.
	var b1 := b + Vector3i(2, 0, 0)
	var b2 := b + Vector3i(4, 0, 0)
	var same := Farming.plot(a, b)
	for pb in [b1, b2]:
		w.set_block(pb.x, pb.y, pb.z, Farming.tilled_id())
		w.set_block_data(pb, Farming.KEY, same.duplicate(true), a.clock.hours)
	a.give(1, "einkorn_grain", 4)
	t._select("einkorn_grain")
	var r1 := a.request_place(1, "", t._top_target(b1))
	var r2 := a.request_place(1, "", t._top_target(b2))
	var c1 := int(r1.get("id", -1))
	var c2 := int(r2.get("id", -1))
	var e1 := a.entities.get_entity(c1)
	var e2 := a.entities.get_entity(c2)
	t.check(r1.get("ok", false) and r2.get("ok", false) and float(e1.get("weed_p", 0.0)) > 0.5 and bool(Farming.plot(a, b1).get("sown", false)),
		"sowing takes the weed pressure onto the crop and marks the plot sown (%.2f)" % float(e1.get("weed_p", 0.0)))
	e2["weed_p"] = 0.0   # the clean plot never gets weeds
	a.cure_now()   # the test site's cell joins the active area now, so run alone the next pass steps it the whole 48 hours
	a.clock.hours += 48.0
	a.cure_now()
	e1 = a.entities.get_entity(c1)
	e2 = a.entities.get_entity(c2)
	var w1 := float(e1.get("weed", 0.0))
	t.check(w1 > 0.15 and float(e2.get("weed", 0.0)) == 0.0, "over two game days weeds come up in the sown plot (%.2f)" % w1)
	e1["weed"] = 0.9
	var g1 := float(e1.get("g", 0.0))
	var g2 := float(e2.get("g", 0.0))
	a.clock.hours += 24.0
	a.cure_now()
	e1 = a.entities.get_entity(c1)
	e2 = a.entities.get_entity(c2)
	t.check(float(e1["g"]) - g1 < (float(e2["g"]) - g2) * 0.7, "a weedy crop grows more slowly than a clean one (%.3f vs %.3f a day)" % [float(e1["g"]) - g1, float(e2["g"]) - g2])
	t.check(Farming.reading(a, b1).contains("Weeds"), "the plot reading shows its weeds (%s)" % Farming.reading(a, b1))
	# E pulls weeds by hand; a hoe clears them.
	t._hold(ToolDefs.HAND)
	var wb := float(e1["weed"])
	res = a.request_interact(1, {"kind": "entity", "id": c1})
	e1 = a.entities.get_entity(c1)
	t.check(res.get("ok", false) and res.get("action", "") == "weed" and float(e1["weed"]) < wb - 0.3 and not e1.is_empty(),
		"E on a weedy growing crop pulls weeds by hand (%.2f -> %.2f)" % [wb, float(e1["weed"])])
	t._hold("wooden_hoe")
	t.check(Farming.hint(a, "wooden_hoe", {"kind": "entity", "id": c1})[1].begins_with("Hoe the weeds"), "a hoe over a weedy plot offers to hoe the weeds")
	res = a.request_place(1, "", {"kind": "entity", "id": c1})
	e1 = a.entities.get_entity(c1)
	t.check(res.get("ok", false) and float(e1["weed"]) == 0.0, "a wooden hoe clears the weeds in a stroke (%s)" % str(res))
	# Weeds stay on the plot after the harvest and go onto the next crop.
	e1["weed"] = 0.5
	e1["g"] = 1.0
	e1["fit_sum"] = 0.8
	t._hold(ToolDefs.HAND)
	res = a.request_interact(1, {"kind": "entity", "id": c1})
	var pa := Farming.plot(a, b1)
	t.check(res.get("ok", false) and res.get("drawn", "") == "n" and absf(float(pa.get("weed", 0.0)) - 0.5) < 0.001 and not bool(pa.get("sown", true)),
		"after the harvest the weeds stay on the plot and it lies fallow (weeds %.2f)" % float(pa.get("weed", 0.0)))
	res = a.request_interact(1, t._top_target(b1))
	t.check(res.get("ok", false) and res.get("action", "") == "weed" and float(Farming.plot(a, b1).get("weed", 1.0)) < 0.5,
		"E on a bare weedy plot pulls weeds too")
	a.entities.remove(c2)
	for pb in [b, b1, b2]:
		w.set_block(pb.x, pb.y, pb.z, VoxelDefs.GRASS)
	a.clock.hours = h0
	t._clear_inv()
