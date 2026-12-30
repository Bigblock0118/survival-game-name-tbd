class_name FishingHands
extends RefCounted
## What left click does with a hook line or fishing pole in hand (Block,
## 2026-12-29; docs/design/line-fishing.md). With no line out: hold to draw back,
## let go to throw (from a canoe a click lets it down). With the line out: a
## click strikes. With a fish on: hold to pull, let go to give. Everything is
## asked of the authority (request_fish); this keeps only the draw.

const AGAIN_S := 0.4   # a held pull is said again this often

var _drawn := -1.0     # seconds drawn back, -1 not drawing
var _power := -1.0     # let go at this power, on its way out of the hand
var _was_down := false
var _pulling := false
var _said := 0.0
var _in_hand := ""


## How far drawn back, 0 to 1; -1 when not.
func power() -> float:
	if _drawn < 0.0:
		return -1.0
	return _power if _power >= 0.0 else clampf(_drawn / float(HandLines.cfg()["draw_s"]), 0.0, 1.0)


## Every frame. True when left click is the line's, and nothing else swings.
func step(p: Player, down: bool, delta: float) -> bool:
	var pressed := down and not _was_down
	_was_down = down
	var a := p.authority
	var pid := p.player_id
	var st = Inventory.held(a.inventory(pid))
	if st == null or not LineFishing.fishes(str(st["item"])) or not p.input_enabled or Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED \
			or a.vitals(pid).get("asleep", false):
		_stop(p)
		return false
	if _drawn >= 0.0 and str(st["item"]) != _in_hand:
		_stop(p)
	var out := LineFishing.shown(a, pid)
	if not out.is_empty():
		_drawn = -1.0
		_power = -1.0
		_line(p, str(out.get("ph", "")), down, pressed, delta)
		return true
	_pulling = false
	if _drawn >= 0.0:
		_draw(p, down, delta)
		return true
	if not pressed:
		return down and open(p, str(st["item"]))
	if not open(p, str(st["item"])):
		return false
	if p.boating:
		_ask(p, "throw", 0.0)
		return true
	_drawn = 0.0
	_power = -1.0
	_in_hand = str(st["item"])
	p.feedback.raise_throw("cast")
	return true


## Is there room to throw? A line in the hand still digs and works what is
## aimed at in reach; a pole only fishes, and only things standing there come first.
static func open(p: Player, item: String) -> bool:
	var kind := str(p.target.get("kind", ""))
	return p.boating or kind in ["", "water"] or (item == LineFishing.POLE and kind != "entity")


func _draw(p: Player, down: bool, delta: float) -> void:
	var fb := p.feedback
	if fb.current_motion() != "cast":
		_stop(p)
		return
	if down and _power < 0.0:
		_drawn += delta
		return
	if _power < 0.0:
		_power = power()
	if fb.throw_drawn():
		fb.let_fly()
	if fb.motion_t() >= float(ActionMotions.windup("cast")["release"]):
		var k := _power
		_drawn = -1.0
		_power = -1.0
		if not _ask(p, "throw", k).get("ok", false):
			fb.lower_throw()


func _line(p: Player, ph: String, down: bool, pressed: bool, delta: float) -> void:
	_said += delta
	if ph != LineFishing.FIGHT:
		_pulling = false
		if pressed:
			_ask(p, "strike", 0.0)
			p.feedback.play_motion("fish_strike", 0.45)
		return
	if down != _pulling or (down and _said >= AGAIN_S):
		_pulling = down
		_said = 0.0
		_ask(p, "pull" if down else "give", 0.0)
	if down:
		p.feedback.play_motion("fish_pull", 0.9)
		p.feedback.keep_motion()


func _ask(p: Player, what: String, k: float) -> Dictionary:
	var res := p.authority.request_fish(p.player_id, what, p.look_dir(), k)
	p.acted.emit("request_fish", res, {})
	return res


func _stop(p: Player) -> void:
	if _drawn >= 0.0:
		p.feedback.lower_throw()
	_drawn = -1.0
	_power = -1.0
	_pulling = false
