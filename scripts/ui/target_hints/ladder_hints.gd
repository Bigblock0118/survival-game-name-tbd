class_name LadderHints
extends RefCounted
## Target box lines for a hung rope ladder (RopeLadders), and the
## right-click line for letting a carried one down over an edge.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	b.title = "Wooden ladder" if RopeLadders.is_wooden(RopeLadders.item_of(e)) else "Rope ladder"
	b.info = RopeLadders.describe(e)
	b.acts.append(["W / S", "Walk into it to climb; Space lets go", true])
	var top := (c.pos + Vector3(0, Player.EYE, 0)).distance_to(e["pos"]) <= ToolDefs.reach_m() + 0.75 and c.pos.y >= (e["pos"] as Vector3).y - 1.0
	b.acts.append(["E", ("Take it up" if RopeLadders.is_wooden(RopeLadders.item_of(e)) else "Untie it and roll it up") if top else "Untie it at the top", top])


## Right-click a carried ladder onto the top of the ground at an edge.
static func rmb(c: HintCtx, t: Dictionary, st: Dictionary, item: String, _name: String) -> Variant:
	if not RopeLadders.is_ladder_item(item):
		return null
	var look: Vector3 = (t.get("position", c.pos) as Vector3) - c.pos
	var p := RopeLadders.plan(c.world, t, look, str(st["item"]), c.entities)
	if not p["ok"]:
		return ["RMB", str(p["why"]), false]
	return ["RMB", "Peg the ladder here and let it down (%s)" % Units.length(float(p["len"]), 1), true]
