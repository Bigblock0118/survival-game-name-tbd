class_name DataRefs
extends RefCounted
## Cross-references in the merged data. Only check keys the reader will use.

var _items: Dictionary
var _errors: Array[String]


func validate(db: Dictionary, errors: Array[String], trade: Dictionary) -> void:
	_errors = errors
	_items = db["items"]
	var metals := {}
	for id in db["materials"]:
		if db["materials"][id].get("category", "") == "metal":
			metals[id] = true
	var blocks := {}
	for id in BlockRegistry.tables()["type_names"]:
		blocks[id] = true
	_actions(db, trade)
	_ground(db, blocks)
	_processes(db, blocks, metals)
	_stations(db["fire"])
	_recipes(db, metals)
	_mending()
	_fields(db["metal"].get("tin", {}), "metal.json tin", ["item", "washed"])
	var camps: Dictionary = db["discovery"].get("camps", {})
	_fields(camps.get("found_map", {}), "discovery.json camps.found_map", ["item"])
	var plants: Dictionary = db["plants"].get("species", {})
	for id in plants:
		var path := "plants.json species.%s" % id
		_fields(plants[id].get("seeds", {}), path + ".seeds", ["item"])
		_fields(plants[id].get("crop", {}), path + ".crop", ["seed"])


func _check(path: String, id: String, known: Dictionary) -> void:
	if not known.has(id):
		_errors.append("%s: unknown id '%s'" % [path, id])


func _fields(row: Dictionary, path: String, keys: Array) -> void:
	for key in keys:
		if row.has(key):
			_check(path + "." + key, str(row[key]), _items)


func _processes(db: Dictionary, blocks: Dictionary, metals: Dictionary) -> void:
	var actions := {}
	for action in GameData.TOOL_ACTIONS:
		actions[action] = true
	var species: Dictionary = db["animals"].get("species", {})
	for id in _items:
		var row: Dictionary = _items[id]
		var path := "items.json items.%s" % id
		_fields(row, path, ["drive_in"])
		_fields(row.get("tool", {}).get("split", {}), path + ".tool.split", ["needs"])
		_refs(row.get("pot_lid", {}), path + ".pot_lid", ["closes"], _items)
		_refs(row.get("lop", {}), path + ".lop", ["tools"], actions)
		_refs(row.get("tap", {}), path + ".tap", ["bore_with"], actions)
		var entries := Salvage.quarry_entries(row)
		for i in entries.size():
			var suffix := "[%d]" % i if row.quarried is Array else ""
			_refs(entries[i], path + ".quarried" + suffix, ["from"], blocks)
		var mould: Dictionary = row.get("mould", {})
		for part in mould.get("needs", {}):
			_check(path + ".mould.needs", str(part), _items)
		_refs(mould, path + ".mould", ["metals"], metals)
		_refs(row.get("spin", {}), path + ".spin", ["material"], db["materials"])
		_refs(row.get("tool", {}).get("ignite", {}).get("spark", {}),
			path + ".tool.ignite.spark", ["stones"], db["materials"])
		_fields(row, path, ["grinds_into", "bakes_into", "kiln_bakes_to"])
		_fields(row.get("greenware", {}), path + ".greenware", ["fires_into", "dries_into"])
		for key in ["draws_into", "saws_into"]:
			_fields(row.get(key, {}), path + "." + key, ["item"])
		_fields(row.get("mould", {}), path + ".mould", ["casts"])
		var paint: Dictionary = row.get("water_paint", {})
		_fields(paint, path + ".water_paint", ["makes"])
		for ingredient in paint.get("uses", {}):
			_check(path + ".water_paint.uses", str(ingredient), _items)
		if row.has("live"):
			_check(path + ".live.species", str(row.live.get("species", "")), species)
	var machines: Dictionary = db["survival"].get("machines", {})
	var lays: Dictionary = machines.get("rope_walk", {}).get("lays", {})
	for id in lays:
		_fields(lays[id], "survival.json machines.rope_walk.lays.%s" % id, ["item"])


func _stations(fire: Dictionary) -> void:
	_fields(fire.get("stew", {}), "fire.json stew", ["item"])
	_fields(fire.get("kiln", {}), "fire.json kiln",
		["lime_makes", "brick_item", "seal_item", "lime_item"])
	var oven: Dictionary = fire.get("oven", {})
	_fields(oven, "fire.json oven", ["cob_item"])
	for id in oven.get("roast_items", []):
		_check("fire.json oven.roast_items", str(id), _items)
	var pottery: Dictionary = fire.get("pottery", {})
	_fields(pottery, "fire.json pottery", ["burnish_tool", "pack_item"])
	var tempers: Array = pottery.get("tempers", [])
	for i in tempers.size():
		_fields(tempers[i], "fire.json pottery.tempers[%d]" % i, ["item"])


func _recipes(db: Dictionary, metals: Dictionary) -> void:
	var forms: Dictionary = db["forms"].get("forms", {})
	for id in db["recipes"]:
		var row: Dictionary = db["recipes"][id]
		var path := "recipes.json recipes.%s" % id
		for metal in row.get("metals", []):
			_check(path + ".metals", str(metal), metals)
		for metal in row.get("not_metals", []):
			_check(path + ".not_metals", str(metal), metals)
		_refs(row, path, ["stones"], db["materials"])
		if str(row.get("form", "")) != "":
			_check(path + ".form", str(row.form), forms)
		var stages: Array = row.get("stages", [])
		for i in stages.size():
			if str(stages[i].get("form", "")) != "":
				_check(path + ".stages[%d].form" % i, str(stages[i].form), forms)


# Check optional leaf fields in their own namespaces. Some readers use a
# single id and others an array. Missing optional keys keep their defaults.
func _refs(row: Dictionary, path: String, keys: Array, known: Dictionary) -> void:
	for key in keys:
		if not row.has(key):
			continue
		var value: Variant = row[key]
		for id in (value if value is Array else [value]):
			_check(path + (" " if path.ends_with(".json") else ".") + key, str(id), known)


func _actions(db: Dictionary, trade: Dictionary) -> void:
	var survival: Dictionary = db["survival"]
	var spoil: Dictionary = survival.get("spoilage", {})
	_refs(spoil.get("pickling", {}), "survival.json spoilage.pickling", ["jar_items", "never"], _items)
	_refs(spoil.get("salting", {}), "survival.json spoilage.salting",
		["food_items", "hides_rot_into", "cheese_items"], _items)
	_refs(survival.get("soaking_jars", {}), "survival.json soaking_jars", ["bark", "jar_items"], _items)
	_refs(survival.get("power", {}).get("belt", {}), "survival.json power.belt", ["items"], _items)
	_refs(survival.get("mills", {}), "survival.json mills", ["grinds"], _items)
	var liquids: Dictionary = survival.get("hydration", {}).get("liquids", {})
	for id in liquids:
		var path := "survival.json hydration.liquids.%s" % id
		if not liquids[id] is Dictionary:
			continue
		var liquid: Dictionary = liquids[id]
		_refs(liquid.get("finish", {}), path + ".finish", ["items"], _items)
		_refs(liquid, path, ["melts"], _items)
		_fields(liquid.get("dairy", {}).get("strains", {}), path + ".dairy.strains", ["item"])
	var fire: Dictionary = db["fire"]
	_refs(fire, "fire.json", ["fuel_once_going"], _items)
	_refs(fire.get("heat_treat", {}), "fire.json heat_treat", ["items"], _items)
	_refs(fire.get("stew", {}), "fire.json stew", ["thickeners"], _items)
	var metal: Dictionary = db["metal"]
	_fields(metal.get("smith_tongs", {}), "metal.json smith_tongs", ["item"])
	_fields(metal.get("bloomery", {}), "metal.json bloomery", ["clay_item", "tuyere_item"])
	var smelt: Dictionary = metal.get("smelting", {})
	_refs(smelt.get("dross", {}), "metal.json smelting.dross", ["items", "skim_with"], _items)
	_refs(smelt.get("pour_tongs", {}), "metal.json smelting.pour_tongs", ["heavy"], _items)
	var animals: Dictionary = db["animals"]
	var traps: Dictionary = animals.get("traps", {})
	_fields(animals.get("weirs", {}), "animals.json weirs", ["piece"])
	_refs(animals.get("fish_ponds", {}), "animals.json fish_ponds", ["live_traps"], traps)
	_refs(animals.get("tidal_weirs", {}), "animals.json tidal_weirs", ["traps"], traps)
	_band(trade.get("band", {}), db["materials"])


func _band(band: Dictionary, materials: Dictionary) -> void:
	var wear: Dictionary = band.get("wear", {})
	for group in ["all", "cold", "mats"]:
		var slots: Dictionary = wear.get(group, {})
		_refs(slots, "trade.json band.wear." + group, slots.keys(), materials if group == "mats" else _items)
	_refs(wear, "trade.json band.wear", ["furs"], materials)
	# Settlements tests the start of the carried id (e.g. cast_).
	for prefix in band.get("copper_carried", []):
		var matches := false
		for id in _items:
			if str(prefix) != "" and str(id).begins_with(str(prefix)):
				matches = true
				break
		if not matches:
			_errors.append("trade.json band.copper_carried: unknown item prefix '%s'" % prefix)


func _ground(db: Dictionary, blocks: Dictionary) -> void:
	_refs(db["animals"].get("footprints", {}), "animals.json footprints", ["mud_on"], blocks)
	var kinds: Dictionary = db["discovery"].get("old_sites", {}).get("kinds", {})
	for id in kinds:
		_refs(kinds[id], "discovery.json old_sites.kinds.%s" % id, ["earth", "rubble"], blocks)
	var plants: Dictionary = db["plants"]
	var species: Dictionary = plants.get("species", {})
	_refs(plants.get("reaping", {}), "plants.json reaping", ["sweeps"], species)
	_refs(plants.get("trails", {}), "plants.json trails", ["trample"], species)


func _mending() -> void:
	for id in Mending.AWLS:
		_check("mending.gd AWLS", id, _items)
	for id in Mending.THREADS:
		_check("mending.gd THREADS", id, _items)
