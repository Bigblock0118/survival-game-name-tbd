extends RefCounted
## Smoke checks for the game's name (Block named it "Stone and Embers",
## 2026-12-19) and for UserDataMove, which copies the player's worlds and
## settings from the folder of the game's old name. Works only in its own
## folders under user://, so the player's files are never touched.

const TEST_DIR := "user://smoke_user_data_move"


static func run(t) -> void:
	print("-- game name and the copy from the old name's folder")
	t.check(str(ProjectSettings.get_setting("application/config/name")) == "Stone and Embers"
			and StartMenu.game_title() == "Stone and Embers",
		"the game is called Stone and Embers in the project settings (window title) and on the start screen")
	var cur := "/data/godot/app_userdata/Stone and Embers"
	t.check(UserDataMove.old_dir(cur, "Survival Crafting (name TBD)") == "/data/godot/app_userdata/Survival Crafting (name TBD)"
			and UserDataMove.old_dir(cur, "Stone and Embers") == "",
		"the old name's folder sits beside the new one in app_userdata, and the current name is never copied from")
	var base := ProjectSettings.globalize_path(TEST_DIR)
	_wipe(base)
	var old := base.path_join("old")
	var new := base.path_join("new")
	_write(old.path_join("settings.cfg"), "old settings")
	_write(old.path_join("saves/my_camp/save.sav"), "camp save")
	_write(old.path_join("saves/quicksave.sav"), "quick")
	_write(old.path_join("benchmark_1.txt"), "bench")
	_write(old.path_join("logs/godot.log"), "log")
	_write(old.path_join("shader_cache/x.bin"), "cache")
	_write(new.path_join("settings.cfg"), "new settings")
	var n := UserDataMove.copy_tree(old, new)
	t.check(n == 3 and _read(new.path_join("saves/my_camp/save.sav")) == "camp save"
			and _read(new.path_join("saves/quicksave.sav")) == "quick" and _read(new.path_join("benchmark_1.txt")) == "bench",
		"worlds, old quicksaves and benchmark files are copied over, keeping their folders (copied %d)" % n)
	t.check(_read(new.path_join("settings.cfg")) == "new settings",
		"a file the new folder already has is never overwritten")
	t.check(not FileAccess.file_exists(new.path_join("logs/godot.log")) and not DirAccess.dir_exists_absolute(new.path_join("shader_cache")),
		"Godot's logs and shader caches are not copied")
	t.check(_read(old.path_join("saves/my_camp/save.sav")) == "camp save" and _read(old.path_join("settings.cfg")) == "old settings",
		"the old folder is left as it was (copied, not moved)")
	t.check(UserDataMove.copy_tree(old, new) == 0, "copying again copies nothing")
	_wipe(base)


static func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)


static func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


static func _wipe(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	for f in d.get_files():
		d.remove(f)
	for sub in d.get_directories():
		_wipe(path.path_join(sub))
	DirAccess.remove_absolute(path)
