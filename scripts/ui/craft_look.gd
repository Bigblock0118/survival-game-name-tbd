class_name CraftLook
extends RefCounted
## Which art a workpiece's stock gets (asked for by Block): stone (flake
## scars, cortex) or wood (fresh-cut faces, bark). The pieces themselves are
## drawn where they lie (WorkpieceModels, HandWorkModels); the crafting
## window's grid that this once drew is gone (Block, question 782). Looks
## only: the authority decides what a strike does.


## "stone" or "wood": which art and marks a workpiece's stock gets.
static func kind_of(e: Dictionary) -> String:
	var d := EntityViews.ground_detail(str(e["src"]["item"]))
	return "stone" if d == "stone" else "wood"
