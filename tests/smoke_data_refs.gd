extends RefCounted
## Keep the real database intact. Break one reference at a time in a tiny
## database, including a live item outside the husbandry lists.


static func run(t) -> void:
	var db := {
		"items": {"ok": {
			"grinds_into": "ok", "bakes_into": "ok", "draws_into": {"item": "ok"},
			"saws_into": {"item": "ok"}, "mould": {"casts": "ok"},
			"water_paint": {"makes": "ok", "uses": {"ok": 1}}, "live": {"species": "hare"},
		}},
		"animals": {"species": {"hare": {}}},
		"survival": {"machines": {"rope_walk": {"lays": {"rope": {"item": "ok"}}}}},
		"metal": {"tin": {"item": "ok", "washed": "ok"}},
		"discovery": {"camps": {"found_map": {"item": "ok"}}},
		"plants": {"species": {"flax": {"seeds": {"item": "ok"}, "crop": {"seed": "ok"}}}},
		"fire": {
			"kiln": {"lime_makes": "ok", "brick_item": "ok", "seal_item": "ok", "lime_item": "ok"},
			"stew": {"item": "ok"}, "oven": {"cob_item": "ok", "roast_items": ["ok"]},
			"pottery": {"tempers": [{"item": "ok"}], "burnish_tool": "ok", "pack_item": "ok"},
		},
		"forms": {"forms": {"axe": {}}},
		"materials": {"bronze": {"category": "metal"}, "oak": {"category": "wood"}},
		"recipes": {"cut": {"form": "axe", "stages": [{"form": "axe"}], "metals": ["bronze"]}},
	}
	var errors: Array[String] = []
	DataRefs.new().validate(db, errors)
	t.check(errors.is_empty(), "valid references pass: %s" % str(errors))
	var cases := {
		"items": ["ok.grinds_into", "ok.bakes_into", "ok.draws_into.item", "ok.saws_into.item",
			"ok.mould.casts", "ok.water_paint.makes", "ok.water_paint.uses", "ok.live.species"],
		"survival": ["machines.rope_walk.lays.rope.item"],
		"metal": ["tin.item", "tin.washed"],
		"discovery": ["camps.found_map.item"],
		"plants": ["species.flax.seeds.item", "species.flax.crop.seed"],
		"fire": ["kiln.lime_makes", "kiln.brick_item", "kiln.seal_item", "kiln.lime_item",
			"stew.item", "oven.cob_item", "oven.roast_items", "pottery.tempers.0.item",
			"pottery.burnish_tool", "pottery.pack_item"],
		"recipes": ["cut.form", "cut.stages.0.form", "cut.metals"],
	}
	for file in cases:
		for path in cases[file]:
			_bad(t, db.duplicate(true), file, path, "typo")
	_bad(t, db, "recipes", "cut.metals", "oak")


static func _bad(t, db: Dictionary, file: String, path: String, id: String) -> void:
	var row: Variant = db[file]
	var keys := path.split(".")
	for i in keys.size() - 1:
		row = row[int(keys[i])] if row is Array else row[keys[i]]
	var key := keys[-1]
	if key == "uses":
		row[key] = {id: 1}
	elif row[key] is Array:
		row[key][0] = id
	else:
		row[key] = id
	var errors: Array[String] = []
	DataRefs.new().validate(db, errors)
	var label := file + ".json " + path.replace(".0.", "[0].")
	t.check(errors.size() == 1 and errors[0].contains(file + ".json")
		and errors[0].contains(label.get_slice(" ", 1)) and errors[0].contains(id),
		"%s rejects %s: %s" % [label, id, str(errors)])
