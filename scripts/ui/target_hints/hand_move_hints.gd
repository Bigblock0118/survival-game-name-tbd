class_name HandMoveHints
extends RefCounted
## The crosshair box while a piece is worked by hand moves (HandMoves; Block,
## 2026-12-28, question 109101). It is kept to a few short lines and sits just
## above the hotbar (HUD.target_bottom), so it never covers the piece.


## For a workpiece on the ground whose stage can be worked now.
static func ground(e: Dictionary, cell := -1) -> Array:
	if ClayForm.applies(e):
		return _clay(e, cell)
	var acts := [["Hold LMB", str(Crafting.current_stage(e)["verb"]), true], ["E", "What to make  ·  take it apart", true]]
	return [_title(e), _info(e), acts]


## Clay formed like a coil pot (ClayForm): what each of the two clicks does.
static func _clay(e: Dictionary, cell: int) -> Array:
	var lk := HandMoves.stage_look(e)
	var n := ClayForm.total(e)
	var k := ClayForm.next(e)
	var lay := ClayForm.refuse(e, cell, true)
	var acts := []
	if cell >= 0 and ClayForm.done_at(e, cell) >= 0:
		acts.append(["LMB", str(lk["spoil"]), false])
	elif k < n:
		acts.append(["LMB", "%s (%d of %d)" % [str(lk["lay"]), k + 1, n], lay == "" and ClayForm.waiting(e) == 0])   # smoothing comes first: laid over, it leaves a seam
	if not ClayForm.single(e):
		acts.append(["RMB", str(lk["smooth"]), ClayForm.waiting(e) > 0])
	acts.append(["E", "What to make  ·  take it apart", true])
	return [_title(e), _info(e), acts]


## For the piece held up in the hands while R is held (HandJoinView.piece).
static func hands(piece: Dictionary) -> Array:
	return [_title(piece), _info(piece), [CraftKeys.row("Hold R", str(Crafting.current_stage(piece)["verb"]), true)]]


static func _title(e: Dictionary) -> String:
	var r := Crafting.recipe_of(e)
	return "%s  ·  step %d of %d" % [str(r["name"]).get_slice(" (", 0), int(e.get("stage", 0)) + 1, Crafting.stages(r).size()]


static func _info(e: Dictionary) -> String:
	var out := "%s." % HandMoves.stage_look(e)["hint"]
	var n := int(e.get("rough", 0))
	if n > 0:
		out += "\n%d loose, thin or uneven place%s so far: a little less quality" % [n, "" if n == 1 else "s"]
	return out
