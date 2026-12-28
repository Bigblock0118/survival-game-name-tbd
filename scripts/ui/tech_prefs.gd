class_name TechPrefs
## What the drawn tech tree remembers between runs (Block, 2026-12-26: toggles
## to show only some segments): which Show choice it opens on and which
## segments are switched off. Kept in the player's settings file
## (user://settings.cfg, section "tech_tree"), never in a save, like
## CoopPrefs; the values sit in Engine metadata (CLAUDE.md on static vars).
## Tests pass persist = false so they never touch the player's file.

## Finished goods are drawn only when asked (Block, 2026-12-28, question 103101,
## replacing his question 91701 answer of on by default).
const DEFAULT_ENDS := false
const META := "tech_prefs"
const SECTION := "tech_tree"


static func _values() -> Dictionary:
	if not Engine.has_meta(META):
		var d := {"mode": TechGraph.MODE_FOUND, "off": "", "show_goods": DEFAULT_ENDS}
		var cf := ConfigFile.new()
		if cf.load(Units.SETTINGS_PATH) == OK:
			d["mode"] = clean_mode(str(cf.get_value(SECTION, "mode", TechGraph.MODE_FOUND)))
			d["off"] = str(cf.get_value(SECTION, "off", ""))
			# "show_goods", not the older "ends" and "show_ends": those were
			# written with the old default (finished goods on), so reading them
			# would keep the old look for everyone who had used the tree.
			d["show_goods"] = bool(cf.get_value(SECTION, "show_goods", DEFAULT_ENDS))
		Engine.set_meta(META, d)
	return Engine.get_meta(META)


static func clean_mode(m: String) -> String:
	return m if [TechGraph.MODE_NEXT, TechGraph.MODE_FOUND, TechGraph.MODE_ALL].has(m) else TechGraph.MODE_FOUND


## The Show choice: "next", "found" or "all".
static func mode() -> String:
	return str(_values()["mode"])


static func set_mode(m: String, persist := true) -> void:
	_values()["mode"] = clean_mode(m)
	if persist:
		_save()


## Whether finished goods (baskets, clothes, huts) are drawn too.
static func ends() -> bool:
	return bool(_values()["show_goods"])


static func set_ends(on: bool, persist := true) -> void:
	_values()["show_goods"] = on
	if persist:
		_save()


## The segment ids switched off: {segment id: true}.
static func off() -> Dictionary:
	var out := {}
	for s in str(_values()["off"]).split(",", false):
		out[s] = true
	return out


static func set_off(segments: Dictionary, persist := true) -> void:
	var ids := PackedStringArray()
	for s in segments:
		ids.append(str(s))
	ids.sort()
	_values()["off"] = ",".join(ids)
	if persist:
		_save()


## Tests: forget what was read, so the next read starts from the file.
static func reset_cache() -> void:
	if Engine.has_meta(META):
		Engine.remove_meta(META)


static func _save() -> void:
	var cf := ConfigFile.new()
	cf.load(Units.SETTINGS_PATH)
	var v := _values()
	for k in v:
		cf.set_value(SECTION, k, v[k])
	for old in ["ends", "show_ends"]:
		if cf.has_section_key(SECTION, old):
			cf.erase_section_key(SECTION, old)
	cf.save(Units.SETTINGS_PATH)
