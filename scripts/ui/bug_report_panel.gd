class_name BugReportPanel
extends PanelContainer
## Esc → Report a bug... (and F8, and the start screen's Report a bug; asked
## for by Block, 2026-12-23): the player writes what went wrong, the panel
## saves it as a report with BugReport, then says BugReport.THANKS (Block's
## playtest joke, worded as he gave it), says plainly that it isn't sent yet,
## and offers the two ways to send it: Open GitHub issue (the browser opens a
## new issue and the report goes on the clipboard to paste in) or the files
## from Open folder sent to Block or Kyle (Block, 2026-12-24: "make it easier
## to send and clear to the tester that they need to send them"). Nothing
## leaves the PC unless the player sends it.
##
## `context` is a Callable returning what the game knows about where the
## player is (main's bug_context, or the start screen's); `open(shot)` takes
## the screenshot taken just before the panel showed.

signal closed

var context := Callable()
var shot: Image = null
var last: Dictionary = {}      # the last save's result (BugReport.save)
var last_report := ""
var _names: Array = []         # players' names from the last save's context, kept out of the issue title
var _text: TextEdit
var _with_shot: CheckBox
var _write: VBoxContainer
var _done: VBoxContainer
var _thanks: Label
var _copied: Label
var _files: Label
var _error: Label
var _not_sent: Label


func _init() -> void:
	name = "BugReportPanel"
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_theme_stylebox_override("panel", HUD.panel_style(Color(0.07, 0.07, 0.06, 0.95)))
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(540, 0)
	add_child(box)
	_build_write(box)
	_build_done(box)
	visible = false


func _build_write(box: VBoxContainer) -> void:
	_write = VBoxContainer.new()
	_write.add_theme_constant_override("separation", 8)
	box.add_child(_write)
	var title := Label.new()
	title.text = "Report a bug"
	title.add_theme_font_size_override("font_size", 20)
	_write.add_child(title)
	var note := Label.new()
	note.text = ("Say what went wrong and what you were doing just before. The report is saved on this "
		+ "computer, and nobody sees it until you send it: the next page shows how. It holds what you write, "
		+ "the game's version and settings, where you are in the world and the game's last log lines; "
		+ "never your name, your computer's name, network addresses or folders.")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(540, 0)
	note.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	_write.add_child(note)
	_text = TextEdit.new()
	_text.name = "ReportText"
	_text.placeholder_text = "What happened? What did you expect to happen?"
	_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_text.custom_minimum_size = Vector2(540, 180)
	_write.add_child(_text)
	_with_shot = CheckBox.new()
	_with_shot.text = "Add a screenshot of the game"
	_with_shot.button_pressed = true
	_write.add_child(_with_shot)
	_error = Label.new()
	_error.add_theme_color_override("font_color", Color(0.95, 0.55, 0.45))
	_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error.custom_minimum_size = Vector2(540, 0)   # a wrapping label needs a width, or it wraps a letter a line
	_error.visible = false
	_write.add_child(_error)
	var row := _row(_write)
	_button(row, "Back", close)
	_spacer(row)
	_button(row, "Save report", submit).name = "Send"


func _build_done(box: VBoxContainer) -> void:
	_done = VBoxContainer.new()
	_done.add_theme_constant_override("separation", 10)
	box.add_child(_done)
	_thanks = Label.new()
	_thanks.name = "Thanks"
	_thanks.text = BugReport.THANKS
	_thanks.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_thanks.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_thanks.custom_minimum_size = Vector2(540, 0)
	_thanks.add_theme_font_override("font", UiStyle.heading_font())
	_thanks.add_theme_font_size_override("font_size", 24)
	_thanks.add_theme_color_override("font_color", UiStyle.ACCENT)
	_done.add_child(_thanks)
	# Every wrapping label here has a width of its own: one without wraps a
	# letter a line, and the saved line made this page 2,500 pixels tall,
	# Block's line and the buttons off the screen (Kyle's report, 2026-12-24).
	_not_sent = _wrapped(_done, "Not sent yet. Block and Kyle only see this report once you send it to them.",
		Color(0.98, 0.62, 0.45))
	_not_sent.name = "NotSent"
	_not_sent.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_not_sent.add_theme_font_size_override("font_size", 18)
	var how := _wrapped(_done, ("Send it one of two ways:\n"
		+ "1. Open GitHub issue: your browser opens a new issue and the report is copied. Paste it in "
		+ "(Ctrl+V), drag the screenshot in and press Create.\n"
		+ "2. No GitHub account? Open folder and send the files below to Block or Kyle (Discord, email, anything)."),
		UiStyle.TEXT)
	how.name = "HowToSend"
	_files = _wrapped(_done, "", UiStyle.TEXT_DIM)
	_files.name = "Files"
	_copied = _wrapped(_done, "", Color(0.93, 0.86, 0.68))
	_copied.name = "Copied"
	_copied.visible = false
	var row := _row(_done)
	_button(row, "Open GitHub issue", open_issue).name = "OpenIssue"
	_button(row, "Copy report", copy_report).name = "CopyReport"
	_button(row, "Open folder", open_folder).name = "OpenFolder"
	_spacer(row)
	_button(row, "Done", close)
	_done.visible = false


func _wrapped(parent: Control, text: String, colour: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(540, 0)
	l.add_theme_color_override("font_color", colour)
	parent.add_child(l)
	return l


func _row(parent: Control) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	parent.add_child(r)
	return r


func _spacer(row: HBoxContainer) -> void:
	var s := Control.new()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(s)


func _button(row: HBoxContainer, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	row.add_child(b)
	return b


# --- use ----------------------------------------------------------------------

## Show the panel, empty, with `shot_img` (null: no screenshot to offer).
func open(shot_img: Image = null) -> void:
	shot = shot_img if shot_img != null and not shot_img.is_empty() else null
	_with_shot.visible = shot != null
	_with_shot.button_pressed = shot != null
	_text.text = ""
	_error.visible = false
	_copied.visible = false
	_write.visible = true
	_done.visible = false
	visible = true
	_center()
	_text.grab_focus.call_deferred()


func close() -> void:
	visible = false
	shot = null
	closed.emit()


## Save the report; on success the panel turns to the thanks page.
func submit() -> Dictionary:
	var ctx: Dictionary = context.call() if context.is_valid() else {}
	_names = ctx.get("names", [])
	last_report = BugReport.build(_text.text, ctx, BugReport.recent_log())
	last = BugReport.save(last_report, shot if _with_shot.button_pressed else null)
	if not last["ok"]:
		_error.text = "The report couldn't be saved: %s" % last["error"]
		_error.visible = true
		_center()
		return last
	_files.text = files_text(last)
	_write.visible = false
	_done.visible = true
	_center()
	return last


func is_thanking() -> bool:
	return visible and _done.visible


func thanks_text() -> String:
	return _thanks.text if is_thanking() else ""


func set_text(t: String) -> void:
	_text.text = t


func open_folder() -> void:
	var p := ProjectSettings.globalize_path(str(last.get("txt", "")))
	if p != "" and FileAccess.file_exists(p):
		OS.shell_show_in_file_manager(p)
	else:
		DirAccess.make_dir_recursive_absolute(BugReport.root())
		OS.shell_open(BugReport.folder())


## The files to send, shown plainly: their names and the folder they're in,
## written without the PC's account name (a tester may take a picture of
## the page): %APPDATA% or ~ stands for the start of the path.
static func files_text(saved: Dictionary) -> String:
	var t := "Report: %s" % str(saved.get("txt", "")).get_file()
	if str(saved.get("png", "")) != "":
		t += "\nScreenshot: %s" % str(saved["png"]).get_file()
	t += "\nFolder: %s" % short_path(ProjectSettings.globalize_path(str(saved.get("txt", "")).get_base_dir()))
	return t


## `path` with the user's own folder written as %APPDATA% or ~, so it shows
## no account name; anything else it can't shorten becomes the game's user
## folder by name.
static func short_path(path: String, env: Dictionary = {}) -> String:
	var p := path.replace("\\", "/")
	for pair in [["APPDATA", "%APPDATA%"], ["HOME", "~"], ["USERPROFILE", "%USERPROFILE%"]]:
		var root := str(env.get(pair[0], OS.get_environment(pair[0]))).replace("\\", "/").trim_suffix("/")
		if root != "" and p.to_lower().begins_with(root.to_lower() + "/"):
			var rest := p.substr(root.length())
			return pair[1] + (rest.replace("/", "\\") if pair[1].begins_with("%") else rest)
	return BugReport.scrub(path)


## Open GitHub issue: the report on the clipboard and the browser on a new
## issue that says where to paste it. Returns the link it opened ("" with no
## report). With no clipboard or no browser it says to send the files.
func open_issue() -> String:
	if last_report == "":
		return ""
	var url := BugReport.open_url(_text.text, _names)
	var copied := CoopInvite.copy(last_report)
	var opened := DisplayServer.get_name() != "headless" and OS.shell_open(url) == OK
	if opened and copied:
		_say("Your browser is opening GitHub and the report is copied: paste it in (Ctrl+V), drag the screenshot in and press Create. Not signed in? Sign in there first, or send the files instead.")
	elif copied:
		_say("The report is copied, but no browser opened. Paste it into a message to Block or Kyle with the screenshot, or go to the game's GitHub page and open a new issue.")
	else:
		_say("Couldn't copy the report or open a browser here: press Open folder and send the files to Block or Kyle.")
	return url


## Copy report: the whole report on the clipboard, to paste anywhere.
func copy_report() -> bool:
	if last_report == "":
		return false
	var ok := CoopInvite.copy(last_report)
	_say("The report is copied: paste it into a message to Block or Kyle, with the screenshot." if ok
		else "Couldn't copy here: press Open folder and send the files to Block or Kyle.")
	return ok


func _say(t: String) -> void:
	_copied.text = t
	_copied.visible = true
	_center()


func copy_issue_link() -> bool:
	if last_report == "":
		return false
	var ok := CoopInvite.copy(BugReport.issue_url(_text.text, last_report, _names))
	if ok:
		_say("Copied. Paste it into your browser to open a GitHub issue with the report filled in, drag the screenshot in, and press Create.")
	return ok


func _center() -> void:
	reset_size()
	size = get_combined_minimum_size()
	var vs := get_viewport_rect().size if is_inside_tree() else Vector2(1280, 720)
	position = ((vs - size) * 0.5).round()
