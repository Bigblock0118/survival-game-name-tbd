class_name GameUpdate
extends RefCounted
## The start screen's Update button (asked for by Kyle, 2026-12-22; see
## `docs/design/updates.md`): which copy of the game this is, which commit it
## was made from, and the small pure pieces the check and install use.
## The network steps are in `UpdateCheck`.
##
## Three kinds of copy can update themselves:
## - "source": the project files run by Godot from a playtest folder whose
##   launcher (`tools/playtest/play_game.bat`) passed `-- --launcher=PATH`.
##   The new main is downloaded as GitHub's zip of the repository and the
##   launcher unpacks it the next time it starts.
## - "release": an exported Windows build that knows its update link
##   (`FEED_FILE`). The link is a small JSON file (`read_feed`) at an unlisted
##   address, written only when Block publishes a build, never on every merge
##   (Kyle, 2026-12-22). The repository is public, so the link is never in it:
##   only the publishing run writes it into the build. A small script swaps the
##   files once the game has closed. Where the builds are kept and who publishes
##   them waits on Block (question 2150).
## - "clone": a git clone, a developer's copy. It only says whether main has moved;
##   `git pull` updates it.
## Anything else ("none") can't update itself.

const REPO := "Bigblock0118/survival-game-name-tbd"
const BRANCH := "main"
const API := "https://api.github.com/repos/Bigblock0118/survival-game-name-tbd"
const RAW := "https://raw.githubusercontent.com/Bigblock0118/survival-game-name-tbd"
const CODELOAD := "https://codeload.github.com/Bigblock0118/survival-game-name-tbd/zip/"
const SAVE_FILE := "scripts/save/save_system.gd"
## Holds `$Format:%H$` in the repository; `git archive` and GitHub's zip
## downloads put the commit there (`export-subst` in `.gitattributes`), and the
## Windows export writes it before exporting.
const COMMIT_FILE := "res://scripts/update/build_commit.txt"
## Empty in the repository; the publishing run writes the unlisted update link in.
const FEED_FILE := "res://scripts/update/build_feed.txt"
const ASSET := "StoneAndEmbers-windows.zip"
const USER_AGENT := "StoneAndEmbers-updater"
## Beside the launcher: the downloaded zip, and the commit it holds.
const SOURCE_ZIP := "update.zip"
const SOURCE_NOTE := "update.txt"
const RELEASE_DIR := "user://update"


## Which kind of copy this is: "source", "release", "clone" or "none".
static func current_mode() -> String:
	return mode_for(OS.get_cmdline_user_args(), OS.has_feature("template"),
			BuildInfo.commit() != "", OS.get_name() == "Windows", feed_url() != "")


static func mode_for(user_args: PackedStringArray, exported: bool, clone: bool, windows: bool, has_feed: bool) -> String:
	if exported:
		return "release" if windows and has_feed else "none"
	if clone:
		return "clone"
	if launcher_in(user_args) != "" and windows:
		return "source"
	return "none"


## The launcher's path from `--launcher=PATH`, or "".
static func launcher_in(user_args: PackedStringArray) -> String:
	for a in user_args:
		if a.begins_with("--launcher="):
			return a.trim_prefix("--launcher=").strip_edges().trim_prefix("\"").trim_suffix("\"").replace("\\", "/")
	return ""


static func launcher() -> String:
	return launcher_in(OS.get_cmdline_user_args())


## The commit this copy was made from (40 hex characters, or 10 from a clone's
## BuildInfo), or "" when it isn't known.
static func local_commit() -> String:
	if FileAccess.file_exists(COMMIT_FILE):
		var t := FileAccess.get_file_as_string(COMMIT_FILE).strip_edges()
		if is_commit(t):
			return t
	var c := BuildInfo.commit()
	if c != "" and not c.begins_with("unknown"):
		return c.get_slice(" ", 0)
	return ""


## The unlisted update link this build was published with, or "".
static func feed_url() -> String:
	if not FileAccess.file_exists(FEED_FILE):
		return ""
	var t := FileAccess.get_file_as_string(FEED_FILE).strip_edges()
	return t if t.begins_with("https://") else ""


static func is_commit(t: String) -> bool:
	return t.length() >= 7 and t.length() <= 40 and t.is_valid_hex_number()


## True when the two commits are the same (one may be a short form).
static func same_commit(a: String, b: String) -> bool:
	if a == "" or b == "":
		return false
	return a.begins_with(b) if a.length() >= b.length() else b.begins_with(a)


## SaveSystem.VERSION in a copy of `save_system.gd`, or 0.
static func save_version_in(text: String) -> int:
	var re := RegEx.new()
	re.compile("(?m)^const VERSION := (\\d+)")
	var m := re.search(text)
	return int(m.get_string(1)) if m != null else 0


## The update link's answer, checked: {"commit", "save_version", "zip", "date",
## "title"}, or {} when it isn't one. The link's file looks like
## {"commit": "<40 hex>", "save_version": 46, "zip": "https://.../build.zip",
##  "date": "2026-12-22", "title": "what changed"}.
static func read_feed(d: Dictionary) -> Dictionary:
	var c := str(d.get("commit", ""))
	var z := str(d.get("zip", ""))
	if not is_commit(c) or not z.begins_with("https://"):
		return {}
	return {"commit": c, "save_version": int(d.get("save_version", 0)), "zip": z,
		"date": str(d.get("date", "")).left(10), "title": str(d.get("title", ""))}


static func source_zip_url(commit: String) -> String:
	return CODELOAD + commit


static func save_file_url(commit: String) -> String:
	return "%s/%s/%s" % [RAW, commit, SAVE_FILE]


## Where a downloaded update goes for this kind of copy ("" when it can't).
static func download_path(mode: String) -> String:
	if mode == "source":
		var l := launcher()
		return "" if l == "" else l.get_base_dir().path_join(SOURCE_ZIP)
	if mode == "release":
		return ProjectSettings.globalize_path(RELEASE_DIR).path_join(ASSET)
	return ""


## The script that puts an exported build's update in place: it waits for the
## game (process `pid`) to close, unpacks the zip over the game's folder, and
## starts the game again.
static func apply_script(pid: int, zip: String, game_dir: String, exe: String) -> String:
	var w := zip.replace("/", "\\")
	var d := game_dir.replace("/", "\\")
	var e := exe.replace("/", "\\")
	var lines: Array[String] = [
		"@echo off",
		"rem Written by Stone and Embers' Update button. It waits for the game to close,",
		"rem puts the new build in place and starts it again.",
		"echo Updating Stone and Embers, the game will start again in a moment ...",
		":wait",
		"tasklist /fi \"PID eq %d\" 2>nul | find \"%d\" >nul && (timeout /t 1 /nobreak >nul & goto wait)" % [pid, pid],
		"tar -xf \"%s\" -C \"%s\"" % [w, d],
		"if errorlevel 1 goto fail",
		"del \"%s\"" % w,
		"start \"\" \"%s\"" % e,
		"exit /b 0",
		":fail",
		"echo The update could not be unpacked. The zip is still at %s" % w,
		"pause",
		"exit /b 1",
	]
	return "\r\n".join(lines) + "\r\n"
