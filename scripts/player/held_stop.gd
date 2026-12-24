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

## The held action each request belongs to.
const BUTTON_OF := {
	"request_swing": LMB,
	"request_craft_strike": LMB,
	"request_scoop": E,
}

var _stopped := {}   # button -> what was in hand when it stopped


## The request's result: a "stop" ends the held `button` until it is pressed again.
func note(button: String, res: Dictionary, in_hand: String) -> void:
	if bool(res.get("stop", false)):
		_stopped[button] = in_hand


## True while the held `button` is stopped: send nothing more for it.
func blocks(button: String) -> bool:
	return _stopped.has(button)


## Every frame, for each button: letting it go, or taking another item in
## hand, lets it work again.
func step(button: String, down: bool, in_hand: String) -> void:
	if _stopped.has(button) and (not down or str(_stopped[button]) != in_hand):
		_stopped.erase(button)


## What is in hand, as `step` compares it: the hotbar slot and its item.
static func in_hand_of(inv: Dictionary) -> String:
	var st = Inventory.held(inv)
	return "%d:%s" % [Inventory.selected(inv), "" if st == null else str(st["item"])]
