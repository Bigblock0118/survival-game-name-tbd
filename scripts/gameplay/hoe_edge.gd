class_name HoeEdge
extends RefCounted
## The held hoe's "till" action as its stack's metal makes it (bronze step 6:
## "better hoes, larger plots and faster clearing"; Block, questions 4260
## and 4261).
##
## A till tool's stack may lay its by_material "tool" entry's "till" over the
## item's (the bronze hoe, cast in bronze from the copper hoe's mould): its
## "power" tills and hoes weeds faster, still one block a stroke, and its
## "wear" scales what each stroke takes off the tool.


## The held stack's "till" action: the item's, with its by_material "till"
## laid over it ({} when the tool doesn't till).
static func profile(a: GameAuthority, pid: int, tool_id: String) -> Dictionary:
	var p: Dictionary = ToolDefs.tool_data(tool_id).get("till", {})
	if p.is_empty() or pid < 0 or not a.players.has(pid):
		return p
	var st = Inventory.held(a.inventory(pid))
	if st == null or str(st["item"]) != tool_id:
		return p
	var over: Dictionary = (ItemDefs.by_material(st).get("tool", {}) as Dictionary).get("till", {})
	if over.is_empty():
		return p
	var out := p.duplicate()
	out.merge(over, true)
	return out


## Till power of pid's held tool (0 = it can't till).
static func power(a: GameAuthority, pid: int, tool_id: String) -> float:
	return float(profile(a, pid, tool_id).get("power", 0.0))


## What one stroke takes off the tool, against its usual wear (1 = as usual).
static func wear(a: GameAuthority, pid: int, tool_id: String) -> float:
	return float(profile(a, pid, tool_id).get("wear", 1.0))
