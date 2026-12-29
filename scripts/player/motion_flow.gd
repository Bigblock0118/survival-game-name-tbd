class_name MotionFlow
extends RefCounted
## First-person motions that run on while their button is held, and the lift of
## what you made when a craft is done (Block's animation notes, 2026-12-28;
## ActionFeedback keeps one). A motion with a loop (data/motions.json "loops",
## [from, to] of the motion) doesn't start again from rest for the next stroke:
## it goes round that stretch until the button comes up or no more strokes are
## asked for, then plays on to its end. Looks only.

const LIFT := "lift"

const HELD_S := 0.15        # the button counts as down this long after the last frame it was
const SPARE_S := 0.8        # and a loop ends this long after its last stroke would have
const BLEND_S := 0.12       # over the join of the loop
const LIFT_S := 0.7
const LIFT_WAIT_S := 1.5    # a lift the hands weren't free for by then is dropped

## The last stroke asked for ran on from the one before.
var continued := false
## The finished item is in the hands in place of what you hold.
var lifting := false

var _held := 0.0
var _fresh := 0.0
var _result := ""      # a finished item waiting to be lifted
var _wait := 0.0


## Call every frame a button that works is down.
func keep() -> void:
	_held = HELD_S


## Whether asking for `motion` while `playing` runs on instead of starting over.
func goes_on(playing: String, motion: String) -> bool:
	return playing == motion and _held > 0.0 and ActionMotions.loop_of(motion) != Vector2.ZERO


## A stroke of `length` seconds was asked for, `on` from the last one or not.
func stroke(length: float, on: bool) -> void:
	continued = on
	_fresh = length + SPARE_S


func step(delta: float) -> void:
	_held = maxf(0.0, _held - minf(delta, 0.05))   # a long frame is not a button let go
	_fresh = maxf(0.0, _fresh - minf(delta, 0.1))


## Where `motion` is after reaching t: back round its loop while it runs on.
func wrap(motion: String, t: float) -> float:
	var l := ActionMotions.loop_of(motion)
	if l == Vector2.ZERO or t < l.y or _held <= 0.0 or _fresh <= 0.0:
		return t
	return l.x + fmod(t - l.y, l.y - l.x)


## A craft's result: what it made is lifted once the hands are free.
func made(res: Dictionary) -> void:
	var out: Variant = res.get("output")
	if res.get("completed", false) and out is Dictionary and (out as Dictionary).has("item"):
		_result = str((out as Dictionary)["item"])
		_wait = LIFT_WAIT_S


## The item to lift now, or "". `free`: nothing else is moving the hands.
func due(free: bool, delta: float) -> String:
	if _result == "":
		return ""
	_wait -= delta
	var item := _result
	if free or _wait <= 0.0:
		_result = ""
	return item if free and _wait > 0.0 else ""
