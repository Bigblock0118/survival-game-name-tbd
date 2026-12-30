class_name SpinRhythm
extends RefCounted
## The rhythm of spinning (asked for by Block, 2026-12-29: "let go for a moment
## as the thread fills, then go on"; docs/design/stations-by-hand.md). A thread
## has a mark a little past half way. Stopping there for a moment lets the twist
## run up into the fibre and the thread comes out even; spinning straight on, or
## stopping somewhere else, makes a weaker one. No fibre is ever lost. Twisting
## two threads into twine has no mark.
##
## Used by the drop spindle (Spinning) and both wheels (SpinningWheels): the
## work they keep for a half-spun thread gets "even" once it was done.

const PART := 0.6        # where the mark is
const PAUSE_S := 0.35    # how much longer than a turn the hand has to rest
const UNEVEN := 0.92     # quality of a thread that didn't get its rest
const SKILLED := 20.0    # from this level the rest may come a turn earlier or later still


## The turn after which to let go.
static func mark(need: int) -> int:
	return clampi(roundi(need * PART), 1, maxi(1, need - 1))


## Whether a rest after turn `n` counts.
static func in_window(n: int, need: int, lv: float) -> bool:
	return n >= 1 and n < need and absi(n - mark(need)) <= (2 if lv >= SKILLED else 1)


static func pause_ms(stroke_s: float) -> int:
	return int((stroke_s + PAUSE_S) * 1000.0)


## Before a turn goes in: `rested` ms since the one before.
static func turn(w: Dictionary, need: int, lv: float, rested: int, stroke_s: float) -> void:
	if rested >= pause_ms(stroke_s) and in_window(int(w["n"]), need, lv):
		w["even"] = true


static func quality(w: Dictionary) -> float:
	return 1.0 if w.get("even", false) or w.get("ply", false) else UNEVEN


## Weaken an uneven thread: after everything else, so the best fibre shows it too.
static func finish(thread: Dictionary, w: Dictionary) -> void:
	if quality(w) < 1.0 and thread.has("q"):
		thread["q"] = maxf(1.0, roundf(float(thread["q"]) * quality(w)))


## What is said after an uneven thread.
static func said(w: Dictionary) -> String:
	return "" if quality(w) >= 1.0 else " It is a little uneven: let go for a moment at the mark."
