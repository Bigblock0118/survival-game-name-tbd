class_name MusicPlayer
extends Node
## Background music (asked for by Block, 2026-12-19; first draft): a quiet
## piece now and then with long quiet gaps between, more likely at dawn and
## dusk, so the world's own sounds carry most of the time (Block's choice).
## Options > Sound has Music (the Music bus volume) and Music frequency (how
## long the gaps are; 0 turns music off). Tracks are free CC0 pieces listed
## in data/sound.json "music" with their sources (assets/music/SOURCES.md).
##
## Client side only and made by Ambience (its child). The rules are static
## (`gap_scale`, `phase`, `pick`, `next_gap_s`) so the smoke test can check
## them; the node only plays what they say.

var clock: GameClock
var season := "spring"    # set by Ambience from its context
var wait_s := -1.0        # seconds until the next piece (counted faster at dawn and dusk); < 0: not set yet
var playing := ""         # file of the piece playing now

var _player: AudioStreamPlayer
var _recent: Array[String] = []
var _fade := 0.0          # 0-1 fade-in gain
var _rng := RandomNumberGenerator.new()


static func cfg() -> Dictionary:
	return GameData.sound().get("music", {})


func setup(c: GameClock) -> void:
	name = "MusicPlayer"
	clock = c
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_player = AudioStreamPlayer.new()
	_player.bus = GameSettings.BUS_MUSIC
	_player.volume_db = -80.0
	add_child(_player)
	_player.finished.connect(_on_finished)


func _process(delta: float) -> void:
	var c := cfg()
	var often := float(GameSettings.get_value("sound", "music_often"))
	if playing != "":
		var fs := maxf(0.1, float(c.get("fade_s", 4.0)))
		_fade = minf(1.0, _fade + delta / fs)
		if often <= 0.0:
			_fade = 0.0   # turned off: stop now
			_player.stop()
			_on_finished()
			return
		_player.volume_db = float(c.get("db", -4.0)) + linear_to_db(maxf(_fade, 0.0001))
		return
	if often <= 0.0:
		return
	var hour := clock.hour_of_day() if clock != null else 12.0
	if wait_s < 0.0:
		var fm: Array = c.get("first_min", [3.0, 6.0])
		wait_s = _rng.randf_range(float(fm[0]), float(fm[1])) * 60.0 * MusicPlayer.gap_scale(often)
	var ph := MusicPlayer.phase(hour)
	wait_s -= delta * (float(c.get("dawn_dusk_mult", 2.0)) if ph == "dawn" or ph == "dusk" else 1.0)
	if wait_s > 0.0:
		return
	var file := MusicPlayer.pick(c.get("tracks", []), ph, season, _recent, _rng.randf())
	if file == "":
		wait_s = 60.0   # nothing fits now: look again in a minute
		return
	start(file)


## Play a piece now (fading in).
func start(file: String) -> void:
	var path := str(cfg().get("dir", "res://assets/music/")) + file
	if not ResourceLoader.exists(path):
		wait_s = 60.0
		return
	var s := load(path) as AudioStream
	if s == null:
		wait_s = 60.0
		return
	_player.stream = s
	_fade = 0.0
	_player.volume_db = -80.0
	_player.play()
	playing = file
	_recent.append(file)
	while _recent.size() > int(cfg().get("no_repeat", 2)):
		Crumb.n = 2
		_recent.remove_at(0)


func _on_finished() -> void:
	playing = ""
	wait_s = MusicPlayer.next_gap_s(cfg(), float(GameSettings.get_value("sound", "music_often")), _rng.randf())


# --- rules (static, checked by the smoke test) -------------------------------

## How much the Music frequency setting (0-100) stretches the gaps: 1 at 50,
## halved every 25 more (0.25 at 100), doubled every 25 less; 0 is off (INF).
static func gap_scale(often: float) -> float:
	if often <= 0.0:
		return INF
	return pow(2.0, (50.0 - often) / 25.0)


## Part of the day for music: "dawn", "day", "dusk" or "night" (sound.json
## music dawn_h, dusk_h).
static func phase(hour: float) -> String:
	var c := cfg()
	var dw: Array = c.get("dawn_h", [5.0, 8.0])
	var dk: Array = c.get("dusk_h", [18.0, 21.0])
	if hour >= float(dw[0]) and hour < float(dw[1]):
		return "dawn"
	if hour >= float(dk[0]) and hour < float(dk[1]):
		return "dusk"
	if hour >= float(dw[1]) and hour < float(dk[0]):
		return "day"
	return "night"


## Seconds of quiet before the next piece: a random share (`roll` 0-1) of
## gap_min at the given frequency.
static func next_gap_s(c: Dictionary, often: float, roll: float) -> float:
	var g: Array = c.get("gap_min", [10.0, 20.0])
	return lerpf(float(g[0]), float(g[1]), roll) * 60.0 * gap_scale(often)


## A piece that fits the part of the day and the season and wasn't played
## lately (`roll` 0-1 picks among them), or "" when none does. Each track:
## {"file", "times" (parts of the day; empty = any), "seasons" (empty = any)}.
static func pick(tracks: Array, ph: String, season_name: String, recent: Array, roll: float) -> String:
	var fits := []
	for t in tracks:
		var td: Dictionary = t
		var times: Array = td.get("times", [])
		var seasons: Array = td.get("seasons", [])
		if (times.is_empty() or times.has(ph)) and (seasons.is_empty() or seasons.has(season_name)):
			fits.append(str(td["file"]))
	var fresh := fits.filter(func(f): return not recent.has(f))
	if fresh.is_empty():
		fresh = fits
	if fresh.is_empty():
		return ""
	return str(fresh[mini(int(roll * fresh.size()), fresh.size() - 1)])


## data/sound.json "music" (GameData, at startup): every track's file
## exists, gaps and hours are in range.
static func validate(sd: Dictionary, errors: Array[String]) -> void:
	var c: Dictionary = sd.get("music", {})
	if c.is_empty():
		errors.append("sound.json: missing section 'music'")
		return
	var g: Array = c.get("gap_min", [])
	if g.size() != 2 or float(g[0]) <= 0.0 or float(g[1]) < float(g[0]):
		errors.append("sound.json music: gap_min must be [low, high] above 0")
	for t in c.get("tracks", []):
		var f := str(c.get("dir", "res://assets/music/")) + str(t.get("file", ""))
		if not ResourceLoader.exists(f):
			errors.append("sound.json music: no file %s" % f)
		for ph in t.get("times", []):
			if not str(ph) in ["dawn", "day", "dusk", "night"]:
				errors.append("sound.json music: unknown time '%s' (dawn, day, dusk, night)" % ph)
