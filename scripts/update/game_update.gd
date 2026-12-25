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
## - "clone": a git clone, a developer's copy (Block, 2026-12-23: the button is
##   for the developers' own use). On main it pulls the new commits itself
##   (`git pull --ff-only`) and starts the game again, importing first; on
##   another branch it only says main has moved.
## Anything else ("none") can't update itself, and the start screen leaves the
## button out.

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
## "title", "sha256"}, or {} when it isn't one. The link's file looks like
## {"commit": "<40 hex>", "save_version": 46, "zip": "https://.../build.zip",
##  "date": "2026-12-22", "title": "what changed", "sha256": "<64 hex>"}.
## `sha256` is optional: the zip's SHA-256, checked before it is unpacked. An
## answer that has one that isn't 64 hex characters is refused, so a mangled
## checksum never turns the check off ("sha256" is "" when the answer has none).
static func read_feed(d: Dictionary) -> Dictionary:
	var c := str(d.get("commit", ""))
	var z := str(d.get("zip", ""))
	if not is_commit(c) or not z.begins_with("https://"):
		return {}
	var h := ""
	if d.has("sha256"):
		h = str(d["sha256"]).strip_edges().to_lower()
		if not is_sha256(h):
			return {}
	return {"commit": c, "save_version": int(d.get("save_version", 0)), "zip": z,
		"date": str(d.get("date", "")).left(10), "title": str(d.get("title", "")), "sha256": h}


static func is_sha256(t: String) -> bool:
	return t.length() == 64 and t.is_valid_hex_number()


## True when the file at `path` has SHA-256 `expected` (64 hex characters).
## Reads the whole file: call it off the main thread for a big download.
static func sha256_matches(path: String, expected: String) -> bool:
	if not is_sha256(expected.to_lower()) or not FileAccess.file_exists(path):
		return false
	return FileAccess.get_sha256(path) == expected.to_lower()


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


## The branch in BuildInfo's line ("abc1234def (main)"), or "" when the
## clone's HEAD is detached or there's no clone.
static func branch_of(build_line: String) -> String:
	var i := build_line.find(" (")
	if i < 0 or not build_line.ends_with(")"):
		return ""
	var b := build_line.substr(i + 2, build_line.length() - i - 3)
	return "" if b == "detached" else b


## Where git may be, in the order tried: on the PATH, then Git for Windows'
## usual folders, then the git GitHub Desktop carries with it (newest first).
## `env` holds LOCALAPPDATA and PROGRAMFILES; `desktop_apps` the app-* folders
## found in GitHub Desktop's folder.
static func git_candidates(windows: bool, env: Dictionary, desktop_apps: PackedStringArray) -> Array[String]:
	var out: Array[String] = ["git"]
	if not windows:
		return out
	var pf := str(env.get("PROGRAMFILES", "C:/Program Files")).replace("\\", "/")
	out.append(pf.path_join("Git/cmd/git.exe"))
	var local := str(env.get("LOCALAPPDATA", "")).replace("\\", "/")
	if local != "":
		out.append(local.path_join("Programs/Git/cmd/git.exe"))
		var apps := Array(desktop_apps)
		apps.sort()
		apps.reverse()
		for a in apps:
			out.append(local.path_join("GitHubDesktop").path_join(str(a)).path_join("resources/app/git/cmd/git.exe"))
	return out


## The first git that answers `git --version`, or "". Runs programs: call it
## off the main thread.
static func find_git() -> String:
	var windows := OS.get_name() == "Windows"
	var env := {"PROGRAMFILES": OS.get_environment("PROGRAMFILES"), "LOCALAPPDATA": OS.get_environment("LOCALAPPDATA")}
	if str(env["PROGRAMFILES"]) == "":
		env.erase("PROGRAMFILES")
	var apps := PackedStringArray()
	if windows and str(env["LOCALAPPDATA"]) != "":
		var dir := DirAccess.open(str(env["LOCALAPPDATA"]).path_join("GitHubDesktop"))
		if dir != null:
			for d in dir.get_directories():
				if d.begins_with("app-"):
					apps.append(d)
	for g in git_candidates(windows, env, apps):
		if g != "git" and not FileAccess.file_exists(g):
			continue
		var out: Array = []
		if OS.execute(g, PackedStringArray(["--version"]), out, true) == 0:
			return g
	return ""


## Pulls the newest main into the clone at `root` (fast-forward only, so local
## commits or edits that clash are left alone and git says why). Runs
## programs: call it off the main thread. {"ok": bool, "out": git's last lines}.
static func pull_clone(root: String) -> Dictionary:
	var git := find_git()
	if git == "":
		return {"ok": false, "out": "Couldn't find git. Install Git for Windows (git-scm.com) or put git on the PATH, or pull in GitHub Desktop."}
	var out: Array = []
	var code := OS.execute(git, PackedStringArray(["-C", root, "pull", "--ff-only", "--quiet", "origin", BRANCH]), out, true)
	var text := ""
	for o in out:
		text += str(o)
	return {"ok": code == 0, "out": last_lines(text, 4)}


static func last_lines(text: String, n: int) -> String:
	var lines := PackedStringArray()
	for l in text.strip_edges().split("\n"):
		if l.strip_edges() != "":
			lines.append(l.strip_edges())
	return "\n".join(lines.slice(maxi(lines.size() - n, 0)))


## The arguments that start the game again from the clone at `project`: the
## window and driver choices it was started with, never the editor's debugger
## ones, then its own `--` arguments.
static func restart_args(cmdline: PackedStringArray, user_args: PackedStringArray, project: String) -> PackedStringArray:
	const PAIRS := ["--rendering-driver", "--rendering-method", "--display-driver", "--audio-driver", "--log-file"]
	const FLAGS := ["--fullscreen", "--maximized", "--windowed"]
	var out := PackedStringArray(["--path", project])
	var i := 0
	while i < cmdline.size():
		var a := cmdline[i]
		if a == "--":
			break
		if a in PAIRS and i + 1 < cmdline.size():
			out.append(a)
			out.append(cmdline[i + 1])
			i += 1
		elif a in FLAGS:
			out.append(a)
		i += 1
	if not user_args.is_empty():
		out.append("--")
		out.append_array(user_args)
	return out


## The script that starts a pulled clone again: it waits for the game (process
## `pid`) to close, imports the new files (a new class_name needs it) and
## starts the game. A .bat on Windows, sh elsewhere.
static func restart_script(windows: bool, pid: int, godot: String, args: PackedStringArray) -> String:
	if windows:
		var exe := godot.replace("/", "\\")
		var console: String = exe
		if not exe.ends_with("_console.exe"):
			console = exe.trim_suffix(".exe") + "_console.exe"
		var q := PackedStringArray()
		for a in args:
			q.append("\"%s\"" % a)
		var project := "."
		if args.has("--path"):
			project = args[args.find("--path") + 1]
		var lines: Array[String] = [
			"@echo off",
			"rem Written by Stone and Embers' Update button after git pull. It waits for",
			"rem the game to close, imports the new files and starts the game again.",
			"echo Importing the update, the game will start again in a moment ...",
			":wait",
			"tasklist /fi \"PID eq %d\" 2>nul | find \"%d\" >nul && (timeout /t 1 /nobreak >nul & goto wait)" % [pid, pid],
			"set GODOTC=\"%s\"" % console,
			"if not exist %%GODOTC%% set GODOTC=\"%s\"" % exe,
			"%%GODOTC%% --headless --path \"%s\" --import" % project,
			"start \"\" \"%s\" %s" % [exe, " ".join(q)],
			"exit /b 0",
		]
		return "\r\n".join(lines) + "\r\n"
	var sh := PackedStringArray()
	for a in args:
		sh.append("'%s'" % a.replace("'", "'\\''"))
	var project_sh := "."
	if args.has("--path"):
		project_sh = args[args.find("--path") + 1]
	return "while kill -0 %d 2>/dev/null; do sleep 1; done; '%s' --headless --path '%s' --import; '%s' %s &" % [pid, godot, project_sh, godot, " ".join(sh)]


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
