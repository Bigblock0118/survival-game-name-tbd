class_name UpdateCheck
extends Node
## The network side of the start screen's Update button (Kyle, 2026-12-22;
## `docs/design/updates.md`): asks for the signed update (`GameUpdate.read_signed_feed`)
## and whether it is newer than this copy, which save version it has,
## downloads it, checks it and hands it to the launcher or the swap script.
## A developer's git clone on main pulls it instead (Block, 2026-12-23), on a
## thread of its own, and starts again through a small script that imports first.
## One request at a time, on an HTTPRequest with its own thread.

signal changed

## idle, checking, current, available, unavailable, downloading, ready, failed
var state := "idle"
var mode := ""
var local := ""
var remote := ""          # the newer commit
var remote_title := ""    # its first line, or the release's name
var remote_date := ""     # yyyy-mm-dd
var remote_save := 0      # its SaveSystem.VERSION, 0 when not known
var message := ""         # why it failed or can't update
var branch := ""          # a clone's branch ("" when detached)
var pulled := ""          # what git said after a clone's pull
var _url := ""            # what to download
var _sha256 := ""         # the zip's SHA-256 from the update link, "" when it gave none
var _path := ""           # where it goes
var _step := ""
var _http: HTTPRequest
var _pull: Thread = null
var _verify: Thread = null


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.use_threads = true
	add_child(_http)
	_http.request_completed.connect(_on_done)


func _exit_tree() -> void:
	if _pull != null:
		_pull.wait_to_finish()
		_pull = null
	if _verify != null:
		_verify.wait_to_finish()
		_verify = null


func busy() -> bool:
	return state == "checking" or state == "downloading"


## True when this copy can download and install the update itself: a clone
## only on main, so a developer's own branch is never moved.
func can_install() -> bool:
	return mode == "source" or mode == "release" or (mode == "clone" and branch == GameUpdate.BRANCH)


## True when the game was started from the editor (F5): it can pull, but the
## editor has to start it again.
static func in_editor() -> bool:
	return EngineDebugger.is_active()


func check() -> void:
	if busy():
		return
	mode = GameUpdate.current_mode()
	local = GameUpdate.local_commit()
	branch = GameUpdate.branch_of(BuildInfo.commit())
	pulled = ""
	remote = ""
	remote_save = 0
	message = ""
	_sha256 = ""
	if mode == "none":
		_to("unavailable", "This copy can't update itself: start it from the playtest launcher (tools/playtest/play_game.bat), or ask for a newer build.")
		return
	if mode != "clone" and GameUpdate.update_key() == null:
		_to("unavailable", "This copy has no update key, so it can't tell a real update from a fake one. Download the newest playtest build instead.")
		return
	_to("checking", "")
	if mode != "clone":
		# A source or release copy installs only a signed update (GameUpdate.read_signed_feed).
		if not _get_url("release", GameUpdate.signed_feed_for(mode)):
			_to("failed", "Couldn't reach GitHub.")
	elif not _get_url("commit", GameUpdate.API + "/commits/" + GameUpdate.BRANCH):
		_to("failed", "Couldn't reach GitHub.")


func download() -> void:
	if state != "available" or not can_install():
		return
	if mode == "clone":
		_pull = Thread.new()
		_pull.start(_pull_clone.bind(ProjectSettings.globalize_path("res://").trim_suffix("/"), _pulled))
		_to("downloading", "")
		return
	_path = GameUpdate.download_path(mode)
	if _path == "" or _url == "":
		_to("failed", "No place to put the download.")
		return
	DirAccess.make_dir_recursive_absolute(_path.get_base_dir())
	DirAccess.remove_absolute(_path)
	if not GameUpdate.is_sha256(_sha256):
		_to("failed", "The update has no checksum, so it wasn't downloaded.")
		return
	_http.download_file = _path + ".part"   # renamed when whole, so a cut-off download is never installed
	_http.timeout = 0.0
	if _http.request(_url, _headers(true)) != OK:
		_to("failed", "The download didn't start.")
		return
	_step = "download"
	_to("downloading", "")


## Megabytes downloaded so far, and the whole size (0 when GitHub doesn't say).
func progress_mb() -> Vector2:
	if state != "downloading":
		return Vector2.ZERO
	var total := _http.get_body_size()
	return Vector2(_http.get_downloaded_bytes() / 1048576.0, maxf(total, 0) / 1048576.0)


## Closes the game and lets the launcher (a source copy) or the swap script
## (an exported build) put the update in place and start it again.
func install(tree: SceneTree) -> void:
	if state != "ready":
		return
	if mode == "clone":
		if in_editor():
			return
		var windows := OS.get_name() == "Windows"
		var args := GameUpdate.restart_args(OS.get_cmdline_args(), OS.get_cmdline_user_args(),
				ProjectSettings.globalize_path("res://").trim_suffix("/"))
		var script := GameUpdate.restart_script(windows, OS.get_process_id(), OS.get_executable_path(), args)
		if windows:
			var bat := ProjectSettings.globalize_path(GameUpdate.RELEASE_DIR).path_join("restart_clone.bat")
			DirAccess.make_dir_recursive_absolute(bat.get_base_dir())
			var f := FileAccess.open(bat, FileAccess.WRITE)
			if f == null:
				_to("failed", "Couldn't write the restart script. Close the game and start it again.")
				return
			f.store_string(script)
			f.close()
			OS.shell_open(bat)
		else:
			OS.create_process("sh", PackedStringArray(["-c", script]))
	elif mode == "source":
		var note := FileAccess.open(_path.get_base_dir().path_join(GameUpdate.SOURCE_NOTE), FileAccess.WRITE)
		if note != null:
			note.store_string(remote + "\n")
			note.close()
		OS.shell_open(GameUpdate.launcher())
	elif mode == "release":
		var exe := OS.get_executable_path()
		var bat := ProjectSettings.globalize_path(GameUpdate.RELEASE_DIR).path_join("apply_update.bat")
		var f := FileAccess.open(bat, FileAccess.WRITE)
		if f == null:
			_to("failed", "Couldn't write the update script.")
			return
		f.store_string(GameUpdate.apply_script(OS.get_process_id(), _path, exe.get_base_dir(), exe))
		f.close()
		OS.shell_open(bat)
	tree.quit()


## On the pull's own thread: only GameUpdate's static helpers and locals.
static func _pull_clone(root: String, done: Callable) -> void:
	var r := GameUpdate.pull_clone(root)
	done.call_deferred(r)


## On the check's own thread: only GameUpdate's static helpers and locals.
static func _verify_zip(part: String, sha256: String, done: Callable) -> void:
	done.call_deferred(GameUpdate.sha256_matches(part, sha256))


func _verified(ok: bool) -> void:
	if _verify != null:
		_verify.wait_to_finish()
		_verify = null
	var part := _path + ".part"
	if not ok:
		DirAccess.remove_absolute(part)
		_to("failed", "The download doesn't match its checksum, so it wasn't installed. Try again.")
		return
	DirAccess.rename_absolute(part, _path)
	_to("ready", "")


func _pulled(r: Dictionary) -> void:
	if _pull != null:
		_pull.wait_to_finish()
		_pull = null
	pulled = str(r.get("out", ""))
	if not bool(r.get("ok", false)):
		_to("failed", "git pull didn't finish:\n" + pulled)
		return
	var now := GameUpdate.local_commit()
	if now != "":
		local = now
	_to("ready", "")


func _headers(download := false) -> PackedStringArray:
	return PackedStringArray(["User-Agent: " + GameUpdate.USER_AGENT,
		"Accept: " + ("application/octet-stream" if download else "application/vnd.github+json")])


func _get_url(step: String, url: String) -> bool:
	if url == "":
		return false
	_http.download_file = ""
	_http.timeout = 20.0
	if _http.request(url, _headers()) != OK:
		return false
	_step = step
	return true


func _to(s: String, why: String) -> void:
	state = s
	message = why
	changed.emit()


func _json(body: PackedByteArray) -> Dictionary:
	var d = JSON.parse_string(body.get_string_from_utf8())
	return d if d is Dictionary else {}


func _on_done(result: int, code: int, _headers_in: PackedStringArray, body: PackedByteArray) -> void:
	var step := _step
	_step = ""
	if step == "download":
		var part := _path + ".part"
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			DirAccess.remove_absolute(part)
			_to("failed", "The download stopped (%s). Try again." % _why(result, code))
			return
		# The signed update gave the zip's SHA-256: check the whole file on a thread
		# of its own (a build is hundreds of megabytes) before it is renamed, so a
		# damaged or swapped download is never unpacked.
		_verify = Thread.new()
		_verify.start(_verify_zip.bind(part, _sha256, _verified))
		return
	if step == "release" and code == 404:
		_to("unavailable", "No update has been published for download yet.")
		return
	if step == "save" and (result != HTTPRequest.RESULT_SUCCESS or code != 200):
		_to("available", "")   # the save version is only a warning
		return
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_to("failed", "Couldn't check for updates (%s)." % _why(result, code))
		return
	match step:
		"commit":
			var d := _json(body)
			remote = str(d.get("sha", ""))
			var c = d.get("commit", {})
			if c is Dictionary:
				remote_title = str(c.get("message", "")).get_slice("\n", 0)
				var who = c.get("committer", {})
				if who is Dictionary:
					remote_date = str(who.get("date", "")).left(10)
			_found()
		"release":
			var f := GameUpdate.read_signed_feed(_json(body), GameUpdate.update_key(), GameUpdate.kind_for(mode))
			if f.is_empty():
				_to("failed", "The update isn't signed with this game's update key, so it wasn't trusted.")
				return
			remote = str(f["commit"])
			remote_title = str(f["title"])
			remote_date = str(f["date"])
			_url = str(f["zip"])
			_sha256 = str(f["sha256"])
			if not GameUpdate.is_commit(remote) or GameUpdate.same_commit(local, remote):
				_found()
				return
			remote_save = int(f["save_version"])
			_to("available", "")
		"save":
			remote_save = GameUpdate.save_version_in(body.get_string_from_utf8())
			_to("available", "")


func _found() -> void:
	if not GameUpdate.is_commit(remote):
		_to("failed", "GitHub's answer didn't name a commit.")
		return
	if GameUpdate.same_commit(local, remote):
		_to("current", "")
		return
	if not _get_url("save", GameUpdate.save_file_url(remote)):
		_to("available", "")   # the save version is only a warning: go on without it


func _why(result: int, code: int) -> String:
	if result != HTTPRequest.RESULT_SUCCESS:
		return "no connection" if result in [HTTPRequest.RESULT_CANT_CONNECT, HTTPRequest.RESULT_CANT_RESOLVE] else "error %d" % result
	return "GitHub answered %d" % code


## What the Update page says, a line per paragraph.
func describe(save_now: int) -> Array[String]:
	var out: Array[String] = []
	var here := "This copy: %s." % (local.left(10) if local != "" else "an unknown version")
	match state:
		"idle":
			out.append(here)
		"checking":
			out.append("Checking GitHub for a newer version ...")
		"current":
			out.append("%s It is the newest version." % here)
		"available", "downloading", "ready":
			out.append("A newer version is out: %s%s." % [remote.left(10), " from " + remote_date if remote_date != "" else ""])
			if remote_title != "":
				out.append("\"%s\"" % remote_title)
			if remote_save > 0 and remote_save != save_now:
				out.append("It changes the save version (%d to %d): worlds saved by this copy won't load after the update. They stay on disk." % [save_now, remote_save])
			elif remote_save == save_now:
				out.append("Your worlds will still load after it.")
			out.append("Everyone in a co-op game needs the same version, so tell the others to update too.")
			if mode == "clone" and not can_install():
				out.append("This copy is a git clone on %s: switch it to main (GitHub Desktop, or git switch main) to update it here, or merge main into your branch." % ("branch " + branch if branch != "" else "no branch"))
			if state == "downloading" and mode == "clone":
				out.append("Pulling from GitHub ...")
			elif state == "ready" and mode == "clone":
				if in_editor():
					out.append("Pulled. Stop the game and run it again from the editor (F5); the editor imports the new files.")
				else:
					out.append("Pulled. Restart to load it: the game closes, imports the new files and starts again.")
			elif state == "downloading" and _verify != null:
				out.append("Downloaded. Checking it against its checksum ...")
			elif state == "downloading":
				var p := progress_mb()
				out.append("Downloading: %.0f MB%s" % [p.x, " of %.0f MB" % p.y if p.y > 0.0 else ""])
			elif state == "ready":
				out.append("Downloaded. Restart to install it: the game closes, puts the new version in place and starts again.")
		_:
			out.append(here)
			if message != "":
				out.append(message)
	return out
