class_name HintBox
extends RefCounted
## What one target's hint helper fills in: the title and detail lines and the
## actions ([key, text, possible]). A helper that has the whole answer at once
## sets `early` instead (TargetHints returns it as it is).

var title := ""
var info := ""
var acts: Array = []
var early: Array = []


func result() -> Array:
	return [title, info, acts]
