extends RefCounted
## Smoke checks for rain gear (Block, question 204: "all three", early to
## later): the grass rain cape, the birch bark rain cape and oiled leather.
## Own file so parallel branches don't collide in smoke_test.gd; run from
## there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- rain gear: grass and birch bark rain capes, oiled leather")
	var a: GameAuthority = t.authority
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the rain gear tests")
	for id in ["grass_rain_cape", "bark_rain_cape"]:
		var d := GameData.item(id)
		t.check(str(d.get("wear", "")) == "jacket" and Clothing.is_clothing(id) and PlayerModel.has_model(id)
			and BlockTextures.icon(id) != null, "%s is worn in the jacket slot, with an icon and a body model" % ItemDefs.item_name(id))
		var m := PlayerModel.build({"jacket": id})
		t.check(PeopleRig.worn_layer(m, {"grass_rain_cape": "cape_grass", "bark_rain_cape": "cape_bark"}[id]) != null, "the body model wears the %s" % ItemDefs.item_name(id).to_lower())
		m.free()
	var grass := Quality.make_stack("grass_rain_cape")
	var bark := Quality.make_stack("bark_rain_cape")
	var fur := Quality.make_stack("fur_cloak")
	var tunic := Quality.make_stack("leather_tunic")
	t.check(Weather.rain_shed([fur]) == 0.0 and Weather.rain_shed([grass]) > 0.5 and Weather.rain_shed([bark]) > Weather.rain_shed([grass]),
		"a grass cape sheds most rain (%.0f%%), birch bark more (%.0f%%), a fur cloak none" % [Weather.rain_shed([grass]) * 100.0, Weather.rain_shed([bark]) * 100.0])
	t.check(int(GameData.item("bark_rain_cape")["durability"]) > int(GameData.item("grass_rain_cape")["durability"]),
		"the bark cape lasts longer than the grass one (early to later)")
	t.check(not Clothing.treatable(grass) and not Clothing.treatable(bark) and Clothing.treatable(tunic), "fat or wax oils leather, not a grass or bark cape")
	var w := {"precip": 1.0, "kind": "rain"}
	t.check(Weather.wet_per_hour(w, Weather.rain_shed([grass])) < Weather.wet_per_hour(w, 0.0) * 0.5, "in a cape you soak far more slowly")
	# Oiled leather: tallow rubbed into a leather tunic.
	t._clear_inv()
	var inv := a.inventory(1)
	a.give_stack(1, tunic)
	a.give_stack(1, Quality.make_stack("tallow", 1))
	t._select("tallow")
	var r := a.request_place(1, "", {})
	var got = Inventory.stacks(inv).filter(func(pr: Array): return pr[1]["item"] == "leather_tunic")[0][1]
	t.check(r.get("action", "") == "treat" and bool(got.get("treated", false)), "tallow rubbed into a leather tunic oils it")
	var treated_fur := Quality.make_stack("fur_mitts")
	treated_fur["treated"] = true
	t.check(Weather.rain_shed([got]) > Weather.rain_shed([treated_fur]) and Weather.rain_shed([got]) < Weather.rain_shed([grass]),
		"oiled leather sheds rain (%.0f%%), more than treated fur (%.0f%%), less than a cape" % [Weather.rain_shed([got]) * 100.0, Weather.rain_shed([treated_fur]) * 100.0])
	t._clear_inv()
	# Making them: the bark cape is stitched in steps, the grass cape woven.
	t.check(str(GameData.recipe("grass_rain_cape").get("kind", "")) == "weave" and str(GameData.recipe("grass_rain_cape_reeds").get("kind", "")) == "weave",
		"the grass cape is twined on a weaving pattern, from cut grass or reeds")
	var saved_pos: Vector3 = a.players[1]["pos"]
	t._stand(Vector3(site.x + 3.5, site.y + 1, site.z + 1.5))
	t._give_raw("birch_bark", "birch_bark", "fresh", 6)
	a.give_stack(1, Quality.make_stack("root_lashing", 4))
	a.give_stack(1, Quality.make_stack("chert_flake", 1))
	t._select("birch_bark")
	var wp := a.request_place(1, "", t._top_target(site))
	var wid: int = wp.get("id", -1)
	var ch := a.request_craft_choose(1, wid, "bark_rain_cape")
	t.check(ch.get("ok", false), "birch bark laid down can become a rain cape (%s)" % str(ch) + " " + str(wp))
	t._hold_last("chert_flake")
	var res: Dictionary = t._work_until_done(wid)
	t.check(res.get("completed", false) and a.count_item(1, "bark_rain_cape") == 1 and a.count_item(1, "root_lashing") == 0,
		"six bark sheets and four root lashings stitch into a birch bark rain cape (%s)" % res.get("reason", ""))
	t._clear_inv()
	t._stand(saved_pos)
