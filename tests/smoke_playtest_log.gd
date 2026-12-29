extends RefCounted
## Smoke checks for the local playtest log (asked for by Block, 2026-12-24;
## PlaytestLog, PlaytestWatch): the file is written on this PC only, one JSON
## line an event, holds no private details, and the watcher finds slow frames,
## stuck points, first held items and new hints. Own file so parallel branches
## don't collide in smoke_test.gd; run from there with `t` = the smoke test.

const DIR := "user://smoke_playtest_logs"
const DIR_ALT := "user://smoke_playtest_logs_alt"


static func run(t) -> void:
	print("-- Playtest log: written on this PC, one line an event, nothing private")
	Engine.set_meta(PlaytestLog.ROOT_META, DIR)
	_clear()
	_off(t)
	_writing(t)
	_watching(t)
	_death(t)
	_size_cap(t)
	_root_switch(t)
	_pruning(t)
	_clear()
	Engine.remove_meta(PlaytestLog.ROOT_META)


static func _lines(file: String) -> Array:
	var out := []
	for l in FileAccess.get_file_as_string(file).split("\n", false):
		var v = JSON.parse_string(l)
		out.append(v if v is Dictionary else {"bad": l})
	return out


static func _kinds(lines: Array, kind: String) -> Array:
	return lines.filter(func(l: Dictionary) -> bool: return l.get("kind", "") == kind)


static func _off(t) -> void:
	PlaytestLog.event("death", {"cause": "x"})   # nothing open: a no-op, never an error
	t.check(not PlaytestLog.active(), "with no log open, writing an event does nothing")
	GameSettings.set_value("gameplay", "playtest_log", false, false)
	t.check(PlaytestLog.begin() == "" and not PlaytestLog.active(), "with the option off no log is opened")
	GameSettings.set_value("gameplay", "playtest_log", true, false)


static func _writing(t) -> void:
	var file := PlaytestLog.begin({"role": "alone", "seed": 77})
	t.check(file.begins_with(DIR + "/playtest-") and FileAccess.file_exists(file), "a log file is made in the logs folder: " + file)
	PlaytestLog.event("hint", {"id": "x", "text": "Mail someone@example.com from 203.0.113.5 in " + OS.get_user_data_dir()})
	PlaytestLog.event("tip", {"text": "second line while open"})
	var while_open := _lines(file)
	t.check(PlaytestLog.active() and while_open.size() == 3 and while_open[1]["kind"] == "hint" and while_open[2]["kind"] == "tip",
		"two back-to-back events reach the file while the log stays open (%d lines)" % while_open.size())
	PlaytestLog.end()
	t.check(not PlaytestLog.active(), "ending a log closes it")
	var lines := _lines(file)
	t.check(lines.size() == 4 and lines[0]["kind"] == "start" and lines[3]["kind"] == "end" and lines.all(func(l: Dictionary) -> bool: return not l.has("bad")),
		"start, the events and end are four valid lines: %d" % lines.size())
	var h: Dictionary = lines[0]
	t.check(int(h["save_version"]) == SaveSystem.VERSION and h.has("commit") and h.has("godot") and h.has("gpu") and int(h["seed"]) == 77,
		"the first line has the build, the machine and the world's seed")
	var raw := FileAccess.get_file_as_string(file)
	t.check(not raw.contains("someone@") and not raw.contains("203.0.113.5") and not raw.contains(OS.get_user_data_dir()),
		"text in the log is scrubbed of emails, addresses and folders")
	var counts: Dictionary = lines[3]["counts"]
	t.check(int(counts.get("hint", 0)) == 1 and int(counts.get("tip", 0)) == 1, "the last line counts each kind")
	var second := PlaytestLog.begin()
	PlaytestLog.end()
	t.check(second != file, "a second play gets its own file")


static func _watching(t) -> void:
	var file := PlaytestLog.begin()
	var w := PlaytestWatch.new()
	var pos := Vector3(10.2, 40.0, -3.7)
	# A slow frame in the settling-in time is ignored, a later one is written.
	w.step(0.5, pos, false, "", 1.0)
	for i in int(PlaytestWatch.SPIKE_GRACE_S / 0.05) + 1:
		w.step(0.05, pos, false, "", 1.0)
	w.step(0.25, pos, false, "", 1.0)
	# First held item: once.
	w.step(0.016, pos, false, "flint_knife", 1.0)
	w.step(0.016, pos, false, "", 1.0)
	w.step(0.016, pos, false, "flint_knife", 1.0)
	w.step(0.016, pos, false, "stick", 1.0)
	# Pushing on the spot for the window: stuck, once, then not again at once.
	for i in 40:
		w.step(0.1, pos, true, "stick", 2.0)
	# Walking on: not stuck.
	var walk := pos
	for i in 40:
		walk += Vector3(0.05, 0, 0)
		w.step(0.1, walk, true, "stick", 2.0)
	w.hint("find_stone", "Look for stone")
	w.hint("find_stone", "Look for stone")
	w.hint("", "")
	w.hint("make_fire", "Make a fire")
	PlaytestLog.end()
	var lines := _lines(file)
	var spikes := _kinds(lines, "spike")
	t.check(spikes.size() == 1 and int(spikes[0]["ms"]) == 250 and spikes[0]["at"] == "10,40,-4",
		"one slow frame is written, with its length and place; the settling-in one is not (%s)" % str(spikes))
	var held := _kinds(lines, "first_held").map(func(l: Dictionary) -> String: return str(l["item"]))
	t.check(held == ["flint_knife", "stick"], "each item is written the first time it is held: %s" % str(held))
	var stuck := _kinds(lines, "stuck")
	t.check(stuck.size() == 1 and stuck[0]["at"] == "10,40,-4" and stuck[0]["held"] == "stick",
		"standing against the world with the keys held is written once as stuck (%d)" % stuck.size())
	var hints := _kinds(lines, "hint").map(func(l: Dictionary) -> String: return str(l["id"]))
	t.check(hints == ["find_stone", "make_fire"], "a hint is written when it first shows, not every frame: %s" % str(hints))
	# Many spikes stop at the cap.
	var file2 := PlaytestLog.begin()
	var w2 := PlaytestWatch.new()
	for i in int(PlaytestWatch.SPIKE_GRACE_S / 0.05) + 1:
		w2.step(0.05, pos, false, "", 1.0)
	for i in PlaytestWatch.SPIKE_MAX + 20:
		w2.step(0.2, pos, false, "", 1.0)
	PlaytestLog.end()
	var n := _kinds(_lines(file2), "spike").size()
	t.check(n <= PlaytestWatch.SPIKE_MAX + 2 and n >= PlaytestWatch.SPIKE_MAX, "a machine that spikes every frame fills only %d lines (%d)" % [PlaytestWatch.SPIKE_MAX, n])


static func _death(t) -> void:
	var a: GameAuthority = t.authority
	var file := PlaytestLog.begin()
	var was: Vector3 = a.players[1]["pos"]
	PlayerSurvival.die(a, 1, "drowning")
	t._stand(was)
	PlaytestLog.end()
	var d := _kinds(_lines(file), "death")
	t.check(d.size() == 1 and d[0]["cause"] == "drowning" and int(d[0]["player"]) == 1 and str(d[0]["at"]).count(",") == 2,
		"a death is written with its cause and place: %s" % str(d))


static func _size_cap(t) -> void:
	var file := PlaytestLog.begin()
	var big := "a".repeat(250_000)
	for i in 12:
		PlaytestLog.event("tip", {"text": big, "i": i})
	var capped := _lines(file)
	PlaytestLog.event("tip", {"text": "after cap"})
	PlaytestLog.end()
	var after := _lines(file)
	t.check(after.size() == capped.size() and after.size() >= 2 and after.all(func(l: Dictionary) -> bool: return not l.has("bad")),
		"a capped log stops growing and every line stays valid JSON (%d lines)" % after.size())
	var last: Dictionary = after[after.size() - 1]
	t.check(last.get("kind", "") == "end" and last.get("note", "") == "log full",
		"hitting MAX_BYTES writes the log-full end line once")


static func _root_switch(t) -> void:
	_clear_dir(DIR_ALT)
	var file1 := PlaytestLog.begin()
	PlaytestLog.event("tip", {"text": "before switch"})
	Engine.set_meta(PlaytestLog.ROOT_META, DIR_ALT)
	var file2 := PlaytestLog.begin()
	PlaytestLog.event("tip", {"text": "in alt root"})
	var removed1 := DirAccess.remove_absolute(ProjectSettings.globalize_path(file1))
	t.check(file2.begins_with(DIR_ALT + "/playtest-") and removed1 == OK,
		"switching ROOT_META and starting a new log closes the old file handle cleanly")
	Engine.set_meta(PlaytestLog.ROOT_META, DIR)
	PlaytestLog.event("tip", {"text": "after mid-run switch"})
	var removed2 := DirAccess.remove_absolute(ProjectSettings.globalize_path(file2))
	t.check(not PlaytestLog.active() and removed2 == OK,
		"switching ROOT_META mid-run closes the stale handle before writing")
	PlaytestLog.end()
	_clear_dir(DIR_ALT)


static func _pruning(t) -> void:
	_clear()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	for i in PlaytestLog.KEEP + 5:
		var f := FileAccess.open("%s/playtest-2026-01-01_00-00-%02d.log" % [DIR, i], FileAccess.WRITE)
		f.store_string("{}\n")
		f.close()
	var file := PlaytestLog.begin()
	PlaytestLog.end()
	var names := DirAccess.get_files_at(DIR)
	t.check(names.size() == PlaytestLog.KEEP and FileAccess.file_exists(file) and not names.has("playtest-2026-01-01_00-00-00.log"),
		"only the newest %d logs are kept, the oldest deleted (%d)" % [PlaytestLog.KEEP, names.size()])


static func _clear() -> void:
	_clear_dir(DIR)
	_clear_dir(DIR_ALT)


static func _clear_dir(dir: String) -> void:
	var gdir := ProjectSettings.globalize_path(dir)
	if not DirAccess.dir_exists_absolute(gdir):
		return
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir + "/" + f))
