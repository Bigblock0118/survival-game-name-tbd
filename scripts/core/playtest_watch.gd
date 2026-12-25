class_name PlaytestWatch
extends RefCounted
## What the playtest log (PlaytestLog) learns by watching the player each
## frame: slow frames, a player pushing against the world without getting
## anywhere (stuck), the first time each item is held, and each new next-step
## hint. Main owns one and calls `step` every frame and `hint` when the hint
## line is worked out. Every method is cheap with no log open.

## A frame longer than this is a spike (seconds). The 100 ms line is the one
## the walk test and the F10 report already use.
const SPIKE_S := 0.1
## Spikes in the first seconds are the world still settling in, and a log
## keeps no more than this many (a bad machine would fill it with them).
const SPIKE_GRACE_S := 20.0
const SPIKE_MAX := 80
## Stuck: movement keys held this long on foot, yet the player moved less
## than this many blocks sideways.
const STUCK_WINDOW_S := 3.0
const STUCK_MIN_M := 0.4
## The same stuck place is written once, then again only after this long.
const STUCK_COOLDOWN_S := 30.0

var _age := 0.0
var _spikes := 0
var _spiked_over := false
var _stuck_t := 0.0
var _stuck_from := Vector3.ZERO
var _stuck_cool := 0.0
var _held: Dictionary = {}
var _last_held := ""
var _hint_id := ""


## One frame. `delta` is the frame's real length; `pos` and `walking` (movement
## keys held, mouse captured, awake, on foot) and `held` (the hotbar item, ""
## for an empty hand) are the local player's; `game_h` the game clock.
func step(delta: float, pos: Vector3, walking: bool, held: String, game_h: float) -> void:
	if not PlaytestLog.active():
		return
	_age += delta
	if delta > SPIKE_S and _age > SPIKE_GRACE_S and DisplayServer.window_is_focused():
		if _spikes < SPIKE_MAX:
			PlaytestLog.event("spike", {"ms": roundi(delta * 1000.0), "at": PlaytestLog.block_text(pos), "game_h": snappedf(game_h, 0.01)})
		elif not _spiked_over:
			_spiked_over = true
			PlaytestLog.event("spike", {"note": "no more spikes are written"})
		_spikes += 1
	if held != _last_held:
		_last_held = held
		if held != "" and not _held.has(held):
			_held[held] = true
			PlaytestLog.event("first_held", {"item": held, "at": PlaytestLog.block_text(pos), "game_h": snappedf(game_h, 0.01)})
	_stuck_cool = maxf(0.0, _stuck_cool - delta)
	if not walking:
		_stuck_t = 0.0
		return
	if _stuck_t == 0.0:
		_stuck_from = pos
	_stuck_t += delta
	if _stuck_t >= STUCK_WINDOW_S:
		var moved := Vector2(pos.x - _stuck_from.x, pos.z - _stuck_from.z).length()
		if moved < STUCK_MIN_M and _stuck_cool <= 0.0:
			_stuck_cool = STUCK_COOLDOWN_S
			PlaytestLog.event("stuck", {"at": PlaytestLog.block_text(pos), "held": held, "game_h": snappedf(game_h, 0.01)})
		_stuck_t = 0.0


## The next-step hint line as main worked it out ("" = none). Each new hint is
## written once when it first shows, and again only after another one has.
func hint(id: String, text: String) -> void:
	if id == _hint_id or not PlaytestLog.active():
		return
	_hint_id = id
	if id != "":
		PlaytestLog.event("hint", {"id": id, "text": text})
