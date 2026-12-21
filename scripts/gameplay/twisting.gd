class_name Twisting
extends RefCounted
## Cord, twine and rope twisted by hand where the fibre lies, a click at a
## time, like weaving (Block, 2026-12-21, question 1493). A twisting recipe is
## a weave recipe with "twist": true: each row of its "weave" is one strand
## (two for cord and twine, three for rope), each cell one turn of it. Left
## click twists the strand (an "X" cell), right click wraps it over the one
## beside it (an "O" cell): the reverse wrap that locks two plies together.
## The wrong one is a mistake like a wrong crossing in a weave, which costs
## quality (a weaker cord); too many and the fibre comes apart and is given
## back. Everything else (rows in order, extras taken at the end, the
## Spinning skill named by the recipe's "skill") is Weaving's. This file only
## says it in cord words and tells weaving and twisting apart; the mesh is
## TwistModels.


static func is_twist(r: Dictionary) -> bool:
	return Weaving.is_weave(r) and bool(r.get("twist", false))


## The words a weave or a twist is told in.
static func words(r: Dictionary) -> Dictionary:
	if is_twist(r):
		return {"over": "twist", "under": "wrap", "over_act": "Twist this turn of the strand", "under_act": "Wrap it over the next strand",
			"unit": "turn", "units": "turns", "row": "strand", "work": "twisting", "done": "twisted", "undo": "The fibre comes apart: you get the %s back.",
			"aim": "Aim at a turn on the strand marked out."}
	return {"over": "over", "under": "under", "over_act": "Weft over this crossing", "under_act": "Weft under it",
		"unit": "crossing", "units": "crossings", "row": "row", "work": "weaving", "done": "woven", "undo": "Too many mistakes: you unpick the weave and get the %s back.",
		"aim": "Aim at a crossing in the row marked out."}


## The crosshair line for the aimed cell: what the pattern wants there.
static func want_line(r: Dictionary, over: bool) -> String:
	if is_twist(r):
		return "This turn wants a %s: %s click." % ["twist" if over else "wrap", "left" if over else "right"]
	return "The pattern takes the weft %s here: %s click." % ["over" if over else "under", "left" if over else "right"]


## The feedback after a wrong click.
static func mistake_line(r: Dictionary, over: bool, mistakes: int) -> String:
	if is_twist(r):
		return "That turn wanted a %s (mistakes %d of %d allowed): the cord will be weaker." % [
			"wrap" if over else "twist", mistakes, int(r.get("max_mistakes", 3))]
	return "That crossing should go %s (mistakes %d of %d allowed)." % [
		"over" if not over else "under", mistakes, int(r.get("max_mistakes", 3))]
