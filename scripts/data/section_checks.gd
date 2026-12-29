class_name SectionChecks
extends RefCounted
## Settings that nothing checked at startup (the code review of 2026-12-28): a
## missing key or a mistyped id in them only showed as a script error once a
## player lit a bloomery, ground a tool or used a remedy. Each section's keys
## that the code reads, and the ids it names. Called by GameData._validate.

## data/metal.json sections and the keys they need.
const METAL := {
	"bloomery": ["clay_item", "courses", "course_clay", "tuyere_item", "mend_clay", "dry_h", "mend_dry_h", "air_names", "air_share", "draft",
		"blow_tau_h", "hand_blow", "draft_c", "air_c", "tau_h", "blast_tau_h", "air_burn", "air_weak", "air_strong", "air_best", "strong_loss",
		"bloom_c", "smelt_h", "holds", "charge", "roasted", "bloom_item", "bloom_kg", "lift_c", "q_base", "q_air", "q_roasted", "clear_m", "clear_h"],
	"forge": ["stone_items", "brick_items", "courses", "tuyere_item", "hood_blocks", "work_m", "trip_m", "clear_m", "clear_h"],
	"iron_gate": ["ores", "pick", "metals"],
	"iron_heat": ["share", "blow_c", "cool_tau_h", "work_c", "burn_c", "flaw_q", "burn_q", "iron_anvil_blows"],
	"cold_work": ["hardened_from", "brittle_over", "brittle_loss", "anneal_s"],
	"roasting": ["items", "roast_h", "embers_mult", "max"],
}
## Where those sections name items: single ids, lists of ids, and tables keyed by id.
const METAL_ITEMS := {
	"bloomery": ["clay_item", "tuyere_item", "bloom_item", "charge", "roasted"],
	"forge": ["stone_items", "brick_items", "tuyere_item"],
	"iron_gate": ["pick"],
	"roasting": ["items"],
}
const GRINDSTONE := ["ground_stone", "metals", "stop_h", "treadle", "powered"]
const REMEDIES := ["max_mend", "quality_low", "quality_high", "eases"]


static func validate(db: Dictionary, spots: Dictionary, errors: Array[String]) -> void:
	_metal(db, errors)
	_grindstone(db, errors)
	_remedies(db["survival"], errors)
	_spots(db["items"], spots, errors)


## The keys `sec` lacks, as errors; false when there are any.
static func _has(sec: Variant, keys: Array, where: String, errors: Array[String]) -> bool:
	if not sec is Dictionary:
		errors.append("%s: missing" % where)
		return false
	var whole := true
	for k in keys:
		if not (sec as Dictionary).has(k):
			errors.append("%s: missing '%s'" % [where, k])
			whole = false
	return whole


static func _items(v: Variant, items: Dictionary, where: String, errors: Array[String]) -> void:
	var ids: Array = [v]
	if v is Dictionary:
		ids = (v as Dictionary).keys()
	elif v is Array:
		ids = v
	for id in ids:
		if not items.has(str(id)):
			errors.append("%s: unknown item '%s'" % [where, str(id)])


static func _metals(list: Array, db: Dictionary, where: String, errors: Array[String]) -> void:
	for m in list:
		if str((db["materials"].get(str(m), {}) as Dictionary).get("category", "")) != "metal":
			errors.append("%s: '%s' is not a metal" % [where, str(m)])


static func _metal(db: Dictionary, errors: Array[String]) -> void:
	var mt: Dictionary = db["metal"]
	for sec in METAL:
		var where := "metal.json %s" % sec
		if not _has(mt.get(sec), METAL[sec], where, errors):
			continue
		for k in METAL_ITEMS.get(sec, []):
			_items(mt[sec][k], db["items"], "%s %s" % [where, k], errors)
	if mt.has("iron_gate") and (mt["iron_gate"] as Dictionary).has("metals"):
		_metals(mt["iron_gate"]["metals"], db, "metal.json iron_gate metals", errors)
		for ore in mt["iron_gate"].get("ores", []):
			if BlockRegistry.id(str(ore)) < 0:
				errors.append("metal.json iron_gate ores: unknown block '%s'" % str(ore))
	var b: Dictionary = mt.get("bloomery", {})
	if b.has("air_names") and b.has("air_share") and (b["air_names"] as Array).size() != (b["air_share"] as Array).size():
		errors.append("metal.json bloomery: one air_names name for each air_share")
	for from in mt.get("roasting", {}).get("items", {}):
		_items(mt["roasting"]["items"][from], db["items"], "metal.json roasting %s" % from, errors)
	var cw: Dictionary = mt.get("cold_work", {})
	if cw.has("hardened_from") and cw.has("brittle_over") and int(cw["hardened_from"]) > int(cw["brittle_over"]):
		errors.append("metal.json cold_work: copper hardens before it grows brittle")


static func _grindstone(db: Dictionary, errors: Array[String]) -> void:
	var where := "survival.json power grindstone"
	var gs: Variant = (db["survival"].get("power", {}) as Dictionary).get("grindstone")
	if not _has(gs, GRINDSTONE, where, errors):
		return
	_items(gs["ground_stone"], db["items"], where + " ground_stone", errors)
	_metals(gs["metals"], db, where + " metals", errors)
	_has(gs["treadle"], ["stroke_s", "share", "q_loss"], where + " treadle", errors)
	_has(gs["powered"], ["stroke_s", "share", "q_loss", "min_w", "max_w"], where + " powered", errors)


static func _remedies(sv: Dictionary, errors: Array[String]) -> void:
	var where := "survival.json remedies"
	var rm: Variant = sv.get("remedies")
	if not _has(rm, REMEDIES, where, errors):
		return
	if float(rm["max_mend"]) <= 0.0 or float(rm["quality_low"]) > float(rm["quality_high"]):
		errors.append("%s: max_mend above 0, and quality_low no higher than quality_high" % where)


## data/ground_spots.json: how many spots a thing lying down takes, and its box.
static func _spots(items: Dictionary, spots: Dictionary, errors: Array[String]) -> void:
	var where := "ground_spots.json"
	if not _has(spots, ["pile_stacks", "max_shown", "footprints", "boxes"], where, errors):
		return
	if int(spots["pile_stacks"]) < 1 or int(spots["max_shown"]) < 1:
		errors.append("%s: pile_stacks and max_shown are at least 1" % where)
	_items(spots["footprints"], items, where + " footprints", errors)
	_items(spots["boxes"], items, where + " boxes", errors)
	for id in spots["footprints"]:
		var f: Variant = spots["footprints"][id]
		if not f is Array or (f as Array).size() != 2 or not int(f[0]) in [1, 2] or not int(f[1]) in [1, 2]:
			errors.append("%s footprints %s: [1 or 2, 1 or 2] spots" % [where, id])
	for id in spots["boxes"]:
		var b: Variant = spots["boxes"][id]
		if not b is Array or (b as Array).size() != 6 or float(b[3]) <= 0.0 or float(b[4]) <= 0.0 or float(b[5]) <= 0.0:
			errors.append("%s boxes %s: [x, y, z, size x, size y, size z], with sizes above 0" % [where, id])
