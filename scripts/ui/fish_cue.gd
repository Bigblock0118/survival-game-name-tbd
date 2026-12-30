class_name FishCue
extends RefCounted
## What the screen says while a line is out (LineFishing; docs/design/
## line-fishing.md): how far the throw is drawn back, and with a fish on how hard
## the cord pulls, with the mark where it is about to go. Reads only.

const DANGER := 0.75   # where the bar's mark is, and the bar turns red

var progress := -1.0
var mark := -1.0
var danger := false
var title := ""
var words := ""


## Once a frame. `power` is FishingHands.power().
func step(a: GameAuthority, pid: int, power: float, delta: float) -> void:
	var was := progress
	progress = -1.0
	mark = -1.0
	danger = false
	title = ""
	words = ""
	if power >= 0.0:
		progress = clampf(power, 0.01, 0.99)
		return
	var f := LineFishing.shown(a, pid)
	if f.is_empty():
		return
	if str(f.get("ph", "")) != LineFishing.FIGHT:
		title = "Your line is out"
		words = "Small dips are nibbles. Left click when the float goes right under, right click to bring it in."
		return
	var to := clampf(float(f.get("strain", 0.0)), 0.01, 0.99)
	progress = to if was < 0.0 else move_toward(was, to, delta * 2.5)
	mark = DANGER
	danger = progress >= DANGER
	title = "A fish is on"
	if bool(f.get("run", false)):
		words = "It runs: let go of the button"
	else:
		words = "It's tired: hold left click and bring it in" if f.get("spent", false) else "It rests: hold left click to pull"


## Is a line being thrown or out?
func on() -> bool:
	return progress >= 0.0 or title != ""


## The crosshair box, or [] while the throw is drawn back.
func box() -> Array:
	return [title, words, []]
