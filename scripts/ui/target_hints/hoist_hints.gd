class_name HoistHints
extends RefCounted
## Target box lines for a hoist (Hoists), and the right-click line for
## hanging a pulley block.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	b.title = "Hoist (block and tackle)" if Hoists.pulleys(e) >= 2 else "Hoist"
	b.info = Hoists.describe(e)
	var sneak := bool((c.authority.players.get(c.pid, {}) as Dictionary).get("sneak", false))
	if sneak:
		b.acts.append(["Hold LMB", "Let the hook down", not Hoists.at_bottom(e)])
	else:
		b.acts.append(["Hold LMB", "Haul the hook up (sneak to let it down)", not Hoists.at_top(e) and Hoists.load_kg(e) <= Hoists.lift_kg(e)])
	var hp := Hoists.hook_point(e)
	var eye := c.pos + Vector3(0, Player.EYE, 0)
	var at_hook := eye.distance_to(hp) <= ToolDefs.reach_m() + 0.5 or eye.distance_to(hp + Vector3(0, 0.5, 0)) <= ToolDefs.reach_m() + 0.5
	b.acts.append(["RMB", "Hang what you hold on the hook" if at_hook else "Hang things on the hook when it's in reach", at_hook and not e.has("log")])
	var what := "Take the hoist down"
	if not (e.get("goods", []) as Array).is_empty():
		what = "Take a stack off the hook"
	elif e.has("log"):
		what = "Unhook the log"
	elif Hoists.at_bottom(e) and not Hoists._log_by_hook(c.authority, e).is_empty():
		what = "Hook the log lying here"
	b.acts.append(["E", what if at_hook else "Reach the hook to use it", at_hook])


## Right-click a pulley block under a beam, or onto a hoist.
static func rmb(c: HintCtx, t: Dictionary, _st: Dictionary, item: String, _name: String) -> Variant:
	if not Hoists.is_pulley(item):
		return null
	if t.get("kind", "") == "entity":
		var e := c.entities.get_entity(int(t["id"]))
		if str(e.get("type", "")) == Hoists.TYPE:
			if Hoists.pulleys(e) >= 2:
				return ["RMB", "It has two pulleys already", false]
			return ["RMB", "Add a second pulley: a block and tackle lifts twice the weight", true]
		return null
	if t.get("kind", "") != "voxel":
		return null
	var p := Hoists.plan(c.world, t, c.entities, Hoists.look_of(c.authority, c.pid, t))
	if not p["ok"]:
		return ["RMB", str(p["why"]), false]
	var inv := c.authority.inventory(c.pid)
	var rope := Inventory.count_item(inv, Hoists.ROPE) > 0
	var drop := Units.length((p["pos"] as Vector3).y - float(p["bottom"]), 1)
	if p.has("tripod"):
		var miss := Hoists.tripod_missing(inv)
		if not rope and miss == "":
			miss = "carry a rope"
		return ["RMB", "Stand a pole tripod here and hang the pulley from it (%s)%s" % [drop, "" if miss == "" and rope else ": " + (miss if miss != "" else "carry a rope")], miss == "" and rope]
	return ["RMB", "Hang the pulley here and let the rope down (%s)%s" % [drop, "" if rope else ": carry a rope"], rope]
