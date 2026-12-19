extends RefCounted
## Smoke checks for background music (asked for by Block, 2026-12-19): now
## and then with long quiet gaps, more likely at dawn and dusk, the Music
## volume and frequency settings, and the player. Kept in its own file so
## parallel branches don't collide in smoke_test.gd; run from there with
## `t` = the smoke test.


static func run(t) -> void:
	print("-- background music: gaps, times of day, settings")
	_rules(t)
	_settings(t)
	_node(t)


static func _rules(t) -> void:
	t.check(MusicPlayer.gap_scale(50.0) == 1.0 and is_equal_approx(MusicPlayer.gap_scale(100.0), 0.25)
		and is_equal_approx(MusicPlayer.gap_scale(25.0), 2.0) and MusicPlayer.gap_scale(0.0) == INF,
		"the Music frequency setting shortens or stretches the quiet gaps, and 0 turns music off")
	var c := MusicPlayer.cfg()
	var lo := MusicPlayer.next_gap_s(c, 50.0, 0.0) / 60.0
	var hi := MusicPlayer.next_gap_s(c, 50.0, 1.0) / 60.0
	t.check(lo >= 5.0 and hi <= 40.0 and hi > lo, "at the default frequency a piece comes every %d to %d minutes" % [roundi(lo), roundi(hi)])
	t.check(MusicPlayer.phase(6.0) == "dawn" and MusicPlayer.phase(12.0) == "day" and MusicPlayer.phase(19.5) == "dusk"
		and MusicPlayer.phase(23.0) == "night" and MusicPlayer.phase(2.0) == "night", "the day is split into dawn, day, dusk and night")
	t.check(float(c.get("dawn_dusk_mult", 1.0)) > 1.0, "pieces come sooner at dawn and dusk")
	var tracks := [{"file": "a.ogg", "times": ["dawn", "dusk"]}, {"file": "b.ogg", "times": []},
		{"file": "c.ogg", "times": ["night"], "seasons": ["winter"]}]
	t.check(MusicPlayer.pick(tracks, "day", "summer", [], 0.0) == "b.ogg", "by day only a piece for any time fits")
	t.check(MusicPlayer.pick(tracks, "night", "winter", ["b.ogg"], 0.0) == "c.ogg", "a winter night piece on a winter night, not the one just played")
	t.check(MusicPlayer.pick(tracks, "night", "summer", ["b.ogg"], 0.9) == "b.ogg", "when only the last piece fits it may play again")
	t.check(MusicPlayer.pick([], "day", "summer", [], 0.5) == "", "no tracks: no music")
	var errs: Array[String] = []
	MusicPlayer.validate({"music": {"gap_min": [10.0, 5.0], "tracks": [{"file": "missing.ogg", "times": ["noon"]}]}}, errs)
	t.check(errs.size() == 3, "bad music data (gaps, a missing file, an unknown time) is caught at startup (%d)" % errs.size())
	var all_tracks: Array = c.get("tracks", [])
	var covered := true
	for ph in ["dawn", "day", "dusk", "night"]:
		for se in ["spring", "summer", "autumn", "winter"]:
			covered = covered and MusicPlayer.pick(all_tracks, ph, se, [], 0.5) != ""
	t.check(all_tracks.size() >= 8 and covered, "%d pieces, and one fits every part of the day in every season" % all_tracks.size())
	var good: Array[String] = []
	MusicPlayer.validate(GameData.sound(), good)
	t.check(good.is_empty(), "sound.json's music section passes its checks (%s)" % [good])


static func _settings(t) -> void:
	t.check(not GameSettings.option("sound", "music").is_empty() and not GameSettings.option("sound", "music_often").is_empty(),
		"Options > Sound has Music and Music frequency")
	GameSettings.apply_audio()
	t.check(AudioServer.get_bus_index(GameSettings.BUS_MUSIC) >= 0, "music plays on its own Music bus")


static func _node(t) -> void:
	var m := MusicPlayer.new()
	t.root.add_child(m)
	m.setup(t.clock)
	var tracks: Array = MusicPlayer.cfg().get("tracks", [])
	if not tracks.is_empty():
		m.start(str(tracks[0]["file"]))
		t.check(m.playing == str(tracks[0]["file"]), "a piece starts")
		m._on_finished()
		t.check(m.playing == "" and m.wait_s >= 60.0 * 5.0, "after a piece, a long quiet gap (%d s)" % roundi(m.wait_s))
	else:
		m.wait_s = 0.0
		m._process(0.1)
		t.check(m.playing == "" and m.wait_s > 0.0, "with no tracks nothing plays and it waits")
	m.queue_free()
