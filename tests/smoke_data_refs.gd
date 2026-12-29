extends RefCounted
## Keep the real database intact. Break one reference at a time in a tiny
## database, including a live item outside the husbandry lists.


static func run(t) -> void:
	var db := {
		"items": {"ok": {
			"grinds_into": "ok", "bakes_into": "ok", "kiln_bakes_to": "ok",
			"greenware": {"fires_into": "ok", "dries_into": "ok"},
			"draws_into": {"item": "ok"},
			"saws_into": {"item": "ok"}, "mould": {"casts": "ok"},
			"water_paint": {"makes": "ok", "uses": {"ok": 1}}, "live": {"species": "hare"},
		}},
		"animals": {"species": {"hare": {}}, "traps": {"fish_trap": {}}},
		"survival": {"machines": {"rope_walk": {"lays": {"rope": {"item": "ok"}}}}},
		"metal": {
			"tin": {"item": "ok", "washed": "ok"},
			"bloomery": {"clay_item": "ok", "tuyere_item": "ok"},
		},
		"discovery": {"camps": {"found_map": {"item": "ok"}}},
		"plants": {"species": {"flax": {"seeds": {"item": "ok"}, "crop": {"seed": "ok"}}}},
		"fire": {
			"kiln": {"lime_makes": "ok", "brick_item": "ok", "seal_item": "ok", "lime_item": "ok"},
			"stew": {"item": "ok"}, "oven": {"cob_item": "ok", "roast_items": ["ok"]},
			"pottery": {"tempers": [{"item": "ok"}], "burnish_tool": "ok", "pack_item": "ok"},
		},
		"forms": {"forms": {"axe": {}}},
		"materials": {"bronze": {"category": "metal"}, "oak": {"category": "wood"}},
		"recipes": {"cut": {"form": "axe", "stages": [{"form": "axe"}], "metals": ["bronze"],
			"stones": ["oak"]}},
	}
	for id in Mending.AWLS + Mending.THREADS:
		db["items"][id] = {}
	_action_cases(t, db)
	var errors: Array[String] = []
	DataRefs.new().validate(db, errors, db.get("trade", {}))
	t.check(errors.is_empty(), "valid references pass: %s" % str(errors))
	var cases := {
		"items": ["ok.grinds_into", "ok.bakes_into", "ok.kiln_bakes_to",
			"ok.greenware.fires_into", "ok.greenware.dries_into",
			"ok.draws_into.item", "ok.saws_into.item",
			"ok.mould.casts", "ok.water_paint.makes", "ok.water_paint.uses", "ok.live.species"],
		"survival": ["machines.rope_walk.lays.rope.item"],
		"metal": ["tin.item", "tin.washed", "bloomery.clay_item", "bloomery.tuyere_item"],
		"discovery": ["camps.found_map.item"],
		"plants": ["species.flax.seeds.item", "species.flax.crop.seed"],
		"fire": ["kiln.lime_makes", "kiln.brick_item", "kiln.seal_item", "kiln.lime_item",
			"stew.item", "oven.cob_item", "oven.roast_items", "pottery.tempers.0.item",
			"pottery.burnish_tool", "pottery.pack_item"],
		"recipes": ["cut.form", "cut.stages.0.form", "cut.metals", "cut.stones"],
	}
	for file in cases:
		for path in cases[file]:
			_bad(t, db.duplicate(true), file, path, "typo")
	_bad(t, db.duplicate(true), "recipes", "cut.metals", "oak")
	for pair in [["AWLS", Mending.AWLS[0]], ["THREADS", Mending.THREADS[0]]]:
		var missing := db.duplicate(true)
		missing["items"].erase(pair[1])
		var merrs: Array[String] = []
		DataRefs.new().validate(missing, merrs, missing.get("trade", {}))
		t.check(merrs.size() == 1 and merrs[0].contains("mending.gd " + pair[0])
			and merrs[0].contains(pair[1]),
			"mending.gd %s rejects missing %s: %s" % [pair[0], pair[1], str(merrs)])


static func _bad(t, db: Dictionary, file: String, path: String, id: String) -> void:
	var row: Variant = db[file]
	var keys := path.split(".")
	for i in keys.size() - 1:
		row = row[int(keys[i])] if row is Array else row[keys[i]]
	var key := keys[-1]
	if key == "uses" or path.ends_with("mould.needs"):
		row[key] = {id: 1}
	elif row[key] is Array:
		row[key][0] = id
	else:
		row[key] = id
	var errors: Array[String] = []
	DataRefs.new().validate(db, errors, db.get("trade", {}))
	var label := file + ".json " + path.replace(".0.", "[0].")
	t.check(errors.size() == 1 and errors[0].contains(file + ".json")
		and errors[0].contains(label.get_slice(" ", 1)) and errors[0].contains(id),
		"%s rejects %s: %s" % [label, id, str(errors)])


static func _action_cases(t, db: Dictionary) -> void:
	var cases := {
		"survival": {
			"spoilage.pickling.jar_items": ["ok"], "spoilage.pickling.never": ["ok"],
			"spoilage.salting.food_items": ["ok"], "spoilage.salting.hides_rot_into": ["ok"],
			"spoilage.salting.cheese_items": ["ok"], "soaking_jars.bark": "ok",
			"soaking_jars.jar_items": ["ok"], "power.belt.items": ["ok"], "mills.grinds": ["ok"],
			"hydration.liquids.linseed_oil.finish.items": ["ok"],
			"hydration.liquids.rendered_fat.melts": ["ok"],
			"hydration.liquids.curds_whey.dairy.strains.item": "ok",
		},
		"fire": {"fuel_once_going": ["ok"], "heat_treat.items": ["ok"], "stew.thickeners": ["ok"]},
		"items": {
			"ok.tool.split.needs": "ok", "ok.drive_in": "ok", "ok.mould.needs": {"ok": 1},
			"ok.mould.metals": ["bronze"], "ok.pot_lid.closes": ["ok"], "ok.lop.tools": ["carve"],
			"ok.tap.bore_with": ["stitch"], "ok.quarried.from": "granite",
			"ok.spin.material": "oak", "ok.tool.ignite.spark.stones": ["oak"],
		},
		"metal": {"smith_tongs.item": "ok", "smelting.dross.items": ["ok"],
			"smelting.dross.skim_with": ["ok"], "smelting.pour_tongs.heavy": ["ok"]},
		"animals": {"weirs.piece": "ok", "footprints.mud_on": ["dirt"],
			"fish_ponds.live_traps": ["fish_trap"], "tidal_weirs.traps": ["fish_trap"]},
		"trade": {"band.wear.all.shirt": "ok", "band.wear.cold.hat": "ok",
			"band.wear.mats.shirt": "oak", "band.wear.furs": ["oak"], "band.copper_carried": ["o"]},
		"discovery": {"old_sites.kinds.mound.earth": "dirt", "old_sites.kinds.heap.rubble": "granite_rubble"},
		"plants": {"reaping.sweeps": ["flax"], "trails.trample": ["flax"]},
	}
	db["trade"] = {}
	for file in cases:
		for path in cases[file]:
			var row: Dictionary = db[file]
			var keys: PackedStringArray = path.split(".")
			for i in keys.size() - 1:
				row = row.get_or_add(keys[i], {})
			row[keys[-1]] = cases[file][path]
			_bad(t, db.duplicate(true), file, path, "typo")
	_bad(t, db.duplicate(true), "items", "ok.mould.metals", "oak")
	db.items.ok.quarried = [{"from": "granite"}]
	_bad(t, db.duplicate(true), "items", "ok.quarried.0.from", "typo")
