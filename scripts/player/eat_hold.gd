class_name EatHold
extends RefCounted
## Eating by holding right click (Block, 2026-12-28: "change eating to Hold RMB
## (~0.4-0.5s with a short bite/eat cue) anywhere so plain tap RMB lays all 9
## food recipes on valid surfaces without Shift"). While food, or a remedy that
## has something to do, is in hand, pressing right click waits: held for
## eat_hold_s it eats one, wherever it is aimed, and the hand starts for the
## mouth a little before (eat_cue_s), so you can see it coming and let go.
## Held on, it eats another every eat_next_s until you are full, the slot is
## empty or the button comes up. Let go sooner it was a tap, and does what a
## right click does with anything else in hand: lay it down to craft with, put
## it in the fire or the basket, pick up what lies there (Player.tap_right_click).
## The times are in data/survival.json "nutrition".

const LONGEST_FRAME_S := 0.1   # one long frame must not turn a click into a bite

var _on := false
var _t := 0.0
var _wait := 0.0
var _cued := false
var _ate := 0
var _in_hand := ""


## True when holding right click with this stack in hand eats it (or uses it
## like food).
static func edible(a: GameAuthority, pid: int, st: Variant) -> bool:
	if st == null:
		return false
	var item := str(st["item"])
	return Survival.is_food(item) or (Remedies.is_remedy(item) and Remedies.wants(a.vitals(pid), item))


## What a tap says when there was nothing here to do with the food in hand.
static func how(item: String) -> String:
	return "Hold right click to %s the %s." % ["eat" if Survival.is_food(item) else "use", ItemDefs.item_name(item).to_lower()]


## Right click went down. True when it is held food, and the click waits for
## `step` to tell a hold from a tap.
func start(p: Player) -> bool:
	if not edible(p.authority, p.player_id, Inventory.held(p.authority.inventory(p.player_id))):
		return false
	_on = true
	_t = 0.0
	_wait = float(Survival.cfg("nutrition")["eat_hold_s"])
	_cued = false
	_ate = 0
	_in_hand = HeldStop.in_hand_of(p.authority.inventory(p.player_id))
	return true


## Every frame, with whether right click is down.
func step(p: Player, holding: bool, delta: float) -> void:
	if not _on:
		return
	if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		_end(p)
		return
	advance(p, holding, delta)


## `step` once the mouse is known to be the game's (tests call this).
func advance(p: Player, holding: bool, delta: float) -> void:
	if not _on:
		return
	if not p.input_enabled or Lifting.is_lifting(p.authority, p.player_id) \
			or p.authority.vitals(p.player_id).get("asleep", false) or HeldStop.in_hand_of(p.authority.inventory(p.player_id)) != _in_hand:
		_end(p)
		return
	if not holding:
		var tap := _ate == 0
		_end(p)
		if tap:
			p.tap_right_click()
		return
	_t += minf(delta, LONGEST_FRAME_S)
	if not _cued and _t >= _wait - _lead():
		if _ate > 0 and _refused(p):
			_end(p)   # full now: the first try says so, going on by itself doesn't
			return
		_cued = true
		p.feedback.play_motion("eat", 0.8)
	if _t >= _wait:
		_eat(p)


## How long before the bite the hand starts for the mouth.
static func _lead() -> float:
	var nu := Survival.cfg("nutrition")
	return float(nu["eat_hold_s"]) - float(nu["eat_cue_s"])


static func _refused(p: Player) -> bool:
	var st = Inventory.held(p.authority.inventory(p.player_id))
	if not edible(p.authority, p.player_id, st):
		return true
	var item := str(st["item"])
	return Survival.is_food(item) and Survival.refuse_eat(p.authority.vitals(p.player_id), item, Salting.meal(st, Stews.food_of_stack(st))) != ""


func _eat(p: Player) -> void:
	var r := p.authority.request_eat(p.player_id, "")
	if not r.get("ok", false):
		_ate += 1   # it was held, not tapped
		_end(p)
		return
	_ate += 1
	_t = 0.0
	_wait = float(Survival.cfg("nutrition")["eat_next_s"])
	_cued = false
	p.acted.emit("request_eat", r, {})


func _end(p: Player) -> void:
	_on = false
	if _cued and p.feedback.current_motion() == "eat":
		p.feedback.stop_motion()


# --- right click (RmbTable) ----------------------------------------------


static func rmb_how() -> RmbRow:
	return RmbRow.make("food.hold_to_eat",
		func(c: RmbClick) -> bool: return EatHold.edible(c.a, c.pid, c.st),
		func(c: RmbClick) -> Dictionary: return c.a._fail(c.pid, EatHold.how(c.item)))
