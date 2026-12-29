class_name MoveFeel
extends RefCounted
## How walking and jumping feel to the player at the screen (Block, 2026-12-28):
## the view eases up over a half-block step instead of snapping, a jump pressed
## just before landing or just after walking off an edge still happens, and the
## view angle opens a little at a sprint and closes a little under a heavy load.
## Only the moving player's view and input: nothing here is saved or sent.

const COYOTE_S := 0.1         ## s after walking off an edge that a jump still happens
const BUFFER_S := 0.12        ## s before landing that a jump press is remembered
const STEP_EASE := 14.0       ## how fast the view catches up with a step (per second)
const STEP_LAG_MAX := 0.75    ## m the view may trail below on a fast climb
const FOV_SPRINT := 3.0       ## degrees wider at a sprint
const FOV_LOADED := -2.0      ## degrees narrower at the slowest a load makes you
const FOV_EASE := 8.0         ## how fast the angle changes (per second)

var _coyote := 0.0
var _buffer := 0.0
var _jump_down := false
var _lag := 0.0               ## m the view is below its place after a step up
var _fov := 0.0               ## degrees added to the camera's own angle now


## One physics step of the jump key: true when a jump should start now.
## `held` is the key this step, `can` whether the player may jump at all
## (awake, on foot, the game holding the mouse), `vy` the upward speed.
## Holding the key jumps again on each landing, as before.
func jump(held: bool, can: bool, on_floor: bool, vy: float, delta: float) -> bool:
	var pressed := held and not _jump_down
	_jump_down = held
	if not can:
		forget_jump()
		return false
	_buffer = BUFFER_S if pressed else maxf(_buffer - delta, 0.0)
	_coyote = COYOTE_S if on_floor else maxf(_coyote - delta, 0.0)
	var go := (held and on_floor) or ((pressed or _buffer > 0.0) and (on_floor or (_coyote > 0.0 and vy <= 0.0)))
	if go:
		forget_jump()
	return go


## Drop any remembered press or edge: after a jump, a hit, or leaving the ground
## by boat, ladder, water or flight.
func forget_jump() -> void:
	_coyote = 0.0
	_buffer = 0.0
	_jump_down = true   # a key still held (Space to let go of a ladder) is not a new press


## The camera's height this step. `now` is where it was, `eye` where it rests,
## `stepped` how far the body was just lifted up a step.
func eye_y(now: float, eye: float, stepped: float, delta: float) -> float:
	var base := move_toward(now + _lag, eye, delta * 3.0)
	_lag = minf(_lag * exp(-STEP_EASE * delta) + stepped, STEP_LAG_MAX)
	if _lag < 0.001:
		_lag = 0.0
	return base - _lag


## The camera's angle this step. `now` is the angle it has, `sprinting` whether
## the player runs, `load_mult` the speed left under the load (1 = unhindered)
## and `slowest` the least a load ever leaves.
func fov(now: float, sprinting: bool, load_mult: float, slowest: float, delta: float) -> float:
	var loaded := clampf((1.0 - load_mult) / maxf(1.0 - slowest, 0.001), 0.0, 1.0)
	var want := ((FOV_SPRINT if sprinting else 0.0) + FOV_LOADED * loaded) * GameSettings.camera_motion()   # Options → Accessibility
	var was := _fov
	_fov = lerpf(_fov, want, 1.0 - exp(-FOV_EASE * delta))
	if absf(_fov - want) < 0.01:
		_fov = want
	return now + _fov - was


## The camera was just given the angle from the options: ease from there.
func fov_reset() -> void:
	_fov = 0.0
