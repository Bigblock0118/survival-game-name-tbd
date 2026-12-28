class_name ThrowWindup
extends RefCounted
## Throwing by hand, seen (Block, 2026-12-28: "spear throwing needs
## animation"). Right click draws the arm back, the throwing stick or spear
## waits there while the button is held, and it goes when the button is let
## go: a quick click draws back and throws in one. The throw itself is asked
## for at the moment it leaves the hand (request_throw, aimed where you look
## then). Switching item, opening a menu or falling asleep lowers it again.
## Launchers (bow, spear-thrower, sling) are held the same way (Block,
## 2026-12-28: an aim cue for the bow draw): hold to keep it drawn, let go to
## loose, and a click looses as soon as it is drawn, which takes the launcher's
## "draw" seconds. A loosed launcher stays in the hand.

var _on := false
var _let_go := false
var _in_hand := ""
var _motion := "throw"   # the motion raised: "shoot" for a bow, "throw" for anything thrown or slung
var _t := 0.0            # seconds since it was raised
var _need := 0.0         # seconds a launcher takes to draw (0 for a throw by hand)


## Raise the held throwable or draw the held launcher. False: not raised
## (hands full or no arrows, say), and the caller asks for the throw at once so
## the reason is shown.
func start(p: Player, stack: Dictionary) -> bool:
	if _on:
		return true
	if Hands.busy_reason(p.authority, p.player_id, str(stack["item"])) != "":
		return false
	var tool_id := str(stack["item"])
	_motion = "throw"
	_need = 0.0
	if Hunting.can_shoot(tool_id):
		var sh: Dictionary = ToolDefs.tool_data(tool_id)["shoot"]
		if Hunting.ammo_addr(p.authority.inventory(p.player_id), str(sh["ammo"])) == "":
			return false
		_motion = ActionMotions.pick(tool_id, "shoot")
		_need = float(sh.get("draw", 1.0)) / Quality.tool_speed(float(stack.get("q", -1.0)))
	_on = true
	_let_go = false
	_t = 0.0
	_in_hand = HeldStop.in_hand_of(p.authority.inventory(p.player_id))
	p.feedback.raise_throw(_motion, _need)
	p.acted.emit("request_throw_ready", p.authority.request_throw_ready(p.player_id, true), {})
	return true


## How far drawn, 0 to 1 at full draw; -1 with nothing raised.
func readiness(p: Player) -> float:
	if not _on:
		return -1.0
	var k := p.feedback.motion_t() / float(ActionMotions.windup(_motion)["hold"])
	if _need > 0.0:
		k = minf(k, _t / _need)
	return clampf(k, 0.0, 1.0)


## Every frame, with whether right click is down.
func step(p: Player, holding: bool, delta: float) -> void:
	if not _on:
		return
	_t += delta
	var fb := p.feedback
	if fb.current_motion() != _motion or not p.input_enabled or Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED \
			or p.authority.vitals(p.player_id).get("asleep", false) or HeldStop.in_hand_of(p.authority.inventory(p.player_id)) != _in_hand:
		cancel(p)
		return
	if not holding:
		_let_go = true
	if not _let_go or _t < _need:
		return
	if fb.throw_drawn():
		fb.let_fly()
	if fb.motion_t() >= float(ActionMotions.windup(_motion)["release"]):
		_throw(p)


func cancel(p: Player) -> void:
	if not _on:
		return
	_on = false
	p.feedback.lower_throw()
	p.acted.emit("request_throw_ready", p.authority.request_throw_ready(p.player_id, false), {})


func _throw(p: Player) -> void:
	var rt := p.authority.request_throw(p.player_id, p.look_dir())
	if not rt.get("ok", false):
		cancel(p)
		return
	_on = false
	if str(rt.get("action", "")) != "shoot":
		p.feedback.loose()   # what was thrown is out of the hand; a launcher stays
	p.acted.emit("request_throw", rt, {})


## request_throw_ready: only says whether others should see the arm go up
## or down.
static func ready(a: GameAuthority, pid: int, on: bool) -> Dictionary:
	if not a.players.has(pid):
		return {"ok": false}
	if on:
		var st = Inventory.held(a.inventory(pid))
		if a._asleep(pid) or st == null or not (Hunting.can_throw(st["item"]) or Hunting.can_shoot(st["item"])):
			return {"ok": false}
	return {"ok": true, "action": "throw_ready", "on": on}
