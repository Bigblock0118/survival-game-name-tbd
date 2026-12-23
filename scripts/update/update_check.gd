class_name UpdateCheck
extends Node
## The network side of the start screen's Update button (Kyle, 2026-12-22;
## `docs/design/updates.md`): asks GitHub whether main (or the update link,
## for an exported build) is newer than this copy, which save version
## it has, downloads it and hands it to the launcher or the swap script.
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
var _url := ""            # what to download
var _path := ""           # where it goes
var _step := ""
var _http: HTTPRequest


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.use_threads = true
	add_child(_http)
	_http.request_completed.connect(_on_done)


func busy() -> bool:
	return state == "checking" or state == "downloading"


## True when this copy can download and install the update itself.
func can_install() -> bool:
	return mode == "source" or mode == "release"


func check() -> void:
	if busy():
		return
	mode = GameUpdate.current_mode()
	local = GameUpdate.local_commit()
	remote = ""
	remote_save = 0
	message = ""
	if mode == "none":
		_to("unavailable", "This copy can't update itself: start it from the playtest launcher (tools/playtest/play_game.bat), or ask for a newer build.")
		return
	_to("checking", "")
	if mode == "release":
		if not _get_url("release", GameUpdate.feed_url()):
			_to("failed", "Couldn't reach GitHub.")
	elif not _get_url("commit", GameUpdate.API + "/commits/" + GameUpdate.BRANCH):
		_to("failed", "Couldn't reach GitHub.")


func download() -> void:
	if state != "available" or not can_install():
		return
	_path = GameUpdate.download_path(mode)
	if _path == "" or _url == "":
		_to("failed", "No place to put the download.")
		return
	DirAccess.make_dir_recursive_absolute(_path.get_base_dir())
	DirAccess.remove_absolute(_path)
	_http.download_file = _path + ".part"   # renamed when whole, so a cut-off download is never installed
	_http.timeout = 0.0
	if _http.request(_url, _headers()) != OK:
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
	if mode == "source":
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


func _headers() -> PackedStringArray:
	return PackedStringArray(["User-Agent: " + GameUpdate.USER_AGENT, "Accept: application/vnd.github+json"])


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
		DirAccess.rename_absolute(part, _path)
		_to("ready", "")
		return
	if step == "release" and code == 404:
		_to("unavailable", "No build has been published for download yet.")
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
			_url = GameUpdate.source_zip_url(remote)
			_found()
		"release":
			var f := GameUpdate.read_feed(_json(body))
			if f.is_empty():
				_to("failed", "The update link's answer isn't an update.")
				return
			remote = str(f["commit"])
			remote_title = str(f["title"])
			remote_date = str(f["date"])
			_url = str(f["zip"])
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
			if mode == "clone":
				out.append("This copy is a git clone: update it with git pull.")
			if state == "downloading":
				var p := progress_mb()
				out.append("Downloading: %.0f MB%s" % [p.x, " of %.0f MB" % p.y if p.y > 0.0 else ""])
			elif state == "ready":
				out.append("Downloaded. Restart to install it: the game closes, puts the new version in place and starts again.")
		_:
			out.append(here)
			if message != "":
				out.append(message)
	return out
