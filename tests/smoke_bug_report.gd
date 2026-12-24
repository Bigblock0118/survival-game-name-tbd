extends RefCounted
## Smoke checks for bug reports (asked for by Block, 2026-12-23; BugReport,
## BugReportPanel): a report is saved on this PC only, holds no private
## details, and the panel then says Block's line word for word. Own file so
## parallel branches don't collide in smoke_test.gd; run from there with
## `t` = the smoke test.

const DIR := "user://smoke_bug_reports"


static func run(t) -> void:
	print("-- Bug reports: saved on this PC, nothing private, Block's thanks line")
	Engine.set_meta(BugReport.ROOT_META, DIR)
	_scrub(t)
	_build_and_save(t)
	_issue_link(t)
	_panel(t)
	_menus(t)
	_clear()
	Engine.remove_meta(BugReport.ROOT_META)


static func _scrub(t) -> void:
	var raw := ("joined 192.168.1.20:7777 and 203.0.113.5, ipv6 2001:0db8:85a3:0000:0000:8a2e:0370:7334 and fe80::1ff:fe23:4567:890a; "
		+ "mail someone@example.com; C:\\Users\\Alice Smith\\AppData\\Roaming\\Godot\\x.log and C:/Users/alice/Desktop/game; "
		+ "/home/alice/game and /Users/alice/Library; " + OS.get_user_data_dir() + "/saves/save.sav; "
		+ "link https://example.com/secret-build.zip kept https://github.com/godotengine/godot/issues/1; "
		+ "player Kyleson waved; at 06:20:42 Godot 4.8.stable Object::call failed")
	var s := BugReport.scrub(raw, ["Kyleson"])
	for bad in ["192.168", "203.0.113.5", "2001:0db8", "fe80::", "someone@", "Alice", "Smith", "alice", OS.get_user_data_dir(), "example.com", "Kyleson"]:
		t.check(not s.contains(bad), "a report never holds '%s': %s" % [bad, s])
	t.check(s.contains("https://github.com/godotengine/godot/issues/1") and s.contains("06:20:42") and s.contains("4.8.stable")
		and s.contains("Object::call"), "GitHub links, times, versions and engine names are left alone: " + s)
	t.check(s.contains("<address>") and s.contains("<email>") and s.contains("<name>") and s.contains("<link>") and s.contains("<folder>"),
		"what is taken out is marked, so a reader knows something was there")
	var who := OS.get_environment("USERNAME") if OS.get_environment("USERNAME") != "" else OS.get_environment("USER")
	if who.length() >= 3:
		t.check(not BugReport.scrub("log by %s here" % who).contains(who), "the PC's user name is taken out")


static func _build_and_save(t) -> void:
	var ctx := {"where": "playing", "role": "alone", "seed": 1234, "game_time": "Day 2, 08:00", "pos": "10, 40, -3",
		"held": "flint_knife", "names": ["Bodkin"]}
	var log_lines := PackedStringArray(["ERROR: thing failed at 198.51.100.7", "Bodkin joined", "loaded " + OS.get_user_data_dir() + "/x"])
	var r := BugReport.build("The fire went out by itself\nnear my camp", ctx, log_lines)
	t.check(r.contains("The fire went out by itself") and r.contains("Save version: %d" % SaveSystem.VERSION)
		and r.contains("World seed: 1234") and r.contains("Holding: flint_knife") and r.contains("## Settings")
		and r.contains("ERROR: thing failed"), "the report holds what was written, the build, where and the log")
	t.check(not r.contains("198.51.100.7") and not r.contains("Bodkin") and not r.contains(OS.get_user_data_dir()),
		"log lines are scrubbed of addresses, players' names and folders")
	t.check(not r.contains("names"), "the players' names list itself is never written")
	var shot := Image.create(3000, 40, false, Image.FORMAT_RGB8)
	shot.fill(Color(0.4, 0.3, 0.2))
	var s1 := BugReport.save(r, shot)
	var s2 := BugReport.save(r, null)
	t.check(bool(s1["ok"]) and FileAccess.file_exists(s1["txt"]) and str(s1["txt"]).begins_with(DIR + "/bug_"),
		"the report is saved as a text file in the reports folder: %s" % str(s1))
	t.check(FileAccess.get_file_as_string(s1["txt"]) == r, "the saved file is the report as built")
	t.check(str(s1["png"]) != "" and FileAccess.file_exists(s1["png"]), "the screenshot is saved beside it")
	if str(s1["png"]) != "":
		var img := Image.load_from_file(s1["png"])
		t.check(img != null and img.get_width() <= BugReport.SHOT_MAX_W, "a very wide screenshot is shrunk to fit")
	t.check(bool(s2["ok"]) and s2["txt"] != s1["txt"] and str(s2["png"]) == "", "a second report the same second gets its own name, no picture without one")


static func _issue_link(t) -> void:
	var long := "x".repeat(30000) + " 203.0.113.9"
	var u := BugReport.issue_url("It broke at 203.0.113.9", long)
	t.check(u.begins_with(BugReport.ISSUES_URL + "?title=") and u.length() <= BugReport.URL_MAX,
		"the GitHub issue link is the repository's new issue page, cut to fit (%d)" % u.length())
	t.check(not u.contains("203.0.113.9") and u.contains("cut%20short"), "its title is scrubbed and a cut body says where the rest is")
	var short := BugReport.issue_url("", "short report")
	t.check(short.contains("report%20from%20the%20game") and short.ends_with("short%20report"), "a short report goes in whole")


static func _panel(t) -> void:
	var p := BugReportPanel.new()
	t.get_root().add_child(p)
	p.context = func() -> Dictionary: return {"where": "smoke test", "names": []}
	var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
	p.open(img)
	t.check(p.visible and not p.is_thanking() and p.thanks_text() == "", "the panel opens on the page to write in")
	p.set_text("Trees float after cutting, host was 203.0.113.5")
	var r := p.submit()
	t.check(bool(r["ok"]) and p.is_thanking(), "Save report saves it and turns the panel to its thanks")
	t.check(p.thanks_text() == "If Agent showed up this wouldn't have happened.", "the thanks line is exactly Block's words: " + p.thanks_text())
	# Kyle's report (2026-12-24): the saved line wrapped a letter a line and
	# pushed the thanks and the buttons off the screen.
	var sz := p.get_combined_minimum_size()
	t.check(sz.y < 560.0 and sz.x < 700.0, "the thanks page fits on a small screen, Block's line on it (%s)" % sz)
	var not_sent := p.find_child("NotSent", true, false) as Label
	t.check(not_sent != null and not_sent.is_visible_in_tree() and not_sent.text.begins_with("Not sent yet"),
		"the thanks page says plainly the report isn't sent yet")
	var files := BugReportPanel.files_text(r)
	t.check(files.contains(str(r["txt"]).get_file()) and files.contains(str(r["png"]).get_file()) and files.contains("bug_reports"),
		"it names the report, the screenshot and their folder")
	t.check(BugReportPanel.short_path("C:\\Users\\Kyleson\\AppData\\Roaming\\Godot\\app_userdata\\Stone and Embers\\bug_reports",
		{"APPDATA": "C:\\Users\\Kyleson\\AppData\\Roaming"}) == "%APPDATA%\\Godot\\app_userdata\\Stone and Embers\\bug_reports",
		"the folder shown on the page has no account name in it (Windows)")
	t.check(BugReportPanel.short_path("/home/kyleson/.local/share/godot/app_userdata/Stone and Embers/bug_reports",
		{"APPDATA": "", "HOME": "/home/kyleson"}) == "~/.local/share/godot/app_userdata/Stone and Embers/bug_reports",
		"nor on Linux")
	t.check(not files.contains(OS.get_environment("HOME") + "/") or OS.get_environment("HOME") == "", "the page's own folder line is shortened")
	t.check(not BugReport.issue_title("Kyleson's tree floated", ["Kyleson"]).contains("Kyleson"),
		"the issue title takes out players' names too")
	var url := p.open_issue()
	t.check(url.begins_with(BugReport.ISSUES_URL + "?title=Bug%3A%20Trees") and url.length() <= BugReport.OPEN_MAX
		and not url.contains("203.0.113.5") and url.contains("Paste%20the%20report"),
		"Open GitHub issue opens a short new-issue link that says where to paste (%d)" % url.length())
	t.check(p._copied.visible and p.get_combined_minimum_size().y < 680.0, "it says what to do next and still fits on the screen")
	p.set_text("")
	p._error.text = "the folder couldn't be made: " + "x".repeat(60)
	p._error.visible = true
	t.check(p._error.get_combined_minimum_size().y < 120.0, "an error line wraps by words, not a letter a line")
	p._error.visible = false
	t.check(BugReport.THANKS == "If Agent showed up this wouldn't have happened.", "BugReport.THANKS is worded as Block gave it")
	var saved := FileAccess.get_file_as_string(r["txt"])
	t.check(saved.contains("Trees float after cutting") and not saved.contains("203.0.113.5") and saved.contains("Where: smoke test"),
		"what the player typed is saved, scrubbed too")
	t.check(str(r["png"]) != "", "the screenshot the panel was opened with is saved")
	p.close()
	t.check(not p.visible, "Done or Back closes it")
	p.open(null)
	t.check(not p._with_shot.visible, "with no picture (the start screen) there's no screenshot box")
	p.queue_free()


static func _menus(t) -> void:
	var hud := HUD.new()
	t.get_root().add_child(hud)
	var texts := []
	_button_texts(hud._pause, texts)
	t.check(texts.has("Report a bug..."), "the Esc menu has Report a bug...")
	hud.set_paused(true)
	hud.open_bug_report()   # headless: no picture, opens at once
	t.check(hud.bug_report_open() and not hud._pause.visible, "it opens the report panel in the pause menu's place")
	hud.bug_report.close()
	t.check(not hud.bug_report_open() and hud._pause.visible, "closing it brings the pause menu back")
	hud.open_bug_report()
	hud.set_paused(false)
	t.check(not hud.bug_report_open(), "resuming hides it")
	t.check(HUD.HELP.contains("F8"), "the F1 controls list names F8")
	hud.queue_free()


static func _button_texts(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c is Button:
			out.append((c as Button).text)
		_button_texts(c, out)


static func _clear() -> void:
	var d := DirAccess.open(DIR)
	if d == null:
		return
	for f in d.get_files():
		d.remove(f)
	DirAccess.remove_absolute(DIR)
