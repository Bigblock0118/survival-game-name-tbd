class_name SaveMigrations
extends RefCounted
## Carrying a save from an earlier save version forward (asked for by Block,
## 2026-12-28; docs/design/save-versions.md). One step per version turns a vN
## save into a vN+1 save, filling what is new with safe values; a save loads
## when every step from its version to SaveSystem.VERSION is here, and is
## refused as before when one is missing.
##
## A step changes only what the file holds. Land nobody edited is made again
## from the seed, so a version bumped because the generator changed needs more
## than a step here (tests/golden/generation.txt shows whether it did).

## The oldest save version the game promises to carry forward, or 0 while it
## promises none. From the first public demo (the coordinator's pick,
## 2026-12-28; docs/questions): set it to that build's version then, and
## tests/smoke_save_migrations.gd fails on any later bump without its step.
const PROMISED_FROM := 0
## Engine meta with extra steps {from_version: Callable}, for the tests.
const TEST_STEPS := "save_migration_test_steps"


## {from_version: Callable(data: Dictionary)}: each changes `data` in place
## from that version's shape to the next one's. Add a step with its bump, e.g.
## `out[117] = _from_117`.
static func steps() -> Dictionary:
	var out := {}
	out[124] = _from_124
	if Engine.has_meta(TEST_STEPS):
		out.merge(Engine.get_meta(TEST_STEPS), true)
	return out


## Seasons of a chosen length (question 116501): worlds made before have the
## usual one.
static func _from_124(d: Dictionary) -> void:
	d["season_days"] = SeasonLength.usual()


static func can_migrate(version: int) -> bool:
	if version <= 0 or version >= SaveSystem.VERSION:
		return false
	var all := steps()
	for v in range(version, SaveSystem.VERSION):
		if not all.has(v):
			return false
	return true


## Whether a save of `version` can be opened by this build.
static func loads(version: int) -> bool:
	return version == SaveSystem.VERSION or can_migrate(version)


## Bring `data` (a save's contents) up to SaveSystem.VERSION in place; leaves
## it alone when there is no way there. True when it changed.
static func migrate(data: Variant) -> bool:
	if not (data is Dictionary):
		return false
	var d: Dictionary = data
	var from := int(d.get("version", 0))
	if not can_migrate(from):
		return false
	var all := steps()
	for v in range(from, SaveSystem.VERSION):
		(all[v] as Callable).call(d)
		d["version"] = v + 1
	return true


## The promised versions that have no step (empty while nothing is promised).
static func missing() -> Array:
	var out := []
	if PROMISED_FROM > 0:
		var all := steps()
		for v in range(PROMISED_FROM, SaveSystem.VERSION):
			if not all.has(v):
				out.append(v)
	return out


## Before an older save is opened, keep a copy of it as it was (save.sav.v117),
## since the next save writes over it.
static func keep_original(path: String, version: int) -> void:
	var copy := "%s.v%d" % [path, version]
	if not FileAccess.file_exists(copy):
		DirAccess.copy_absolute(path, copy)
