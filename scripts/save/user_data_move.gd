class_name UserDataMove
extends RefCounted
## Brings the player's files along when the game's name changes (Block named
## the game "Stone and Embers", 2026-12-19). Godot keeps user:// in a folder
## named after the project (%APPDATA%\Godot\app_userdata\<name> on Windows,
## ~/.local/share/godot/app_userdata/<name> on Linux), so a new name starts
## an empty folder and the worlds, settings and benchmark files would seem
## lost. The first time the renamed game starts, this copies them over from
## the folder of the old name.
##
## It copies and never moves: the old folder is left as it was, as a backup.
## A file already in the new folder is never overwritten. Logs and the
## engine's shader caches are not copied (the game makes them again).
## It runs once: a small marker file in the new folder says it is done.

## Earlier names of the game, newest first: their folders are copied from.
const OLD_NAMES: Array[String] = ["Survival Crafting (name TBD)"]
const MARKER := "user://copied_from_old_name.txt"
## Folders in user:// that are not the player's (Godot's own logs and caches).
const SKIP_DIRS: Array[String] = ["logs", "objectdb_snapshots", "shader_cache", "vulkan"]


## Call first thing when the game starts (StartMenu and main). Cheap when
## there is nothing to do. Returns how many files it copied.
static func run() -> int:
	if FileAccess.file_exists(MARKER):
		return 0
	var cur := OS.get_user_data_dir()
	var copied := 0
	var found := ""
	for n in OLD_NAMES:
		var old := old_dir(cur, n)
		if old == "" or not DirAccess.dir_exists_absolute(old):
			continue
		copied += copy_tree(old, cur)
		found = old
		break
	if found == "":
		return 0
	var f := FileAccess.open(MARKER, FileAccess.WRITE)
	if f:
		f.store_line("Copied %d files from %s on %s." % [copied, found, Time.get_datetime_string_from_system()])
		f.store_line("That folder was left as it was; delete it once you are happy everything is here.")
	print("UserDataMove: copied %d files from the old game folder %s" % [copied, found])
	return copied


## The folder the game used under an earlier name: a sibling of the current
## user folder (both sit in Godot's app_userdata), or "" when it would be the
## same folder.
static func old_dir(cur: String, old_name: String) -> String:
	var safe := old_name.validate_filename().strip_edges()
	var d := cur.get_base_dir().path_join(safe)
	if safe == "" or d == cur:
		return ""
	return d


## Copies every file under `from` into `to`, keeping the folders, skipping
## SKIP_DIRS at the top and any file `to` already has. Returns files copied.
static func copy_tree(from: String, to: String, top := true) -> int:
	var dir := DirAccess.open(from)
	if dir == null:
		return 0
	DirAccess.make_dir_recursive_absolute(to)
	var n := 0
	for f in dir.get_files():
		var dst := to.path_join(f)
		if FileAccess.file_exists(dst):
			continue
		if DirAccess.copy_absolute(from.path_join(f), dst) == OK:
			n += 1
	for sub in dir.get_directories():
		if top and SKIP_DIRS.has(sub):
			continue
		n += copy_tree(from.path_join(sub), to.path_join(sub), false)
	return n
