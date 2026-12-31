class_name CoopPrefs
## What co-op remembers between runs (Block, questions 2080 and 2081,
## 2026-12-22): the last host address joined (with its port when that wasn't
## the usual one), so the Host address box starts with it instead of
## 127.0.0.1, and whether hosting opens the port on the router (UPnP, on by
## default), and the last name used for joining or hosting, so "Your name"
## starts with it instead of "Player" and a returning player gets their
## character back (Block, question 2431, 2026-12-23). Kept in the player's
## settings file (user://settings.cfg, section "coop"), never in a save, like
## GameSettings; the values sit in Engine metadata (CLAUDE.md on static vars).
## Tests pass persist = false so they never touch the player's file.

const META := "coop_prefs"
const SECTION := "coop"
## What "Your name" says before any name was remembered.
const DEFAULT_NAME := "Player"
## The longest name the host takes (NetSession._c_hello keeps 24).
const NAME_MAX := 24


static func _values() -> Dictionary:
	if not Engine.has_meta(META):
		var d := {"address": "", "upnp": true, "name": "", "steam": true}
		var cf := ConfigFile.new()
		if cf.load(Units.SETTINGS_PATH) == OK:
			d["address"] = str(cf.get_value(SECTION, "address", ""))
			d["upnp"] = bool(cf.get_value(SECTION, "upnp", true))
			d["steam"] = bool(cf.get_value(SECTION, "steam", true))
			d["name"] = clean_name(str(cf.get_value(SECTION, "name", "")))
		Engine.set_meta(META, d)
	return Engine.get_meta(META)


## The last host address joined ("" before the first join).
static func last_address() -> String:
	return str(_values()["address"])


## The last name used for joining or hosting, or "Player" before the first
## (question 2431): what "Your name" starts with.
static func last_name() -> String:
	var n := str(_values()["name"])
	return n if n != "" else DEFAULT_NAME


## A name as the host keeps it: no spaces round it, at most 24 letters.
static func clean_name(n: String) -> String:
	return n.strip_edges().left(NAME_MAX)


## A join reached its host or hosting started under this name: remember it
## (question 2431). An empty name changes nothing.
static func remember_name(n: String, persist := true) -> void:
	var c := clean_name(n)
	if c == "":
		return
	_values()["name"] = c
	if persist:
		_save()


## Hosting asks the router to open the port (on unless switched off).
static func upnp() -> bool:
	return bool(_values()["upnp"])


static func set_upnp(on: bool, persist := true) -> void:
	_values()["upnp"] = on
	if persist:
		_save()


## Hosting goes through Steam, where this copy has it (on unless switched off).
static func steam_host() -> bool:
	return bool(_values()["steam"])


static func set_steam_host(on: bool, persist := true) -> void:
	_values()["steam"] = on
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
