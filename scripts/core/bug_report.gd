class_name BugReport
extends RefCounted
## Bug reports written by players (asked for by Block, 2026-12-23): what the
## player typed, which build and settings the game ran with, where they were
## and the game's last log lines, saved as a text file (and a screenshot)
## in the game's user folder, under bug_reports/. Nothing is sent anywhere
## by itself: the player opens a GitHub issue to paste it into, or sends the
## files from the folder, themselves (BugReportPanel).
##
## Private details never go in a report (Kyle's rule, 2026-12-22, the
## repository is public): `scrub` takes out addresses (IPv4 and IPv6), email
## addresses, folder paths (the user folder, the game's folder, home
## folders), the PC's user and computer names, players' names and links
## other than GitHub's and Godot's, from every line, what the player typed
## too. The report never asks for an account name, the PC's id or a network
## address in the first place.
##
## After a report is saved the panel says THANKS, a playtest joke worded
## exactly as Block gave it.

const THANKS := "If Agent showed up this wouldn't have happened."
const ROOT := "user://bug_reports"
## Engine metadata that moves the reports folder (the smoke test uses its
## own, so it never touches the player's reports).
const ROOT_META := "bug_report_root"
const ISSUES_URL := "https://github.com/Bigblock0118/survival-game-name-tbd/issues/new"
## The game's own log (Godot writes it on desktop by default).
const LOG_FILE := "user://logs/godot.log"
const LOG_LINES := 60
## Longest issue link: browsers and GitHub cut longer ones off.
const URL_MAX := 7000
## A screenshot wider than this is halved until it fits (a 5160 px wide
## screen made 10 MB pictures).
const SHOT_MAX_W := 2560
const TEXT_MAX := 4000
## Links kept as they are; any other link may be an unlisted download.
const KEEP_HOSTS := ["github.com", "godotengine.org"]
## Environment variables naming the person or the PC.
const NAME_VARS := ["USERNAME", "USER", "LOGNAME", "COMPUTERNAME", "HOSTNAME", "USERDOMAIN", "NAME"]


static func root() -> String:
	return str(Engine.get_meta(ROOT_META)) if Engine.has_meta(ROOT_META) else ROOT


## The reports folder as the PC names it, for "Open folder".
static func folder() -> String:
	return ProjectSettings.globalize_path(root())


# --- what goes in a report -----------------------------------------------------

## The whole report. `text` is what the player wrote; `ctx` is what the game
## knows about where they were (main's `bug_context`, or the start screen's):
## "where", "role", "seed", "game_time", "pos", "held", "quality", "one_life",
## "fps", and "names" (players' names, only used to take them out).
static func build(text: String, ctx: Dictionary, log_lines: PackedStringArray = PackedStringArray()) -> String:
	var names: Array = ctx.get("names", [])
	var out: Array[String] = []
	out.append("# Bug report: %s" % ProjectSettings.get_setting("application/config/name", "Stone and Embers"))
	out.append("Written: %s" % Time.get_datetime_string_from_system(false, true))
	out.append("")
	out.append("## What happened")
	var said := text.strip_edges().left(TEXT_MAX)
	out.append(said if said != "" else "(nothing written)")
	out.append("")
	out.append("## Build")
	var c := BuildInfo.commit()
	out.append("Commit: %s" % (c if c != "" else "not run from a git clone (an exported build)"))
	out.append("Save version: %d" % SaveSystem.VERSION)
	out.append("Godot: %s" % Engine.get_version_info().get("string", "?"))
	out.append("System: %s, %d threads" % [OS.get_name(), OS.get_processor_count()])
	out.append("Graphics card: %s" % RenderingServer.get_video_adapter_name())
	out.append("")
	out.append("## Where")
	for k in [["where", "Where"], ["role", "Playing"], ["seed", "World seed"], ["game_time", "Game time"],
			["pos", "Position (block coordinates)"], ["held", "Holding"], ["quality", "Quality"],
			["one_life", "One life only"], ["fps", "Frames a second"]]:
		if ctx.has(k[0]):
			out.append("%s: %s" % [k[1], str(ctx[k[0]])])
	out.append("")
	out.append("## Settings")
	out.append_array(settings_lines())
	out.append("")
	out.append("## Last lines of the game's log")
	if log_lines.is_empty():
		out.append("(no log found)")
	else:
		for l in log_lines:
			out.append(l)
	return scrub("\n".join(out), names) + "\n"


## Every option as the Options menu shows it, and the units and HUD size.
static func settings_lines() -> Array[String]:
	var out: Array[String] = []
	out.append("Preset: %s" % GameSettings.preset_name())
	for o in GameSettings.OPTIONS:
		out.append("%s / %s: %s" % [o[0], o[5], GameSettings.value_text(o[0], o[1])])
	out.append("Units: %s" % ("US" if Units.imperial() else "metric"))
	out.append("HUD size: %d%%" % roundi(UiScale.value() * 100.0))
	return out


## The last `n` lines of the game's log (not scrubbed: build() does that).
static func recent_log(n := LOG_LINES, path := LOG_FILE) -> PackedStringArray:
	if not FileAccess.file_exists(path):
		return PackedStringArray()
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return PackedStringArray()
	var size := f.get_length()
	var from := maxi(0, size - 24000)   # the tail is enough; logs can grow long
	f.seek(from)
	var t := f.get_buffer(size - from).get_string_from_utf8()
	f.close()
	var lines := t.split("\n")
	if from > 0 and lines.size() > 0:
		lines.remove_at(0)   # a cut first line
	var kept := PackedStringArray()
	for l in lines:
		if l.strip_edges() != "":
			kept.append(l.strip_edges(false, true))
	return kept.slice(maxi(0, kept.size() - n))


# --- keeping private details out ----------------------------------------------

## `s` with addresses, emails, folder paths, the PC's user and computer
## names, `names` and unknown links taken out.
static func scrub(s: String, names: Array = []) -> String:
	var t := s
	# Folders first, longest first, while they are whole.
	var dirs: Array[String] = []
	for d in [OS.get_user_data_dir(), ProjectSettings.globalize_path("res://"), OS.get_executable_path().get_base_dir(),
			OS.get_environment("USERPROFILE"), OS.get_environment("HOME"), OS.get_environment("APPDATA"), OS.get_environment("LOCALAPPDATA")]:
		var p := str(d).trim_suffix("/").trim_suffix("\\")
		if p.length() > 3:
			dirs.append(p)
			dirs.append(p.replace("/", "\\"))
			dirs.append(p.replace("\\", "/"))
	dirs.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	for d in dirs:
		t = _replace_nocase(t, d, "<folder>")
	t = _sub(t, "(?i)([a-z]:[\\\\/]+(?:users|documents and settings)[\\\\/]+)(?:[^\\\\/\"'<>\\n]+(?=[\\\\/])|[^\\\\/\\s\"'<>]+)", "$1<name>")
	t = _sub(t, "(/(?:home|Users)/)[^/\\s\"'<>]+", "$1<name>")
	t = _sub(t, "(?i)\\b(?:https?|ftp)://[^\\s\"'<>]+", "", true)
	t = _sub(t, "[\\w.+-]+@[\\w-]+(?:\\.[\\w-]+)+", "<email>")
	t = _sub(t, "(?<![\\w.])(?:\\d{1,3}\\.){3}\\d{1,3}(?![\\w.])", "<address>")
	t = _sub(t, "(?<![\\w:])(?:[0-9a-fA-F]{1,4}:){7}[0-9a-fA-F]{1,4}(?![\\w:])", "<address>")
	t = _sub(t, "(?<![\\w:])(?:[0-9a-fA-F]{1,4}:){1,7}:(?:[0-9a-fA-F]{1,4}(?::[0-9a-fA-F]{1,4}){0,6})?(?![\\w:])", "<address>")
	var who: Array[String] = []
	for v in NAME_VARS:
		who.append(OS.get_environment(v))
	for n in names:
		who.append(str(n))
	for n in who:
		if n.strip_edges().length() >= 3:
			t = _sub(t, "(?i)(?<![\\w])" + _escape(n.strip_edges()) + "(?![\\w])", "<name>")
	return t


## Links: GitHub's and Godot's stay, any other becomes "<link>".
static func _keep_link(url: String) -> String:
	var host := url.get_slice("://", 1).get_slice("/", 0).to_lower()
	for k in KEEP_HOSTS:
		if host == k or host.ends_with("." + k):
			return url
	return "<link>"


static func _sub(t: String, pattern: String, with: String, links := false) -> String:
	var re := RegEx.create_from_string(pattern)
	if re == null or not re.is_valid():
		return t
	if not links:
		return re.sub(t, with, true)
	var out := ""
	var at := 0
	for m in re.search_all(t):
		out += t.substr(at, m.get_start() - at) + _keep_link(m.get_string())
		at = m.get_end()
	return out + t.substr(at)


static func _replace_nocase(t: String, what: String, with: String) -> String:
	var lo := t.to_lower()
	var w := what.to_lower()
	var out := ""
	var at := 0
	var i := lo.find(w)
	while i >= 0:
		out += t.substr(at, i - at) + with
		at = i + what.length()
		i = lo.find(w, at)
	return out + t.substr(at)


static func _escape(s: String) -> String:
	var out := ""
	for ch in s:
		out += ("\\" + ch) if "\\^$.|?*+()[]{}/-".contains(ch) else ch
	return out


# --- saving and sharing -------------------------------------------------------

## Write the report (and `shot`, when there is one) to the reports folder.
## {"ok", "txt", "png" ("" with no picture), "error"}.
static func save(report: String, shot: Image = null) -> Dictionary:
	var dir := root()
	DirAccess.make_dir_recursive_absolute(dir)
	var stamp := Time.get_datetime_string_from_system(false, false).replace(":", "-").replace("T", "_")
	var base := "%s/bug_%s" % [dir, stamp]
	var n := 2
	while FileAccess.file_exists(base + ".txt"):
		base = "%s/bug_%s_%d" % [dir, stamp, n]
		n += 1
	var f := FileAccess.open(base + ".txt", FileAccess.WRITE)
	if f == null:
		return {"ok": false, "txt": "", "png": "", "error": error_string(FileAccess.get_open_error())}
	f.store_string(report)
	f.close()
	var png := ""
	if shot != null and not shot.is_empty():
		var img := shot.duplicate() as Image
		while img.get_width() > SHOT_MAX_W:
			img.resize(img.get_width() >> 1, img.get_height() >> 1, Image.INTERPOLATE_BILINEAR)
		if img.save_png(base + ".png") == OK:
			png = base + ".png"
	return {"ok": true, "txt": base + ".txt", "png": png, "error": ""}


## What the browser opens with "Open GitHub issue": the title and where to
## paste, never the report itself, so the link stays short enough for any
## browser to be handed it (the report goes on the clipboard instead).
const PASTE_HERE := "Paste the report from the game here (Ctrl+V): pressing Open GitHub issue copied it.\nThen drag the screenshot in (Open folder in the game shows it) and press Create (or Submit new issue).\n\n"
const OPEN_MAX := 2000


## The issue's title: "Bug: " and the first line the player wrote, scrubbed
## like the report, players' names (`names`) too.
static func issue_title(text: String, names: Array = []) -> String:
	var first := text.strip_edges().get_slice("\n", 0).left(60)
	return "Bug: " + (scrub(first, names) if first != "" else "report from the game")


## The short "new issue" link the panel opens in the browser (PASTE_HERE).
static func open_url(text: String, names: Array = []) -> String:
	return "%s?title=%s&body=%s" % [ISSUES_URL, issue_title(text, names).uri_encode(), PASTE_HERE.uri_encode()]


## A GitHub "new issue" link with the report filled in, cut to fit.
static func issue_url(text: String, report: String, names: Array = []) -> String:
	var head := "%s?title=%s&body=" % [ISSUES_URL, issue_title(text, names).uri_encode()]
	var note := "\n\n(The report was cut short to fit the link: the whole report, and a screenshot to drag in here, are in the game's bug_reports folder.)"
	var body := report
	if (head + body.uri_encode()).length() > URL_MAX:
		var lo := 0
		var hi := report.length()
		while lo < hi:
			var mid := (lo + hi + 1) >> 1
			if (head + (report.left(mid) + note).uri_encode()).length() <= URL_MAX:
				lo = mid
			else:
				hi = mid - 1
		body = report.left(lo) + note
	return head + body.uri_encode()
