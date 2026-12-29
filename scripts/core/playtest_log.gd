class_name PlaytestLog
extends RefCounted
## The local playtest log (asked for by Block, 2026-12-24): while a world is
## open, the game writes what a playtest needs to look back on into a text
## file in the game's user folder, under playtest_logs/, one file for each
## time the game is played.
## Nothing is sent anywhere, by this or by anything else: the file stays on
## the PC, and a tester who wants it read sends the file themselves, the way
## bug reports are (BugReport; Block, 2026-12-24: reports stay manual).
##
## One JSON object a line, so a person can read it and a script can count it:
## {"t": seconds since the log began, "kind": ..., fields}. The kinds are in
## KINDS. Private details never go in (Kyle's rule, 2026-12-22, the
## repository is public): text goes through `BugReport.scrub`, players are
## numbers, and the file holds no name, address or folder.
##
## Where the events come from: `PlayerSurvival.die` (deaths), `HUD.tip` (tips
## shown), the F6 menu (`SpawnPanel`, `DebugMenu`: items spawned and time
## skipped, "debug"), and `PlaytestWatch` (first held items, hints, stuck points and
## frame spikes), which main steps every frame.

const ROOT := "user://playtest_logs"
## Engine metadata that moves the folder (the smoke test uses its own, so it
## never touches a player's logs).
const ROOT_META := "playtest_log_root"
const SESSION_META := "playtest_log_session"
## How many log files are kept; older ones are deleted when a new one begins.
const KEEP := 20
## A log stops growing at this size (about a day of play), with one last line
## saying so.
const MAX_BYTES := 2_000_000
const KINDS := ["start", "death", "first_held", "hint", "tip", "stuck", "spike", "debug", "end"]

static var _file: FileAccess = null
static var _path: String = ""
static var _root: String = ""


static func root() -> String:
	return str(Engine.get_meta(ROOT_META)) if Engine.has_meta(ROOT_META) else ROOT


## The folder as the PC names it, for telling a tester where to look.
static func folder() -> String:
	return ProjectSettings.globalize_path(root())


## Whether the player's options allow a log (on by default; Options → Game).
static func allowed() -> bool:
	return bool(GameSettings.get_value("gameplay", "playtest_log"))


static func active() -> bool:
	return Engine.has_meta(SESSION_META)


## The file being written, or "".
static func path() -> String:
	return str((Engine.get_meta(SESSION_META) as Dictionary)["path"]) if active() else ""


## Start a log for this play: a new file, the oldest ones pruned, and a first
## line with the build and the machine. `ctx` is what main knows ("role",
## "seed", "one_life"). Does nothing when the option is off.
static func begin(ctx: Dictionary = {}) -> String:
	end()
	if not allowed():
		return ""
	var dir := root()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	_prune(dir)
	var stamp := Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_").replace("T", "_")
	var file := "%s/playtest-%s.log" % [dir, stamp]
	var n := 2
	while FileAccess.file_exists(file):   # two plays in the same second
		file = "%s/playtest-%s-%d.log" % [dir, stamp, n]
		n += 1
	_file = FileAccess.open(file, FileAccess.WRITE)
	_path = file if _file != null else ""
	_root = dir
	Engine.set_meta(SESSION_META, {"path": file, "t0": Time.get_ticks_msec(), "bytes": 0, "full": false, "counts": {}})
	var c := BuildInfo.commit()
	var head := {"commit": c if c != "" else "not a git clone", "save_version": SaveSystem.VERSION,
		"godot": str(Engine.get_version_info().get("string", "?")), "os": OS.get_name(),
		"threads": OS.get_processor_count(), "gpu": RenderingServer.get_video_adapter_name()}
	head.merge(ctx)
	event("start", head)
	return file


## Write one event. A no-op when no log is open, so game code calls it freely.
static func event(kind: String, fields: Dictionary = {}) -> void:
	if not active():
		return
	var s: Dictionary = Engine.get_meta(SESSION_META)
	if _root != "" and root() != _root:
		end()
		return
	_write_event(s, kind, fields)


static func _write_event(s: Dictionary, kind: String, fields: Dictionary) -> void:
	if bool(s["full"]):
		return
	var line := {"t": snappedf(float(Time.get_ticks_msec() - int(s["t0"])) / 1000.0, 0.1), "kind": kind}
	for k in fields:
		var v: Variant = fields[k]
		line[k] = BugReport.scrub(v) if v is String else v
	var text := JSON.stringify(line) + "\n"
	if int(s["bytes"]) + text.length() > MAX_BYTES:
		s["full"] = true
		text = JSON.stringify({"t": line["t"], "kind": "end", "note": "log full"}) + "\n"
	var target := str(s["path"])
	if _file == null or _path != target:
		_close_file()
		_file = FileAccess.open(target, FileAccess.READ_WRITE if FileAccess.file_exists(target) else FileAccess.WRITE)
		if _file == null:
			return
		_file.seek_end()
		_path = target
	_file.store_string(text)
	_file.flush()
	s["bytes"] = int(s["bytes"]) + text.length()
	var counts: Dictionary = s["counts"]
	counts[kind] = int(counts.get(kind, 0)) + 1
	if bool(s["full"]):
		_close_file()


static func _close_file() -> void:
	if _file != null:
		_file.flush()
		_file.close()
		_file = null
	_path = ""


## A player died (PlayerSurvival.die). `at` is where, `hours` the game clock.
static func death(pid: int, cause: String, at: Vector3, hours: float, deaths: int) -> void:
	event("death", {"player": pid, "cause": cause, "at": _block(at), "game_h": snappedf(hours, 0.01), "deaths": deaths})


## Close the log with how many of each kind it holds. Safe to call again.
static func end() -> void:
	if not active():
		_close_file()
		_root = ""
		return
	var s: Dictionary = Engine.get_meta(SESSION_META)
	var counts: Dictionary = (s["counts"] as Dictionary).duplicate()
	if not bool(s["full"]):
		_write_event(s, "end", {"counts": counts})
	_close_file()
	_root = ""
	Engine.remove_meta(SESSION_META)


## "x,y,z" in whole blocks, how the bug report and the map name a place.
static func _block(p: Vector3) -> String:
	return "%d,%d,%d" % [floori(p.x), floori(p.y), floori(p.z)]


static func block_text(p: Vector3) -> String:
	return _block(p)


## Delete the oldest logs so that, with the one about to start, KEEP remain.
static func _prune(dir: String) -> void:
	var names: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.begins_with("playtest-") and f.ends_with(".log"):
			names.append(f)
	names.sort()   # the time stamp sorts oldest first
	while names.size() > KEEP - 1:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir + "/" + names[0]))
		names.remove_at(0)
