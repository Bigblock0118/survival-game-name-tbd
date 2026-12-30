class_name SaveSlots
extends RefCounted
## Worlds on disk for the start screen (asked for by Block, 2026-12-19): each
## world is a folder under user://saves/ holding its save (save.sav, written
## by Save and F5), its last AUTOSAVES autosaves (autosave.sav, autosave_2.sav...)
## and a small world.cfg the menu
## reads without opening the save itself (name, seed, when it was made and
## last played, time played, the in-game date and the save version).
## The save files are SaveSystem's, unchanged.
##
## Which world the game is playing comes from the start screen through
## `launch()` (Engine metadata, like NetSession.launch, so it outlives the
## scene change). Running main.tscn directly (the editor, the boot test)
## has no launch and keeps the old quicksave and autosave paths.

const ROOT := "user://saves"
const SAVE_FILE := "save.sav"
const AUTO_FILE := "autosave.sav"
const INFO_FILE := "world.cfg"
const META := "game_launch"
## What the world from saves made before the start screen is called.
const LEGACY_NAME := "Earlier game"
const NAME_MAX := 32
## The world main plays without the start screen (main's WORLD_SEED, the
## editor and the boot test). New games from the start screen get a random
## seed (Block, question 750).
const DEFAULT_SEED := 20261215
## Autosaves kept per world, newest first: autosave.sav, autosave_2.sav,
## autosave_3.sav (Block, question 753: about three rolling autosaves).
const AUTOSAVES := 3
## Engine metadata that moves the saves folder (the smoke test uses its own,
## so it never touches the player's worlds).
const ROOT_META := "save_slots_root"


static func root() -> String:
	return str(Engine.get_meta(ROOT_META)) if Engine.has_meta(ROOT_META) else ROOT


# --- the launch: what the start screen asked main to play ---------------------

## {"world": folder id, "load": save path or "" for a new game, "seed": int}
## or {} when main runs without the start screen.
static func launch() -> Dictionary:
	if Engine.has_meta(META):
		return Engine.get_meta(META)
	return {}


static func set_launch(d: Dictionary) -> void:
	Engine.set_meta(META, d)


static func clear_launch() -> void:
	if Engine.has_meta(META):
		Engine.remove_meta(META)


# --- paths ----------------------------------------------------------------------

static func dir_of(id: String) -> String:
	return "%s/%s" % [root(), id]


static func save_path(id: String) -> String:
	return SaveSystem.QUICKSAVE if id == "" else "%s/%s" % [dir_of(id), SAVE_FILE]


static func autosave_path(id: String) -> String:
	return SaveSystem.AUTOSAVE if id == "" else "%s/%s" % [dir_of(id), AUTO_FILE]


## A world's autosave number `n` (1 = the newest, autosave.sav).
static func autosave_n_path(id: String, n: int) -> String:
	return autosave_path(id) if n <= 1 else "%s/autosave_%d.sav" % [dir_of(id), n]


## Before an autosave: the older ones move down one (the oldest is dropped),
## so the last AUTOSAVES autosaves are kept. Not without the start screen.
static func rotate_autosaves(id: String) -> void:
	if id == "":
		return
	for n in range(AUTOSAVES, 1, -1):
		var older := autosave_n_path(id, n)
		var newer := SaveSystem.recoverable_path(autosave_n_path(id, n - 1))
		if newer == "":
			continue
		if FileAccess.file_exists(older):
			DirAccess.remove_absolute(older)
		DirAccess.rename_absolute(newer, older)


## Every save a world has, newest first: {"path", "auto", "backup", "time" (unix)}.
## Keep the canonical slot path even when the file on disk is its backup.
static func saves(id: String) -> Array:
	var out := []
	var paths := [save_path(id)]
	for n in range(1, AUTOSAVES + 1):
		paths.append(autosave_n_path(id, n))
	for i in paths.size():
		var p: String = paths[i]
		var actual := SaveSystem.recoverable_path(p)
		if actual != "":
			out.append({"path": p, "auto": i != 0, "backup": actual != p,
				"time": FileAccess.get_modified_time(actual), "order": i})
	# Newest first; within the same second, in file order (autosave before autosave_2).
	out.sort_custom(func(a, b): return int(a["time"]) > int(b["time"]) or (int(a["time"]) == int(b["time"]) and int(a["order"]) < int(b["order"])))
	return out


## "Autosave, 2026-12-19 01:58" for the menu's list of a world's saves.
static func save_label(s: Dictionary) -> String:
	var kind := "Autosave" if bool(s["auto"]) else "Save"
	if bool(s.get("backup", false)):
		kind += " backup"
	return "%s, %s" % [kind, time_text(int(s["time"]))]


static func time_text(unix: int) -> String:
	return Time.get_datetime_string_from_unix_time(unix + _utc_offset_s(), true).left(16)


## A seed for a new world (Block, question 750: every new world is different).
static func random_seed() -> int:
	return randi() % 2000000000 + 1


static func info_path(id: String) -> String:
	return "%s/%s" % [dir_of(id), INFO_FILE]


## The newest of a world's save and autosaves ("" when it has none).
static func newest_save(id: String) -> String:
	var all := saves(id)
	return "" if all.is_empty() else str(all[0]["path"])


# --- listing --------------------------------------------------------------------

## Every world, the most recently played first. Each entry: id, name, seed,
## created, played (unix seconds), play_s (seconds played), hours (game
## hours at the last save), version (save version, -1 if unknown), saved
## (it has a save or autosave), autosave (it has the latest autosave),
## backup (its newest save is a backup), loadable.
static func list() -> Array:
	var out := []
	var d := DirAccess.open(root())
	if d == null:
		return out
	for id in d.get_directories():
		if FileAccess.file_exists(info_path(id)):
			out.append(info(id))
	out.sort_custom(func(a, b): return int(a["played"]) > int(b["played"]))
	return out


static func info(id: String) -> Dictionary:
	var cf := ConfigFile.new()
	cf.load(info_path(id))
	var out := {
		"id": id,
		"name": str(cf.get_value("world", "name", id)),
		"seed": int(cf.get_value("world", "seed", 0)),
		"created": int(cf.get_value("world", "created", 0)),
		"played": int(cf.get_value("world", "played", 0)),
		"play_s": float(cf.get_value("world", "play_s", 0.0)),
		"hours": float(cf.get_value("world", "hours", -1.0)),
		"version": int(cf.get_value("world", "version", -1)),
		"one_life": bool(cf.get_value("world", "one_life", false)),
		"cheats": bool(cf.get_value("world", "cheats", false)),   # "Allow debug / cheats" (Cheats)
		"season_days": int(cf.get_value("world", "season_days", SeasonLength.usual())),
		"ended": bool(cf.get_value("world", "ended", false)),
		"ended_cause": str(cf.get_value("world", "ended_cause", "")),
		"ended_who": str(cf.get_value("world", "ended_who", "")),
		"ended_hours": float(cf.get_value("world", "ended_hours", -1.0)),
	}
	var all := saves(id)
	out["saved"] = not all.is_empty()
	out["autosave"] = SaveSystem.recoverable_path(autosave_path(id)) != ""
	out["saves"] = all.size()
	out["backup"] = not all.is_empty() and bool(all[0]["backup"])
	out["loadable"] = out["saved"] and SaveMigrations.loads(int(out["version"])) and not out["ended"]   # a one-life world that ended can't be played again (question 1062)
	out["lookable"] = out["saved"] and SaveMigrations.loads(int(out["version"])) and out["ended"]   # but it can be looked around (question 1391)
	return out


## The world Continue plays: the most recently played one that can load.
static func latest() -> Dictionary:
	for w in list():
		if w["loadable"]:
			return w
	return {}


## One line about a world for the menu: its date in the game, time played
## and why it can't load, if it can't.
static func describe(w: Dictionary) -> String:
	var parts := PackedStringArray()
	if float(w["hours"]) >= 0.0:
		parts.append(date_text(float(w["hours"]), int(w["season_days"])))
	parts.append("played " + played_text(float(w["play_s"])))
	if int(w["played"]) > 0:
		parts.append("last played " + time_text(int(w["played"])))
	if int(w["season_days"]) != SeasonLength.usual():
		parts.insert(0, "%d-day seasons" % int(w["season_days"]))
	if bool(w["one_life"]):
		parts.insert(0, "one life")
	var line := " · ".join(parts)
	if bool(w["ended"]):
		line += "\n" + ended_text(w)
	elif not bool(w["saved"]):
		line += "\nNot saved yet."
	elif SaveMigrations.can_migrate(int(w["version"])):
		line += "\nMade on an earlier version: it is brought up to date when loaded, and the old file is kept."
	elif int(w["version"]) != SaveSystem.VERSION:
		line += "\n" + SaveSystem.version_error(int(w["version"]))
	if bool(w.get("backup", false)):
		line += "\nNewest save is a backup from an interrupted save."
	return line


## "Ended: died of the cold (hypothermia) on Day 12 (early spring, year 1)." for a
## one-life world whose life is over (OneLife).
static func ended_text(w: Dictionary) -> String:
	var line := "Ended: "
	var who := str(w.get("ended_who", ""))
	line += "%s died" % who if who != "" else "died"
	var cause := str(w.get("ended_cause", ""))
	if cause != "":
		line += " of " + PlayerSurvival.cause_text(cause)
	if float(w.get("ended_hours", -1.0)) >= 0.0:
		line += " on " + date_text(float(w["ended_hours"]), int(w["season_days"]))
	return line + ". It can't be played again, only looked around."


## "Day 12 (early spring, year 1)": the HUD clock's day and the season, by the
## calendar of a world with seasons of `season_days` (0: the one in use).
static func date_text(hours: float, season_days := 0) -> String:
	var was := SeasonLength.current()
	if season_days > 0:
		Calendar.set_season_days(season_days)
	var line := "Day %d (%s, year %d)" % [int(hours / 24.0) + 1, Calendar.month_name(hours).to_lower(), Calendar.year(hours)]
	Calendar.set_season_days(was)
	return line


static func played_text(s: float) -> String:
	var m := int(s / 60.0)
	if m < 60:
		return "%d min" % m
	return "%d h %d min" % [m / 60, m % 60]


static func _utc_offset_s() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60


# --- changes --------------------------------------------------------------------

## A new world folder with its world.cfg; returns its info.
static func create(world_name: String, world_seed: int, one_life := false, cheats := false,
		season_days := 0) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(root()))
	var base := _slug(world_name)
	var id := base
	var n := 2
	while DirAccess.dir_exists_absolute(dir_of(id)):
		id = "%s_%d" % [base, n]
		n += 1
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_of(id)))
	var now := int(Time.get_unix_time_from_system())
	_write(id, {"name": clean_name(world_name), "seed": world_seed, "created": now, "played": now,
		"play_s": 0.0, "hours": -1.0, "version": SaveSystem.VERSION, "one_life": one_life, "cheats": cheats,
		"season_days": season_days if season_days > 0 else SeasonLength.usual()})
	return info(id)


## After a save of world `id`: the date in the game, the save version, now as
## the last time played and `played_s` more seconds of play.
static func note_saved(id: String, hours: float, played_s: float) -> void:
	if id == "" or not FileAccess.file_exists(info_path(id)):
		return
	var w := info(id)
	var d := _record(w)
	d["played"] = int(Time.get_unix_time_from_system())
	d["play_s"] = float(w["play_s"]) + maxf(played_s, 0.0)
	d["hours"] = hours
	d["version"] = SaveSystem.VERSION
	_write(id, d)


## The world's "Allow debug / cheats" switch (Cheats).
static func set_cheats(id: String, on: bool) -> void:
	if id == "" or not FileAccess.file_exists(info_path(id)):
		return
	var d := _record(info(id))
	d["cheats"] = on
	_write(id, d)


## A one-life world's life is over (OneLife): its folder stays, but it can't
## be loaded again. `rec` is OneLife.ended: "name", "cause", "hours".
static func mark_ended(id: String, rec: Dictionary) -> void:
	if id == "" or not FileAccess.file_exists(info_path(id)):
		return
	var d := _record(info(id))
	d["ended"] = true
	d["ended_cause"] = str(rec.get("cause", ""))
	d["ended_who"] = str(rec.get("name", ""))
	d["ended_hours"] = float(rec.get("hours", -1.0))
	_write(id, d)


## What world.cfg keeps of a world's info (every key, so a change to one
## doesn't lose the others).
static func _record(w: Dictionary) -> Dictionary:
	var d := {}
	for k: String in ["name", "seed", "created", "played", "play_s", "hours", "version", "one_life", "cheats", "season_days"]:
		d[k] = w[k]
	if bool(w.get("ended", false)):
		for k in ["ended", "ended_cause", "ended_who", "ended_hours"]:
			d[k] = w[k]
	return d


static func rename(id: String, world_name: String) -> void:
	var cf := ConfigFile.new()
	if cf.load(info_path(id)) != OK:
		return
	cf.set_value("world", "name", clean_name(world_name))
	cf.save(info_path(id))


## Delete a world's folder and everything in it (the start screen asks first).
static func delete(id: String) -> bool:
	if id == "" or id.contains("/") or id.contains(".."):
		return false
	var d := DirAccess.open(dir_of(id))
	if d == null:
		return false
	for f in d.get_files():
		d.remove(f)
	return DirAccess.remove_absolute(dir_of(id)) == OK


## Saves from before the start screen (user://saves/quicksave.sav and
## autosave.sav) move into a world of their own, so they show in the list.
## Returns that world's id, or "" if there was nothing to move.
static func adopt_legacy() -> String:
	var q := root() + "/" + SaveSystem.QUICKSAVE.get_file()
	var a := root() + "/" + SaveSystem.AUTOSAVE.get_file()
	if not FileAccess.file_exists(q) and not FileAccess.file_exists(a):
		return ""
	var head := _peek(q if FileAccess.file_exists(q) else a)
	var w := create(LEGACY_NAME, int(head.get("seed", 0)))
	var id: String = w["id"]
	for pair in [[q, save_path(id)], [a, autosave_path(id)], [q + ".bak", save_path(id) + ".bak"], [a + ".bak", autosave_path(id) + ".bak"]]:
		if FileAccess.file_exists(pair[0]):
			DirAccess.rename_absolute(pair[0], pair[1])
	_write(id, {"name": LEGACY_NAME, "seed": int(head.get("seed", 0)), "created": w["created"],
		"played": w["created"], "play_s": 0.0, "hours": float(head.get("hours", -1.0)),
		"version": int(head.get("version", -1))})
	return id


## A save's version, seed and date (reads the whole file: only for adopting
## old saves, which have no world.cfg).
static func _peek(path: String) -> Dictionary:
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return {}
	var data = f.get_var()
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = data
	return {"version": int(d.get("version", -1)), "seed": int(d.get("seed", 0)), "hours": float(d.get("hours", -1.0))}


static func _write(id: String, v: Dictionary) -> void:
	var cf := ConfigFile.new()
	for k in v:
		cf.set_value("world", k, v[k])
	cf.save(info_path(id))


## A world's name as typed, trimmed and shortened ("World" if empty).
static func clean_name(s: String) -> String:
	var t := s.strip_edges().left(NAME_MAX)
	return t if t != "" else "World"


## A folder name from a world's name: letters, digits and underscores.
static func _slug(s: String) -> String:
	var out := ""
	for ch in clean_name(s).to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
		elif not out.ends_with("_"):
			out += "_"
	out = out.strip_edges().trim_prefix("_").trim_suffix("_")
	return out if out != "" else "world"


## A name for the next new world: "World 1", "World 2"... not yet in use.
static func next_name() -> String:
	var used := {}
	for w in list():
		used[str(w["name"])] = true
	var n := 1
	while used.has("World %d" % n):
		n += 1
	return "World %d" % n
