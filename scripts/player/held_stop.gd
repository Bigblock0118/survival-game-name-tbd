class_name HeldStop
extends RefCounted
## Held actions that stop when their job is done (Block's Stone Age playtest,
## findings 7, 18 and 23; vault task T-0137). Holding left click or E sends a
## request again at every stroke. When the authority refuses one for a reason
## holding won't change (the fire is already burning, nothing to do with that
## here, no room in the hotbar and basket), its result carries "stop"
## (`GameAuthority._fail_stop`): the held action ends there, so the message is
## shown once and the hands go back to rest, and it starts again only when the
## key is let go and pressed again, or another item is taken in hand.
## A refusal that can change while held (too far away, still working) has no
## "stop" and repeats as before.
##
## On a co-op client the request answers "pending" at once; the host's answer
## brings the "stop" (main's `_on_net_result` passes it to `Player.held_stopped`),
## so the client stops the same way, at most a stroke later.

const LMB := "lmb"   # hold left click: request_swing, request_craft_strike
const E := "e"       # hold E: request_scoop
const R := "r"       # hold R: request_hand_work
const UNTIL_UP := "*"   # stopped until the button is let go

## The held action each request belongs to.
const BUTTON_OF := {
	"request_swing": LMB,
	"request_craft_strike": LMB,
	"request_scoop": E,
	"request_hand_work": R,
}

var _stopped := {}   # button -> what was in hand when it stopped
var _on := {}        # button -> the thing the hold has worked on since it was pressed (thing_of)


## The request's result: a "stop" ends the held `button` until it is pressed again.
func note(button: String, res: Dictionary, in_hand: String) -> void:
	if bool(res.get("stop", false)):
		# "release": only letting go works it again, even when what is in hand
		# changed (the cobble that just became a hammerstone mustn't go on to
		# break the rock it was struck on).
		_stopped[button] = UNTIL_UP if bool(res.get("release", false)) else in_hand


## True while the held `button` is stopped: send nothing more for it.
func blocks(button: String) -> bool:
	return _stopped.has(button)


## True when the held `button` has moved off the thing it was working on to
## another thing (second Stone Age playtest, 2026-12-24: holding the drill on
## a fire went on to "You can't dig grass with fire drill" x43 once the aim
## slid off, and pulling a yarrow went on to drilling the fire pit behind it
## x8). The hold then stops as a refusal's "stop" does, and the next thing
## needs a fresh press. Moving from ground to ground (digging along) or
## between a workpiece's cells keeps going.
func moved(button: String, target: Dictionary, in_hand: String) -> bool:
	var th := thing_of(target)
	if th == "":
		return false
	if not _on.has(button):
		_on[button] = th
		return false
	if str(_on[button]) == th:
		return false
	_stopped[button] = in_hand
	return true


## Every frame, for each button: letting it go, or taking another item in
## hand, lets it work again.
func step(button: String, down: bool, in_hand: String) -> void:
	if not down:
		_on.erase(button)
	if _stopped.has(button) and (not down or (str(_stopped[button]) != UNTIL_UP and str(_stopped[button]) != in_hand)):
		_stopped.erase(button)
		_on.erase(button)


## The thing a target is, as `moved` compares them: an entity by its id, any
## block or water as the ground, "" for nothing aimed at.
static func thing_of(target: Dictionary) -> String:
	if target.is_empty():
		return ""
	if str(target.get("kind", "")) == "entity":
		return "e:%d" % int(target.get("id", -1))
	return "ground"


## What is in hand, as `step` compares it: the hotbar slot and its item.
static func in_hand_of(inv: Dictionary) -> String:
	var st = Inventory.held(inv)
	return "%d:%s" % [Inventory.selected(inv), "" if st == null else str(st["item"])]
