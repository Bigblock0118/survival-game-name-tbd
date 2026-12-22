class_name CoopPrefs
## What co-op remembers between runs (Block, questions 2080 and 2081,
## 2026-12-22): the last host address joined (with its port when that wasn't
## the usual one), so the Host address box starts with it instead of
## 127.0.0.1, and whether hosting opens the port on the router (UPnP, on by
## default). Kept in the player's
## settings file (user://settings.cfg, section "coop"), never in a save, like
## GameSettings; the values sit in Engine metadata (CLAUDE.md on static vars).
## Tests pass persist = false so they never touch the player's file.

const META := "coop_prefs"
const SECTION := "coop"


static func _values() -> Dictionary:
	if not Engine.has_meta(META):
		var d := {"address": "", "upnp": true}
		var cf := ConfigFile.new()
		if cf.load(Units.SETTINGS_PATH) == OK:
			d["address"] = str(cf.get_value(SECTION, "address", ""))
			d["upnp"] = bool(cf.get_value(SECTION, "upnp", true))
		Engine.set_meta(META, d)
	return Engine.get_meta(META)


## The last host address joined ("" before the first join).
static func last_address() -> String:
	return str(_values()["address"])


## Hosting asks the router to open the port (on unless switched off).
static func upnp() -> bool:
	return bool(_values()["upnp"])


static func set_upnp(on: bool, persist := true) -> void:
	_values()["upnp"] = on
	if persist:
		_save()


## A join reached its host: remember the address, with the port written
## after it when it wasn't the usual one (question 2082 reads it back).
static func remember_join(address: String, port: int, persist := true) -> void:
	var split := JoinHelp.split_address(address, port)
	var a := str(split[0])
	var p := int(split[1])
	if p != NetSession.DEFAULT_PORT:
		a = ("[%s]:%d" if a.contains(":") else "%s:%d") % [a, p]
	_values()["address"] = a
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
	cf.save(Units.SETTINGS_PATH)
