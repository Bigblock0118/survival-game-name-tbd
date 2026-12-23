class_name BugReportPanel
extends PanelContainer
## Esc → Report a bug... (and F8, and the start screen's Report a bug; asked
## for by Block, 2026-12-23): the player writes what went wrong, the panel
## saves it as a report with BugReport, then says BugReport.THANKS (Block's
## playtest joke, worded as he gave it) and offers to open the reports folder
## or copy a GitHub issue link. Nothing leaves the PC unless the player
## shares it.
##
## `context` is a Callable returning what the game knows about where the
## player is (main's bug_context, or the start screen's); `open(shot)` takes
## the screenshot taken just before the panel showed.

signal closed

var context := Callable()
var shot: Image = null
var last: Dictionary = {}      # the last save's result (BugReport.save)
var last_report := ""
var _text: TextEdit
var _with_shot: CheckBox
var _write: VBoxContainer
var _done: VBoxContainer
var _thanks: Label
var _saved: Label
var _copied: Label
var _error: Label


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
		+ "computer only, and you choose whether to share it. It holds what you write, the game's version "
		+ "and settings, where you are in the world and the game's last log lines; never your name, "
		+ "your computer's name, network addresses or folders.")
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
	_saved = Label.new()
	_saved.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_saved.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_saved.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	_done.add_child(_saved)
	_copied = Label.new()
	_copied.text = ("Copied. Paste it into your browser to open a GitHub issue with the report filled in, "
		+ "drag the screenshot in, and press Submit there.")
	_copied.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_copied.custom_minimum_size = Vector2(540, 0)
	_copied.add_theme_color_override("font_color", Color(0.93, 0.86, 0.68))
	_copied.visible = false
	_done.add_child(_copied)
	var row := _row(_done)
	_button(row, "Open folder", open_folder)
	_button(row, "Copy GitHub issue link", copy_issue_link).name = "CopyLink"
	_spacer(row)
	_button(row, "Done", close)
	_done.visible = false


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
	last_report = BugReport.build(_text.text, ctx, BugReport.recent_log())
	last = BugReport.save(last_report, shot if _with_shot.button_pressed else null)
	if not last["ok"]:
		_error.text = "The report couldn't be saved: %s" % last["error"]
		_error.visible = true
		_center()
		return last
	var file := str(last["txt"]).get_file()
	_saved.text = "Saved as %s%s in the bug_reports folder of the game's user folder." % [
		file, " (with a screenshot)" if str(last["png"]) != "" else ""]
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


func copy_issue_link() -> bool:
	if last_report == "":
		return false
	var ok := CoopInvite.copy(BugReport.issue_url(_text.text, last_report))
	_copied.visible = ok
	_center()
	return ok


func _center() -> void:
	reset_size()
	size = get_combined_minimum_size()
	var vs := get_viewport_rect().size if is_inside_tree() else Vector2(1280, 720)
	position = ((vs - size) * 0.5).round()
