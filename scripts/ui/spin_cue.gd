class_name SpinCue
extends RefCounted
## What the screen shows while a thread is spun (SpinRhythm;
## docs/design/stations-by-hand.md): the bar with its mark, one line saying when
## to let go and when to go on, and the drop spindle sinking as its thread grows.
## Kept up for a moment after the button is let go, or the rest couldn't be
## seen. Looks only: reads the player's half-spun thread, never changes it.

const SINK_M := 0.13
const KEEP_S := 3.0   # how long the box stays after letting go

var progress := -1.0   # -1: nothing being spun
var mark := -1.0       # where the mark is on the bar, -1 without one
var ready := false     # rested long enough
var words := ""
var _last := {}
var _n := -1
var _since := 0.0      # seconds since the last turn went in
var _sunk := 0.0


## Once a frame. `down`: right click is held.
func step(a: GameAuthority, pid: int, target: Dictionary, down: bool, delta: float) -> void:
	var now := look(a, pid, target)
	_since += delta
	if now.is_empty():
		progress = -1.0
		_n = -1
		return
	if int(now["n"]) != _n or now["what"] != _last.get("what", ""):
		_n = int(now["n"])
		_since = 0.0
	_last = now
	if not down and _since > KEEP_S:
		progress = -1.0
		return
	var need := int(now["need"])
	progress = float(_n) / need
	mark = -1.0 if now["ply"] else float(SpinRhythm.mark(need)) / need
	var due: bool = not now["ply"] and not now["even"] and SpinRhythm.in_window(_n, need, float(now["lv"]))
	ready = now["even"] or (due and not down and _since >= SpinRhythm.pause_ms(float(now["stroke_s"])) / 1000.0 + 0.05)
	if now["ply"]:
		words = "Hold right click to twist the threads together"
	elif ready:
		words = "The twist has run in: spin on"
	elif due:
		words = "Let go for a moment" if down else "Wait..."
	elif _n < SpinRhythm.mark(need):
		words = "Spin up to the mark, then let go for a moment"
	else:
		words = "Past the mark: this thread will be uneven"


## The thread under the player's hand: {"what", "n", "need", "even", "ply",
## "stroke_s", "lv"}, or {}.
static func look(a: GameAuthority, pid: int, target: Dictionary) -> Dictionary:
	if Spinning.held_progress(a, pid, target) < 0.0:
		return {}
	var p: Dictionary = a.players[pid]
	var st = Inventory.held(a.inventory(pid))
	var w: Dictionary = p["spin_work"] if st != null else p["wheel_work"]
	var out := {"n": int(w["n"]), "even": bool(w.get("even", false)), "ply": bool(w.get("ply", false)), "lv": a.skill_level(pid, Spinning.KIND)}
	if st != null:
		out["what"] = "spindle"
		out["need"] = Spinning.strokes_needed(st)
		out["stroke_s"] = float(Spinning.spindle_cfg(str(st["item"])).get("stroke_s", 0.7))
	else:
		var e := a.entities.get_entity(int(w["id"]))
		out["what"] = "wheel %d" % int(w["id"])
		out["need"] = SpinningWheels.strokes_needed(e, out["ply"])
		out["stroke_s"] = float(SpinningWheels.cfg(e).get("stroke_s", 0.45))
	return out


## The crosshair box while spinning: what is aimed at gives way to the thread.
func box() -> Array:
	return ["Spinning a thread" if mark >= 0.0 else "Twisting twine", words, []]


## The held spindle hangs lower the more thread there is on it.
func sink(held_root: Node3D, delta: float) -> void:
	var to := progress * SINK_M if progress > 0.0 and _last["what"] == "spindle" else 0.0
	if is_equal_approx(to, _sunk) or held_root == null:
		return
	var low := held_root.find_child(HeldModels.SPINDLE_LOW, true, false) as Node3D
	var line := held_root.find_child(HeldModels.SPINDLE_LINE, true, false) as Node3D
	if low == null or line == null:
		_sunk = 0.0
		return
	_sunk = move_toward(_sunk, to, delta * 0.25)
	low.position.y = -_sunk
	line.position = (line.get_meta("at") as Vector3) - Vector3(0, _sunk * 0.5, 0)
	line.scale.y = 1.0 + _sunk / 0.14
