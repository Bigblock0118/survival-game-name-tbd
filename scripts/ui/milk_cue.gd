class_name MilkCue
extends RefCounted
## What the screen shows while an animal is milked (HandMilking;
## docs/design/farm-work-by-hand.md): the squeeze filling the bar up to its mark,
## and one line saying when to let go, how much is in, and whether the animal
## grows restless. Stays for a moment between squeezes. Looks only.

const KEEP_S := 2.5

var progress := -1.0   # -1: nobody is milking
var mark := -1.0
var ready := false     # let go now
var _title := ""
var _words := ""
var _since := INF


## Once a frame. `squeezed`: FarmHands.squeezed.
func step(a: GameAuthority, pid: int, target: Dictionary, squeezed: float, delta: float) -> void:
	_since = 0.0 if squeezed >= 0.0 else _since + delta
	var e := a.entities.get_entity(int(target["id"])) if target.get("kind", "") == "entity" else {}
	var st = Inventory.held(a.inventory(pid))
	if _since > KEEP_S or e.is_empty() or st == null or not Husbandry.wants_milk(a, str(st["item"]), target):
		progress = -1.0
		return
	var c := HandMilking.cfg()
	var full := float(c["full_s"])
	progress = clampf(squeezed / full, 0.0, 1.0)
	mark = float(c["mark_s"]) / full
	ready = squeezed >= 0.0 and HandMilking.on_beat(squeezed, a.skill_level(pid, HerdCalm.SKILL))
	_title = "%s: %s of milk left" % [Husbandry.name_of(e), Units.volume(float(e.get("milk_l", 0.0)))]
	var mood := HerdCalm.words(a, e)
	if mood != "":
		_words = mood + ": let go at the mark"
	elif squeezed < 0.0:
		_words = "Squeeze again"
	else:
		_words = "Let go" if ready else ("Squeeze..." if squeezed < float(c["mark_s"]) else "Too long: let go")
	if HerdCalm.wary(a, e):
		_words = mood


func on() -> bool:
	return progress >= 0.0


func box() -> Array:
	return [_title, _words, [["Hold RMB", "Squeeze, and let go at the mark", true]]]
