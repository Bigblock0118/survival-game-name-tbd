class_name HoldToggle
extends RefCounted
## "Toggle hold actions" (Options → Accessibility; Block, 2026-12-28: click once
## to keep chopping, mining or sweeping until clicked again or done). With the
## option on, a press that starts something held latches it: the player code
## goes on seeing the button down until it is pressed again or the work is over.
## With the option off nothing latches, and `down` is the button itself.
##
## Player asks `down` wherever it used to ask whether a button is held, latches
## only the presses that start held work (a tap that opens, picks up or throws
## stays a tap), and calls `step` once a frame. All of it is on this screen: the
## authority sees the same requests a held button sends.
## Design: docs/design/comfort-options.md.

const LMB := "lmb"      # swing, strike, sweep
const RMB := "rmb"      # great wheel, grindstone, drop spindle, harpoon line
const USE := "use"      # E: drink, scoop, work a pot bellows
const WORK := "work"    # R: join, take apart, mark a map
const SPRINT := "sprint"
const SNEAK := "sneak"
const WORK_BUTTONS := [LMB, RMB, USE, WORK]   # one at a time: starting one ends the others
## Held work that has done nothing for this long is over.
const IDLE_S := 3.0
## A sprint pressed while standing still waits this long for you to set off.
const SPRINT_WAIT_S := 2.0

var _on := {}      # button -> {"slot", "thing", "idle", "moved"}
var _spent := {}   # button -> true: the press that let it go counts for nothing until it comes up
var _fresh := {}   # sprint/sneak -> whether it was on before the press now down (see chord)


## Whether `button` counts as held, `raw` being whether it is physically down.
func down(button: String, raw: bool) -> bool:
	if _spent.has(button):
		if raw:
			return false
		_spent.erase(button)
	return raw or _on.has(button)


func latched(button: String) -> bool:
	return _on.has(button)


## A press of a latched button lets it go and does nothing else: true then.
func press_ends(button: String) -> bool:
	if not _on.has(button):
		return false
	_on.erase(button)
	_spent[button] = true
	return true


## Latch a button whose press has just started held work, if the option is on.
## `slot` is the hotbar slot in hand, `thing` what is being worked ("" when the
## work doesn't care what is aimed at).
func latch(button: String, slot: int, thing := "") -> void:
	if GameSettings.hold_toggle():
		_on[button] = {"slot": slot, "thing": thing, "idle": 0.0, "moved": false}


## Sprint or sneak pressed: on becomes off and off becomes on.
func flip(button: String) -> void:
	if not GameSettings.hold_toggle():
		return
	_fresh[button] = _on.has(button)
	if not press_ends(button):
		latch(button, -1)


## Another key or click while Shift or Ctrl is still down: it was held for that
## (Shift+E, Ctrl+Q), so put sprint or sneak back as it was.
func chord(button: String, raw: bool) -> void:
	if not _fresh.has(button) or not raw:
		return
	if bool(_fresh[button]):
		_spent.erase(button)
		latch(button, -1)
	else:
		_on.erase(button)
	_fresh.erase(button)


func release(button: String) -> void:
	_on.erase(button)


## Another action was pressed: whatever work was going on is over.
func release_work() -> void:
	for b in WORK_BUTTONS:
		_on.erase(b)


func clear() -> void:
	_on.clear()
	_spent.clear()
	_fresh.clear()


## The work a latched button does got something done (or is still being done).
func worked(button: String) -> void:
	if _on.has(button):
		_on[button]["idle"] = 0.0


## What a request's answer means for a latched button: done or still going
## keeps it, a refusal that waiting won't mend ends it.
func answered(button: String, res: Dictionary) -> void:
	if res.get("ok", false) or res.get("pending", false):
		worked(button)
	elif not (str(res.get("reason", "")) in ["rate", "spot"]):
		release(button)


## Once a frame. `playing`: the game has the mouse and you are awake and in no
## menu. `slot`: the hotbar slot in hand. `moving`: a walking key is down.
## `aimed`: HoldToggle.thing_of the target. `aiming_piece`: a piece worked by
## hand is under the crosshair, which can take any time to sweep.
func step(delta: float, playing: bool, slot: int, moving: bool, aimed: String, aiming_piece: bool) -> void:
	if _on.is_empty():
		return
	if not playing or not GameSettings.hold_toggle():
		clear()
		return
	for b: String in _on.keys():
		var s: Dictionary = _on[b]
		if b == SNEAK:
			continue
		if b == SPRINT:
			if moving:
				s["moved"] = true
				s["idle"] = 0.0
				continue
			s["idle"] = float(s["idle"]) + delta
			if bool(s["moved"]) or float(s["idle"]) > SPRINT_WAIT_S:
				_on.erase(b)
			continue
		if int(s["slot"]) != slot or (str(s["thing"]) != "" and aimed != "" and aimed != str(s["thing"])):
			_on.erase(b)
			continue
		if b == LMB and aiming_piece:
			s["idle"] = 0.0
			continue
		s["idle"] = float(s["idle"]) + delta
		if float(s["idle"]) > IDLE_S:
			_on.erase(b)


## What E is working on, as `step` compares it: water, loose stuff, or one
## placed thing.
static func thing_of(target: Dictionary) -> String:
	match str(target.get("kind", "")):
		"water":
			return "water"
		"voxel":
			return "ground"
		"entity":
			return "e:%d" % int(target.get("id", -1))
	return ""


## The line under which the player reads that something is latched, "" when
## nothing is. Keys are the default ones; the screen puts the player's own in.
func note() -> String:
	if _on.has(LMB):
		return "Working: click to stop"
	if _on.has(RMB):
		return "Working: right click to stop"
	if _on.has(USE):
		return "Working: press E to stop"
	if _on.has(WORK):
		return "Working: press R to stop"
	if _on.has(SNEAK):
		return "Sneaking: press %s to stop" % KeyBinds.shown("sneak")
	if _on.has(SPRINT):
		return "Sprinting: press %s to stop" % KeyBinds.shown("sprint")
	return ""
