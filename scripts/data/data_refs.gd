class_name DataRefs
extends RefCounted
## Cross-references in the merged data. Only check keys the reader will use.

var _items: Dictionary
var _errors: Array[String]


func validate(db: Dictionary, errors: Array[String]) -> void:
	_errors = errors
	_items = db["items"]
	_processes(db)
	_stations(db["fire"])
	_recipes(db)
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


func _processes(db: Dictionary) -> void:
	var species: Dictionary = db["animals"].get("species", {})
	for id in _items:
		var row: Dictionary = _items[id]
		var path := "items.json items.%s" % id
		_fields(row, path, ["grinds_into", "bakes_into"])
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


func _recipes(db: Dictionary) -> void:
	var forms: Dictionary = db["forms"].get("forms", {})
	var metals := {}
	for id in db["materials"]:
		if db["materials"][id].get("category", "") == "metal":
			metals[id] = true
	for id in db["recipes"]:
		var row: Dictionary = db["recipes"][id]
		var path := "recipes.json recipes.%s" % id
		for metal in row.get("metals", []):
			_check(path + ".metals", str(metal), metals)
		if str(row.get("form", "")) != "":
			_check(path + ".form", str(row.form), forms)
		var stages: Array = row.get("stages", [])
		for i in stages.size():
			if str(stages[i].get("form", "")) != "":
				_check(path + ".stages[%d].form" % i, str(stages[i].form), forms)
