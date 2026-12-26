extends RefCounted
## Smoke checks for the start screen's Update button (asked for by Kyle,
## 2026-12-22; docs/design/updates.md): which kind of copy can update itself,
## reading commits and save versions, the release's Windows zip, the swap
## script, and the Update page. No network: the GitHub answers are made here.


static func run(t) -> void:
	print("-- update button")
	var none := PackedStringArray()
	var with_launcher := PackedStringArray(["--launcher=C:\\Games\\Stone\\play_game.bat"])
	t.check(GameUpdate.mode_for(none, true, false, true, true) == "release" and GameUpdate.mode_for(none, true, false, true, false) == "none"
		and GameUpdate.mode_for(none, true, false, false, true) == "none",
		"an exported Windows build published with an update link updates from it; other exports can't update themselves")
	t.check(GameUpdate.mode_for(with_launcher, false, true, true, false) == "clone",
		"a git clone is a developer's copy, updated with git pull")
	t.check(GameUpdate.mode_for(with_launcher, false, false, true, false) == "source" and GameUpdate.mode_for(none, false, false, true, false) == "none",
		"project files started by the playtest launcher update through it; without the launcher they can't")
	t.check(GameUpdate.launcher_in(with_launcher) == "C:/Games/Stone/play_game.bat", "the launcher's path is read from --launcher=")
	var full := "0123456789abcdef0123456789abcdef01234567"
	t.check(GameUpdate.same_commit(full, "0123456789") and GameUpdate.same_commit("0123456789", full)
		and not GameUpdate.same_commit(full, "fedcba9876") and not GameUpdate.same_commit("", full),
		"a short commit from a clone matches its full form, and an unknown one matches nothing")
	t.check(GameUpdate.is_commit(full) and not GameUpdate.is_commit("$Format:%H$") and not GameUpdate.is_commit(""),
		"the repository's commit file before git archive fills it in isn't taken for a commit")
	var c := GameUpdate.local_commit()
	t.check(c == "" or GameUpdate.is_commit(c), "this copy's commit is known or left blank, never made up")
	var src := FileAccess.get_file_as_string("res://" + GameUpdate.SAVE_FILE)
	t.check(GameUpdate.save_version_in(src) == SaveSystem.VERSION and GameUpdate.save_version_in("nothing") == 0,
		"the save version is read from a copy of save_system.gd, as the check reads the new main's")
	var feed := GameUpdate.read_feed({"commit": full, "save_version": 47, "zip": "https://x/game.zip", "date": "2026-12-22T10:00:00Z", "title": "Copper tongs"})
	t.check(feed["commit"] == full and int(feed["save_version"]) == 47 and feed["zip"] == "https://x/game.zip" and feed["date"] == "2026-12-22",
		"the update link names the build's commit, save version and zip")
	t.check(GameUpdate.read_feed({"commit": "nope", "zip": "https://x"}).is_empty() and GameUpdate.read_feed({"commit": full, "zip": "http://x"}).is_empty(),
		"an update link's answer without a commit or a secure zip link is refused")
	_checksum(t, full)
	t.check(GameUpdate.feed_url() == "",
		"the repository holds no update link: only a published build has one")
	t.check(GameUpdate.SIGNED_FEED.begins_with("https://github.com/Bigblock0118/survival-game-name-tbd/releases/download/")
		and GameUpdate.save_file_url(full).ends_with("/%s/scripts/save/save_system.gd" % full),
		"a source copy asks for the signed update on GitHub; a clone still reads the new main's save version")
	var bat := GameUpdate.apply_script(4242, "C:/u/StoneAndEmbers-windows.zip", "C:/Games/SE", "C:/Games/SE/StoneAndEmbers.exe")
	t.check(bat.contains("PID eq 4242") and bat.contains("tar -xf \"C:\\u\\StoneAndEmbers-windows.zip\" -C \"C:\\Games\\SE\"")
		and bat.contains("start \"\" \"C:\\Games\\SE\\StoneAndEmbers.exe\"") and bat.contains("\r\n"),
		"the swap script waits for the game to close, unpacks the build over it and starts it again")
	_clone(t)
	_page(t)


## The update link's optional SHA-256 of the zip, checked before it is unpacked.
static func _checksum(t, full: String) -> void:
	var good := "ab".repeat(32)
	var base := {"commit": full, "zip": "https://x/game.zip"}
	t.check(GameUpdate.read_feed(base)["sha256"] == "",
		"an update link with no checksum still reads, with an empty one, so the download is installed as before")
	var with_sum := base.duplicate()
	with_sum["sha256"] = " " + good.to_upper() + "\n"
	t.check(GameUpdate.read_feed(with_sum)["sha256"] == good,
		"the link's checksum is read as lower case hex without spaces")
	var bad_ok := true
	for bad in ["", "abc", "zz".repeat(32), "ab".repeat(33)]:
		var d := base.duplicate()
		d["sha256"] = bad
		bad_ok = bad_ok and GameUpdate.read_feed(d).is_empty()
	t.check(bad_ok, "a link whose checksum isn't 64 hex characters is refused, never read as having none")
	var dir := "user://smoke_update_sum"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join("update.zip.part")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("pretend zip")
	f.close()
	var sum := FileAccess.get_sha256(path)
	t.check(GameUpdate.sha256_matches(path, sum) and GameUpdate.sha256_matches(path, sum.to_upper()),
		"a download with the checksum the link gave passes")
	t.check(not GameUpdate.sha256_matches(path, good) and not GameUpdate.sha256_matches(path, "")
		and not GameUpdate.sha256_matches(dir.path_join("missing.zip"), sum),
		"a download that differs, a missing checksum or a missing file never passes")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(dir)


static func _clone(t) -> void:
	t.check(GameUpdate.branch_of("0123456789 (main)") == "main" and GameUpdate.branch_of("0123456789 (claude/x-y)") == "claude/x-y"
		and GameUpdate.branch_of("0123456789 (detached)") == "" and GameUpdate.branch_of("") == "",
		"a clone's branch is read from its build line; a detached HEAD has none")
	var gits := GameUpdate.git_candidates(true, {"LOCALAPPDATA": "C:\\Users\\b\\AppData\\Local"}, PackedStringArray(["app-3.4.1", "app-3.5.0"]))
	t.check(gits[0] == "git" and gits.has("C:/Program Files/Git/cmd/git.exe")
		and gits.find("C:/Users/b/AppData/Local/GitHubDesktop/app-3.5.0/resources/app/git/cmd/git.exe") < gits.find("C:/Users/b/AppData/Local/GitHubDesktop/app-3.4.1/resources/app/git/cmd/git.exe")
		and GameUpdate.git_candidates(false, {}, PackedStringArray()) == ["git"],
		"git is looked for on the PATH, in Git for Windows' folders, then in GitHub Desktop's newest copy")
	t.check(GameUpdate.last_lines("a\n\nb\nc\nd\ne\n", 3) == "c\nd\ne", "only git's last lines are shown")
	var cmd := PackedStringArray(["--remote-debug", "tcp://127.0.0.1:6007", "--rendering-driver", "d3d12", "--editor-pid", "99", "--fullscreen", "--", "--host"])
	var args := GameUpdate.restart_args(cmd, PackedStringArray(["--host"]), "B:/games/se")
	t.check(args == PackedStringArray(["--path", "B:/games/se", "--rendering-driver", "d3d12", "--fullscreen", "--", "--host"]),
		"the game starts again with its driver and window choices and its own arguments, never the editor's debugger ones")
	var bat := GameUpdate.restart_script(true, 4242, "C:/Godot/Godot_v4.8-stable_win64.exe", args)
	t.check(bat.contains("PID eq 4242") and bat.contains("Godot_v4.8-stable_win64_console.exe")
		and bat.contains("--headless --path \"B:/games/se\" --import")
		and bat.contains("start \"\" \"C:\\Godot\\Godot_v4.8-stable_win64.exe\" \"--path\" \"B:/games/se\"") and bat.contains("\r\n"),
		"after a pull the restart script waits for the game to close, imports the new files and starts it again")
	var sh := GameUpdate.restart_script(false, 7, "/opt/godot", args)
	t.check(sh.begins_with("while kill -0 7") and sh.contains("'/opt/godot' --headless --path 'B:/games/se' --import"),
		"elsewhere the same steps run in sh")
	t.check(not StartMenu.shows_update("none") and StartMenu.shows_update("clone") and StartMenu.shows_update("source"),
		"the Update button is for developers' copies: one that can't update itself leaves it out")


static func _page(t) -> void:
	var m := StartMenu.new()
	m.change_scene = false
	t.get_root().add_child(m)
	m.options.persist = false
	t.check((m._box.get_node_or_null("Update") != null) == StartMenu.shows_update(GameUpdate.current_mode()) and m.updates.state == "idle",
		"the main menu has an Update button on a copy that can update itself, and a run without a window doesn't check by itself")
	var u := m.updates
	u.mode = "source"
	u.local = "0123456789"
	u.remote = "fedcba9876543210fedcba9876543210fedcba98"
	u.remote_title = "Merge pull request #500"
	u.remote_save = SaveSystem.VERSION + 1
	u.state = "available"
	m.show_page("update")
	var text := ""
	for c in m._box.get_children():
		if c is Label:
			text += (c as Label).text + "\n"
	t.check(text.contains("fedcba9876") and text.contains("won't load") and text.contains("co-op")
		and m._box.find_child("Download", true, false) != null,
		"a newer version shows its commit, warns when old worlds won't load and that co-op needs the same version, and offers the download")
	u.remote_save = SaveSystem.VERSION
	u.mode = "clone"
	u.branch = "claude/some-work"
	m.show_page("update")
	text = _text(m)
	t.check(text.contains("will still load") and text.contains("claude/some-work") and m._box.find_child("Download", true, false) == null,
		"a clone on a branch of its own is told to switch to main, and never moved by the button")
	u.branch = "main"
	m.show_page("update")
	var pull := m._box.find_child("Download", true, false) as Button
	t.check(pull != null and pull.text == "Pull update", "a clone on main offers to pull the update")
	u.state = "ready"
	m.show_page("update")
	text = _text(m)
	t.check(text.contains("Pulled") and (m._box.find_child("Install", true, false) != null) == not UpdateCheck.in_editor(),
		"once pulled, the clone offers to restart (from the editor it says to run it again there)")
	u.state = "ready"
	u.mode = "source"
	m.show_page("main")
	t.check(StartMenu.update_button_text("ready") == "Update: ready to install"
		and (m._box.get_node("Update") as Button).text == "Update: ready to install",
		"the main page's button says when an update is waiting")
	m.queue_free()


static func _text(m: StartMenu) -> String:
	var text := ""
	for c in m._box.get_children():
		if c is Label:
			text += (c as Label).text + "\n"
	return text
