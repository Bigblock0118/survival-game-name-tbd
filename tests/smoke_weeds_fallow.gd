extends RefCounted
## Smoke checks for the soil's folk names, the weeds item and fallow plots
## (Block's answers to questions 2240, 2242 and 2245: leaf, root and ash
## strength; pulled weeds give an item; an unsown plot weeds over and,
## untended for a season, goes back to grass). Own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Soil strengths, weeds item and fallow plots (questions 2240, 2242, 2245)")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the weeds and fallow tests")
	if site.x < 0:
		return
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 2.5, site.y + 1, site.z - 1.5))
	var h0 := a.clock.hours
	var b := site
	# Till a plot: the reading names the three strengths by their folk names.
	t._hold("wooden_hoe")
	for i in 10:
		var r := a.request_place(1, "", t._top_target(b))
		if bool(r.get("completed", false)) or not r.get("ok", false):
			break
	t.check(Farming.is_tilled(w.get_block(b.x, b.y, b.z)), "the hoe tills a plot for the weeds tests")
	var p := Farming.plot(a, b)
	t.check(p.has("tend_h") and p.has("weed_h") and p.has("weed_p"), "a new plot keeps when it was tended and its own weed pressure (%s)" % str(p.keys()))
	var rd := Farming.reading(a, b, "wild_einkorn")
	t.check(rd.contains("Leaf strength") and rd.contains("root strength") and rd.contains("ash strength")
		and rd.contains("feeds mostly on leaf strength") and not rd.to_lower().contains("nitrogen") and not rd.to_lower().contains("potassium"),
		"the plot reading calls the nutrients leaf, root and ash strength (%s)" % rd)
	t.check(SoilNutrients.nutrient_name("n") == "leaf strength" and SoilNutrients.nutrient_name("p") == "root strength"
		and SoilNutrients.nutrient_name("k") == "ash strength", "leaf strength is n, root strength p, ash strength k; the keys stay")
	# Pulling weeds by hand gives the weeds item; a hoe clears the rest and gives more.
	p = Farming.plot(a, b)
	p["weed"] = 1.0
	p["weed_h"] = a.clock.hours
	w.set_block_data(b, Farming.KEY, p, a.clock.hours)
	t._hold(ToolDefs.HAND)
	var res := a.request_interact(1, t._top_target(b))
	var n1 := a.count_item(1, "weeds")
	t.check(res.get("ok", false) and res.get("action", "") == "weed" and n1 >= 1 and int(res.get("items", 0)) == n1,
		"pulling weeds by hand gives weeds (%d)" % n1)
	t._hold("wooden_hoe")
	res = a.request_place(1, "", t._top_target(b))
	var n2 := n1 + int(res.get("items", 0))   # holding the hoe emptied the slot the pulled weeds were in
	t.check(res.get("ok", false) and float(res.get("weed", 1.0)) == 0.0 and n2 > n1 and n2 == int(Weeds.cfg()["items_full"])
		and a.count_item(1, "weeds") == int(res.get("items", 0)),
		"hoeing the rest gives more weeds, %d for a whole plot (%d)" % [int(Weeds.cfg()["items_full"]), n2])
	# Pulling little and often gives no more than pulling once (Grok's review):
	# ten pulls of a few weeds each give what their sum is worth.
	t._hold(ToolDefs.HAND)
	var little := 0
	for i in 10:
		p = Farming.plot(a, b)
		p["weed"] = 0.06
		p["weed_h"] = a.clock.hours
		w.set_block_data(b, Farming.KEY, p, a.clock.hours)
		res = a.request_interact(1, t._top_target(b))
		little += int(res.get("items", 0))
	var worth := floori(10 * 0.06 * float(Weeds.cfg()["items_full"]) + 0.0001)
	t.check(little == worth, "ten small pulls give the weeds the plot's weeds are worth (%d, worth %d)" % [little, worth])
	t.check(Compost.units_of("weeds") > 0 and Husbandry.eats("goat").has("weeds") and Husbandry.eats("sheep").has("weeds"),
		"weeds go on the compost and feed kept goats and sheep")
	# A plot with nothing sown weeds over, about half as fast as a sown one.
	p = Farming.plot(a, b)
	p["weed"] = 0.0
	p["weed_h"] = a.clock.hours
	p["weed_p"] = 1.0
	w.set_block_data(b, Farming.KEY, p, a.clock.hours)
	var hw := a.clock.hours + 72.0
	var fl := Weeds.fallow_level(Farming.plot(a, b), hw)
	var grown := Climate.growing_hours(a.clock.hours, hw) / (float(Weeds.cfg()["grow_days"]) * 24.0)
	t.check(fl > 0.0 and absf(fl - grown * float(Weeds.cfg()["fallow_mult"])) < 0.01,
		"an unsown plot weeds over at %.1f of a sown plot's pace (%.2f in three days)" % [float(Weeds.cfg()["fallow_mult"]), fl])
	var old := {"weed": 0.2, "nut_h": a.clock.hours - 24.0}
	t.check(Weeds.fallow_level(old, a.clock.hours) >= 0.2 and Weeds.untended_h(old, a.clock.hours) == 24.0,
		"a plot record from before reads its weeds and untended time from when it was last worked")
	# Untended for a season with nothing growing, it goes back to grass.
	var wild := Weeds.wild_h()
	t.check(absf(wild - Calendar.season_days() * 24.0 * float(Weeds.cfg()["wild_seasons"])) < 0.01, "a plot goes wild after %d untended days" % roundi(wild / 24.0))
	p = Farming.plot(a, b)
	p["tend_h"] = a.clock.hours - wild * 0.5
	w.set_block_data(b, Farming.KEY, p, a.clock.hours)
	t.check(Farming.reading(a, b).contains("goes back to grass"), "a plot left untended a while says when it goes back to grass (%s)" % Farming.reading(a, b))
	t.check(not Farming.go_wild(a, b) and Farming.is_tilled(w.get_block(b.x, b.y, b.z)), "half a season untended, it is still a plot")
	# A crop standing keeps it a plot, however long since.
	var b2 := b + Vector3i(2, 0, 0)
	w.set_block(b2.x, b2.y, b2.z, Farming.tilled_id())
	var p2 := Farming.plot(a, b2)
	w.set_block_data(b2, Farming.KEY, p2, a.clock.hours)
	a.give(1, "einkorn_grain", 2)
	t._select("einkorn_grain")
	var rs := a.request_place(1, "", t._top_target(b2))
	var cid := int(rs.get("id", -1))
	p2 = Farming.plot(a, b2)
	p2["tend_h"] = a.clock.hours - wild * 2.0
	w.set_block_data(b2, Farming.KEY, p2, a.clock.hours)
	t.check(rs.get("ok", false) and not Farming.go_wild(a, b2) and Farming.is_tilled(w.get_block(b2.x, b2.y, b2.z)),
		"a plot with a crop standing never goes wild")
	a.entities.remove(cid)
	p2 = Farming.plot(a, b2)
	Farming.tend(p2, a.clock.hours)
	w.set_block_data(b2, Farming.KEY, p2, a.clock.hours)
	# Tilling put the plot on the bare ground watch; a season untended and
	# the grass creeping back takes it.
	p = Farming.plot(a, b)
	p["tend_h"] = a.clock.hours - wild - 1.0
	w.set_block_data(b, Farming.KEY, p, a.clock.hours)
	PlantSpread.note_edits(a)
	t.check((a.grass["bare"] as Dictionary).has(Vector2i(b.x, b.z)), "a tilled plot is watched for going back to grass")
	PlantSpread.creep_grass(a, 6.0)
	t.check(w.get_block(b.x, b.y, b.z) == VoxelDefs.GRASS and w.get_block_data(b, Farming.KEY).is_empty()
		and not (a.grass["bare"] as Dictionary).has(Vector2i(b.x, b.z)),
		"a plot untended for a season goes back to grass, and its record with it")
	# Feeding a plot counts as tending it.
	p2 = Farming.plot(a, b2)
	p2["tend_h"] = a.clock.hours - wild - 1.0
	w.set_block_data(b2, Farming.KEY, p2, a.clock.hours)
	a.give(1, "wood_ash", 1)
	t._select("wood_ash")
	rs = a.request_place(1, "", t._top_target(b2))
	t.check(rs.get("ok", false) and absf(float(Farming.plot(a, b2).get("tend_h", -1.0)) - a.clock.hours) < 0.01 and not Farming.go_wild(a, b2),
		"spreading ash on a plot tends it, so it stays a plot")
	for pb in [b, b2]:
		w.set_block(pb.x, pb.y, pb.z, VoxelDefs.GRASS)
	a.clock.hours = h0
	t._clear_inv()
