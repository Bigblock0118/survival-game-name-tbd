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
		"a git clone only says whether main has moved (git pull updates it)")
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
	t.check(GameUpdate.feed_url() == "",
		"the repository holds no update link: only a published build has one")
	t.check(GameUpdate.source_zip_url(full).begins_with("https://codeload.github.com/Bigblock0118/survival-game-name-tbd/zip/")
		and GameUpdate.save_file_url(full).ends_with("/%s/scripts/save/save_system.gd" % full),
		"a source copy downloads GitHub's zip of the new commit")
	var bat := GameUpdate.apply_script(4242, "C:/u/StoneAndEmbers-windows.zip", "C:/Games/SE", "C:/Games/SE/StoneAndEmbers.exe")
	t.check(bat.contains("PID eq 4242") and bat.contains("tar -xf \"C:\\u\\StoneAndEmbers-windows.zip\" -C \"C:\\Games\\SE\"")
		and bat.contains("start \"\" \"C:\\Games\\SE\\StoneAndEmbers.exe\"") and bat.contains("\r\n"),
		"the swap script waits for the game to close, unpacks the build over it and starts it again")
	_page(t)


static func _page(t) -> void:
	var m := StartMenu.new()
	m.change_scene = false
	t.get_root().add_child(m)
	m.options.persist = false
	t.check(m._box.get_node_or_null("Update") != null and m.updates.state == "idle",
		"the main menu has an Update button, and a run without a window doesn't check by itself")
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
	m.show_page("update")
	text = ""
	for c in m._box.get_children():
		if c is Label:
			text += (c as Label).text + "\n"
	t.check(text.contains("will still load") and text.contains("git pull") and m._box.find_child("Download", true, false) == null,
		"a clone is told to git pull instead of downloading")
	u.state = "ready"
	u.mode = "source"
	m.show_page("main")
	t.check(StartMenu.update_button_text("ready") == "Update: ready to install"
		and (m._box.get_node("Update") as Button).text == "Update: ready to install",
		"the main page's button says when an update is waiting")
	m.queue_free()
