class_name BridgeHints
extends RefCounted
## Target box lines for a rope bridge (RopeBridges), and the right-click
## line for tying a bridge rope to a post or tree.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	b.title = "Rope bridge"
	b.info = RopeBridges.describe(e)
	var eye := c.pos + Vector3(0, Player.EYE, 0)
	var at_end := eye.distance_to(e["a"]) <= ToolDefs.reach_m() + 0.75 or eye.distance_to(e["b"]) <= ToolDefs.reach_m() + 0.75
	b.acts.append(["E", "Untie it and take it down" if at_end else "Untie it at one of its ends", at_end])


## Right-click a rope onto a post or tree.
static func rmb(c: HintCtx, t: Dictionary, _st: Dictionary, item: String, _name: String) -> Variant:
	if item != RopeBridges.ROPE:
		return null
	var here := RopeBridges.anchor_at(c.authority, t)
	if here.is_empty():
		return null
	var from: Dictionary = c.authority.players.get(c.pid, {}).get("bridge_from", {})
	if from.is_empty():
		return ["RMB", "Tie a bridge rope to this %s" % here["kind"], true]
	if (from["pos"] as Vector3).distance_to(here["pos"]) < 0.3:
		return ["RMB", "Untie the bridge rope", true]
	var p := RopeBridges.plan(c.authority, from, here)
	if not p["ok"]:
		return ["RMB", str(p["why"]), false]
	var inv := c.authority.inventory(c.pid)
	var have := Inventory.count_item(inv, RopeBridges.ROPE) >= int(p["ropes"]) and RopeBridges.slat_for(inv, int(p["slats"])) != ""
	return ["RMB", "String the bridge across to here (%s: %d ropes, %d planks or poles)" % [Units.length(float(p["span"]), 1), int(p["ropes"]), int(p["slats"])], have]
