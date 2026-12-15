class_name GameData
extends RefCounted
## Loads and validates data/materials.json and data/items.json once, on first
## use. Everything that describes materials, conditions, part roles, items,
## tools, quality constants and carrying rules comes from these files, so
## tuning needs no code changes. Problems are collected in `errors` (shown on
## the HUD and failed by the smoke test) instead of crashing.
## Main thread only.
##
## The loaded tables live in one Dictionary stored as Engine metadata and are
## read through functions. (Measured in M1: static vars of a class_name script
## can be re-initialised when another script first reads them, losing data
## loaded earlier.)

const MATERIALS_PATH := "res://data/materials.json"
const ITEMS_PATH := "res://data/items.json"
const CATEGORIES := ["bulk", "block", "tool", "container"]
const TOOL_ACTIONS := ["loosen", "break", "scoop", "cut", "chop"]

const META := "survival_game_data"


static func _db() -> Dictionary:
	if not Engine.has_meta(META):
		reload()
	return Engine.get_meta(META)


static func ensure_loaded() -> void:
	_db()


## (Re)load both files. Returns true when there were no errors.
static func reload() -> bool:
	var errors: Array[String] = []
	var m := _read(MATERIALS_PATH, errors)
	var it := _read(ITEMS_PATH, errors)
	var db := {
		"traits": m.get("traits", {}), "materials": m.get("materials", {}),
		"conditions": m.get("conditions", {}), "roles": m.get("roles", {}),
		"items": it.get("items", {}), "stages": it.get("stages", {}), "quality": it.get("quality", {}),
		"carry": it.get("carry", {}), "inventory": it.get("inventory", {}), "durability": it.get("durability", {}),
		"bare_hands": it.get("bare_hands", {}), "test_kit": it.get("test_kit", {}),
		"errors": errors,
	}
	Engine.set_meta(META, db)
	_validate(db, errors)
	for e in errors:
		push_warning("GameData: " + e)
	return errors.is_empty()


static func errors() -> Array[String]:
	return _db()["errors"]


static func items() -> Dictionary:
	return _db()["items"]


static func materials() -> Dictionary:
	return _db()["materials"]


static func conditions_of(category: String) -> Dictionary:
	return _db()["conditions"].get(category, {})


static func roles() -> Dictionary:
	return _db()["roles"]


static func quality_cfg() -> Dictionary:
	return _db()["quality"]


static func carry_cfg() -> Dictionary:
	return _db()["carry"]


static func durability_cfg() -> Dictionary:
	return _db()["durability"]


static func inventory_cfg() -> Dictionary:
	return _db()["inventory"]


static func bare_hands() -> Dictionary:
	return _db()["bare_hands"]


static func test_kit() -> Dictionary:
	return _db()["test_kit"]


static func _read(path: String, errors: Array[String]) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		errors.append("cannot open %s" % path)
		return {}
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		errors.append("%s line %d: %s" % [path.get_file(), json.get_error_line(), json.get_error_message()])
		return {}
	if typeof(json.data) != TYPE_DICTIONARY:
		errors.append("%s: top level must be an object" % path.get_file())
		return {}
	return json.data


static func _validate(db: Dictionary, errors: Array[String]) -> void:
	var traits: Dictionary = db["traits"]
	var materials: Dictionary = db["materials"]
	var conditions: Dictionary = db["conditions"]
	var roles: Dictionary = db["roles"]
	var items: Dictionary = db["items"]
	var stages: Dictionary = db["stages"]
	var quality: Dictionary = db["quality"]
	var carry: Dictionary = db["carry"]
	var test_kit: Dictionary = db["test_kit"]
	var _err := func(where: String, what: String) -> void:
		errors.append("%s: %s" % [where, what])
	for mid in materials:
		var md: Dictionary = materials[mid]
		var cat: String = md.get("category", "")
		if not conditions.has(cat):
			_err.call("material " + mid, "category '%s' has no conditions" % cat)
		for t in md.get("traits", {}):
			if not traits.has(t):
				_err.call("material " + mid, "unknown trait '%s'" % t)
	for cat in conditions:
		for cid in conditions[cat]:
			for t in conditions[cat][cid].get("mult", {}):
				if not traits.has(t):
					_err.call("condition %s/%s" % [cat, cid], "unknown trait '%s'" % t)
	for rid in roles:
		var rd: Dictionary = roles[rid]
		if not conditions.has(rd.get("category", "")):
			_err.call("role " + rid, "unknown category '%s'" % rd.get("category", ""))
		var total := 0.0
		for t in rd.get("weights", {}):
			if not traits.has(t):
				_err.call("role " + rid, "unknown trait '%s'" % t)
			total += float(rd["weights"][t])
		if absf(total - 1.0) > 0.001:
			_err.call("role " + rid, "weights add up to %.3f, not 1" % total)
	for k in ["tiers", "cap_above_weakest", "modifier_min", "modifier_max", "min", "max", "tool_speed_at_0", "tool_speed_at_100"]:
		if not quality.has(k):
			_err.call("quality", "missing '%s'" % k)
	for k in ["comfortable_kg", "heavy_kg", "slowest_speed", "no_sprint_above_kg"]:
		if not carry.has(k):
			_err.call("carry", "missing '%s'" % k)
	for sid in stages:
		if not stages[sid].has("ceiling"):
			_err.call("stage " + sid, "missing ceiling")
	for iid in items:
		_validate_item(iid, items[iid], db, errors)
	for k in ["at_q0", "at_q100"]:
		if not (db["durability"] as Dictionary).has(k):
			_err.call("durability", "missing '%s'" % k)
	if int(db["inventory"].get("hotbar", 0)) < 1:
		_err.call("inventory", "hotbar needs at least 1 slot")
	for area in ["hotbar"]:
		for iid in test_kit.get(area, []):
			if not items.has(iid):
				_err.call("test_kit", "unknown item '%s'" % iid)
	for iid in test_kit.get("ground", []):
		if not items.has(iid):
			_err.call("test_kit", "unknown item '%s'" % iid)


static func _validate_item(iid: String, d: Dictionary, db: Dictionary, errors: Array[String]) -> void:
	var materials: Dictionary = db["materials"]
	var conditions: Dictionary = db["conditions"]
	var roles: Dictionary = db["roles"]
	var stages: Dictionary = db["stages"]
	var _err := func(where: String, what: String) -> void:
		errors.append("%s: %s" % [where, what])
	var w := "item " + iid
	for k in ["name", "category", "weight", "stack"]:
		if not d.has(k):
			_err.call(w, "missing '%s'" % k)
	if not CATEGORIES.has(d.get("category", "")):
		_err.call(w, "unknown category '%s'" % d.get("category", ""))
	if d.has("material") and not materials.has(d["material"]):
		_err.call(w, "unknown material '%s'" % d["material"])
	if d.get("category", "") == "tool" and int(d.get("durability", 0)) < 1:
		_err.call(w, "tools need a durability (uses at quality 50)")
	if int(d.get("stack", 1)) < 1:
		_err.call(w, "stack must be at least 1")
	if d.has("stage") and not stages.has(d["stage"]):
		_err.call(w, "unknown stage '%s'" % d["stage"])
	for key in ["places_cell", "places_block"]:
		if d.has(key) and not VoxelDefs.NAMES.has(voxel_name(d[key])):
			_err.call(w, "%s '%s' is not a voxel material" % [key, d[key]])
	var parts: Array = d.get("parts", [])
	var total := 0.0
	for p in parts:
		var role: String = p.get("role", "")
		if not roles.has(role):
			_err.call(w, "unknown part role '%s'" % role)
			continue
		total += float(p.get("weight", 0.0))
		var dm: String = p.get("default", "")
		if not materials.has(dm):
			_err.call(w, "part default material '%s' unknown" % dm)
		elif materials[dm]["category"] != roles[role]["category"]:
			_err.call(w, "part default '%s' is not %s" % [dm, roles[role]["category"]])
		elif not conditions[roles[role]["category"]].has(p.get("default_condition", "")):
			_err.call(w, "part default condition '%s' unknown" % p.get("default_condition", ""))
	if not parts.is_empty() and absf(total - 1.0) > 0.001:
		_err.call(w, "part weights add up to %.3f, not 1" % total)
	if not parts.is_empty() and not d.has("stage"):
		_err.call(w, "items with parts need a stage")
	for a in d.get("tool", {}):
		if not TOOL_ACTIONS.has(a):
			_err.call(w, "unknown tool action '%s'" % a)
	if d.get("category", "") == "container" and int(d.get("container", {}).get("slots", 0)) < 1:
		_err.call(w, "container needs slots")


## "LOOSE_DIRT" -> "Loose dirt" (the VoxelDefs display name).
static func voxel_name(c: String) -> String:
	var s := c.to_lower().replace("_", " ")
	return s.substr(0, 1).to_upper() + s.substr(1)


static func voxel_id(const_name: String) -> int:
	return VoxelDefs.NAMES.find(voxel_name(const_name))


# --- accessors ---------------------------------------------------------------

static func item(id: String) -> Dictionary:
	return _db()["items"].get(id, {})


static func has_item(id: String) -> bool:
	return _db()["items"].has(id)


static func material(id: String) -> Dictionary:
	return _db()["materials"].get(id, {})


static func condition(category: String, id: String) -> Dictionary:
	return _db()["conditions"].get(category, {}).get(id, {})


static func role(id: String) -> Dictionary:
	return _db()["roles"].get(id, {})


static func stage_ceiling(stage: String) -> float:
	return float(_db()["stages"].get(stage, {}).get("ceiling", 100))


static func stage_name(stage: String) -> String:
	return _db()["stages"].get(stage, {}).get("name", stage.capitalize())


## Materials usable for a role (same category).
static func materials_for_role(role_id: String) -> Array:
	var out := []
	var mats: Dictionary = _db()["materials"]
	var cat: String = role(role_id).get("category", "")
	for mid in mats:
		if mats[mid]["category"] == cat:
			out.append(mid)
	return out
