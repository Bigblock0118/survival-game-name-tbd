class_name MetalHammer
extends RefCounted
## The cast metal hammer (Block, question 3464 (c), 2026-12-23: better than
## the hammerstone at every hammering step, with fewer blows and better
## hardened edges, and needed for forging and fine work). Its numbers are on
## the item's "tool" "hammer" action in data/items.json:
## - "blows": the share of a stage's blows it needs (0.6: a five-blow stage
##   takes three). Each blow moves the stage on by more than one, so the
##   copper is worked as hard in fewer blows (ColdWork counts what the stage
##   moved on, not the blows).
## - "q": a stage with "work": true finished with it adds this quality
##   factor to the piece once ("Hammered hard with a metal hammer").
## The hot forging stages use its "forge" action, which no hammerstone has
## (question 3465), so they need it.
## Called from Workpieces.swing, inside the authority's request.

const BONUS := "Hammered hard with a metal hammer"


static func _hammer(tool_id: String) -> Dictionary:
	return ToolDefs.tool_data(tool_id).get("hammer", {})


## How far one blow of this tool moves a stage on (1 for a hammerstone).
static func per_blow(sg: Dictionary, tool_id: String) -> int:
	if str(sg.get("tool", "")) != "hammer":
		return 1
	var m := float(_hammer(tool_id).get("blows", 1.0))
	if m >= 0.999:
		return 1
	var h := int(sg.get("hits", 1))
	return maxi(1, ceili(float(h) / float(maxi(1, roundi(h * m)))))


## The blows this tool takes for a stage.
static func blows(sg: Dictionary, tool_id: String) -> int:
	return ceili(float(int(sg.get("hits", 1))) / float(per_blow(sg, tool_id)))


## A hammer stage that hardens the metal, finished with a metal hammer: the
## piece takes the bonus once.
static func note_stage(sg: Dictionary, tool_id: String, e: Dictionary) -> void:
	if str(sg.get("tool", "")) != "hammer" or not bool(sg.get("work", false)) or bool(e.get("metal_hammered", false)):
		return
	var q := float(_hammer(tool_id).get("q", 1.0))
	if q <= 1.0:
		return
	e["metal_hammered"] = true
	var bs: Array = e.get("bonuses", [])
	bs.append([BONUS, q])
	e["bonuses"] = bs
